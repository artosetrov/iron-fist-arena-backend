// =============================================================================
// tavern.ts — the tavern's two daily gifts (ECONOMY_RULES R22)
// =============================================================================
//
// Grotmund pours one vial a day, on the house; the Thief "finds" one thing a day
// that was yours. Once per ACCOUNT per UTC day, whichever hero asks: gold lives
// on the account, and five heroes must not mean five gifts.
//
// The day's claim is a minigame_sessions row whose id is the mark
// `tavern_<gift>:<user>:<day>`: the primary key is the guard, so two taps at
// once give one gift and no migration is needed.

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

export function utcDay(now: Date): string {
  return now.toISOString().slice(0, 10)
}

export function giftMark(gift: TavernGift, userId: string, now: Date): string {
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
