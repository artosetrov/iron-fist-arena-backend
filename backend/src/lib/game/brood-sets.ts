// =============================================================================
// brood-sets.ts — the Brood Sets: 81 items, what a set does, who holds it
// =============================================================================
//
// Lore: "The Brood Sets" and "Kindred Weapons" in the Book. Three tiers (Rot
// L30, Frost L40, Eclipse L50) with one set per class, five armour pieces and
// one weapon each, and Skargath's Hide with four weapons: 12 × 6 + 5 + 4 = 81.
// They drop only from the beasts hiding at points of the open world
// (`world-beasts.ts`), are never sold and never in the random pool.
//
// Pure data, no imports: dice.ts reads it. The catalog rows are in the
// migration `20261225_brood_sets`, generated from BROOD_ITEMS
// (scripts/generate-brood-migration.ts; tests/lib/brood-sets.test.ts keeps them equal).

export type BroodClass = 'warrior' | 'tank' | 'mage' | 'rogue'
export type BroodTier = 'rot' | 'frost' | 'eclipse' | 'skargath'
export type BroodSlot = 'helmet' | 'chest' | 'gloves' | 'belt' | 'boots' | 'weapon'
export const ARMOUR_SLOTS = ['helmet', 'chest', 'gloves', 'belt', 'boots'] as const

export type BroodEffect =
  | 'seven_scars' | 'living_palisade' | 'spore_whisper' | 'rotshade'
  | 'frozen_wrath' | 'permafrost' | 'stopped_hour' | 'silent_snow'
  | 'black_sun' | 'last_wall' | 'forgotten_name' | 'nobody'
  | 'skargaths_hide'

/** What the five pieces do; the second number is with the set's own weapon. */
export const EFFECT_POWER: Record<BroodEffect, readonly [five: number, withWeapon: number]> = {
  seven_scars: [0.12, 0.24],
  living_palisade: [0.04, 0.08],
  spore_whisper: [0.07, 0.14],
  rotshade: [0.12, 0.24],
  frozen_wrath: [1, 2],
  permafrost: [0.2, 0.4],
  stopped_hour: [0.5, 1],
  silent_snow: [0.25, 0.5],
  black_sun: [0.1, 0.2],
  last_wall: [0.25, 0.5],
  forgotten_name: [2, 1],
  nobody: [0.25, 0.5],
  skargaths_hide: [0.05, 0.1],
}
/** A Nobody strike that slips through a block lands at this share. */
export const NOBODY_DAMAGE = 0.5
/** Rounds the Spore Whisper / Rotshade rot lasts. */
export const ROT_ROUNDS = 2

/** 2 pieces: strikes harder. 4 pieces: takes less. */
export const TIER_STRIKE: Record<BroodTier, number> = { rot: 0.03, frost: 0.04, eclipse: 0.05, skargath: 0.08 }
export const TIER_GUARD: Record<BroodTier, number> = { rot: 0.03, frost: 0.04, eclipse: 0.05, skargath: 0.08 }

export interface BroodSet {
  key: BroodEffect
  name: string
  tier: BroodTier
  /** null = every class (Skargath's Hide). */
  cls: BroodClass | null
  level: number
  /** The line of the item card for 5 pieces, and with the weapon. */
  five: string
  kindred: string
}

const pct = (v: number) => `${Math.round(v * 100)}%`
const P = EFFECT_POWER

