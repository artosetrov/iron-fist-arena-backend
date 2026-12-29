import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { readDiceAction } from '@/lib/game/dice-match'
import { liveAct, liveView } from '@/lib/game/live-duel'
import { liveStatus, withLiveTable } from '@/lib/game/live-table'

/**
 * POST /api/pvp/live/act — one die change in a live duel (a reroll is thrown at once).
 *
 * The same rules as /pvp/dice/act, for either fighter. The other one is not
 * shown the change until both have said FIGHT (/pvp/live/lock).
 *
 * Body: { match_id, round, action: { type: 'reroll' | 'set', die: 'a' | 'd', face?: 0..5 } }
 * Returns: { face, dice, live }. 409 with `dice` when the round has moved on or
 * the change is refused (`error` names why; LIVE_GONE: his shadow has his seat).
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`pvp-dice:${user.id}`, 90, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => null)
    const action = readDiceAction(body?.action)
    return await withLiveTable(user.id, body?.match_id, (table) => {
      const { state, seat, match } = table
      const refuse = (error: string, status = 409, code?: string) => ({
        respond: () => NextResponse.json(
          { error, ...(code ? { code } : {}), dice: liveView(state, seat), live: liveStatus(table) },
          { status },
        ),
      })
      if (!table.open || state.finished) return refuse('finished')
      if (body?.round !== state.round) return refuse('Stale round')
      if (!action) return refuse('Invalid action', 400)
      const acted = liveAct(state, seat, action, match.id)
      if (!acted.ok) return refuse(acted.error, 409, acted.error === 'gone' ? 'LIVE_GONE' : undefined)
      return {
        changed: true,
        respond: () => NextResponse.json({ face: acted.face, dice: liveView(state, seat), live: liveStatus(table) }),
      }
    })
  } catch (error) {
    console.error('pvp live/act error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
