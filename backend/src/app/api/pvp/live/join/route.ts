import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { joinLive } from '@/lib/game/live-duel'
import { tableAnswer, withLiveTable } from '@/lib/game/live-table'
import { pvpMatchKind } from '@/lib/game/pvp-match-kind'

const GONE = { error: 'He did not wait: the duel goes on without you.', code: 'LIVE_GONE' }

/**
 * POST /api/pvp/live/join — the one called to a live duel sits down.
 *
 * Body: { match_id, hall?, says_ready? }
 *   hall — his app has the hall and can say Ready (/pvp/live/ready). When the
 *     owner's app said the same, both stand in the hall first (`live.ready_ms`);
 *     otherwise the fight begins as he sits down.
 *   says_ready — his app gives him the Ready button whichever way he came to
 *     the table. The apps up to 1.0.7 (22) gave none to the sender of a
 *     challenge who had waited for the answer in the hall: he walked in, could
 *     say nothing and was taken for keeping silent, every time (2027-01-01, the
 *     first two live duels ever played). So a challenge's sender whose app does
 *     not send this is counted as Ready when he sits down: it was he who called
 *     the fight. The owner still has to say it. A friend's duel is not touched:
 *     whoever follows a link always had the button.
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
      const cameReady = pvpMatchKind(table.match.matchType, table.match.isRevenge) === 'challenge'
        && body?.says_ready !== true
      const seated = table.open ? joinLive(table.state, table.now, body?.hall === true, cameReady) : 'gone'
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
