/**
 * Arena bots are named fighters on the 80 bundled hero skins (2026-12-19).
 * Before, every bot sent a skin key that does not exist ("human_male_default"),
 * so the app drew a random portrait from a pool of 16 and faces repeated.
 */
import { describe, expect, it } from 'vitest'
import {
  BOT_ROSTER,
  BOT_STYLES,
  pickBotFighters,
  rosterForClass,
  styleMultiplier,
} from '@/lib/game/bot-roster'
import {
  BOT_DIFFICULTY,
  botClassFor,
  botFighterForId,
  generateBotCombatStats,
  generateBotOpponentCard,
  isNpcBot,
} from '@/lib/game/npc-bots'
import type { CharacterStats } from '@/lib/game/combat'
import { emptyPassiveBonuses } from '@/lib/game/passives'

/** Skins whose art ships inside the app (slots 5–12; checked against Assets.xcassets on 2026-12-19). */
const BUNDLED_SUFFIXES: Record<string, string[]> = {
  human_m: ['sellsword', 'crusader', 'cutpurse', 'nightblade', 'alchemist', 'archmage', 'shieldbearer', 'bastion_lord'],
  human_f: ['shieldmaiden', 'valkyrie', 'duelist', 'shadow_queen', 'hedge_witch', 'star_oracle', 'iron_matron', 'templar_saint'],
  orc_m: ['ironjaw', 'bloodlord', 'sneak', 'venomfang', 'fire_shaman', 'storm_seer', 'boulder', 'warwall'],
  orc_f: ['axe_mother', 'war_queen', 'scout', 'widowmaker', 'bone_caller', 'blood_witch', 'ironhide', 'stone_mother'],
  skeleton_m: ['grave_knight', 'bone_king', 'grinner', 'phantom_blade', 'necromancer', 'soul_lich', 'tombguard', 'dread_bulwark'],
  skeleton_f: ['bone_valkyrie', 'death_duchess', 'ghostthief', 'widow_wraith', 'grave_witch', 'lich_queen', 'crypt_warden', 'iron_maiden'],
  demon_m: ['pit_brawler', 'hellknight', 'imp_thief', 'shadow_fiend', 'hexer', 'inferno_lord', 'brimstone_brute', 'abyss_warden'],
  demon_f: ['fury', 'hellblade_queen', 'trickster', 'night_temptress', 'cinder_witch', 'hellfire_empress', 'brimstone_matron', 'obsidian_aegis'],
  dogfolk_m: ['bulldog', 'wolf_lord', 'jackal', 'shadow_hound', 'beagle_scholar', 'moon_seer', 'mastiff', 'iron_saint'],
  dogfolk_f: ['boxer', 'silver_alpha', 'fox_thief', 'night_huntress', 'poodle_enchantress', 'spirit_fox', 'shepherd_guard', 'bastion_matriarch'],
}
const BUNDLED = new Set(
  Object.entries(BUNDLED_SUFFIXES).flatMap(([prefix, suffixes]) => suffixes.map((s) => `${prefix}_${s}`)),
)

