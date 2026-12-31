// =============================================================================
// battle-bench-fights.ts — whole duels for the app's battle bench
// (`Hexbound/Hexbound/Views/Dev/BattleBenchView.swift`)
//
//   npx tsx scripts/battle-bench-fights.ts <out.json> [--fights 100] [--seed 7] [--hp 900] [--runes 3|6] [--boss 5]
//
// The real engine (dice.ts) fights every round, and each answer is written down as
// the routes give it: /pvp/match/start, /pvp/dice/act, /pvp/dice/resolve,
// /pvp/match/complete. The app plays them back without a server.
//
// Made to be heavy: every class against every class, a rune on every socket the rules
// allow (`--runes 6`: on every face, more than the rules do), legendary weapons with
// their traits, another skin, frame, hall and nest for every rival; every `--boss`th fight
// is against a dungeon boss, with his second die (0: none).
// =============================================================================

import { writeFileSync } from 'node:fs'
import {
  actionCost, applyAction, createDiceState, publicView, resolveRound, rollRound, validateAction,
  type DiceAction, type DiceState,
} from '../src/lib/game/dice'
import { runeByKey, runesForClass } from '../src/lib/game/runes'
import { TRAITS, WEAPON_TRAITS } from '../src/lib/game/weapon-traits'

const arg = (name: string, fallback: number) => {
  const at = process.argv.indexOf(`--${name}`)
  return at > 0 ? Number(process.argv[at + 1]) : fallback
}
const OUT = process.argv[2]
const FIGHTS = arg('fights', 100), SEED = arg('seed', 7), HP = arg('hp', 900), RUNES = arg('runes', 3), BOSS = arg('boss', 5)

/** mulberry32: the same fights every time. */
const seeded = (a: number) => () => {
  a |= 0; a = a + 0x6D2B79F5 | 0
  let t = Math.imul(a ^ a >>> 15, 1 | a)
  t = t + Math.imul(t ^ t >>> 7, 61 | t) ^ t
  return ((t ^ t >>> 14) >>> 0) / 4294967296
}
const rng = seeded(SEED)
const pick = <T,>(list: readonly T[]): T => list[Math.floor(rng() * list.length)]

const CLASSES = ['warrior', 'rogue', 'mage', 'tank'] as const
type Cls = typeof CLASSES[number]
const SKINS: Record<Cls, string[]> = {
  warrior: ['orc_m_ironjaw', 'human_f_valkyrie', 'skeleton_m_bone_king', 'demon_f_hellblade_queen', 'dogfolk_m_bear_berserker'],
  rogue: ['human_f_duelist', 'dogfolk_m_rat_cutpurse', 'skeleton_f_ghostthief', 'demon_m_imp_thief', 'orc_f_scout'],
  mage: ['demon_f_cinder_witch', 'skeleton_m_lich', 'human_m_archmage', 'orc_m_fire_shaman', 'dogfolk_f_owl_seer'],
  tank: ['skeleton_m_tombguard', 'dogfolk_m_rhino_guard', 'orc_m_warwall', 'human_m_bastion_lord', 'demon_m_furnace_guard'],
}
const WEAPONS: Record<Cls, string[]> = {
  warrior: ['wpn_excalibur', 'wpn_worldbreaker', 'wpn_dawnbreaker', 'wpn_hellfire_blade'],
  rogue: ['wpn_nightreapers', 'wpn_eclipse_fangs', 'wpn_quiet_pair', 'wpn_widowmakers'],
  mage: ['wpn_starfall_codex', 'wpn_ascendant_staff', 'wpn_frostbite_staff', 'wpn_captive_comet'],
  tank: ['wpn_colossus_maul', 'wpn_gravemaker', 'wpn_last_argument', 'wpn_bell_ringer'],
}
const HEADS = ['helm_dragon_visage', 'helm_crown_of_thorns', 'helm_abyssal_crown', 'helm_ascendant_crown', 'helm_dread_visor']
const CHESTS = ['chest_godplate', 'chest_dragonhide', 'chest_titan_cuirass', 'chest_ascendant_plate', 'chest_bloodweave']
const LEGS = ['legs_titan_greaves', 'legs_voidwalker', 'legs_ascendant_greaves', 'legs_boneguard', 'legs_nightstalker']
const FRAMES = ['arena-grandmaster', 'infernal-throne', 'dragon-hoard', 'frozen-abyss', 'arena-diamond', 'bone-carver', null]
const HALLS = ['dragon', 'inferno', 'storm', 'library', 'spider', 'witch', 'blood-moon', 'throne', 'mirrors', 'sanctum']
const NESTS = ['n-worm', 'n-rat', 'n-spears', 'n-teeth', 'n-obsidian', 'n-spider', 'n-weaver', null]
const BOSSES = ['Cave Spider', 'Bone Colossus', 'Banshee', 'Fire Imp', 'Corpse Weaver', 'Crypt Walker', 'Ember Sprite', 'Bone Warrior']
const NAMES = ['Krag', 'Iris', 'Vexara', 'Bloodtooth', 'Morrigan', 'Skarn', 'Ashka', 'Dolgrim', 'Nyx', 'Hrolf']

const title = (key: string) => key.split('_').slice(1).map((w) => w[0].toUpperCase() + w.slice(1)).join(' ')
const piece = (key: string) => ({ name: title(key), rarity: 'legendary', image_key: key, image_url: null })

