// =============================================================================
// loot-fit.ts — does a found piece fit the hero? (smart loot, 2026-12-29)
//
// Pure: no database. loot.ts asks it, the tests and simulators ask it too.
//
//   level   a piece is from the levels around the hero and what he beat: no
//           more than BAND under the lower of the two, no more than two above
//   slot    weighed against what he wears in the slot it would take, not against
//           gear of its own kind (equip-slots.ts)
//   class   a mage's INT on a warrior's ring counts for a quarter
//   pity    a run of empty drops lifts the next one's rarity, to epic at most
//
// What does not fit becomes a shard, as before.
// =============================================================================

import { rivalSlots } from './equip-slots'

/** A found piece must reach this share of the worn one's power. */
export const GEAR_AWARE_ALPHA = 0.9
/** How far under the hero's or the monster's level a drop can be. A catalog band is five levels. */
export const LOOT_LEVEL_BAND = 6
/** A drop can be this far above the hero: he grows into it. */
export const LOOT_LEVELS_ABOVE = 2
/** What another class's attack stat is worth on a piece. */
export const OFF_CLASS_ATTACK = 0.25

const RARITY_ORDER = ['common', 'uncommon', 'rare', 'epic', 'legendary'] as const
export type LootRarity = (typeof RARITY_ORDER)[number]

/** The stat a class strikes with (item-balance.ts, class damage scaling). A test keeps the two equal. */
export const CLASS_ATTACK_STAT: Record<string, 'str' | 'agi' | 'int'> = {
  warrior: 'str', tank: 'str', rogue: 'agi', mage: 'int',
}
const ATTACK_STATS = ['str', 'agi', 'int'] as const

/** The piece's stats as this class feels them. */
export function classStats(stats: Record<string, number>, characterClass: string): Record<string, number> {
  const own = CLASS_ATTACK_STAT[characterClass]
  if (!own) return stats
  const out: Record<string, number> = {}
  for (const [stat, value] of Object.entries(stats)) {
    out[stat] = (ATTACK_STATS as readonly string[]).includes(stat) && stat !== own ? value * OFF_CLASS_ATTACK : value
  }
  return out
}

/** The item levels a drop is taken from. `sourceLevel`: the monster's; the hero's own when there is none. */
export function lootLevelWindow(heroGearLevel: number, sourceLevel?: number | null): { min: number; max: number } {
  const hero = Math.max(1, Math.floor(heroGearLevel))
  const base = sourceLevel && sourceLevel > 0 ? Math.min(hero, Math.floor(sourceLevel)) : hero
  return { min: Math.max(1, base - LOOT_LEVEL_BAND), max: base + LOOT_LEVELS_ABOVE }
}

export interface WornPiece { slot: string | null; itemType: string; power: number }

/** Power by slot. A piece without a slot on record sits in the first one its kind takes. */
export function wornPowerBySlot(worn: WornPiece[]): Record<string, number> {
  const bySlot: Record<string, number> = {}
  for (const piece of worn) {
    const slot = piece.slot ?? rivalSlots(piece.itemType)[0]
    bySlot[slot] = Math.max(bySlot[slot] ?? 0, piece.power)
  }
  return bySlot
}

/** What a found piece has to match: the weakest piece where it could go; 0 when one of those slots is empty. */
export function rivalPower(bySlot: Record<string, number>, itemType: string): number {
  let weakest = Infinity
  for (const slot of rivalSlots(itemType)) weakest = Math.min(weakest, bySlot[slot] ?? 0)
  return Number.isFinite(weakest) ? weakest : 0
}

export const fitsWorn = (candidatePower: number, rival: number): boolean =>
  rival <= 0 || candidatePower >= GEAR_AWARE_ALPHA * rival

/**
 * The rarity after a run of empty drops. The lift stops at epic: before
 * 2026-12-29 nearly no drop was empty (see equip-slots.ts) and the lift slept;
 * awake and uncapped it would have made every tenth drop a legendary.
 */
export function pityRarity(rolled: LootRarity, bump: number): LootRarity {
  const at = RARITY_ORDER.indexOf(rolled)
  if (bump <= 0 || at >= RARITY_ORDER.indexOf('epic')) return rolled
  return RARITY_ORDER[Math.min(RARITY_ORDER.indexOf('epic'), at + bump)]
}
