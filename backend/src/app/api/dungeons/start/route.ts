import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { refuseWalledGuest } from '@/lib/game/guest-bind'
import { prisma } from '@/lib/prisma'
import { getStaminaConfig } from '@/lib/game/live-config'
import { generateDungeonFloorFromDB, getDungeonBossCountFromDB } from '@/lib/game/dungeon'
import { dungeonGate } from '@/lib/game/dungeon-access'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import { rateLimit } from '@/lib/rate-limit'
import { SLAIN_SELECT, isAsleep, isFreeLap, isSlain, nextAlive } from '@/lib/game/dungeon-laps'

/** The game has one difficulty: price, bosses and pay are counted for it. What the body says is not read. */
const DIFFICULTY = 'normal'

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`dungeon-start:${user.id}`, 10, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const walled = await refuseWalledGuest(user.id)
    if (walled) return walled

    const { DUNGEON_NORMAL: cost } = await getStaminaConfig()

    const body = await req.json()
    const { character_id, dungeon_id, floor: wanted } = body

    if (!character_id) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    // On a repeated lap the hero picks the boss; on the first one it is ignored.
    if (wanted !== undefined && wanted !== null && !(Number.isInteger(wanted) && wanted >= 1)) {
      return NextResponse.json({ error: 'floor must be a boss of this dungeon' }, { status: 400 })
    }

    const dungeonId = typeof dungeon_id === 'string' && dungeon_id ? dungeon_id : 'training_camp'
    const gate = await dungeonGate(prisma, character_id, dungeonId)
    if (gate === 'unknown') return NextResponse.json({ error: 'There is no such dungeon' }, { status: 404 })
    if (gate === 'locked') {
      return NextResponse.json({ error: 'Clear the dungeon before it first', code: 'DUNGEON_LOCKED' }, { status: 403 })
    }

    // The floor's content is read before the hero's row is locked: these helpers
    // use the global client, and waiting for a second connection while holding
    // the lock kept every other action of the hero waiting (tech audit T4).
    const [bossCount, progressBefore] = await Promise.all([
      getDungeonBossCountFromDB(dungeonId),
      prisma.dungeonProgress.findUnique({
        where: { characterId_dungeonId: { characterId: character_id, dungeonId } },
        select: SLAIN_SELECT,
      }),
    ])
    const floorAfter = (progress: Parameters<typeof nextAlive>[0]) =>
      wanted && isFreeLap(progress) ? Math.min(wanted, bossCount) : nextAlive(progress, bossCount) ?? bossCount
    const expectedFloor = floorAfter(progressBefore)
    const preparedFloor = await generateDungeonFloorFromDB(expectedFloor, DIFFICULTY, dungeonId)

    // Use transaction with row-level lock to prevent TOCTOU stamina exploit
    const result = await prisma.$transaction(async (tx) => {
      // Lock character row + check active run in parallel
      const [[character], activeRun, progress] = await Promise.all([
        tx.$queryRawUnsafe<Array<{
          id: string; user_id: string;
          current_stamina: number; max_stamina: number; last_stamina_update: Date | null
        }>>(
          `SELECT id, user_id, current_stamina, max_stamina, last_stamina_update FROM characters WHERE id = $1 FOR UPDATE`,
          character_id
        ),
        tx.dungeonRun.findFirst({
          where: { characterId: character_id, difficulty: { not: 'rush' } },
          select: { id: true, dungeonId: true, difficulty: true, currentFloor: true, state: true },
        }),
        tx.dungeonProgress.findUnique({
          where: { characterId_dungeonId: { characterId: character_id, dungeonId } },
          select: SLAIN_SELECT,
        }),
      ])

      if (!character) throw new Error('NOT_FOUND')
      if (character.user_id !== user.id) throw new Error('FORBIDDEN')

      // Another boss on the same free lap: the open run turns to him, its price
      // is paid. /pvp/match/complete pays only for the boss the match began with.
      if (activeRun) {
        const isTurn = wanted && isFreeLap(progress) && activeRun.dungeonId === dungeonId && activeRun.difficulty === DIFFICULTY
        if (!isTurn) throw new Error('ACTIVE_RUN_EXISTS')
        const nextFloor = floorAfter(progress)
        if (isSlain(progress, nextFloor)) throw new Error('BOSS_SLAIN')
        const old = (activeRun.state ?? {}) as { enemies?: unknown[] }
        if (activeRun.currentFloor === nextFloor && old.enemies?.length) {
          return { run: activeRun, startFloor: nextFloor, floor: { enemies: old.enemies, isBoss: true } }
        }
        const floor = nextFloor === expectedFloor ? preparedFloor : await generateDungeonFloorFromDB(nextFloor, DIFFICULTY, dungeonId)
        await tx.dungeonRun.update({
          where: { id: activeRun.id },
          data: {
            currentFloor: nextFloor,
            state: JSON.parse(JSON.stringify({ ...old, enemies: floor.enemies, isBoss: floor.isBoss })),
          },
        })
        return { run: activeRun, startFloor: nextFloor, floor }
      }

      // Check stamina with time-based regen
      const staminaResult = await calculateCurrentStamina(
        character.current_stamina,
        character.max_stamina,
        character.last_stamina_update ?? new Date()
      )
      if (staminaResult.stamina < cost) throw new Error('NOT_ENOUGH_STAMINA')

      // A cleared dungeon sleeps until it is woken (/api/dungeons/wake). It used
      // to open on its last boss again, which only a hand-made request could ask for.
      if (isAsleep(progress, bossCount)) throw new Error('DUNGEON_ASLEEP')

      // The locked read decides; the prepared floor is only a head start.
      const startFloor = floorAfter(progress)
      if (isSlain(progress, startFloor)) throw new Error('BOSS_SLAIN')

      // Deduct stamina
      await tx.character.update({
        where: { id: character_id },
        data: {
          currentStamina: staminaResult.stamina - cost,
          lastStaminaUpdate: staminaResult.since,
        },
      })

      // Generate first floor (try DB bosses first, fallback to hardcoded)
      const seed = Math.floor(Math.random() * 2147483647)
      const floor = startFloor === expectedFloor
        ? preparedFloor
        : await generateDungeonFloorFromDB(startFloor, DIFFICULTY, dungeonId)

      // Create the dungeon run
      const run = await tx.dungeonRun.create({
        data: {
          characterId: character_id,
          dungeonId,
          difficulty: DIFFICULTY,
          currentFloor: startFloor,
          seed,
          state: JSON.parse(JSON.stringify({
            enemies: floor.enemies,
            isBoss: floor.isBoss,
            floorsCleared: 0,
            totalGoldEarned: 0,
            totalXpEarned: 0,
          })),
        },
      })

      return { run, startFloor, floor }
    })

    return NextResponse.json({
      run_id: result.run.id,
      dungeon_id: dungeonId,
      current_floor: result.startFloor,
      floor: {
        number: result.startFloor,
        enemies: result.floor.enemies,
        isBoss: result.floor.isBoss,
      },
    }, { status: 201 })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'ACTIVE_RUN_EXISTS') return NextResponse.json({ error: 'An active dungeon run already exists. Finish or abandon it first.' }, { status: 409 })
      if (error.message === 'DUNGEON_ASLEEP') return NextResponse.json({ error: 'Everyone here is slain. The dungeon wakes tomorrow.' }, { status: 400 })
      if (error.message === 'BOSS_SLAIN') return NextResponse.json({ error: 'He is slain already. He stands up tomorrow.' }, { status: 400 })
      if (error.message === 'NOT_ENOUGH_STAMINA') return NextResponse.json({ error: 'Not enough stamina' }, { status: 400 })
    }
    console.error('start dungeon error:', error)
    return NextResponse.json(
      { error: 'Failed to start dungeon run' },
      { status: 500 },
    )
  }
}
