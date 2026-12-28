// =============================================================================
// combat-seed.ts — per-match RNG seeds the client can't reproduce
// =============================================================================
//
// Every roll of a fight comes from (match, round, salt), so a repeated request
// rolls the same. The client knows all three; the server's secret is the key
// that turns them into a number, and seeing any number of rolls says nothing
// about the next ones (HMAC-SHA256, its first 32 bits).

import { createHmac } from 'node:crypto'

const SEED_SECRET = process.env.COMBAT_SEED_SECRET ?? process.env.BOT_TICKET_SECRET ?? ''
if (!SEED_SECRET && process.env.NODE_ENV === 'production') {
  console.warn('[combat-seed] COMBAT_SEED_SECRET / BOT_TICKET_SECRET unset: the dice can be known ahead')
}

export function deriveCombatSeed(matchId: string, round: number, salt: string): number {
  return createHmac('sha256', SEED_SECRET).update(`${matchId}:${round}:${salt}`).digest().readInt32BE(0)
}
