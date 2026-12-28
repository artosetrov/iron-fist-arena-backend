import { NextResponse } from 'next/server'

/**
 * The fights from before the dice table: thrown by the server in one go, some of
 * them with the seed told to the app beforehand. They are kept for the day dice
 * combat has to be switched off (INTERACTIVE_COMBAT_V1=false, when
 * /pvp/match/start answers 404 and the app goes back to them) and answer nobody
 * while it is on.
 */
export function refuseOldFight(): NextResponse | null {
  if (process.env.INTERACTIVE_COMBAT_V1 === 'false') return null
  return NextResponse.json(
    { error: 'Fights are thrown on the dice table now. Restart the game, or update it.', code: 'OLD_FIGHT' },
    { status: 410 },
  )
}
