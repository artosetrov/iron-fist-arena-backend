import { NextResponse } from 'next/server'

/**
 * POST /api/minigames/gold-mine/slot-minigame/start: RETIRED 2026-12-28.
 *
 * Opened the falling-coins round of a cart. The Runaway Cart took its place on
 * 2026-12-24 (/gold-mine/ride/start), with three rides a day for the account.
 */
export async function POST() {
  return NextResponse.json(
    { error: 'This endpoint was retired. Use POST /api/minigames/gold-mine/ride/start.', code: 'GONE' },
    { status: 410 }
  )
}
