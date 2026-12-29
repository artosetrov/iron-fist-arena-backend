import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { readDiceAction } from '@/lib/game/dice-match'
import { liveLock, liveView } from '@/lib/game/live-duel'
import { liveStatus, roundAnswer, withLiveTable } from '@/lib/game/live-table'

/**
 * POST /api/pvp/live/lock — FIGHT in a live duel.
 *
 * The round is fought when both fighters have said it, or when its time is up.
 * `action` is the round's die change sent with it (a picked face), as
 * /pvp/dice/resolve takes it.
 *
 * Body: { match_id, round, action? }
 * Returns:
 *   { resolved: false, round, live }             the other one is still choosing: ask /pvp/live/round
 *   { resolved: true, round, events, dice, match_finished, winner_id, resync, live }
 *     the shape of /pvp/dice/resolve, read from the caller's seat. Also the answer
 *     to a FIGHT repeated for a round already fought. `resync`: the table has moved
 *     further than this round; show it as it stands.
 * 409 with `dice`: the change is refused, or the round named is still ahead.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`pvp-dice:${user.id}`, 90, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => null)
    const round = body?.round
    if (!Number.isInteger(round) || round < 1) {
      return NextResponse.json({ error: 'round required' }, { status: 400 })
    }
    const action = body?.action != null ? readDiceAction(body.action) : null
    if (body?.action != null && !action) {
      return NextResponse.json({ error: 'Invalid action' }, { status: 400 })
    }
    return await withLiveTable(user.id, body?.match_id, (table) => {
      const { state, seat, match } = table
      const told = () => NextResponse.json(roundAnswer(table, round))
      // Fought already, by the clock or by a FIGHT whose answer was lost; or over.
      if (!table.open || state.finished || round < state.round) return { respond: told }
      const refuse = (error: string, code?: string) => ({
        respond: () => NextResponse.json(
          { error, ...(code ? { code } : {}), dice: liveView(state, seat), live: liveStatus(table) },
          { status: 409 },
        ),
      })
      if (round !== state.round) return refuse('Stale round')
      const locked = liveLock(state, seat, action, table.now, match.id)
      if (!locked.ok) return refuse(locked.error, locked.error === 'gone' ? 'LIVE_GONE' : undefined)
      return { changed: true, round: locked.round, respond: told }
    })
  } catch (error) {
    console.error('pvp live/lock error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
