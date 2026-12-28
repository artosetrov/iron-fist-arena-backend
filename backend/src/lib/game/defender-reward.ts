// =============================================================================
// defender-reward.ts — how many defenses pay per day
// =============================================================================
//
// The defender of an attack gets a share of the base reward
// (GOLD_REWARDS.DEFENDER_REWARD_SHARE). With no limit on how often, an alt
// that attacks its main and loses on purpose mints 51 gold and 51 XP for the
// main per fight. Until 2026-12-18 each such loss also cost the alt a potion
// or 150 minutes of regen; since a lost fight stopped locking the loser out,
// only the alt's stamina limits it (21 fights a day). The 2026-10-16 balance
// audit asked for this cap; this is it.
//
// Past the cap an attack still moves the defender's rating and record. It
// just mints nothing.

import type { PrismaClient } from '@prisma/client'
import { FRIENDLY_MATCH_TYPE } from './friendly-duel'
import { DEED_MATCH_TYPE } from './deed-duel'

/**
 * Whether a defense finishing now still pays the defender: true for the first
 * `paidPerDay` completed defenses of the UTC day (GOLD_REWARDS.DEFENDER_PAID_PER_DAY,
 * live key `gold_rewards.defender_paid_per_day`). Call it before the fight's own
 * row is completed, so the fight being settled is not counted.
 */
export async function defenseIsPaid(
  prisma: Pick<PrismaClient, 'pvpMatch'>,
  defenderId: string,
  now: Date,
  paidPerDay: number,
): Promise<boolean> {
  // No usable cap: pay, as before the cap existed, instead of zeroing rewards.
  if (!Number.isFinite(paidPerDay)) return true
  const dayStart = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()))
  const defensesToday = await prisma.pvpMatch.count({
    // A friendly duel pays nobody, and the one who waited at the Crossroads is
    // never told: neither must use up a paid defense. `updatedAt`: a defense
    // belongs to the day it was settled on, whenever the fight was opened.
    where: {
      player2Id: defenderId, status: 'completed',
      matchType: { notIn: [FRIENDLY_MATCH_TYPE, DEED_MATCH_TYPE] }, updatedAt: { gte: dayStart },
    },
  })
  return defensesToday < paidPerDay
}
