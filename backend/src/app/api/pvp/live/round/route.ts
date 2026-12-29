import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { roundAnswer, withLiveTable } from '@/lib/game/live-table'

/**
 * GET /api/pvp/live/round?match_id=&round= — has this round been fought?
 *
 * Asked about once a second by a fighter who said FIGHT and waits for the other,
 * and now and then while he is still choosing (to see the other one is ready).
 * Asking is also what moves the clock: a round whose time is up is fought here.
 *
 * Returns: the answers of /pvp/live/lock.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`live-poll:${user.id}`, 150, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const round = Number(req.nextUrl.searchParams.get('round'))
    if (!Number.isInteger(round) || round < 1) {
      return NextResponse.json({ error: 'round required' }, { status: 400 })
    }
    return await withLiveTable(user.id, req.nextUrl.searchParams.get('match_id'), (table) => ({
      respond: () => NextResponse.json(roundAnswer(table, round)),
    }))
  } catch (error) {
    console.error('pvp live/round error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
