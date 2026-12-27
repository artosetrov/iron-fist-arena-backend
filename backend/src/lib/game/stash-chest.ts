// The shared chest: one per account, bought for gold in four sizes.
// Numbers: STASH_CHESTS in balance.ts.

import { STASH_CHESTS } from './balance'

/** Places in the chest of this tier; 0 = no chest. */
export const chestSlots = (tier: number): number => STASH_CHESTS[tier - 1]?.slots ?? 0

/** Gold to go from the chest owned now to this one; null = not for sale to this account. */
export function chestCost(owned: number, wanted: number): number | null {
  const next = STASH_CHESTS[wanted - 1]
  if (!next || wanted <= owned) return null
  return next.price - (STASH_CHESTS[owned - 1]?.price ?? 0)
}

/** The four sizes as the app shows them. */
export function chestOffers(owned: number) {
  return STASH_CHESTS.map((c, i) => ({
    tier: i + 1, key: c.key, name: c.name, slots: c.slots, cost: chestCost(owned, i + 1),
  }))
}
