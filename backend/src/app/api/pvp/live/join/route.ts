import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { joinLive } from '@/lib/game/live-duel'
import { tableAnswer, withLiveTable } from '@/lib/game/live-table'

const GONE = { error: 'He did not wait: the duel goes on without you.', code: 'LIVE_GONE' }

/**
 * POST /api/pvp/live/join — the one called to a live duel sits down.
 *
 * Body: { match_id, hall? }
 *   hall — his app has the hall and can say Ready (/pvp/live/ready). When the
 *     owner's app said the same, both stand in the hall first (`live.ready_ms`);
 *     otherwise the fight begins as he sits down.
 * Returns: the table as /pvp/match/start gives it, read from his seat (he is
 * `attacker`), plus `live`. 409 LIVE_GONE: the chair is taken by his shadow
 * (he came too late or said no) or the duel is over.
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
        return { respond: () => NextResponse.json({ error: 'This table is yours already' }, { status: 409 }) }
      }
      const seated = table.open ? joinLive(table.state, table.now, body?.hall === true) : 'gone'
      if (seated === 'gone') {
        return { respond: () => NextResponse.json(GONE, { status: 409 }) }
      }
      return {
        // A second tap finds him seated: nothing to write.
        changed: seated === 'joined',
        respond: async () => {
          const answer = await tableAnswer(table, true)
          return answer
            ? NextResponse.json(answer)
            : NextResponse.json({ error: 'Fighters not found' }, { status: 409 })
        },
      }
    })
  } catch (error) {
    console.error('pvp live/join error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
