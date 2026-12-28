import { NextResponse } from 'next/server'

export async function POST() {
  return NextResponse.json(
    {
      error: 'This endpoint is deprecated. Use POST /api/pvp/match/start instead.',
      deprecated: true,
      redirect: '/api/pvp/match/start',
    },
    { status: 410 }
  )
}