function seededRandom(seed: number): () => number {
  let state = seed
  return () => {
    state = (state + 0x6d2b79f5) | 0
    let t = Math.imul(state ^ (state >>> 15), state | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

const player: CharacterStats = {
  id: 'p', name: 'Hero', class: 'warrior', level: 5,
  str: 20, agi: 14, vit: 16, end: 12, int: 8, wis: 8, luk: 10, cha: 10,
  maxHp: 196, currentHp: 196, armor: 12, magicResist: 6,
  combatStance: { attack: 'chest', defense: 'chest' },
  equippedSkills: [], passiveBonuses: emptyPassiveBonuses(),
}

describe('BOT_ROSTER', () => {
  it('has 80 fighters, 20 per class, each on its own bundled skin with its own name', () => {
    expect(BOT_ROSTER).toHaveLength(80)
    for (const cls of ['warrior', 'rogue', 'mage', 'tank'] as const) {
      expect(rosterForClass(cls)).toHaveLength(20)
    }
    expect(new Set(BOT_ROSTER.map((f) => f.skinKey)).size).toBe(80)
    expect(new Set(BOT_ROSTER.map((f) => f.name)).size).toBe(80)
    for (const fighter of BOT_ROSTER) expect(BUNDLED.has(fighter.skinKey)).toBe(true)
    BOT_ROSTER.forEach((fighter, i) => expect(fighter.index).toBe(i))
  })

  it('every style keeps the stat budget', () => {
    for (const styles of Object.values(BOT_STYLES)) {
      for (const style of styles) {
        const total = (['str', 'agi', 'vit', 'end', 'int', 'wis'] as const)
          .reduce((acc, stat) => acc + styleMultiplier(style, stat), 0)
        expect(total).toBeCloseTo(6, 10)
      }
    }
  })
})

describe('pickBotFighters', () => {
  it('never shows the same face twice in one list, and mixes origins', () => {
    for (let seed = 1; seed <= 300; seed++) {
      const picked = pickBotFighters(['rogue', 'mage', 'tank'], seededRandom(seed))
      expect(picked.map((f) => f.class)).toEqual(['rogue', 'mage', 'tank'])
      expect(new Set(picked.map((f) => f.skinKey)).size).toBe(3)
      expect(new Set(picked.map((f) => f.origin)).size).toBe(3)
    }
  })

  it('gives different faces from one refresh to the next', () => {
    const faces = new Set<string>()
    for (let seed = 1; seed <= 40; seed++) {
      faces.add(pickBotFighters(['rogue'], seededRandom(seed))[0].skinKey)
    }
    expect(faces.size).toBeGreaterThan(10)
  })

  it('keeps faces unique in a six-card list that repeats classes', () => {
    const picked = pickBotFighters(['rogue', 'mage', 'tank', 'warrior', 'rogue', 'mage'], seededRandom(7))
    expect(new Set(picked.map((f) => f.skinKey)).size).toBe(6)
  })
})

describe('bot ids, cards and fights', () => {
  it('the card shows the bot the fight builds', () => {
    const [fighter] = pickBotFighters([botClassFor('warrior', 0)], seededRandom(3))
    const card = generateBotOpponentCard(5, 'warrior', 0, { playerStats: player, totalFights: 0 }, fighter)
    const id = card.id as string
    expect(isNpcBot(id)).toBe(true)
    expect(botFighterForId(id)).toBe(fighter)

    const fight = generateBotCombatStats(id, player, 0)
    expect(card).toMatchObject({
      avatar: fighter.skinKey,
      characterName: fighter.name,
      class: fighter.class,
      origin: fighter.origin,
      gender: fighter.gender,
      botTitle: fighter.style.title,
      maxHp: fight.maxHp,
      str: fight.str,
      agi: fight.agi,
    })
    expect(fight.avatar).toBe(fighter.skinKey)
  })

  it('a style moves points, it does not add them', () => {
    const plainTotal = (['str', 'agi', 'vit', 'end', 'int', 'wis'] as const)
      .reduce((acc, stat) => acc + Math.floor(player[stat] * BOT_DIFFICULTY[0]), 0)
    for (const fighter of BOT_ROSTER) {
      const id = `npc_${fighter.class}_0_1_${fighter.index}`
      const bot = generateBotCombatStats(id, player, 0)
      const total = bot.str + bot.agi + bot.vit + bot.end + bot.int + bot.wis
      // floor() per stat plus the max(1) clamp drift a point or so each at 50%.
      expect(Math.abs(total - plainTotal)).toBeLessThanOrEqual(8)
    }
  })

  it('styles show: a rogue cutthroat out-agilities a tank bulwark from the same player', () => {
    const rogue = BOT_ROSTER.find((f) => f.style.key === 'cutthroat')!
    const tank = BOT_ROSTER.find((f) => f.style.key === 'bulwark')!
    const r = generateBotCombatStats(`npc_rogue_0_1_${rogue.index}`, player, 0)
    const t = generateBotCombatStats(`npc_tank_0_1_${tank.index}`, player, 0)
    expect(r.agi).toBeGreaterThan(t.agi)
    expect(t.maxHp).toBeGreaterThan(r.maxHp)
    expect(t.armor).toBeGreaterThan(r.armor)
  })

  it('an id from before the roster still gets a real, bundled skin of its class', () => {
    const fighter = botFighterForId('npc_mage_2_1797000000000')
    expect(fighter.class).toBe('mage')
    expect(BUNDLED.has(fighter.skinKey)).toBe(true)
    expect(generateBotCombatStats('npc_mage_2_1797000000000', player, 2).avatar).toBe(fighter.skinKey)
  })

  it('an id whose roster index names another class falls back to its own class', () => {
    const tank = BOT_ROSTER.find((f) => f.class === 'tank')!
    expect(botFighterForId(`npc_rogue_0_1_${tank.index}`).class).toBe('rogue')
  })
})
