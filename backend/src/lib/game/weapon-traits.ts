// =============================================================================
// weapon-traits.ts — what a weapon does in a dice fight besides its stats.
//
// Until 2026-12-25 a weapon's special_effect ("5% poison on hit") was a line of
// text nothing read. Now every rare+ weapon has one trait, and the text is
// generated from the numbers here. The powers are set by simulation so that all
// traits of one rarity are worth about the same number of won fights:
// docs/06_game_systems/WEAPON_TRAITS.md.
// =============================================================================

import { BROOD_ITEMS, broodItem, type BroodClass } from './brood-sets'

export type TraitKey = 'poison' | 'bleed' | 'burn' | 'chill' | 'crush' | 'leech' | 'focus' | 'keen'
export type TraitRarity = 'rare' | 'epic' | 'legendary'

export interface WeaponTrait { key: TraitKey; power: number }

interface TraitDef {
  /** Shown in the fight log. */
  name: string
  power: Readonly<Record<TraitRarity, number>>
  text: (pct: number) => string
}

/** Rounds a trait's lasting damage ticks. */
export const TRAIT_ROUNDS = { poison: 2, bleed: 1, burn: 2 } as const

export const TRAITS: Readonly<Record<TraitKey, TraitDef>> = {
  poison: { name: 'Venom', power: { rare: 0.02, epic: 0.04, legendary: 0.06 }, text: (p) => `Hits poison for ${p * TRAIT_ROUNDS.poison}% more damage over ${TRAIT_ROUNDS.poison} rounds` },
  bleed: { name: 'Open Wound', power: { rare: 0.04, epic: 0.08, legendary: 0.12 }, text: (p) => `Hits bleed for ${p}% more damage next round` },
  burn: { name: 'Scorch', power: { rare: 0.05, epic: 0.09, legendary: 0.14 }, text: (p) => `Head hits burn for ${p * TRAIT_ROUNDS.burn}% more damage over ${TRAIT_ROUNDS.burn} rounds` },
  chill: { name: 'Numb', power: { rare: 0.08, epic: 0.15, legendary: 0.22 }, text: (p) => `A hit numbs: the enemy's next strike is ${p}% weaker` },
  crush: { name: 'Crush', power: { rare: 0.15, epic: 0.25, legendary: 0.37 }, text: (p) => `A blocked strike still deals ${p}% of its damage` },
  leech: { name: 'Leech', power: { rare: 0.05, epic: 0.1, legendary: 0.14 }, text: (p) => `Heals you for ${p}% of the damage dealt` },
  focus: { name: 'Clear Mind', power: { rare: 0.2, epic: 0.4, legendary: 0.6 }, text: (p) => `A hit has a ${p}% chance to give 1 Focus` },
  keen: { name: 'Keen Edge', power: { rare: 0.07, epic: 0.14, legendary: 0.21 }, text: (p) => `Head hits deal ${p}% more damage` },
}

