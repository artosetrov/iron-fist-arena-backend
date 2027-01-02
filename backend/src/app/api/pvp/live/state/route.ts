import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { tableAnswer, withLiveTable } from '@/lib/game/live-table'

/**
 * GET /api/pvp/live/state?match_id= — a live duel as it stands, for either fighter.
 *
 * The app opens its duel screen on this: the shape of /pvp/match/start, read
 * from the caller's seat (he is `attacker`), plus `live`:
 *   { seat, joined, shadow, gone, locked, rival_locked, round_ms, join_ms, ready_ms, ready, rival_ready, over }
 * `shadow` is why the rival's shadow fights, `gone` why the caller's own seat is his shadow's (live-duel.ts, `liveInfo`).
 * The owner of the table also asks it while he waits for the rival to sit down.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`live-poll:${user.id}`, 150, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    return await withLiveTable(user.id, req.nextUrl.searchParams.get('match_id'), (table) => ({
      respond: async () => {
        const answer = await tableAnswer(table)
        return answer
          ? NextResponse.json(answer)
          : NextResponse.json({ error: 'Fighters not found' }, { status: 409 })
      },
    }))
  } catch (error) {
    console.error('pvp live/state error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