export const BROOD_SETS: readonly BroodSet[] = [
  { key: 'seven_scars', name: 'Seven Scars', tier: 'rot', cls: 'warrior', level: 30,
    five: `after a hit you take, your next strike is ${pct(P.seven_scars[0])} harder`, kindred: pct(P.seven_scars[1]) },
  { key: 'living_palisade', name: 'Living Palisade', tier: 'rot', cls: 'tank', level: 30,
    five: `a block heals ${pct(P.living_palisade[0])} of your health`, kindred: pct(P.living_palisade[1]) },
  { key: 'spore_whisper', name: 'Spore Whisper', tier: 'rot', cls: 'mage', level: 30,
    five: `a head hit leaves spores: ${pct(P.spore_whisper[0])} of it again for ${ROT_ROUNDS} rounds`, kindred: pct(P.spore_whisper[1]) },
  { key: 'rotshade', name: 'Rotshade', tier: 'rot', cls: 'rogue', level: 30,
    five: `a leg hit leaves rot: ${pct(P.rotshade[0])} of it again for ${ROT_ROUNDS} rounds`, kindred: pct(P.rotshade[1]) },
  { key: 'frozen_wrath', name: 'Frozen Wrath', tier: 'frost', cls: 'warrior', level: 40,
    five: 'two hits in a row in one place break the guard for a round', kindred: 'two rounds' },
  { key: 'permafrost', name: 'Permafrost', tier: 'frost', cls: 'tank', level: 40,
    five: `after your block the foe's next strike is ${pct(P.permafrost[0])} weaker`, kindred: pct(P.permafrost[1]) },
  { key: 'stopped_hour', name: 'Stopped Hour', tier: 'frost', cls: 'mage', level: 40,
    five: 'the first reroll of a fight costs half its Focus', kindred: 'it is free' },
  { key: 'silent_snow', name: 'Silent Snow', tier: 'frost', cls: 'rogue', level: 40,
    five: `you open the fight, and that strike is ${pct(P.silent_snow[0])} harder`, kindred: pct(P.silent_snow[1]) },
  { key: 'black_sun', name: 'Black Sun', tier: 'eclipse', cls: 'warrior', level: 50,
    five: `the less health you have, the harder you strike, up to ${pct(P.black_sun[0])}`, kindred: pct(P.black_sun[1]) },
  { key: 'last_wall', name: 'Last Wall', tier: 'eclipse', cls: 'tank', level: 50,
    five: `once a fight a killing strike may leave you at 1 health: ${pct(P.last_wall[0])}`, kindred: pct(P.last_wall[1]) },
  { key: 'forgotten_name', name: 'Forgotten Name', tier: 'eclipse', cls: 'mage', level: 50,
    five: "every second round the foe's guard rune is silent", kindred: 'every round' },
  { key: 'nobody', name: 'Nobody', tier: 'eclipse', cls: 'rogue', level: 50,
    five: `a blocked strike slips through at half force ${pct(P.nobody[0])} of the time`, kindred: pct(P.nobody[1]) },
  { key: 'skargaths_hide', name: "Skargath's Hide", tier: 'skargath', cls: null, level: 50,
    five: `your strikes feed you ${pct(P.skargaths_hide[0])} of their damage`, kindred: pct(P.skargaths_hide[1]) },
]

export interface BroodItem {
  catalogId: string
  set: BroodEffect
  slot: BroodSlot
  name: string
  cls: BroodClass | null
  rarity: 'epic' | 'legendary'
  level: number
  stats: Record<string, number>
  sellPrice: number
  imageKey: string
  description: string
  /** Shown on the item card (`special_effect`). */
  effect: string
}