/** Every rare+ catalog weapon. Commons and uncommons have no trait. */
export const WEAPON_TRAITS: Readonly<Record<string, readonly [TraitKey, TraitRarity]>> = {
  // warrior
  wpn_flamebrand: ['burn', 'rare'], wpn_stormbringer: ['keen', 'epic'], wpn_excalibur: ['keen', 'legendary'],
  wpn_serrated_cleaver: ['bleed', 'rare'], wpn_hellfire_blade: ['burn', 'epic'], wpn_worldbreaker: ['bleed', 'legendary'],
  wpn_soulreaver: ['leech', 'legendary'], wpn_dawnbreaker: ['burn', 'legendary'], wpn_ascendant_blade: ['keen', 'legendary'],
  // tank
  wpn_bonecleaver: ['crush', 'epic'], wpn_bell_ringer: ['chill', 'epic'], wpn_gravemaker: ['crush', 'legendary'],
  wpn_last_argument: ['chill', 'legendary'], wpn_colossus_maul: ['crush', 'legendary'], wpn_ascendant_bulwark: ['chill', 'legendary'],
  // rogue
  wpn_venom_fang: ['poison', 'rare'], wpn_gutter_kisses: ['poison', 'epic'], wpn_fey_bow: ['keen', 'rare'],
  wpn_widowmakers: ['poison', 'epic'], wpn_nightreapers: ['leech', 'legendary'], wpn_quiet_pair: ['poison', 'legendary'],
  wpn_eclipse_fangs: ['keen', 'legendary'], wpn_ascendant_edge: ['poison', 'legendary'],
  // mage
  wpn_frostbite_staff: ['chill', 'rare'], wpn_void_scepter: ['focus', 'epic'], wpn_nightmare_staff: ['chill', 'epic'],
  wpn_ember_wand: ['burn', 'rare'], wpn_crystalcore_staff: ['focus', 'epic'], wpn_captive_comet: ['chill', 'legendary'],
  wpn_astral_codex: ['focus', 'legendary'], wpn_starfall_codex: ['burn', 'legendary'], wpn_ascendant_staff: ['burn', 'legendary'],
  // dungeon trophies
  trophy_mage_wand: ['focus', 'rare'], trophy_shadow_dagger: ['poison', 'rare'], trophy_wardens_blade: ['keen', 'epic'],
  trophy_knights_edge: ['keen', 'rare'], trophy_wraith_blade: ['chill', 'epic'], trophy_lich_scythe: ['leech', 'legendary'],
  trophy_hound_fang: ['bleed', 'rare'], trophy_obsidian_blade: ['bleed', 'epic'], trophy_titan_hammer: ['crush', 'epic'],
  trophy_pyrox_greatsword: ['burn', 'legendary'],
  // the fallen hundred
  fallen_capsplitter: ['crush', 'rare'],
  fallen_stewmasters_ladle: ['poison', 'epic'],
  fallen_glassbreaker: ['crush', 'epic'],
  fallen_tuskbreaker: ['chill', 'epic'],
  fallen_clockwork_wingblade: ['bleed', 'epic'],
  fallen_returned_arrow: ['keen', 'rare'],
  fallen_noonhammer: ['burn', 'epic'],
  fallen_sunless_fang: ['poison', 'epic'],
  fallen_traitors_banner_spear: ['bleed', 'epic'],
}

/** A Brood weapon keeps its class's own trait next to the set's effects. */
export const CLASS_TRAIT: Readonly<Record<BroodClass, TraitKey>> = { warrior: 'bleed', tank: 'crush', rogue: 'poison', mage: 'burn' }

const BROOD: ReadonlyMap<string, readonly [TraitKey, TraitRarity]> = new Map(
  BROOD_ITEMS.filter((i) => i.slot === 'weapon' && i.cls)
    .map((i) => [i.catalogId, [CLASS_TRAIT[i.cls as BroodClass], i.rarity === 'legendary' ? 'legendary' : 'epic'] as const]),
)

const entry = (catalogId: string) => WEAPON_TRAITS[catalogId] ?? BROOD.get(catalogId)

export function weaponTrait(catalogId: string | null | undefined): WeaponTrait | null {
  const e = catalogId ? entry(catalogId) : undefined
  return e ? { key: e[0], power: TRAITS[e[0]].power[e[1]] } : null
}

/** items.special_effect of a weapon, or null when it has no trait. */
export function traitText(catalogId: string): string | null {
  const t = weaponTrait(catalogId)
  if (!t) return null
  const text = TRAITS[t.key].text(Math.round(t.power * 100))
  // A Brood weapon also says what its set does.
  const set = broodItem(catalogId)?.effect
  return set ? `${text}. ${set}` : text
}

/** An arena bot has no gear of its own: it gets its class's trait at the rarity of the hero's. */
export function botTrait(botClass: string, hero: WeaponTrait | null): WeaponTrait | null {
  if (!hero) return null
  const rarity = (Object.keys(TRAITS[hero.key].power) as TraitRarity[]).find((r) => TRAITS[hero.key].power[r] === hero.power)
  const key = CLASS_TRAIT[botClass as BroodClass]
  return rarity && key ? { key, power: TRAITS[key].power[rarity] } : null
}

export const TRAIT_WEAPON_IDS: string[] = [...Object.keys(WEAPON_TRAITS), ...BROOD.keys()]
