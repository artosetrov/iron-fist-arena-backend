import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { giveUpSeat } from '@/lib/game/live-duel'
import { withLiveTable } from '@/lib/game/live-table'

/**
 * POST /api/pvp/live/leave — the far seat gets up from a live duel.
 *
 * His shadow fights on in his place: the duel ends as it would have if he had
 * never sat down, and he reads the outcome in his letters. The owner of the
 * table leaves through /pvp/match/forfeit, which loses it.
 *
 * Body: { match_id }
 * Returns: { left: true }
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
      if (table.seat !== 'p') {
        const gave = table.open ? giveUpSeat(table.state, 'left', table.now, table.match.id) : null
        return {
          changed: gave !== null,
          round: gave?.round ?? null,
          respond: () => NextResponse.json({ left: true }),
        }
      }
      return {
        respond: () => NextResponse.json(
          { error: 'The owner of the table leaves through /api/pvp/match/forfeit' }, { status: 409 },
        ),
      }
    })
  } catch (error) {
    console.error('pvp live/leave error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
