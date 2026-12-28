import { NextResponse } from 'next/server'

/**
 * POST /api/pvp/fight: RETIRED 2026-12-28.
 *
 * The first arena fight, thrown by the server in one go. No app has called it
 * since the dice table; a fight opens with /pvp/match/start.
 */
export async function POST() {
  return NextResponse.json(
    { error: 'This endpoint was retired. Use POST /api/pvp/match/start.', code: 'GONE' },
    { status: 410 }
  )
}
