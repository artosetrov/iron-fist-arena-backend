// =============================================================================
// day-two-gift.ts — the thing to wear in the second day's chest
// =============================================================================
//
// Day two of the tribute paid one small stamina potion: the weakest reward of
// the week on the day a newcomer decides whether to come back (hooks review,
// 2026-12-27). The first time an account opens the second chest, the potion has
// company: a ring he can wear from level 3. The app shows its outline a day
// early. Once per account, and only while the account is new (ECONOMY_RULES
// R6.8); the table of the seven days is untouched.

import type { Prisma, PrismaClient } from '@prisma/client'
import { ACCOUNT_ONCE, claimAccountOnce } from './account-once'
import type { Tribute } from './daily-login'
import { putCatalogItem } from './dungeon-loot'
import type { LootResponseItem } from './loot'

export const DAY_TWO_GIFT = {
  day: 2,
  catalogId: 'ring_silver',
  name: 'Silver Ring',
  rarity: 'uncommon',
  imageKey: 'ring_silver',
  /** An account that has opened this many chests is no newcomer. */
  untilClaims: 7,
} as const

/** What the app needs to draw it. */
export interface GiftView {
  name: string
  rarity: string
  imageKey: string | null
  /** A full bag turned it into a shard. */
  isShard: boolean
}

const PROMISED: GiftView = {
  name: DAY_TWO_GIFT.name, rarity: DAY_TWO_GIFT.rarity, imageKey: DAY_TWO_GIFT.imageKey, isShard: false,
}

/** The gift still waiting for this account, or null: had already, or no newcomer. */
export async function giftAhead(
  db: PrismaClient | Prisma.TransactionClient, userId: string, claims: Pick<Tribute, 'totalClaims'>,
): Promise<GiftView | null> {
  if (claims.totalClaims >= DAY_TWO_GIFT.untilClaims) return null
  const had = await db.milestoneClaim.findUnique({
    where: { userId_milestoneLevel: { userId, milestoneLevel: ACCOUNT_ONCE.dayTwoGift } },
    select: { id: true },
  })
  return had ? null : PROMISED
}

/**
 * Puts the gift in the bag when the chest just opened is the second day's.
 * `after` is the ladder with this claim already counted.
 */
export async function takeDayTwoGift(
  tx: Prisma.TransactionClient, userId: string, characterId: string, day: number, after: Pick<Tribute, 'totalClaims'>,
): Promise<GiftView | null> {
  if (day !== DAY_TWO_GIFT.day || after.totalClaims > DAY_TWO_GIFT.untilClaims) return null
  if (!(await claimAccountOnce(tx, userId, 'dayTwoGift', characterId))) return null
  const given: LootResponseItem | null = await putCatalogItem(tx, characterId, DAY_TWO_GIFT.catalogId)
  if (!given) return null
  return { name: given.name, rarity: given.rarity, imageKey: given.image_key, isShard: given.shard != null }
}
