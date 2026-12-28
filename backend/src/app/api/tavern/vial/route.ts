import { NextRequest } from 'next/server'
import { claimTavernGift } from '@/lib/game/tavern-claim'

/** POST /api/tavern/vial: Grotmund's vial for the day, on the house (ECONOMY_RULES R22). */
export async function POST(req: NextRequest) {
  return claimTavernGift(req, 'vial')
}
