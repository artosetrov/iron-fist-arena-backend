import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { giveUpSeat } from '@/lib/game/live-duel'
import { withLiveTable } from '@/lib/game/live-table'

/**
 * POST /api/pvp/live/decline — the one called to a live duel says no.
 *
 * His shadow takes the chair at once and the one who called fights it, as in
 * any duel. Saying no twice, or after sitting down, changes nothing.
 *
 * Body: { match_id }
 * Returns: { declined: true }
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
      if (table.seat !== 'o') {
        return { respond: () => NextResponse.json({ error: 'Only the one called can refuse' }, { status: 403 }) }
      }
      const gave = table.open ? giveUpSeat(table.state, 'declined', table.now, table.match.id) : null
      return {
        changed: gave !== null,
        round: gave?.round ?? null,
        respond: () => NextResponse.json({ declined: true }),
      }
    })
  } catch (error) {
    console.error('pvp live/decline error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
