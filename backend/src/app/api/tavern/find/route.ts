import { NextRequest } from 'next/server'
import { claimTavernGift } from '@/lib/game/tavern-claim'

/** POST /api/tavern/find: what the Thief "found" of yours today (ECONOMY_RULES R22). */
export async function POST(req: NextRequest) {
  return claimTavernGift(req, 'find')
}
