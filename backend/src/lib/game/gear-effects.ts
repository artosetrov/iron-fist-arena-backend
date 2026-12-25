// =============================================================================
// gear-effects.ts — what armour and jewels do in a dice fight besides stats.
//
// Until 2026-12-25 their special_effect ("+10% max HP", "+12% movement speed")
// was text nothing read. The rule is one slot, one effect: any rare+ piece in
// the slot has it, only the strength depends on rarity. The text is generated
// from the numbers here. Weapons have traits of their own (weapon-traits.ts).
// Powers are set by simulation: docs/06_game_systems/GEAR_EFFECTS.md.
// =============================================================================

import type { TraitRarity } from './weapon-traits'

export type GearSlot =
  | 'helmet' | 'chest' | 'legs' | 'ring' | 'gloves' | 'boots'
  | 'accessory' | 'belt' | 'amulet' | 'necklace' | 'relic'

interface GearDef {
  power: Readonly<Record<TraitRarity, number>>
  text: (pct: number) => string
}

export const GEAR_EFFECTS: Readonly<Record<GearSlot, GearDef>> = {
  helmet: { power: { rare: 0.02, epic: 0.03, legendary: 0.05 }, text: (p) => `Head hits you take are ${p}% weaker` },
  chest: { power: { rare: 0.03, epic: 0.06, legendary: 0.09 }, text: (p) => `Chest hits you take are ${p}% weaker` },
  legs: { power: { rare: 0.03, epic: 0.06, legendary: 0.1 }, text: (p) => `Leg hits you take are ${p}% weaker` },
  ring: { power: { rare: 0.02, epic: 0.03, legendary: 0.05 }, text: (p) => `Your head hits are ${p}% stronger` },
  gloves: { power: { rare: 0.03, epic: 0.06, legendary: 0.09 }, text: (p) => `Your chest hits are ${p}% stronger` },
  boots: { power: { rare: 0.03, epic: 0.06, legendary: 0.1 }, text: (p) => `Your leg hits are ${p}% stronger` },
  accessory: { power: { rare: 0.04, epic: 0.07, legendary: 0.11 }, text: (p) => `Your block returns ${p}% of the blow` },
  belt: { power: { rare: 0.01, epic: 0.02, legendary: 0.03 }, text: (p) => `Your block heals ${p}% of your health` },
  amulet: { power: { rare: 0.05, epic: 0.1, legendary: 0.16 }, text: (p) => `Once a fight, ${p}% chance to survive a killing strike at 1 health` },
  necklace: { power: { rare: 0.01, epic: 0.02, legendary: 0.04 }, text: (p) => `Heals you for ${p}% of the damage dealt` },
  relic: { power: { rare: 0.03, epic: 0.07, legendary: 0.1 }, text: (p) => `Each round, ${p}% chance of 1 extra Focus` },
}

export type GearPower = Partial<Record<GearSlot, number>>

const isRarity = (r: string): r is TraitRarity => r === 'rare' || r === 'epic' || r === 'legendary'
const isSlot = (t: string): t is GearSlot => Object.prototype.hasOwnProperty.call(GEAR_EFFECTS, t)

export function gearEffect(itemType: string, rarity: string): number {
  return isSlot(itemType) && isRarity(rarity) ? GEAR_EFFECTS[itemType].power[rarity] : 0
}

/** The snapshot taken at match start. Two rings add up. */
export function gearPowerFor(worn: ReadonlyArray<{ itemType: string; rarity: string }>): GearPower | null {
  const out: GearPower = {}
  for (const { itemType, rarity } of worn) {
    const p = gearEffect(itemType, rarity)
    if (p > 0) out[itemType as GearSlot] = (out[itemType as GearSlot] ?? 0) + p
  }
  return Object.keys(out).length > 0 ? out : null
}

/** items.special_effect of a piece of gear, or null when it has no effect. */
export function gearText(itemType: string, rarity: string): string | null {
  const p = gearEffect(itemType, rarity)
  return p > 0 ? GEAR_EFFECTS[itemType as GearSlot].text(Math.round(p * 1000) / 10) : null
}
