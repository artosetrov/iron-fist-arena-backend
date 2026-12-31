// Two-handed weapons occupy both weapon and relic (off-hand) slots simultaneously.
// When equipped, the off-hand slot must be cleared.
// Used by: equip route (slot clearing), shop route (UI flag), inventory route (UI flag).
export const TWO_HANDED_CATALOG_IDS = new Set([
  // Hammers & Cleavers
  'wpn_war_hammer',
  'wpn_bonecleaver',
  'wpn_serrated_cleaver',
  // Legendary melee
  'wpn_excalibur',
  'wpn_worldbreaker',
  'wpn_soulreaver',
  'wpn_gravemaker',
  'wpn_last_argument',
  // Staves (mage two-handers)
  'wpn_wooden_staff',
  'wpn_frostbite_staff',
  'wpn_nightmare_staff',
  'wpn_crystalcore_staff',
  // Codex (legendary mage two-hander)
  'wpn_astral_codex',
])

// Weapons by their shape in the bag's grid (`lib/game/bag-grid.ts`). A one-handed
// weapon is one cell wide and three tall; the lists below are the ones that are
// not. A new weapon that is short, or drawn as a pair or a book, is added here.

// One cell wide, two tall: the ones whose name says dagger, knife, fang or wand.
export const SHORT_WEAPON_CATALOG_IDS = new Set([
  'wpn_iron_dagger',
  'wpn_shadow_knife',
  'wpn_venom_fang',
  'wpn_arcane_wand',
  'wpn_ember_wand',
])

// Two by two: a pair of blades, a book, a bulwark. Their pictures are as wide as
// they are tall and would be a speck in a column one cell wide.
export const WIDE_WEAPON_CATALOG_IDS = new Set([
  'wpn_eclipse_fangs',
  'wpn_gutter_kisses',
  'wpn_nightreapers',
  'wpn_quiet_pair',
  'wpn_widowmakers',
  'wpn_starfall_codex',
  'wpn_ascendant_bulwark',
])
