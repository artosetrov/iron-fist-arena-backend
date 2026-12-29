import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { giveUpSeat } from '@/lib/game/live-duel'
import { tableAnswer, withLiveTable } from '@/lib/game/live-table'

/**
 * POST /api/pvp/live/solo — the owner of the table stops waiting.
 *
 * The rival's shadow takes the empty chair and the duel is fought as any other.
 * Once the rival has sat down there is nothing to stop: the table is returned
 * as it stands.
 *
 * Body: { match_id }
 * Returns: the table as /pvp/match/start gives it, plus `live`.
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
        return { respond: () => NextResponse.json({ error: 'Only the owner of the table decides that' }, { status: 403 }) }
      }
      const gave = table.open ? giveUpSeat(table.state, 'absent', table.now, table.match.id) : null
      return {
        changed: gave !== null,
        round: gave?.round ?? null,
        respond: async () => {
          const answer = await tableAnswer(table)
          return answer
            ? NextResponse.json(answer)
            : NextResponse.json({ error: 'Fighters not found' }, { status: 409 })
        },
      }
    })
  } catch (error) {
    console.error('pvp live/solo error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