/** Six faces: one great rune at most, the rest of the class's own, no zone left without one. */
function faces(cls: Cls, die: 'atk' | 'grd'): (string | null)[] {
  const mine = runesForClass(cls).filter((r) => r.die === die)
  const small = mine.filter((r) => r.tier !== 'great'), great = mine.filter((r) => r.tier === 'great')
  const set = [pick(great), ...Array.from({ length: 5 }, () => pick(small))].map((r) => r.key)
  const order = RUNES >= 6 ? [0, 1, 2, 3, 4, 5] : [0, 2, 4]
  const out: (string | null)[] = Array.from({ length: 6 }, () => null)
  order.forEach((face, i) => { out[face] = set[(i + Math.floor(rng() * set.length)) % set.length] })
  return out
}

function fighter(id: string, cls: Cls, name: string) {
  const skin = pick(SKINS[cls]), weapon = pick(WEAPONS[cls]), trait = WEAPON_TRAITS[weapon]
  const nest = pick(NESTS)
  return {
    init: {
      id, name, maxHp: HP, hit: 60, agi: 14 + rng() * 14, atk: faces(cls, 'atk'), grd: faces(cls, 'grd'),
      trait: trait ? { key: trait[0], power: TRAITS[trait[0]].power[trait[1]] } : null,
    },
    seen: {
      id, character_name: name, class: cls, origin: skin.split('_')[0], level: 30, avatar: skin,
      frame: pick(FRAMES), hero_hall: pick(HALLS), dice_nest: nest, is_bot: id === 'o', is_online: null,
      gender: skin.includes('_f_') ? 'female' : 'male',
      worn: { weapon: piece(weapon), head: piece(pick(HEADS)), chest: piece(pick(CHESTS)), legs: piece(pick(LEGS)) },
      max_hp: HP, current_hp: HP,
    },
  }
}

/** What a player does with his Focus: the best zone when he can pay for it, else a blocked strike again. */
function choice(s: DiceState, view: ReturnType<typeof publicView>): DiceAction | null {
  const best = (view.face_preview?.a ?? []).map((chip, face) => ({ face, worth: chip?.expected ?? 0 }))
    .sort((a, b) => b.worth - a.worth)[0]
  const set: DiceAction | null = best ? { type: 'set', die: 'a', face: best.face } : null
  if (set && s.p.focus >= actionCost(s, set) && !validateAction(s, 'p', set)
      && Math.floor(best.face / 2) !== Math.floor(s.roll.p.a / 2)) return set
  const reroll: DiceAction = { type: 'reroll', die: 'a' }
  if (view.preview.p?.out === 'blocked' && !validateAction(s, 'p', reroll)) return reroll
  return null
}

const fights = []
let rounds = 0, blows = 0, crits = 0, runes = 0
for (let f = 0; f < FIGHTS; f++) {
  // The hero is one man for a stretch of fights, as a player's is; every rival is another.
  const mine = CLASSES[Math.floor(f / 4) % 4], theirs = CLASSES[f % 4]
  const me = fighter('p', mine, 'Grumbak'), foe = fighter('o', theirs, NAMES[f % NAMES.length])
  const isBoss = BOSS > 0 && f % BOSS === BOSS - 1
  if (isBoss) {
    // A monster has no race, no things and no hall of his own.
    Object.assign(foe.init, { boss: true, trait: null })
    Object.assign(foe.seen, {
      character_name: pick(BOSSES), origin: null, avatar: null, frame: null, hero_hall: null, dice_nest: null, is_bot: null, gender: null, worn: null,
    })
  }
  const match = `bench-${f}`
  const s = createDiceState(me.init as never, foe.init as never)
  const dice = seeded(1000 + f * 31 + SEED)
  rollRound(s, dice)
  const keys = new Set([...s.p.atk, ...s.p.grd, ...s.o.atk, ...s.o.grd])
  const start = {
    match_id: match, max_rounds: s.cfg.MAX_ROUNDS, attacker: me.seen, defender: foe.seen, dice: publicView(s),
    rune_info: [...keys].map((k) => runeByKey(k)).filter((r) => r !== null)
      .map((r) => ({ key: r.key, name: r.name, desc: r.desc, asset: r.asset, die: r.die, tier: r.tier })),
    dice_table: isBoss ? 'dragon' : theirs, live: null,
  }
  const played = []
  while (!s.finished && s.round < 40) {
    const act = choice(s, publicView(s))
    let changed = null
    if (act) {
      const face = applyAction(s, 'p', act, dice)
      changed = { action: act, answer: { face, dice: publicView(s) } }
    }
    const round = s.round, events = resolveRound(s, dice, dice)
    played.push({
      change: changed,
      answer: {
        round, events, dice: publicView(s), match_finished: s.finished,
        winner_id: s.finished ? (s.winner === 'p' ? 'p' : 'o') : null,
      },
    })
    rounds++
    blows += events.filter((e) => e.t === 'strike').length
    crits += events.filter((e) => e.t === 'strike' && e.out === 'crit').length
    runes += events.filter((e) => e.t === 'rune' || (e.t === 'strike' && e.runes.length > 0)).length
  }
  const won = s.winner === 'p'
  const side = (x: typeof me.seen, hp: number) => ({
    id: x.id, character_name: x.character_name, class: x.class, origin: x.origin, level: x.level,
    max_hp: HP, current_hp: Math.max(0, hp), avatar: x.avatar,
  })
  fights.push({
    boss: isBoss, start, rounds: played,
    complete: {
      player: side(me.seen, s.p.hp), enemy: side(foe.seen, s.o.hp), combat_log: [],
      result: { is_win: won, winner_id: won ? 'p' : 'o', gold_reward: 100, xp_reward: 50, turns_taken: played.length },
      source: isBoss ? 'dungeon' : 'pvp', match_id: match,
    },
  })
}
writeFileSync(OUT, JSON.stringify(fights))
console.log(`${FIGHTS} fights, ${rounds} rounds (${(rounds / FIGHTS).toFixed(1)} a fight), ${blows} blows, ${crits} crits, ${runes} times a rune spoke`)
