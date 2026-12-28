import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { getDungeonLapsConfig, getGoldRewardsConfig } from '@/lib/game/live-config'
import { claimAccountOnce, findMark } from '@/lib/game/account-once'
import { dungeonGate } from '@/lib/game/dungeon-access'
import { SLAIN_SELECT, isSlain, nextAlive } from '@/lib/game/dungeon-laps'
import { FIND_SELECT, findAt, findGold, findPage, findsLeft, isFound, markFound } from '@/lib/game/dungeon-finds'
import { walletNote } from '@/lib/wallet-ledger'

const REFUSALS: Record<string, [number, string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
  TOO_FAR: [400, 'You have not come that far'],
  EMPTY: [409, 'Nothing lies here any more'],
}

/**
 * POST /api/dungeons/find
 * Body: { character_id, dungeon_id, place }
 * Picks up the small thing hidden at a place (1…10) the hero can walk to.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`dungeon-find:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const { character_id, dungeon_id, place } = await req.json()
    const kind = typeof dungeon_id === 'string' ? findAt(dungeon_id, place) : null
    if (typeof character_id !== 'string' || !character_id || !kind) {
      return NextResponse.json({ error: 'character_id, dungeon_id and place are required' }, { status: 400 })
    }

    // Config reads stay outside the transaction (P2028).
    const [laps, goldRewards, gate] = await Promise.all([
      getDungeonLapsConfig(), getGoldRewardsConfig(), dungeonGate(prisma, character_id, dungeon_id),
    ])
    if (gate !== 'open') return NextResponse.json({ error: 'You have not come that far' }, { status: 400 })

    const result = await prisma.$transaction(async (tx) => {
      // Always the account first, then the hero: the order of /dungeons/wake.
      const [account] = await tx.$queryRaw<Array<{ gold: number; gems: number }>>`
        SELECT gold, gems FROM users WHERE id = ${user.id} FOR UPDATE`
      const [hero] = await tx.$queryRaw<Array<{ user_id: string; level: number }>>`
        SELECT user_id, level FROM characters WHERE id = ${character_id} FOR UPDATE`
      if (!hero || !account) throw new Error('NOT_FOUND')
      if (hero.user_id !== user.id) throw new Error('FORBIDDEN')

      const where = { characterId_dungeonId: { characterId: character_id, dungeonId: dungeon_id as string } }
      const state = await tx.dungeonProgress.findUnique({
        where,
        select: { ...SLAIN_SELECT, ...FIND_SELECT },
      })
      if (!isSlain(state, place) && place !== nextAlive(state, 10)) throw new Error('TOO_FAR')
      if (isFound(state, kind, place)) throw new Error('EMPTY')

      const marks = markFound(state, kind, place)
      await tx.dungeonProgress.upsert({
        where,
        create: { characterId: character_id, dungeonId: dungeon_id, ...marks },
        update: marks,
      })

      const isNewGem = kind === 'gem' && (await claimAccountOnce(tx, user.id, findMark(dungeon_id, place)!, character_id))
      const gems = isNewGem ? Math.round(laps.FIND_GEMS) : 0
      const purse = kind === 'gem' && !isNewGem ? 'purse' : kind
      const gold = purse === 'coins' || purse === 'purse'
        ? findGold(purse, { level: hero.level, lap: state?.lap ?? 1 }, laps, goldRewards.PVP_WIN_BASE)
        : 0
      if (gold || gems) {
        await tx.user.update({ where: { id: user.id }, data: { gold: { increment: gold }, gems: { increment: gems }, ...walletNote('dungeon_find', character_id) } })
      }
      return { marks, gold, gems, total: { gold: account.gold + gold, gems: account.gems + gems } }
    })

    return NextResponse.json({
      kind,
      place,
      found: { gold: result.gold, gems: result.gems },
      page: findPage(dungeon_id, kind),
      gold: result.total.gold,
      gems: result.total.gems,
      things: findsLeft(dungeon_id, result.marks),
    })
  } catch (error) {
    const refusal = error instanceof Error ? REFUSALS[error.message] : undefined
    if (refusal) return NextResponse.json({ error: refusal[1] }, { status: refusal[0] })
    console.error('dungeon find error:', error)
    return NextResponse.json({ error: 'Failed to pick it up' }, { status: 500 })
  }
}
