import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { grantRewardEntries } from '@/lib/game/reward-grants'
import { FIND_GAME_TYPE, FINDS_FLAG, findMark, findPay, payingToday, weekStart } from '@/lib/game/world-finds'

const ERRORS: Record<string, [number, string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
}

/**
 * POST /api/world/finds/take   { character_id, find_id }
 * A finger on a find, or on a walker with a coin. The server checks that it lies
 * there for this account today and pays it once (ECONOMY_RULES R23).
 *
 * Response: { find_id, find_gold, find_gems, rumour, gold, gems }
 * 404 `NOT_HERE`: nothing there today (the day has turned); 409 `ALREADY_TAKEN`.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`world-find-take:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => ({}))
    const characterId = typeof body?.character_id === 'string' ? body.character_id : null
    const findId = typeof body?.find_id === 'string' ? body.find_id : null
    if (!characterId || !findId) {
      return NextResponse.json({ error: 'character_id and find_id are required' }, { status: 400 })
    }
    if (!(await isFeatureOpen(FINDS_FLAG, user.id))) {
      return NextResponse.json({ error: 'Nothing lies about today', code: 'FINDS_CLOSED' }, { status: 403 })
    }
    const now = new Date()
    if (!payingToday(user.id, now).includes(findId)) {
      return NextResponse.json({ error: 'Nothing there today', code: 'NOT_HERE' }, { status: 404 })
    }

    const result = await prisma.$transaction(async (tx) => {
      // The hero's row, then the wallet's: the order every payout takes them in.
      const [hero] = await tx.$queryRawUnsafe<Array<{ user_id: string; level: number }>>(
        `SELECT user_id, level FROM characters WHERE id = $1 FOR UPDATE`, characterId,
      )
      if (!hero) throw new Error('NOT_FOUND')
      if (hero.user_id !== user.id) throw new Error('FORBIDDEN')
      await tx.$queryRawUnsafe(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, user.id)

      const gemOfTheWeek = await tx.minigameSession.findFirst({
        where: { gameType: FIND_GAME_TYPE, claimedGems: { gt: 0 }, claimedAt: { gte: weekStart(now) }, character: { userId: user.id } },
        select: { id: true },
      })
      const pay = findPay(findId, hero.level, !gemOfTheWeek)
      const paid = { gold: pay.kind === 'gold' ? pay.amount : 0, gems: pay.kind === 'gem' ? pay.amount : 0 }
      // The mark is the guard: a second claim today fails on its primary key.
      await tx.minigameSession.create({
        data: {
          id: findMark(findId, user.id, now),
          characterId,
          gameType: FIND_GAME_TYPE,
          status: 'claimed',
          claimedGold: paid.gold,
          claimedGems: paid.gems,
          claimedAt: now,
        },
      })
      const granted = await grantRewardEntries(tx, {
        reason: 'world_find',
        userId: user.id,
        characterId,
        rewards: [{ type: 'gold', quantity: paid.gold }, { type: 'gems', quantity: paid.gems }],
      })
      return { paid, rumour: pay.kind === 'rumour', gold: granted.gold, gems: granted.gems }
    })

    return NextResponse.json({
      find_id: findId,
      find_gold: result.paid.gold,
      find_gems: result.paid.gems,
      rumour: result.rumour,
      gold: result.gold,
      gems: result.gems,
    })
  } catch (error) {
    if (typeof error === 'object' && error !== null && (error as { code?: string }).code === 'P2002') {
      return NextResponse.json({ error: 'Already taken today', code: 'ALREADY_TAKEN' }, { status: 409 })
    }
    const known = error instanceof Error ? ERRORS[error.message] : undefined
    if (known) return NextResponse.json({ error: known[1] }, { status: known[0] })
    console.error('world find take error:', error)
    return NextResponse.json({ error: 'Failed to take the find' }, { status: 500 })
  }
}
