import { createHash, createHmac } from 'crypto'

export const BOT_TICKET_SECRET_MISSING = 'BOT_TICKET_SECRET_MISSING'

function getBotTicketSecret(): string {
  const secret = process.env.BOT_TICKET_SECRET
  if (!secret) throw new Error(BOT_TICKET_SECRET_MISSING)
  return secret
}

/**
 * Bot fights have no ticket row, so the ticket is a hash. It binds the
 * attacker's fight counter (pvpWins + pvpLosses) at /prepare time: once any
 * fight is recorded the counter moves and the ticket stops matching, so one
 * winning seed can no longer be resolved over and over.
 */
export function createBotBattleTicketId(
  characterId: string,
  opponentId: string,
  battleSeed: number,
  totalFights: number,
): string {
  const secret = getBotTicketSecret()

  return `bot_${createHash('sha256')
    .update(`${characterId}:${opponentId}:${battleSeed}:${totalFights}:${secret}`)
    .digest('hex')
    .slice(0, 32)}`
}

/**
 * Seed for a classic (/pvp/prepare → /pvp/resolve) fight.
 *
 * /prepare hands the seed and both fighters' full stats to the client, and
 * the combat engine is deterministic, so a random seed per call let a script
 * call /prepare until the local simulation said "win" and resolve only that.
 * The seed is now fixed for (attacker, opponent, attacker's stance, fights
 * played so far): asking again returns the same fight until one is recorded.
 *
 * Returns null when no secret is configured (falls back to a random seed).
 */
/**
 * What the seed is keyed on for an opponent id. A bot's fight depends only on
 * its class (the rest of the id is cosmetics and a timestamp), so any
 * `npc_<class>_*` id maps to the same key: inventing new bot ids no longer
 * yields new seeds. A revenge attack is a separate ticket, so it gets its own
 * key and a normal prepare cannot overwrite it.
 */
export function seedOpponentKey(opponentId: string, revengeId?: string | null): string {
  const base = opponentId.startsWith('npc_')
    ? `npc:${opponentId.slice(4).split('_')[0] || 'warrior'}`
    : opponentId
  return revengeId ? `${base}:revenge:${revengeId}` : base
}

export function deterministicBattleSeed(
  characterId: string,
  opponentId: string,
  totalFights: number,
  stanceKey: string,
): number | null {
  const secret = process.env.BOT_TICKET_SECRET
  if (!secret) return null
  const digest = createHmac('sha256', secret)
    .update(`pvp-seed:${characterId}:${opponentId}:${totalFights}:${stanceKey}`)
    .digest()
  // Same range as the old (Math.random() * 0x7FFFFFFF) | 0; never 0.
  return (digest.readUInt32BE(0) & 0x7fffffff) || 1
}
