// =============================================================================
// hero-slots.ts — how many heroes an account may have, and make in a day
// =============================================================================
//
// A new hero starts with a full bar of stamina, three quests, the Scavenger's
// first crate for nothing. Deleting one gives his place back, not the day's
// (ECONOMY_RULES R6.7): ten is every slot filled twice over, far more than
// anybody trying out names and faces needs.

import type { Prisma } from '@prisma/client'
import { ACCOUNT_USES, claimAccountUse } from './account-day'

/** Heroes an account has at once. */
export const HERO_SLOTS = 5
/** Heroes an account makes in a UTC day. */
export const HEROES_A_DAY = 10

/**
 * Takes a place for a new hero. Call it in the transaction that makes him: the
 * wallet's row is locked here, so taps at once cannot fill more than the slots.
 */
export async function takeHeroSlot(tx: Prisma.TransactionClient, userId: string, now: Date): Promise<'ok' | 'full' | 'enough_today'> {
  await tx.$queryRawUnsafe(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, userId)
  if ((await tx.character.count({ where: { userId } })) >= HERO_SLOTS) return 'full'
  return (await claimAccountUse(tx, userId, ACCOUNT_USES.heroMade, HEROES_A_DAY, now)) ? 'ok' : 'enough_today'
}
