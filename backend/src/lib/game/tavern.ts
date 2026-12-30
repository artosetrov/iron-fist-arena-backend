// =============================================================================
// tavern.ts — the tavern's two daily gifts (ECONOMY_RULES R22)
// =============================================================================
//
// Grotmund pours one vial a day, on the house; the Thief "finds" one thing a day
// that was yours. Once per ACCOUNT per UTC day, whichever hero asks: gold lives
// on the account, and five heroes must not mean five gifts. The account's mark
// is the guard (account-day.ts): two taps at once give one gift, and a hero who
// is gone does not take the memory of it with him.
//
// What was given, and to whom, is a minigame_sessions row with the id
// `tavern_<gift>:<user>:<day>`.

import { ACCOUNT_DAY } from './account-day'

export type TavernGift = 'vial' | 'find'

export const TAVERN_VIAL = { consumableType: 'health_potion_small', amount: 1 } as const

export type TavernFind =
  | { kind: 'gold'; amount: number }
  | { kind: 'potion'; consumableType: 'health_potion_small' | 'stamina_potion_small'; amount: number }

/** What the Thief can turn out of his bag, equally likely. */
export const TAVERN_FINDS: readonly TavernFind[] = [
  { kind: 'gold', amount: 150 },
  { kind: 'potion', consumableType: 'health_potion_small', amount: 1 },
  { kind: 'potion', consumableType: 'stamina_potion_small', amount: 1 },
]

/**
 * The glove the Thief took off the hero's chest and gives back when he is caught in the city:
 * once per account (`ACCOUNT_ONCE.thiefGlove`), from the level the tavern opens at.
 */
export const THIEF_GLOVE = { catalogId: 'glove_iron_gauntlets', fromLevel: 4 } as const

export function utcDay(now: Date): string {
  return now.toISOString().slice(0, 10)
}

/** The account's mark of a gift. */
export const GIFT_MARKS: Record<TavernGift, number> = { vial: ACCOUNT_DAY.tavernVial, find: ACCOUNT_DAY.tavernFind }

/** The id of the row that tells what was given that day. */
export function giftRowId(gift: TavernGift, userId: string, now: Date): string {
  return `tavern_${gift}:${userId}:${utcDay(now)}`
}

/** When the next gift can be asked for: the coming UTC midnight. */
export function nextGiftAt(now: Date): Date {
  return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate() + 1))
}

/** `roll` in [0, 1). */
export function pickFind(roll: number): TavernFind {
  const index = Math.min(TAVERN_FINDS.length - 1, Math.max(0, Math.floor(roll * TAVERN_FINDS.length)))
  return TAVERN_FINDS[index]
}
