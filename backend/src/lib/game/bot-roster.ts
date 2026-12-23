// =============================================================================
// bot-roster.ts — the arena's bot fighters
//
// Every bot is a named fighter built on one of the 80 hero skins bundled in the
// app (slots 5–12 of each origin and gender in `appearance_skins`; slots 1–4
// load from a URL and are left out so a bot never waits on a download). The
// skin decides the class:
//   slots 5–6 warrior · 7–8 rogue · 9–10 mage · 11–12 tank
// and each class has two fighting styles that lean the stat budget one way.
//
// Ten Beastfolk skins were redrawn as other beasts under new keys on 2026-12-19
// (bulldog → bull_brute, boxer → lioness, …; migration
// 20261219_avatar_grid_beastfolk). The roster keeps the old keys: store builds
// from before then carry only that art, and later builds map the old keys to
// the new beasts (GameDataCache.renamedSkins). Names stay as they are.
// =============================================================================

import type { CharacterClassType } from './combat'

export type BotOrigin = 'human' | 'orc' | 'skeleton' | 'demon' | 'dogfolk'
export type BotGender = 'male' | 'female'

/** Primary stats a style leans. A style never changes the total budget. */
export type LeanStat = 'str' | 'agi' | 'vit' | 'end' | 'int' | 'wis'

export interface BotStyle {
  key: string
  /** Shown on the card where the client supports it. */
  title: string
  /** Multipliers on the scaled player stats; normalised to a mean of 1. */
  lean: Partial<Record<LeanStat, number>>
  /** Multiplier on armor and magic resist. */
  defense: number
}

export interface BotFighter {
  /** Stable index in BOT_ROSTER; encoded in the bot id. */
  index: number
  name: string
  skinKey: string
  origin: BotOrigin
  gender: BotGender
  class: CharacterClassType
  style: BotStyle
}

export const BOT_STYLES: Record<CharacterClassType, [BotStyle, BotStyle]> = {
  warrior: [
    { key: 'brawler', title: 'Brawler', lean: { str: 1.3, end: 1.15, agi: 0.85, int: 0.8, wis: 0.8 }, defense: 1 },
    { key: 'champion', title: 'Champion', lean: { str: 1.2, vit: 1.15, wis: 0.85, int: 0.8 }, defense: 1.1 },
  ],
  rogue: [
    { key: 'cutthroat', title: 'Cutthroat', lean: { agi: 1.3, str: 1.1, vit: 0.8, wis: 0.8 }, defense: 0.9 },
    { key: 'assassin', title: 'Assassin', lean: { agi: 1.25, end: 1.1, vit: 0.85, int: 0.8 }, defense: 0.9 },
  ],
  mage: [
    { key: 'hexer', title: 'Hexer', lean: { int: 1.3, wis: 1.05, vit: 0.8, str: 0.85 }, defense: 0.9 },
    { key: 'archmage', title: 'Archmage', lean: { int: 1.2, wis: 1.25, str: 0.8, agi: 0.85 }, defense: 1 },
  ],
  tank: [
    { key: 'bruiser', title: 'Bruiser', lean: { vit: 1.25, str: 1.15, agi: 0.8, int: 0.8 }, defense: 1.1 },
    { key: 'bulwark', title: 'Bulwark', lean: { vit: 1.2, end: 1.2, agi: 0.85, int: 0.75 }, defense: 1.25 },
  ],
}

