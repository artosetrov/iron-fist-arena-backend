import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { readyLive } from '@/lib/game/live-duel'
import { liveStatus, withLiveTable } from '@/lib/game/live-table'

const GONE = { error: 'The duel goes on without you.', code: 'LIVE_GONE' }

/**
 * POST /api/pvp/live/ready — Ready, in the hall of a live duel.
 *
 * Once the one called has sat down, both fighters stand in the hall and each
 * says Ready. The fight begins when both have (`live.ready_ms` turns null and
 * the first round's clock starts). Whoever has not said it when the hall's time
 * is up is taken: his shadow stands on his stone and the other one fights it.
 *
 * Body: { match_id }
 * Returns: { ready: true, live }. Saying it twice, or after the fight has begun,
 * answers the same.
 * 409 LIVE_EARLY: the one called has not sat down yet.
 * 409 LIVE_GONE: the caller's seat is his shadow's (he kept silent too long), or
 * the duel is over.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`live-join:${user.id}`, 20, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  try {
    const body = await req.json().catch(() => null)
    return await withLiveTable(user.id, body?.match_id, (table) => {
      const said = table.open ? readyLive(table.state, table.seat, table.now) : 'gone'
      if (said === 'gone') {
        return { respond: () => NextResponse.json({ ...GONE, live: liveStatus(table) }, { status: 409 }) }
      }
      if (said === 'early') {
        return {
          respond: () => NextResponse.json(
            { error: 'Nobody has sat down yet', code: 'LIVE_EARLY', live: liveStatus(table) }, { status: 409 },
          ),
        }
      }
      return {
        changed: said !== 'already',
        respond: () => NextResponse.json({ ready: true, live: liveStatus(table) }),
      }
    })
  } catch (error) {
    console.error('pvp live/ready error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