// Armour names and lines: helmet, chest, gloves, belt, boots. Weapon last.
type Line = readonly [name: string, line: string]
const PIECES: Record<Exclude<BroodEffect, 'skargaths_hide'>, readonly Line[]> = {
  seven_scars: [
    ['Scarjaw Helm', 'The jaw still closes when it smells a fight.'],
    ['Seven Scars Plate', 'Six are from beasts. The seventh is from a cook.'],
    ['Rootfist Gauntlets', 'They grip harder every spring.'],
    ['Belt of the Eighth Scar', 'There is room left. Nobody asks what for.'],
    ['Barkstep Boots', 'Do not stand still too long.'],
    ['Rootcleaver', 'The blade still puts out buds. Pick them off.'],
  ],
  living_palisade: [
    ['Hedge Helm', 'Something nests in it. It pays no rent.'],
    ['Palisade Chest', 'A wall that learned to walk, slowly.'],
    ['Log Gauntlets', 'Shaking hands is not advised.'],
    ['Rootbound Girdle', 'It tied itself. Untying is your problem.'],
    ['Stump Boots', 'You do not step back. They will not let you.'],
    ['Rotten Stump', 'Soft to look at. Only to look at.'],
  ],
  spore_whisper: [
    ['Sporecap Hood', 'The mushrooms are the clean part.'],
    ['Mould Robe', 'Washed once. The river complained.'],
    ['Capknuckle Gloves', 'Every knuckle has an opinion.'],
    ['Sash of Spores', 'Do not open the third pouch. Or the second.'],
    ['Moss Slippers', 'Quiet, warm and slightly alive.'],
    ['Bad Adviser', 'It always gives advice. It is always wrong, and loud.'],
  ],
  rotshade: [
    ['Rotshade Hood', 'The smell arrives first. Nobody believes it.'],
    ['Vinewrap Vest', 'It holds on tighter than its last owner did.'],
    ['Thornfinger Gloves', 'Good for locks. Bad for noses.'],
    ['Belt of Small Mistakes', 'Three vials. One of them is lunch.'],
    ['Leafstep Boots', 'It is always autumn where you walk.'],
    ['The Toadstools', 'A cut is not needed. A scratch will do.'],
  ],
  frozen_wrath: [
    ['Rimehorn Helm', 'Keeps a hot head at a useful temperature.'],
    ['Wrathplate', 'It cracks every time you calm down.'],
    ['Iceclaw Gauntlets', 'Do not touch your face.'],
    ['Wyvern Fang Belt', 'The fang is from the wyvern. She wants it back.'],
    ['Icefall Boots', 'You always arrive downhill.'],
    ['Last Winter', 'The previous owner is still inside. He looks unhappy.'],
  ],
  permafrost: [
    ['Glacier Helm', 'Conversations end at the visor.'],
    ['Permafrost Plate', 'It has not thawed since there was nobody to thaw it.'],
    ['Floe Gauntlets', 'Two small icebergs with fingers.'],
    ['Frozen Chain Belt', 'It used to hold a ship. The ship left.'],
    ['Icebound Boots', 'Standing still is what they do best.'],
    ['Icebreaker', 'It breaks ice. Everything is ice if you wait.'],
  ],
  stopped_hour: [
    ['Stillwing Hood', 'Made of a wing that never finished its stroke.'],
    ['Robe of the Stopped Clock', 'It is right twice a day and smug all day.'],
    ['Frostthread Gloves', 'Every gesture takes as long as you like.'],
    ['Hourglass Sash', 'The sand is frozen. So is the bill.'],
    ['Late Boots', 'You are never late. Everybody else is early.'],
    ['Voice of the Blizzard', 'It howls. Nod and pretend you understood.'],
  ],
  silent_snow: [
    ['Snowveil Hood', 'White fur, white mask, no witnesses.'],
    ['Coat of Fresh Snow', 'It leaves footprints for somebody else.'],
    ['Needle Gloves', 'Cold hands. Everything else is colder.'],
    ['Icicle Belt', 'Eight icicles. Count them again.'],
    ['Hush Boots', 'Snow falls louder.'],
    ['The Icicles', 'The evidence melts before the guard arrives.'],
  ],
  black_sun: [
    ['Eclipse Helm', 'The light goes round it.'],
    ['Black Sun Plate', 'The hole in the middle was there before the smith.'],
    ['Noonless Gauntlets', 'They cast no shadow. They are one.'],
    ['Corona Belt', 'It is only gold round the edge of nothing.'],
    ['Duskwalker Boots', 'It gets dark a step before you.'],
    ['Midnight', 'It strikes once. Nobody has asked for twelve.'],
  ],
  last_wall: [
    ['Slab Helm', 'One slit. One opinion.'],
    ['Last Wall Plate', 'There were other walls. This is the one left.'],
    ['Lintel Gauntlets', 'They held up a gate. The gate is gone.'],
    ['Keystone Girdle', 'Take it out and everything falls. So do not.'],
    ['Threshold Boots', 'Nothing has crossed them yet.'],
    ['Silence', 'You do not hear the blow. You hear them fall.'],
  ],
  forgotten_name: [
    ['Faceless Hood', 'It looked like someone. Nobody recalls who.'],
    ['Robe of the Blank Page', 'The hem is torn where the name was.'],
    ['Eraser Gloves', 'What they touch, people stop mentioning.'],
    ['Nameless Sash', 'The plate is empty. It was not always.'],
    ["Nobody's Errand Shoes", 'They know the way. They forgot whose.'],
    ["Someone Else's Whisper", 'It is not talking to you. Listen anyway.'],
  ],
  nobody: [
    ['Empty Hood', 'There is a face in it. Probably.'],
    ['Vest of No One', 'The tailor swears he never made it.'],
    ['Untouched Gloves', 'They were never here.'],
    ['Belt with an Empty Sheath', 'The knife is already where it should be.'],
    ['Unheard Boots', 'The floor does not remember them.'],
    ['Never and Nowhere', 'When were you there? Where were you? Exactly.'],
  ],
}
const HIDE: readonly Line[] = [
  ["Skargath's Skull", 'It is still hungry. Keep your hair short.'],
  ["Skargath's Hide", 'Cut from him while he slept. He noticed.'],
  ["Skargath's Grip", 'They do not let go of what is theirs.'],
  ["Skargath's Bite", 'One fang holds it shut. The others miss it.'],
  ["Skargath's Tread", 'The city knows this step. Doors close.'],
]
const HIDE_WEAPONS: Record<BroodClass, Line> = {
  warrior: ['The Fang', 'Whole. One tooth. He had more.'],
  tank: ['Fist of Hunger', 'The claw never opened again.'],
  mage: ['The Blue Flame', 'Cut from a horn. It remembers the oath by heart.'],
  rogue: ['The Claws', 'A pair. The left one is the polite one.'],
}