/** Skin suffix (slots 5–12 in order) and the fighter's name, per origin and gender. */
const ROSTER_SOURCE: Record<BotOrigin, Record<BotGender, Array<[string, string]>>> = {
  human: {
    male: [
      ['sellsword', 'Brann Coldmark'], ['crusader', 'Aldric Vane'],
      ['cutpurse', 'Pip Quickhand'], ['nightblade', 'Corvin Ashe'],
      ['alchemist', 'Tobias Wren'], ['archmage', 'Magnus Hale'],
      ['shieldbearer', 'Gareth Stone'], ['bastion_lord', 'Lord Osric'],
    ],
    female: [
      ['shieldmaiden', 'Sigrid Ashwood'], ['valkyrie', 'Brynja Holt'],
      ['duelist', 'Lisette Marr'], ['shadow_queen', 'Morwen Black'],
      ['hedge_witch', 'Agnes Thorn'], ['star_oracle', 'Celeste Dawn'],
      ['iron_matron', 'Hilda Forge'], ['templar_saint', 'Saint Elowen'],
    ],
  },
  orc: {
    male: [
      ['ironjaw', 'Gorrak Ironjaw'], ['bloodlord', 'Thrall-Kar'],
      ['sneak', 'Snik'], ['venomfang', 'Vruk Venomfang'],
      ['fire_shaman', 'Ozgar Emberhide'], ['storm_seer', 'Durza Stormcall'],
      ['boulder', 'Grumm'], ['warwall', 'Mok the Wall'],
    ],
    female: [
      ['axe_mother', 'Grashka'], ['war_queen', 'Queen Ulgra'],
      ['scout', 'Zesha'], ['widowmaker', 'Morgha Widowmaker'],
      ['bone_caller', 'Yazga Bonecall'], ['blood_witch', 'Shara Redhand'],
      ['ironhide', 'Bolga Ironhide'], ['stone_mother', 'Old Mother Rukh'],
    ],
  },
  skeleton: {
    male: [
      ['grave_knight', 'Sir Hollow'], ['bone_king', 'King Ossian'],
      ['grinner', 'Grinning Jack'], ['phantom_blade', 'Phantom Vex'],
      ['necromancer', 'Malgrave'], ['soul_lich', 'Lich Morteus'],
      ['tombguard', 'Tombward Kael'], ['dread_bulwark', 'The Dread Bulwark'],
    ],
    female: [
      ['bone_valkyrie', 'Ossa'], ['death_duchess', 'Duchess Mordanne'],
      ['ghostthief', 'Wisp'], ['widow_wraith', 'Lady Veil'],
      ['grave_witch', 'Nell Gravemoss'], ['lich_queen', 'Queen Sepulchra'],
      ['crypt_warden', 'Warden Ysolde'], ['iron_maiden', 'The Iron Maiden'],
    ],
  },
  demon: {
    male: [
      ['pit_brawler', 'Kragoth'], ['hellknight', 'Azgaroth'],
      ['imp_thief', 'Nibbix'], ['shadow_fiend', 'Malphas'],
      ['hexer', 'Xul the Hexer'], ['inferno_lord', 'Belzaar'],
      ['brimstone_brute', 'Brimgor'], ['abyss_warden', 'Abaddor'],
    ],
    female: [
      ['fury', 'Alecta'], ['hellblade_queen', 'Queen Lilitha'],
      ['trickster', 'Vexa'], ['night_temptress', 'Nyxara'],
      ['cinder_witch', 'Cinda Ashveil'], ['hellfire_empress', 'Empress Infernia'],
      ['brimstone_matron', 'Matron Sulpha'], ['obsidian_aegis', 'Obsidia'],
    ],
  },
  dogfolk: {
    male: [
      ['bulldog', 'Brutus'], ['wolf_lord', 'Fenric Wolflord'],
      ['jackal', 'Jax'], ['shadow_hound', 'Shade'],
      ['beagle_scholar', 'Barnaby Inkpaw'], ['moon_seer', 'Lunaris'],
      ['mastiff', 'Mastro'], ['iron_saint', 'Saint Rufus'],
    ],
    female: [
      ['boxer', 'Roxy'], ['silver_alpha', 'Silverna'],
      ['fox_thief', 'Vixie'], ['night_huntress', 'Nyla Nightpaw'],
      ['poodle_enchantress', 'Madame Fifi'], ['spirit_fox', 'Kitsu'],
      ['shepherd_guard', 'Greta'], ['bastion_matriarch', 'Matriarch Brenna'],
    ],
  },
}

const SLOT_CLASSES: CharacterClassType[] = [
  'warrior', 'warrior', 'rogue', 'rogue', 'mage', 'mage', 'tank', 'tank',
]

function buildRoster(): BotFighter[] {
  const roster: BotFighter[] = []
  for (const origin of Object.keys(ROSTER_SOURCE) as BotOrigin[]) {
    for (const gender of ['male', 'female'] as BotGender[]) {
      ROSTER_SOURCE[origin][gender].forEach(([suffix, name], slot) => {
        const cls = SLOT_CLASSES[slot]
        roster.push({
          index: roster.length,
          name,
          skinKey: `${origin}_${gender === 'male' ? 'm' : 'f'}_${suffix}`,
          origin,
          gender,
          class: cls,
          style: BOT_STYLES[cls][slot % 2],
        })
      })
    }
  }
  return roster
}

/** 80 fighters, 20 per class. Order is part of the bot id: append, never reorder. */
export const BOT_ROSTER: readonly BotFighter[] = buildRoster()

export function rosterForClass(cls: CharacterClassType): BotFighter[] {
  return BOT_ROSTER.filter((fighter) => fighter.class === cls)
}

/** Normalised multiplier for one stat of a style (mean over the six lean stats = 1). */
export function styleMultiplier(style: BotStyle, stat: LeanStat): number {
  const stats: LeanStat[] = ['str', 'agi', 'vit', 'end', 'int', 'wis']
  const sum = stats.reduce((acc, s) => acc + (style.lean[s] ?? 1), 0)
  return (style.lean[stat] ?? 1) * (stats.length / sum)
}

/**
 * Picks `count` fighters for one arena list: one per requested class, no skin
 * twice, and different origins while there are any left.
 */
export function pickBotFighters(
  classes: CharacterClassType[],
  random: () => number = Math.random,
): BotFighter[] {
  const picked: BotFighter[] = []
  for (const cls of classes) {
    const pool = rosterForClass(cls).filter((f) => !picked.some((p) => p.index === f.index))
    const fresh = pool.filter((f) => !picked.some((p) => p.origin === f.origin))
    const from = fresh.length > 0 ? fresh : pool
    if (from.length === 0) continue
    picked.push(from[Math.floor(random() * from.length)])
  }
  return picked
}
