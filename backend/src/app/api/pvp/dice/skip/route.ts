import { NextRequest, NextResponse } from 'next/server'
import { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { publicView } from '@/lib/game/dice'
import { loadDiceMatch, saveDiceMatch } from '@/lib/game/dice-match'
import { fightToTheEnd } from '@/lib/game/fight-skip'
import { walletNote } from '@/lib/wallet-ledger'

/**
 * POST /api/pvp/dice/skip — the rest of the fight at once, for gems.
 *
 * Body: { match_id, expected_gems? }
 * Returns: { rounds: [{ round, events }], dice, match_finished, winner_id, gems, cost }
 * The gems and the fight are written together: a fight that could not be saved
 * costs nothing. The app then settles it with /pvp/match/complete as any other.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`pvp-dice-skip:${user.id}`, 20, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => null)
    const loaded = await loadDiceMatch(user.id, body?.match_id)
    if (!loaded.ok) return loaded.res
    const { match, state } = loaded

    if (state.finished) return NextResponse.json({ error: 'Match already resolved', dice: publicView(state) }, { status: 409 })
    const cost = state.skip?.gems ?? 0
    if (cost <= 0) return NextResponse.json({ error: 'This fight cannot be skipped' }, { status: 400 })
    if (typeof body?.expected_gems === 'number' && body.expected_gems !== cost) {
      return NextResponse.json({ error: 'The price has changed. Look again.', dice: publicView(state) }, { status: 409 })
    }

    const firstRound = state.round
    const { rounds, stored } = fightToTheEnd(match.id, state)
    if (!state.finished) {
      console.error('pvp dice/skip: the fight did not end', { matchId: match.id, round: state.round })
      return NextResponse.json({ error: 'Internal error' }, { status: 500 })
    }
    const choices = Array.isArray(match.interactiveChoices) ? (match.interactiveChoices as unknown[]) : []
    const lastRound = firstRound + rounds.length - 1

    const gems = await prisma.$transaction(async (tx) => {
      const [account] = await tx.$queryRawUnsafe<Array<{ gems: number }>>(
        `SELECT gems FROM users WHERE id = $1 FOR UPDATE`,
        user.id,
      )
      if (!account) throw new Error('USER_NOT_FOUND')
      if (account.gems < cost) throw new Error('NOT_ENOUGH_GEMS')
      const saved = await saveDiceMatch(match, state, {
        interactiveChoices: [...choices, ...stored] as unknown as Prisma.InputJsonValue,
        interactiveStrikeIndex: lastRound,
        turnsTaken: lastRound,
      }, tx)
      if (!saved) throw new Error('CONCURRENT')
      const updated = await tx.user.update({
        where: { id: user.id },
        data: { gems: { decrement: cost }, ...walletNote('fight_skip', match.player1Id) },
        select: { gems: true },
      })
      return updated.gems
    })

    return NextResponse.json({
      rounds,
      dice: publicView(state),
      match_finished: true,
      winner_id: state.winner === 'p' ? state.p.id : state.o.id,
      gems,
      cost,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_ENOUGH_GEMS') return NextResponse.json({ error: 'Not enough gems', code: 'NOT_ENOUGH_GEMS' }, { status: 400 })
      if (error.message === 'CONCURRENT') return NextResponse.json({ error: 'Concurrent update, retry' }, { status: 409 })
    }
    console.error('pvp dice/skip error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
