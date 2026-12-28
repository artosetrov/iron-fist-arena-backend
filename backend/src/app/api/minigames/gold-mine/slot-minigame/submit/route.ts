import { NextResponse } from 'next/server'

/**
 * POST /api/minigames/gold-mine/slot-minigame/submit: RETIRED 2026-12-28.
 *
 * Paid the falling-coins round of a cart. The Runaway Cart took its place on
 * 2026-12-24 (/gold-mine/ride/finish), with three rides a day for the account.
 */
export async function POST() {
  return NextResponse.json(
    { error: 'This endpoint was retired. Use POST /api/minigames/gold-mine/ride/finish.', code: 'GONE' },
    { status: 410 }
  )
}
