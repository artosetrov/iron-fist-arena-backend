import { NextResponse } from 'next/server'

/**
 * POST /api/dungeon-rush/start: RETIRED 2026-12-28.
 *
 * Opened a run of the first Dungeon Rush. The Descent replaced it
 * (/dungeon-rush/v2/start), and no app begins the old one any more.
 */
export async function POST() {
  return NextResponse.json(
    { error: 'This endpoint was retired. Use POST /api/dungeon-rush/v2/start.', code: 'GONE' },
    { status: 410 }
  )
}
