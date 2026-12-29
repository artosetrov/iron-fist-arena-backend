import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { getDungeonLapsConfig, getGoldRewardsConfig } from '@/lib/game/live-config'
import { getDungeonBossCountFromDB } from '@/lib/game/dungeon'
import { FIND_SELECT, findsLeft } from '@/lib/game/dungeon-finds'
import { DUNGEON_LOOT, HAD, loadTrophyMisses, trophyChance } from '@/lib/game/dungeon-loot'
import { LAP_SELECT, canWake, isAsleep, lapView, paidWakeUsed, wakePrice, wakesFree } from '@/lib/game/dungeon-laps'
import { walletNote } from '@/lib/wallet-ledger'

const REFUSALS: Record<string, [number, string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
  AWAKE: [400, 'This dungeon is awake already'],
  TOO_EARLY: [400, 'It wakes by itself tomorrow'],
  WOKEN_TODAY: [400, 'You have woken it once today'],
  NOT_ENOUGH_GOLD: [400, 'Not enough gold'],
  NOT_ENOUGH_GEMS: [400, 'Not enough gems'],
}

/**
 * GET /api/dungeons/wake?character_id&dungeon_id
 * What waking this dungeon costs, and its trophies with the chance they have now.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`dungeon-wake-look:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    const dungeonId = req.nextUrl.searchParams.get('dungeon_id')
    if (!characterId || !dungeonId) {
      return NextResponse.json({ error: 'character_id and dungeon_id are required' }, { status: 400 })
    }

    const drops = DUNGEON_LOOT[dungeonId] ?? []
    const ids = drops.map((d) => d.catalogId)
    const [hero, progress, bosses, laps, gold, misses, items] = await Promise.all([
      prisma.character.findFirst({ where: { id: characterId, userId: user.id }, select: { level: true } }),
      prisma.dungeonProgress.findUnique({
        where: { characterId_dungeonId: { characterId, dungeonId } },
        select: LAP_SELECT,
      }),
      getDungeonBossCountFromDB(dungeonId),
      getDungeonLapsConfig(),
      getGoldRewardsConfig(),
      loadTrophyMisses(prisma, characterId, dungeonId, ids),
      prisma.item.findMany({
        where: { catalogId: { in: ids } },
        select: { catalogId: true, itemName: true, itemType: true, rarity: true, imageKey: true, imageUrl: true },
      }),
    ])
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (!progress) return NextResponse.json({ error: 'This dungeon is awake already' }, { status: 400 })

    const byId = new Map(items.map((i) => [i.catalogId, i]))
    return NextResponse.json({
      lap: lapView(dungeonId, progress, bosses, new Date(), laps.REPEAT_STAMINA),
      price: wakePrice(hero.level, laps, gold.PVP_WIN_BASE),
      pity_points: laps.PITY_POINTS,
      // Entry paid for the whole first lap; on the next ones every fight is paid for.
      fight_stamina: laps.REPEAT_STAMINA,
      trophies: drops.flatMap((d) => {
        const item = byId.get(d.catalogId)
        return item
          ? [{
              floor: d.floor,
              name: item.itemName,
              type: item.itemType,
              rarity: item.rarity,
              image_key: item.imageKey,
              image_url: item.imageUrl,
              is_found: misses[d.catalogId] === HAD,
              chance: trophyChance(d, misses, laps.PITY_POINTS),
            }]
          : []
      }),
    })
  } catch (error) {
    console.error('dungeon wake look error:', error)
    return NextResponse.json({ error: 'Failed to look at the dungeon' }, { status: 500 })
  }
}

/**
 * POST /api/dungeons/wake
 * Body: { character_id, dungeon_id, pay: 'free' | 'gold' | 'gems' }
 * Everyone in a cleared dungeon stands up again: the next lap begins. A
 * repeated lap wakes the next day even when some were left alive.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`dungeon-wake:${user.id}`, 10, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const { character_id, dungeon_id, pay } = await req.json()
    if (!character_id || !dungeon_id || !['free', 'gold', 'gems'].includes(pay)) {
      return NextResponse.json({ error: 'character_id, dungeon_id and pay are required' }, { status: 400 })
    }

    // Config and catalog reads stay outside the transaction (P2028).
    const [bosses, laps, goldRewards] = await Promise.all([
      getDungeonBossCountFromDB(dungeon_id),
      getDungeonLapsConfig(),
      getGoldRewardsConfig(),
    ])

    const result = await prisma.$transaction(async (tx) => {
      // Always the account first, then the hero: the order of /stamina/refill.
      const [account] = await tx.$queryRaw<Array<{ gold: number; gems: number }>>`
        SELECT gold, gems FROM users WHERE id = ${user.id} FOR UPDATE`
      const [hero] = await tx.$queryRaw<Array<{ user_id: string; level: number }>>`
        SELECT user_id, level FROM characters WHERE id = ${character_id} FOR UPDATE`
      if (!hero || !account) throw new Error('NOT_FOUND')
      if (hero.user_id !== user.id) throw new Error('FORBIDDEN')

      const where = { characterId_dungeonId: { characterId: character_id as string, dungeonId: dungeon_id as string } }
      const state = await tx.dungeonProgress.findUnique({ where, select: LAP_SELECT })
      const now = new Date()
      if (!state || !canWake(state, bosses)) throw new Error('AWAKE')

      const price = wakePrice(hero.level, laps, goldRewards.PVP_WIN_BASE)
      const isFree = wakesFree(state, now)
      // Gold and gems wake only a dungeon where everyone is slain: paying for
      // the richest boss again and again is not for sale.
      if (!isFree && pay !== 'free' && !isAsleep(state, bosses)) throw new Error('AWAKE')
      if (pay === 'free' && !isFree) throw new Error('TOO_EARLY')
      // Never take money for what is free by now (the sheet was open at midnight).
      const cost = isFree ? { gold: 0, gems: 0 } : pay === 'gold' ? { gold: price.gold, gems: 0 } : { gold: 0, gems: price.gems }
      if (!isFree) {
        if (paidWakeUsed(state, now)) throw new Error('WOKEN_TODAY')
        if (account.gold < cost.gold) throw new Error('NOT_ENOUGH_GOLD')
        if (account.gems < cost.gems) throw new Error('NOT_ENOUGH_GEMS')
        await tx.user.update({
          where: { id: user.id },
          data: { gold: { decrement: cost.gold }, gems: { decrement: cost.gems }, ...walletNote('dungeon_wake', character_id) },
        })
      }

      const next = await tx.dungeonProgress.update({
        where,
        data: { lap: { increment: 1 }, lapIndex: 0, lapMask: 0, clearedAt: null, findsLap: 0, ...(isFree ? {} : { paidWakeAt: now }) },
        select: { ...LAP_SELECT, ...FIND_SELECT },
      })
      return { next, cost, gold: account.gold - cost.gold, gems: account.gems - cost.gems, now }
    })

    return NextResponse.json({
      lap: lapView(dungeon_id, result.next, bosses, result.now, laps.REPEAT_STAMINA),
      spent: result.cost,
      gold: result.gold,
      gems: result.gems,
      things: findsLeft(dungeon_id, result.next),
    })
  } catch (error) {
    const refusal = error instanceof Error ? REFUSALS[error.message] : undefined
    if (refusal) return NextResponse.json({ error: refusal[1] }, { status: refusal[0] })
    console.error('dungeon wake error:', error)
    return NextResponse.json({ error: 'Failed to wake the dungeon' }, { status: 500 })
  }
}