// Points an item of this slot and level holds: a line through the catalog's
// own legendaries, times the set's share (STAT_SHARE).
const BUDGET: Record<BroodSlot, readonly [base: number, perLevel: number]> = {
  weapon: [25, 1.78], helmet: [37, 0.83], chest: [27.6, 1.36],
  gloves: [25.5, 0.92], belt: [29.5, 0.79], boots: [29, 0.77],
}
/**
 * How much of the slot's budget a set holds. Set by simulation, see
 * docs/06_game_systems/BROOD_SETS.md: a full set against the best catalog gear of
 * its level, same class, should win 60-70%, bonuses included.
 */
export const STAT_SHARE: Record<BroodEffect, number> = {
  seven_scars: 0.84, living_palisade: 0.96, spore_whisper: 0.67, rotshade: 0.74,
  frozen_wrath: 0.82, permafrost: 0.97, stopped_hour: 0.8, silent_snow: 0.67,
  black_sun: 0.78, last_wall: 0.93, forgotten_name: 0.8, nobody: 0.78,
  skargaths_hide: 0.9,
}
/** The Hide is one for all classes, so its weapons carry the difference. */
const HIDE_WEAPON_SHARE: Record<BroodClass, number> = { warrior: 1.2, tank: 1.08, mage: 0.68, rogue: 1.06 }
type Spread = Readonly<Record<string, number>>
const WEAPON_SPREAD: Record<BroodClass, Spread> = {
  warrior: { str: 0.54, agi: 0.22, vit: 0.14, luk: 0.1 },
  tank: { str: 0.45, vit: 0.28, end: 0.2, luk: 0.07 },
  mage: { int: 0.53, wis: 0.26, luk: 0.13, cha: 0.08 },
  rogue: { agi: 0.54, luk: 0.25, str: 0.12, vit: 0.09 },
}
const ARMOUR_SPREAD: Record<BroodClass | 'any', Spread> = {
  warrior: { vit: 0.42, str: 0.24, end: 0.22, agi: 0.12 },
  tank: { vit: 0.42, end: 0.33, str: 0.17, wis: 0.08 },
  mage: { vit: 0.38, end: 0.26, int: 0.16, wis: 0.1, luk: 0.1 },
  rogue: { vit: 0.38, agi: 0.24, end: 0.2, luk: 0.18 },
  // Every class wears the Hide: the class numbers come from its weapon.
  any: { vit: 0.5, end: 0.3, luk: 0.2 },
}

function statsFor(s: BroodSet, slot: BroodSlot, cls: BroodClass | null) {
  const [base, per] = BUDGET[slot]
  const share = slot === 'weapon' && s.cls === null ? HIDE_WEAPON_SHARE[cls as BroodClass] : STAT_SHARE[s.key]
  const total = (base + per * s.level) * share
  const spread = slot === 'weapon' ? WEAPON_SPREAD[cls as BroodClass] : ARMOUR_SPREAD[cls ?? 'any']
  return Object.fromEntries(Object.entries(spread).map(([k, part]) => [k, Math.round(total * part)]))
}

