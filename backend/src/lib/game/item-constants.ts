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

// Short weapons: one cell wide and two tall in the bag's grid, where any other
// one-handed weapon is three tall (`lib/game/bag-grid.ts`). Only the ones whose
// name says dagger, knife, fang or wand; a new short weapon is added here.
export const SHORT_WEAPON_CATALOG_IDS = new Set([
  'wpn_iron_dagger',
  'wpn_shadow_knife',
  'wpn_venom_fang',
  'wpn_eclipse_fangs',
  'wpn_arcane_wand',
  'wpn_ember_wand',
])
