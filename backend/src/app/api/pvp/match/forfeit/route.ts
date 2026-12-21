import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { cacheDeletePrefix } from '@/lib/cache'
import { forfeitMatchNow } from '@/lib/game/pvp-forfeit'

/**
 * POST /api/pvp/match/forfeit — the player left an arena duel: it is lost now.
 *
 * Body: { match_id }
 * Returns: { forfeited: true, rating_before, rating_after, rating_change }
 * 404 unknown match / not yours, 409 already settled, won, or not an arena duel.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`pvp-match-forfeit:${user.id}`, 10, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => null)
    const matchId = body?.match_id
    if (typeof matchId !== 'string') {
      return NextResponse.json({ error: 'match_id required' }, { status: 400 })
    }

    const match = await prisma.pvpMatch.findUnique({ where: { id: matchId }, select: { player1Id: true } })
    if (!match) return NextResponse.json({ error: 'Match not found' }, { status: 404 })
    const attacker = await prisma.character.findUnique({ where: { id: match.player1Id }, select: { userId: true } })
    if (!attacker || attacker.userId !== user.id) {
      return NextResponse.json({ error: 'Match not found' }, { status: 404 })
    }

    const result = await forfeitMatchNow(prisma, matchId, match.player1Id)
    if (!result.ok) return NextResponse.json({ error: result.error }, { status: result.status })

    await cacheDeletePrefix('leaderboard:').catch(() => {})
    return NextResponse.json({
      forfeited: true,
      rating_before: result.ratingBefore,
      rating_after: result.ratingAfter,
      rating_change: result.ratingAfter - result.ratingBefore,
    })
  } catch (error) {
    console.error('pvp match forfeit error:', error)
    return NextResponse.json({ error: 'Failed to forfeit match' }, { status: 500 })
  }
}
