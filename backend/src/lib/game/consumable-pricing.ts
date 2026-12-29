import { ConsumableType, type Prisma, type PrismaClient } from '@prisma/client'
import { getGameConfig } from '@/lib/game/config'
import { utcDayStart } from '@/lib/game/account-day'
import type { WalletReason } from '@/lib/wallet-ledger'

// Direct-sale consumables in the regular shop. Other consumable enum members
// (e.g. protection_scroll, legendary_shard) are granted by rewards/offers and
// must never be purchasable through /shop/buy-consumable.
export const DIRECT_PURCHASE_CONSUMABLES: readonly ConsumableType[] = [
  'stamina_potion_small',
  'stamina_potion_medium',
  'stamina_potion_large',
  'health_potion_small',
  'health_potion_medium',
  'health_potion_large',
] as const

const DIRECT_PURCHASE_CONSUMABLE_SET = new Set<ConsumableType>(DIRECT_PURCHASE_CONSUMABLES)

// Fallback values are aligned with the seeded item catalog and current
// transactional shop pricing. GameConfig remains the primary live source.
const DEFAULT_CONSUMABLE_PRICES: Record<ConsumableType, number> = {
  stamina_potion_small: 100,
  stamina_potion_medium: 250,
  // 2,000 (was 500). A full bar is ~18 PvP fights ≈ 4,800 gold at L40, so
  // 500 bought gold at 1:10 and undercut the 50–240 gem refill for the
  // same stamina. 2,000 still pays for itself, just not ×10
  // (2026-10-16 balance audit §6).
  stamina_potion_large: 2000,
  health_potion_small: 150,
  health_potion_medium: 350,
  health_potion_large: 700,
  protection_scroll: 0,
  legendary_shard: 0,
}

export function isDirectPurchaseConsumableType(value: string): value is ConsumableType {
  return DIRECT_PURCHASE_CONSUMABLE_SET.has(value as ConsumableType)
}

export async function getConsumablePrice(type: ConsumableType): Promise<number> {
  return getGameConfig<number>(
    `consumable.price.${type}`,
    DEFAULT_CONSUMABLE_PRICES[type],
  )
}

export async function getConsumablePriceMap(
  types: readonly ConsumableType[] = DIRECT_PURCHASE_CONSUMABLES,
): Promise<Map<ConsumableType, number>> {
  const entries = await Promise.all(
    types.map(async (type) => [type, await getConsumablePrice(type)] as const)
  )
  return new Map(entries)
}

// --- The day's second large stamina potion (Art, 2026-12-28) ---
//
// A full bar for 2,000 gold twice a day was the first thing any spare gold went
// into: 6,400 of the 14,000 gold a level 11 hero had spent, and no reason left
// to look at the gem refill. The day's first keeps its price, every next one
// that hero buys the same UTC day costs this.

/** The potion whose price climbs within the day. */
export const LARGE_STAMINA_POTION = 'stamina_potion_large' as const

/** Its purchases carry their own reason in the wallet ledger: that is the count. */
export const LARGE_STAMINA_REASON = 'shop_potion_large' as const satisfies WalletReason

export const LARGE_STAMINA_AGAIN_KEY = 'consumable.price.stamina_potion_large_again'
export const DEFAULT_LARGE_STAMINA_AGAIN = 4000

export async function getLargeStaminaAgainPrice(): Promise<number> {
  return getGameConfig<number>(LARGE_STAMINA_AGAIN_KEY, DEFAULT_LARGE_STAMINA_AGAIN)
}

/** Why the wallet moved when this potion was bought. */
export function potionWalletReason(type: string): WalletReason {
  return type === LARGE_STAMINA_POTION ? LARGE_STAMINA_REASON : 'shop_potion'
}

export interface DayPrice {
  /** What the next one costs. */
  now: number
  /** What each one after it costs, today. */
  after: number
}

export function dayPrice(first: number, again: number, boughtToday: boolean): DayPrice {
  return { now: boughtToday ? again : first, after: again }
}

export function dayTotal(price: DayPrice, quantity: number): number {
  return price.now + price.after * (quantity - 1)
}

/** Has this hero bought a large one since midnight UTC? */
export async function boughtLargeToday(
  db: Prisma.TransactionClient | PrismaClient,
  userId: string,
  characterId: string,
  now: Date,
): Promise<boolean> {
  const row = await db.walletLedger.findFirst({
    where: { userId, characterId, reason: LARGE_STAMINA_REASON, createdAt: { gte: utcDayStart(now) } },
    select: { id: true },
  })
  return row !== null
}

/** What a potion costs this hero right now; the same every time for all but the large one. */
export async function getDayPrice(
  db: Prisma.TransactionClient | PrismaClient,
  type: ConsumableType,
  hero: { userId: string; characterId: string },
  now: Date,
): Promise<DayPrice> {
  const first = await getConsumablePrice(type)
  if (type !== LARGE_STAMINA_POTION) return { now: first, after: first }
  const again = await getLargeStaminaAgainPrice()
  return dayPrice(first, again, await boughtLargeToday(db, hero.userId, hero.characterId, now))
}