const SELL: Record<BroodTier, number> = { rot: 1200, frost: 2000, eclipse: 2800, skargath: 3500 }

function effectText(s: BroodSet): string {
  const [strike, guard] = [pct(TIER_STRIKE[s.tier]), pct(TIER_GUARD[s.tier])]
  return `Set ${s.name}. 2 pieces: strikes +${strike}. 4: damage taken -${guard}. 5: ${s.five}. With its weapon: ${s.kindred}.`
}

function build(s: BroodSet, slot: BroodSlot, line: Line, cls: BroodClass | null): BroodItem {
  const rarity = s.tier === 'rot' ? 'epic' : 'legendary'
  const slug = s.key.replace(/_/g, '-')
  // The Hide has one weapon per class.
  const tail = slot === 'weapon' && s.cls === null ? `weapon_${cls}` : slot
  return {
    catalogId: `brood_${s.key}_${tail}`,
    set: s.key, slot, name: line[0], cls, rarity, level: s.level,
    stats: statsFor(s, slot, cls),
    sellPrice: SELL[s.tier],
    imageKey: `brood-${slug}-${tail.replace('_', '-')}`,
    description: line[1],
    effect: effectText(s),
  }
}

const SLOTS: readonly BroodSlot[] = [...ARMOUR_SLOTS, 'weapon']
export const BROOD_ITEMS: readonly BroodItem[] = BROOD_SETS.flatMap((s) => {
  if (s.key === 'skargaths_hide') {
    return [
      ...ARMOUR_SLOTS.map((slot, i) => build(s, slot, HIDE[i], null)),
      ...(Object.keys(HIDE_WEAPONS) as BroodClass[]).map((c) => build(s, 'weapon', HIDE_WEAPONS[c], c)),
    ]
  }
  return SLOTS.map((slot, i) => build(s, slot, PIECES[s.key as keyof typeof PIECES][i], s.cls))
})

const BY_ID = new Map(BROOD_ITEMS.map((i) => [i.catalogId, i]))
const SET_BY_KEY = new Map(BROOD_SETS.map((s) => [s.key, s]))
export const broodItem = (catalogId: string): BroodItem | undefined => BY_ID.get(catalogId)
export const broodSet = (key: BroodEffect): BroodSet => SET_BY_KEY.get(key) as BroodSet
export const isBroodItem = (catalogId: string): boolean => BY_ID.has(catalogId)
export const BROOD_CATALOG_IDS: string[] = BROOD_ITEMS.map((i) => i.catalogId)

// --- What the worn pieces give in a fight ------------------------------------

/** Snapshot on a DiceSide: taken at match start, the duel runs on it. */
export interface SetPower {
  /** Strike and damage-taken multipliers, every worn set counted. */
  strike: number
  take: number
  /** The five-piece effect. Five armour slots: there is only ever one. */
  effect: BroodEffect | null
  power: number
}

/** Works everywhere a hero fights in his own gear: he won it, he wears it (Art, 2026-12-25). */
export function setPowerFor(wornCatalogIds: readonly string[]): SetPower | null {
  const worn = [...new Set(wornCatalogIds)].map(broodItem).filter((i): i is BroodItem => !!i)
  const out: SetPower = { strike: 1, take: 1, effect: null, power: 0 }
  for (const s of BROOD_SETS) {
    const mine = worn.filter((i) => i.set === s.key)
    const armour = mine.filter((i) => i.slot !== 'weapon').length
    // The weapon is a sixth piece: it counts for 2 and 4, never stands in for the fifth.
    if (mine.length >= 2) out.strike += TIER_STRIKE[s.tier]
    if (mine.length >= 4) out.take -= TIER_GUARD[s.tier]
    if (armour === 5) {
      out.effect = s.key
      out.power = EFFECT_POWER[s.key][mine.length > armour ? 1 : 0]
    }
  }
  return out.strike === 1 && out.take === 1 && !out.effect ? null : out
}
