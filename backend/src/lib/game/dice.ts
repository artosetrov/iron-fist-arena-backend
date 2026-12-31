// =============================================================================
// dice.ts — dice combat engine (pure, deterministic given an RNG)
// Spec: docs/06_game_systems/DICE_RUNES_DESIGN.md, prototype "Hexbound Dice Duel"
// =============================================================================
//
// Round flow (server-authoritative; the routes only wire seeds + persistence):
//   1. rollRound   — four dice land (boss: telegraphed attack + phase-2 2nd die).
//                    The AI's simultaneous decision is taken here, on the
//                    pre-action roll, and kept server-side until the reveal.
//   2. applyAction — the player may spend Focus once: reroll a die (2) or set a
//                    face (4).
//   3. resolveRound — AI action lands, DoTs tick, on_land runes, stance/omen,
//                    both strikes by initiative, on_hit / on_block / on_take
//                    runes, statuses for next round, Focus +1, next roll.
//
// Faces are indices 0..5 into FACE_ZONES; a die's runes are a 6-slot array of
// rune keys (null = bare face).

import { DICE } from './balance'
import { TRAITS, TRAIT_ROUNDS, type TraitKey, type WeaponTrait } from './weapon-traits'
import type { GearPower, GearSlot } from './gear-effects'
import { broodSet, NOBODY_DAMAGE, ROT_ROUNDS, type BroodEffect, type SetPower } from './brood-sets'
import type { SeededRng } from './combat'
import type { LiveDuel } from './live-duel'
import { RUNE_PARAMS as RP, runeSlug } from './runes'

export type Zone = 'head' | 'chest' | 'legs'
export const FACE_ZONES: readonly Zone[] = ['head', 'head', 'chest', 'chest', 'legs', 'legs']
export const zoneOf = (face: number): Zone => FACE_ZONES[((face % 6) + 6) % 6]

export type DieId = 'a' | 'd'
export type SideId = 'p' | 'o'

export interface DiceConfig {
  HEAD_MULT: number
  CHEST_MULT: number
  LEGS_MULT: number
  FOCUS_START: number
  FOCUS_PER_ROUND: number
  FOCUS_MAX: number
  REROLL_COST: number
  SET_FACE_COST: number
  MAX_ROUNDS: number
  FATIGUE_START_ROUND: number
  FATIGUE_PER_ROUND: number
  DAMAGE_VARIANCE: number
  DAMAGE_SCALE: number
  WINDOW_MS: number
  BOSS_PHASE2_HP: number
  BOSS_SECOND_DIE_MULT: number
  FOCUS_POTION_WINS: number
  /** Absent in a fight begun before 2026-12-31. */
  SKIP_GEMS?: number
}
export const DEFAULT_DICE_CONFIG: DiceConfig = { ...DICE }

export interface Dot { kind: 'bleed' | 'poison' | 'burn'; dmg: number; rounds: number }

export interface DiceSide {
  id: string
  name: string
  hp: number
  maxHp: number
  focus: number
  /** One plain ×1 hit against this opponent (stats, passives, resists folded in). */
  hit: number
  /** Lifesteal %, from passives. */
  lifesteal: number
  agi: number
  /** Rune key per face, 6 slots each. */
  atk: (string | null)[]
  grd: (string | null)[]
  /** Rounds (including this one) the guard is broken by a sweep. */
  opened: number
  dots: Dot[]
  stunned: boolean
  frozen: boolean
  boss: boolean
  /** Focus spent this round (Time rune refunds it). */
  spent: number
  // effects scheduled for next round
  nextOpened: number
  nextStunned: boolean
  nextFrozen: boolean
  nextTaunt: Zone | null
  /** Brood set worn at match start (brood-sets.ts); absent without one. */
  set?: SetPower | null
  setState?: SetState
  /** The weapon's trait at match start (weapon-traits.ts); absent without one. */
  trait?: WeaponTrait | null
  /** Armour and jewel effects at match start (gear-effects.ts). */
  gear?: GearPower | null
  /** Arcane Ward: health points the shield still absorbs from strikes; absent without one. */
  ward?: number
}

/** What the fight log calls the shield of a mage or a rogue. */
export const WARD_NAME = 'Ward'
/** And a blow the hero has met before (the blood of the Remembering). */
export const REMEMBERED = 'Remembered'

/** What a set effect remembers between strikes. */
export interface SetState {
  /** Seven Scars: a hit was taken, the next strike is harder. */
  scarred?: boolean
  /** Permafrost or a numbing weapon, on the victim: the next strike is this much weaker. */
  chilled?: number
  /** Frozen Wrath: where the last strike landed (null after a block or a miss). */
  lastZone?: Zone | null
  /** Stopped Hour: the reroll is already refunded. */
  refunded?: boolean
  /** Silent Snow: the opening strike is spent. */
  opened?: boolean
  /** Last Wall: already used. */
  stood?: boolean
  /** The amulet has had its one try. */
  saved?: boolean
}

export interface DiceRoll { a: number; d: number; a2?: number | null }

export type DiceAction =
  | { type: 'reroll'; die: DieId }
  | { type: 'set'; die: DieId; face: number }

/**
 * What the player drank at Grotmund's before this fight (tavern-drinks.ts). Only
 * against dungeon bosses and beasts of the world. Focus and the foe's harder
 * blows are folded in by `pourDrink`; the rest is read round by round.
 */
export interface FightDrink {
  id: string
  /** Focus he starts with. */
  focusStart?: number
  /** For these first rounds his blood throws the attack die: always the head, and he may not touch it. */
  headRounds?: number
  /** What the foe's blows are multiplied by. */
  foeHit?: number
  /** The foe does not smell him: it misses the first round. */
  foeSleeps?: boolean
  /** The place the foe wounds first takes this much of its later blows. */
  scarTakes?: number
}

export interface DiceState {
  v: 1
  round: number
  finished: boolean
  winner: SideId | null
  p: DiceSide
  o: DiceSide
  roll: { p: DiceRoll; o: DiceRoll }
  /** Actions taken this round. `o` is hidden from the client until resolve. */
  acted: { p: DiceAction | null; o: DiceAction | null }
  /** Boss telegraph: the face its attack die will show next round. */
  bossNext: number | null
  cfg: DiceConfig
  /** Dungeon boss fights only: one potion a fight, the price fixed at the start. */
  focusPotion?: { price: number; used: boolean } | null
  /** The rest of the fight may be thrown at once for this many gems (fight-skip.ts); the price is fixed at the start. */
  skip?: { gems: number; chance?: number }
  /** The player called out a stronger hero (courage.ts): percent on both blows, already in `hit`. */
  courage?: { hero_blow: number; foe_blow: number }
  /** Grotmund's drink; `scar`: where the foe wounded first, once it has. */
  drink?: FightDrink & { scar?: Zone }
  /**
   * Both fighters sit at this table and throw for themselves (live-duel.ts).
   * Absent in every other fight: there `o` is thrown by the server.
   */
  live?: LiveDuel
}

export interface SideInit {
  id: string
  name: string
  maxHp: number
  hp?: number
  hit: number
  lifesteal?: number
  agi: number
  atk?: (string | null)[]
  grd?: (string | null)[]
  boss?: boolean
  set?: SetPower | null
  trait?: WeaponTrait | null
  gear?: GearPower | null
  ward?: number
}

// --- events (what the client animates, in order) ------------------------------

export type StrikeOut = 'crit' | 'hit' | 'pierce' | 'blocked' | 'miss' | 'stunned'

export type DiceEvent =
  | { t: 'dot'; side: SideId; kind: Dot['kind']; dmg: number; hp: HpSnap }
  | { t: 'omen'; hp: HpSnap }
  | { t: 'stance'; side: SideId; focus: number; hp: HpSnap }
  | { t: 'act'; side: SideId; action: DiceAction; face: number; focus: number; hp: HpSnap }
  | {
      t: 'strike'; from: SideId; die: 'a' | 'a2'; out: StrikeOut; dmg: number
      zone: Zone; guard: Zone; opens: boolean; halved: boolean
      runes: string[]; heal: number; hp: HpSnap
    }
  | { t: 'rune'; side: SideId; die: DieId; rune: string; fx: RuneFx; value: number; focus: number; hp: HpSnap }

export type RuneFx = 'focus' | 'heal' | 'counter' | 'reflect' | 'bleed' | 'poison' | 'burn' | 'stun' | 'freeze' | 'taunt'
export interface HpSnap { p: number; o: number }

/**
 * The Ward of a mage or a rogue against a monster: a share of his full health,
 * once a fight. Never against a hero: there it would win a mage up to 76% of duels.
 */
export function monsterWard(heroClass: string, maxHp: number, cfg: { MAGE_WARD: number; ROGUE_WARD: number }): number {
  const share = heroClass === 'mage' ? cfg.MAGE_WARD : heroClass === 'rogue' ? cfg.ROGUE_WARD : 0
  return Math.round(maxHp * Math.max(0, share))
}

// --- setup ---------------------------------------------------------------------

const six = (arr?: (string | null)[]): (string | null)[] =>
  Array.from({ length: 6 }, (_, i) => (arr && typeof arr[i] === 'string' ? arr[i] : null))

function makeSide(init: SideInit, cfg: DiceConfig): DiceSide {
  return {
    id: init.id,
    name: init.name,
    hp: Math.max(1, Math.round(init.hp ?? init.maxHp)),
    maxHp: Math.max(1, Math.round(init.maxHp)),
    focus: cfg.FOCUS_START,
    hit: Math.max(1, Math.round(init.hit)),
    lifesteal: Math.max(0, Math.min(50, init.lifesteal ?? 0)),
    agi: init.agi,
    atk: six(init.atk),
    grd: six(init.grd),
    opened: 0,
    dots: [],
    stunned: false,
    frozen: false,
    boss: init.boss === true,
    spent: 0,
    nextOpened: 0,
    nextStunned: false,
    nextFrozen: false,
    nextTaunt: null,
    ...(init.set ? { set: init.set, setState: {} } : {}),
    ...(init.trait ? { trait: init.trait } : {}),
    ...(init.gear ? { gear: init.gear } : {}),
    ...(init.ward && init.ward > 0 ? { ward: Math.round(init.ward) } : {}),
  }
}

export function createDiceState(p: SideInit, o: SideInit, cfg: DiceConfig = DEFAULT_DICE_CONFIG): DiceState {
  return {
    v: 1,
    round: 1,
    finished: false,
    winner: null,
    p: makeSide(p, cfg),
    o: makeSide(o, cfg),
    roll: { p: { a: 0, d: 0 }, o: { a: 0, d: 0 } },
    acted: { p: null, o: null },
    bossNext: null,
    cfg,
  }
}

/** The hero has drunk before the fight: call it on a new state, before the first roll. */
export function pourDrink(s: DiceState, drink: FightDrink): void {
  s.drink = { ...drink }
  if (drink.focusStart) s.p.focus = Math.min(s.cfg.FOCUS_MAX, Math.max(s.p.focus, drink.focusStart))
  if (drink.foeHit) s.o.hit = Math.max(1, Math.round(s.o.hit * drink.foeHit))
  if (drink.foeSleeps) s.o.stunned = true
}

/** The hero's attack die is thrown by his blood this round. */
export const bloodThrows = (s: DiceState): boolean => s.round <= (s.drink?.headRounds ?? 0)

/** The side's set effect strength, or 0 when it does not wear that set. */
const setFx = (side: DiceSide, key: BroodEffect): number => (side.set?.effect === key ? side.set.power : 0)
/** The weapon trait's strength, or 0 when the weapon has another one. */
const traitFx = (side: DiceSide, key: TraitKey): number => (side.trait?.key === key ? side.trait.power : 0)
/** The strength of the effect worn in this slot. */
const gearFx = (side: DiceSide, slot: GearSlot): number => side.gear?.[slot] ?? 0
/** Which pieces soften and sharpen a hit in each zone. */
const ZONE_ARMOUR: Record<Zone, GearSlot> = { head: 'helmet', chest: 'chest', legs: 'legs' }
const ZONE_EDGE: Record<Zone, GearSlot> = { head: 'ring', chest: 'gloves', legs: 'boots' }
const memo = (side: DiceSide): SetState => (side.setState ??= {})

const d6 = (rng: SeededRng) => Math.min(5, Math.floor(rng() * 6))

const firstFaceOf = (zone: Zone): number => FACE_ZONES.indexOf(zone)

export const bossPhase2 = (s: DiceState, side: DiceSide = s.o): boolean =>
  side.boss && side.hp <= side.maxHp * s.cfg.BOSS_PHASE2_HP

/** Roll the round's dice and take the AI's simultaneous decision on the raw roll. */
export function rollRound(s: DiceState, rng: SeededRng): void {
  const roll = (side: DiceSide, telegraph: number | null): DiceRoll => {
    let a = telegraph ?? d6(rng)
    const d = d6(rng)
    if (side.nextTaunt) { a = firstFaceOf(side.nextTaunt); side.nextTaunt = null }
    const r: DiceRoll = { a, d }
    if (side.boss && bossPhase2(s, side)) r.a2 = d6(rng)
    return r
  }
  s.roll = { p: roll(s.p, null), o: roll(s.o, s.o.boss ? s.bossNext : null) }
  // Faces 0 and 1 are the two heads. No extra throw: the rest of the round's dice stay as seeded.
  if (bloodThrows(s)) s.roll.p.a %= 2
  // Boss telegraph: next round's attack face is decided now and shown to the player.
  s.bossNext = s.o.boss ? d6(rng) : null
  s.acted = { p: null, o: null }
  s.p.spent = 0
  s.o.spent = 0
  s.acted.o = s.o.boss ? null : aiDecide(s, 'o')
}

// --- actions ------------------------------------------------------------------

export type ActionError = 'finished' | 'already_acted' | 'not_enough_focus' | 'frozen' | 'bad_face' | 'same_face' | 'blood_throws'

export function actionCost(s: DiceState, a: DiceAction): number {
  return a.type === 'reroll' ? s.cfg.REROLL_COST : s.cfg.SET_FACE_COST
}

export function validateAction(s: DiceState, side: SideId, a: DiceAction): ActionError | null {
  if (s.finished) return 'finished'
  const me = s[side]
  if (side === 'p' && s.acted.p) return 'already_acted'
  if (me.focus < actionCost(s, a)) return 'not_enough_focus'
  if (a.die === 'a' && me.frozen) return 'frozen'
  if (a.die === 'a' && side === 'p' && bloodThrows(s)) return 'blood_throws'
  if (a.type === 'set') {
    if (!Number.isInteger(a.face) || a.face < 0 || a.face > 5) return 'bad_face'
    if (s.roll[side][a.die] === a.face) return 'same_face'
  }
  return null
}

export type PotionError = 'finished' | 'potion_unavailable' | 'potion_used' | 'focus_full'

/** May the player drink the Focus potion now? */
export function validateFocusPotion(s: DiceState): PotionError | null {
  if (s.finished) return 'finished'
  if (!s.focusPotion) return 'potion_unavailable'
  if (s.focusPotion.used) return 'potion_used'
  if (s.p.focus >= s.cfg.FOCUS_MAX) return 'focus_full'
  return null
}

/** Fills the player's Focus. Not a die change: the round's one action stays. */
export function drinkFocusPotion(s: DiceState): void {
  if (!s.focusPotion) return
  s.focusPotion.used = true
  s.p.focus = s.cfg.FOCUS_MAX
}

/** Apply one Focus action. Returns the face the die now shows. */
export function applyAction(s: DiceState, side: SideId, a: DiceAction, rng: SeededRng): number {
  const me = s[side]
  const cost = actionCost(s, a)
  me.focus -= cost
  me.spent += cost
  // Stopped Hour: the first reroll of the fight gives its Focus back, half or all.
  const hour = setFx(me, 'stopped_hour')
  if (hour > 0 && a.type === 'reroll' && !me.setState?.refunded) {
    memo(me).refunded = true
    const back = Math.round(cost * hour)
    me.focus += back
    me.spent -= back
  }
  const face = a.type === 'reroll' ? d6(rng) : a.face
  s.roll[side][a.die] = face
  if (side === 'p') s.acted.p = a
  return face
}

// --- the strike -----------------------------------------------------------------

export interface StrikeCalc {
  out: 'crit' | 'hit' | 'pierce' | 'blocked' | 'miss'
  /** Multiplier on the attacker's hit (0 when blocked). */
  mult: number
  /** What the strike would have done unblocked — for Mirror/Bastion reflects. */
  rawMult: number
  opens: number
  missChance: number
  halved: boolean
  /** Rune slugs that shaped this strike (passive effects), attacker then defender. */
  firedA: string | null
  firedD: string | null
}

interface StrikeCtx {
  atkFace: number
  atkRune: string | null       // slug
  grdFace: number
  grdRune: string | null       // slug
  ownGuardRune: string | null  // attacker's own guard face — Oath buffs the strike
  defOpened: boolean
  omen: boolean
  attackerFirst: boolean
  attackerFrozen: boolean
  defHpPct: number
  defPoisoned: boolean
}

export function strikeCalc(c: StrikeCtx, cfg: DiceConfig = DEFAULT_DICE_CONFIG): StrikeCalc {
  const zone = zoneOf(c.atkFace)
  const gZone = zoneOf(c.grdFace)
  const ar = c.atkRune
  const guardActive = !c.defOpened
  const gr = guardActive ? c.grdRune : null

  let mult = zone === 'head' ? cfg.HEAD_MULT : zone === 'legs' ? cfg.LEGS_MULT : cfg.CHEST_MULT
  let crit = zone === 'head'
  let opens = zone === 'legs' ? 1 : 0
  let unblockable = false
  let ignoresWall = false
  let firedA: string | null = null
  let firedD: string | null = null

  switch (ar) {
    case 'blade': mult *= RP.blade.mult; firedA = ar; break
    case 'spark': mult *= RP.spark.mult; ignoresWall = true; firedA = ar; break
    case 'ram': mult *= RP.ram.mult; if (zone === 'legs') opens = RP.ram.sweepRounds; firedA = ar; break
    case 'flame': ignoresWall = true; break
    case 'beast': mult = Math.max(mult, RP.beast.mult); crit = true; firedA = ar; break
    case 'meteor': mult = Math.max(mult, RP.meteor.mult); crit = true; unblockable = true; firedA = ar; break
    case 'reaper': mult = Math.max(mult, RP.reaper.mult); crit = true; firedA = ar; if (c.defPoisoned) unblockable = true; break
    case 'headsman':
      if (c.defHpPct < RP.headsman.hpBelow) { mult = Math.max(mult, RP.headsman.mult); crit = true; unblockable = true; firedA = ar }
      break
    case 'shadowstrike':
      if (c.attackerFirst) { mult = Math.max(mult, RP.shadowstrike.mult); crit = true; unblockable = true; firedA = ar }
      break
    case 'challenge': mult *= RP.challenge.mult; firedA = ar; break
    default: break
  }
  if (c.ownGuardRune === 'oath') mult *= RP.oath.strikeBonus
  if (c.attackerFrozen) mult *= RP.frost.strikeMult
  if (c.omen) { mult = Math.max(mult, cfg.HEAD_MULT); crit = true }
  const rawMult = mult

  const base = { rawMult, opens: 0, halved: false }
  const blocked = !c.omen && !unblockable && guardActive && gZone === zone
  if (blocked) {
    if (ar === 'dagger') {
      // The pierce goes through the block, not through the armour runes:
      // Mail/Barrier/Stone/Unbreakable reduce what the holder takes on an
      // open face, so they must reduce the pierce too. Returning before that
      // block made a blocked Dagger (×0.8) hit harder than an unblocked one
      // into Stone (×0.6) — blocking was the wrong call (2026-10-16 audit).
      let pierce = mult * RP.dagger.pierce
      let armourRune: string | null = null
      if (gr === 'mail') { pierce *= RP.mail.take; armourRune = gr }
      if (gr === 'barrier') { pierce *= RP.barrier.take; armourRune = gr }
      if (gr === 'stone') { pierce *= RP.stone.take; armourRune = gr }
      if (gr === 'unbreakable') { pierce *= RP.unbreakable.take; armourRune = gr }
      return { ...base, out: 'pierce', mult: pierce, missChance: 0, firedA: ar, firedD: armourRune }
    }
    return { ...base, out: 'blocked', mult: 0, missChance: 0, firedA, firedD: gr }
  }

  let missChance = 0
  let halved = false
  if (gr && !c.omen) {
    if (gr === 'smoke') { missChance = RP.smoke.missChance; firedD = gr }
    if (gr === 'vanish') { missChance = RP.vanish.missChance; firedD = gr }
    const otherZone = gr === 'wall' ? RP.wall.otherZone : gr === 'oath' ? RP.oath.otherZone : gr === 'bastion' ? RP.bastion.otherZone : 1
    if (otherZone < 1 && !(gr === 'wall' && ignoresWall)) { mult *= otherZone; halved = true; firedD = gr }
  }
  if (gr === 'mail') { mult *= RP.mail.take; firedD = gr }
  if (gr === 'barrier') { mult *= RP.barrier.take; firedD = gr }
  if (gr === 'stone') { mult *= RP.stone.take; firedD = gr }
  if (gr === 'unbreakable') { mult *= RP.unbreakable.take; firedD = gr }
  if (ar === 'frenzy') { mult *= 1 + RP.frenzy.extra; firedA = ar }

  return { out: crit ? 'crit' : 'hit', mult, rawMult, opens, missChance, halved, firedA, firedD }
}

const other = (side: SideId): SideId => (side === 'p' ? 'o' : 'p')

/**
 * Who strikes first this round. The quicker side (higher AGI; the player on a
 * tie) opens on odd rounds and the other side on even ones. Before 2026-12-20
 * the quicker side struck first every round, which paid AGI a fourth time
 * (damage, dodge, crit, initiative): rogue beat warrior 74% at L40 on the dice
 * engine. See docs: CLASS_BALANCE_DICE_2026-12-20.
 */
export function playerStrikesFirst(s: DiceState): boolean {
  // Silent Snow opens the fight; two of them cancel out.
  if (s.round === 1) {
    const [p, o] = [setFx(s.p, 'silent_snow') > 0, setFx(s.o, 'silent_snow') > 0]
    if (p !== o) return p
  }
  const pQuicker = s.p.agi >= s.o.agi
  return s.round % 2 === 1 ? pQuicker : !pQuicker
}

export function isOmen(s: DiceState): boolean {
  const z = [s.roll.p.a, s.roll.p.d, s.roll.o.a, s.roll.o.d].map(zoneOf)
  return z.every((x) => x === z[0])
}

/** The rune on the guard face showing now; silent under the foe's Forgotten Name. */
function guardRune(s: DiceState, side: SideId): string | null {
  const every = setFx(s[other(side)], 'forgotten_name')
  if (every > 0 && s.round % every === 0) return null
  return runeSlug(s[side].grd[s.roll[side].d])
}

/** Every set and weapon multiplier known before the strike lands (preview and resolve). */
function setStrike(s: DiceState, from: SideId, atkFace: number): { mult: number; fired: string[] } {
  const me = s[from]
  const foe = s[other(from)]
  let mult = (me.set?.strike ?? 1) * (foe.set?.take ?? 1)
  const fired: string[] = []
  const add = (key: BroodEffect, by: number) => { mult *= 1 + by; fired.push(broodSet(key).name) }
  const scars = setFx(me, 'seven_scars')
  if (scars > 0 && me.setState?.scarred) add('seven_scars', scars)
  const snow = setFx(me, 'silent_snow')
  if (snow > 0 && !me.setState?.opened) add('silent_snow', snow)
  const sun = setFx(me, 'black_sun') * (1 - me.hp / me.maxHp)
  if (sun > 0) { mult *= 1 + sun; if (sun >= 0.05) fired.push(broodSet('black_sun').name) }
  if (me.setState?.chilled) mult *= 1 - me.setState.chilled
  const keen = traitFx(me, 'keen')
  if (keen > 0 && zoneOf(atkFace) === 'head') { mult *= 1 + keen; fired.push(TRAITS.keen.name) }
  if (from === 'o' && s.drink?.scarTakes !== undefined && s.drink.scar === zoneOf(atkFace)) { mult *= s.drink.scarTakes; fired.push(REMEMBERED) }
  // Armour and jewels are always on, so they shape the number and stay out of the log.
  const zone = zoneOf(atkFace)
  mult *= (1 + gearFx(me, ZONE_EDGE[zone])) * (1 - gearFx(foe, ZONE_ARMOUR[zone]))
  return { mult, fired }
}

function ctxFor(s: DiceState, from: SideId, atkFace: number, omen: boolean): StrikeCtx {
  const me = s[from]
  const foe = s[other(from)]
  const grdFace = s.roll[other(from)].d
  return {
    atkFace,
    atkRune: runeSlug(me.atk[atkFace]),
    grdFace,
    grdRune: guardRune(s, other(from)),
    ownGuardRune: guardRune(s, from),
    defOpened: foe.opened > 0,
    omen,
    attackerFirst: (from === 'p') === playerStrikesFirst(s),
    attackerFrozen: me.frozen,
    defHpPct: foe.hp / foe.maxHp,
    defPoisoned: foe.dots.some((d) => d.kind === 'poison'),
  }
}

/** Late-fight fatigue: every strike hits harder after FATIGUE_START_ROUND. */
function fatigueMult(s: DiceState): number {
  return 1 + Math.max(0, s.round - s.cfg.FATIGUE_START_ROUND) * s.cfg.FATIGUE_PER_ROUND
}

/** Beast's price: a side whose attack die shows Beast takes more from every strike. */
function beastVuln(s: DiceState, side: SideId): number {
  return runeSlug(s[side].atk[s.roll[side].a]) === 'beast' ? RP.beast.selfVuln : 1
}

/**
 * Deterministic preview of `from`'s main strike on the current roll (UI chips + AI).
 * `expected` is the resolve formula minus its two rolls: fatigue and Beast's
 * vulnerability are in (2026-12-18 — the die sheet shows the number), the
 * ±DAMAGE_VARIANCE roll is not, and a miss chance counts as an expectation.
 */
export function previewStrike(s: DiceState, from: SideId): StrikeCalc & { expected: number } {
  return previewFace(s, from, s.roll[from].a, 1)
}

/**
 * The enraged boss's second strike (`a2`), or null while it rolls one die.
 * Same formula at BOSS_SECOND_DIE_MULT, as in resolve (2026-12-23 — the round
 * choice modal shows both blows).
 */
export function previewSecondStrike(s: DiceState): (StrikeCalc & { expected: number }) | null {
  const face = s.roll.o.a2
  return face == null ? null : previewFace(s, 'o', face, s.cfg.BOSS_SECOND_DIE_MULT)
}

function previewFace(s: DiceState, from: SideId, atkFace: number, scale: number): StrikeCalc & { expected: number } {
  const omen = isOmen(s)
  const calc = strikeCalc(ctxFor(s, from, atkFace, omen), s.cfg)
  const stunned = s[from].stunned
  const unit = s[from].hit * s.cfg.DAMAGE_SCALE * fatigueMult(s) * scale * beastVuln(s, other(from)) * setStrike(s, from, atkFace).mult
  const landed = Math.max(0, unit * calc.mult - (s[other(from)].ward ?? 0))
  const expected = stunned ? 0 : Math.round(landed * (1 - calc.missChance))
  return { ...calc, expected }
}

const FACES = [0, 1, 2, 3, 4, 5]

/**
 * The die sheet's six-face grid (2026-12-18): `a[f]` is the player's strike if
 * their attack die showed face f, `d[f]` is the opponent's strike if the
 * player's guard die showed face f. Same math as `previewStrike` on the
 * visible roll with one face swapped (Omen re-checked), so the client never
 * re-derives the rules. The AI's hidden action is not in `s.roll`, so this
 * shows nothing the plain preview doesn't. `seat` is whose dice are "the
 * player's": the second fighter of a live duel reads the same grid from the
 * far side of the table.
 */
export function previewFaces(s: DiceState, seat: SideId = 'p') {
  const withMine = (die: 'a' | 'd', face: number): DiceState =>
    ({ ...s, roll: { ...s.roll, [seat]: { ...s.roll[seat], [die]: face } } })
  return {
    a: FACES.map((f) => previewStrike(withMine('a', f), seat)),
    d: FACES.map((f) => previewStrike(withMine('d', f), other(seat))),
    /** The boss's second strike per guard face; null without a second die. */
    d2: seat === 'o' || s.roll.o.a2 == null ? null : FACES.map((f) => previewSecondStrike(withMine('d', f))),
  }
}

// --- AI -------------------------------------------------------------------------

const mean = (xs: number[]) => xs.reduce((t, x) => t + x, 0) / xs.length

/** Greedy one-step EV (prototype `decide`). Returns null when spending isn't worth it. */
export function aiDecide(s: DiceState, side: SideId): DiceAction | null {
  const me = s[side]
  const foe = s[other(side)]
  if (me.stunned) return null
  const omen = isOmen(s)
  const held = me.frozen || (side === 'p' && bloodThrows(s))
  const outV = (face: number) => {
    const c = strikeCalc(ctxFor(s, side, face, omen), s.cfg)
    return c.mult * (1 - c.missChance)
  }
  const inV = (guardFace: number) => {
    const saved = s.roll[side].d
    s.roll[side].d = guardFace
    const c = strikeCalc(ctxFor(s, other(side), s.roll[other(side)].a, omen), s.cfg)
    s.roll[side].d = saved
    return foe.stunned ? 0 : c.mult * (1 - c.missChance)
  }
  const out0 = outV(s.roll[side].a)
  const in0 = inV(s.roll[side].d)
  const faces = [0, 1, 2, 3, 4, 5]
  let best: DiceAction | null = null
  let bestGain = 0.15
  const consider = (a: DiceAction, gain: number) => { if (gain > bestGain) { best = a; bestGain = gain } }
  if (me.focus >= s.cfg.REROLL_COST) {
    if (!held) consider({ type: 'reroll', die: 'a' }, (mean(faces.map(outV)) - out0) * me.hit / s.cfg.REROLL_COST)
    consider({ type: 'reroll', die: 'd' }, (in0 - mean(faces.map(inV))) * foe.hit / s.cfg.REROLL_COST)
  }
  if (me.focus >= s.cfg.SET_FACE_COST) {
    if (!held) {
      const bA = faces.reduce((b, f) => (outV(f) > outV(b) ? f : b), 0)
      if (bA !== s.roll[side].a) consider({ type: 'set', die: 'a', face: bA }, (outV(bA) - out0) * me.hit / s.cfg.SET_FACE_COST)
    }
    const bD = faces.reduce((b, f) => (inV(f) < inV(b) ? f : b), 0)
    if (bD !== s.roll[side].d) consider({ type: 'set', die: 'd', face: bD }, (in0 - inV(bD)) * foe.hit / s.cfg.SET_FACE_COST)
  }
  return best
}

// --- resolve ----------------------------------------------------------------------

function finish(s: DiceState, winner: SideId) {
  s.finished = true
  s.winner = winner
}

/**
 * Resolve the current round. `rng` drives the AI's reroll, misses and variance;
 * `nextRng` rolls the next round (pass separate seeded streams so a reroll in
 * this round can't shift next round's dice).
 *
 * `table.oActLanded`: the far side's change of the round is on the dice already
 * (a live duel lays both fighters' changes itself, live-duel.ts). `s.acted.o`
 * still names it, for the runes that ask what was changed.
 */
export function resolveRound(
  s: DiceState, rng: SeededRng, nextRng: SeededRng, table: { oActLanded?: boolean } = {},
): DiceEvent[] {
  if (s.finished) return []
  const ev: DiceEvent[] = []
  const hp = (): HpSnap => ({ p: s.p.hp, o: s.o.hp })
  const cfg = s.cfg

  // 0. the opponent's simultaneous action lands
  const oAct = s.acted.o
  if (oAct && !table.oActLanded && !validateAction(s, 'o', oAct)) {
    const face = applyAction(s, 'o', oAct, rng)
    ev.push({ t: 'act', side: 'o', action: oAct, face, focus: s.o.focus, hp: hp() })
  }

  // 1. damage over time from last round
  for (const id of ['p', 'o'] as SideId[]) {
    const me = s[id]
    for (const dot of me.dots) {
      me.hp = Math.max(0, me.hp - dot.dmg)
      dot.rounds -= 1
      ev.push({ t: 'dot', side: id, kind: dot.kind, dmg: dot.dmg, hp: hp() })
    }
    me.dots = me.dots.filter((d) => d.rounds > 0)
    if (me.hp <= 0) { finish(s, other(id)); return ev }
  }

  // 2. omen / stance / on_land
  const omen = isOmen(s)
  if (omen) ev.push({ t: 'omen', hp: hp() })
  const gainFocus = (id: SideId, n: number) => { s[id].focus = Math.min(cfg.FOCUS_MAX, s[id].focus + n) }
  for (const id of ['p', 'o'] as SideId[]) {
    const r = s.roll[id]
    if (!omen && zoneOf(r.a) === zoneOf(r.d)) {
      gainFocus(id, 1)
      ev.push({ t: 'stance', side: id, focus: s[id].focus, hp: hp() })
    }
    const ar = runeSlug(s[id].atk[r.a])
    const gr = guardRune(s, id)
    if (ar === 'mana') { gainFocus(id, RP.mana.focus); ev.push({ t: 'rune', side: id, die: 'a', rune: ar, fx: 'focus', value: RP.mana.focus, focus: s[id].focus, hp: hp() }) }
    if (gr === 'flow') { gainFocus(id, RP.flow.focus); ev.push({ t: 'rune', side: id, die: 'd', rune: gr, fx: 'focus', value: RP.flow.focus, focus: s[id].focus, hp: hp() }) }
    if (gr === 'time') {
      // Refunds Focus spent on the attack die only — setting the guard onto
      // Time itself must not be free.
      const refund = s.acted[id]?.die === 'a' ? s[id].spent : 0
      const n = refund + RP.time.bonus
      gainFocus(id, n)
      ev.push({ t: 'rune', side: id, die: 'd', rune: gr, fx: 'focus', value: n, focus: s[id].focus, hp: hp() })
    }
  }

  // 3. strikes by initiative (boss phase 2 adds a second, weaker strike)
  const fatigue = fatigueMult(s)
  const pFirst = playerStrikesFirst(s)
  const order: Array<{ from: SideId; die: 'a' | 'a2' }> = pFirst
    ? [{ from: 'p', die: 'a' }, { from: 'o', die: 'a' }]
    : [{ from: 'o', die: 'a' }, { from: 'p', die: 'a' }]
  if (s.roll.o.a2 != null) order.push({ from: 'o', die: 'a2' })

  for (const step of order) {
    const from = step.from
    const to = other(from)
    const A = s[from]
    const D = s[to]
    if (A.hp <= 0 || D.hp <= 0) continue
    const atkFace = step.die === 'a2' ? (s.roll[from].a2 as number) : s.roll[from].a
    const guardFace = s.roll[to].d
    const base = { from, die: step.die, zone: zoneOf(atkFace), guard: zoneOf(guardFace), halved: false, heal: 0 }

    if (A.stunned) {
      ev.push({ t: 'strike', ...base, out: 'stunned', dmg: 0, opens: false, runes: [], hp: hp() })
      continue
    }

    let c = strikeCalc(ctxFor(s, from, atkFace, omen), cfg)
    const sets = setStrike(s, from, atkFace)
    // One strike spends them, whatever becomes of it.
    if (A.setState) { A.setState.scarred = false; A.setState.chilled = 0; A.setState.opened = true }
    // Nobody: now and then a block turns out to have caught nothing.
    const slip = setFx(A, 'nobody')
    if (slip > 0 && c.out === 'blocked' && rng() < slip) {
      c = { ...c, out: 'pierce', mult: c.rawMult * NOBODY_DAMAGE }
      sets.fired.push(broodSet('nobody').name)
    }
    const runes = [c.firedA, c.firedD].filter((x): x is string => !!x)
    const missed = c.out === 'miss' || (c.missChance > 0 && rng() < c.missChance)
    if (missed) {
      if (A.setState) A.setState.lastZone = null
      ev.push({ t: 'strike', ...base, out: 'miss', dmg: 0, opens: false, runes, hp: hp() })
      const gr = guardRune(s, to)
      if (gr === 'vanish') {
        gainFocus(to, RP.vanish.focus)
        ev.push({ t: 'rune', side: to, die: 'd', rune: gr, fx: 'focus', value: RP.vanish.focus, focus: D.focus, hp: hp() })
      }
      continue
    }

    const gr = D.opened > 0 ? null : guardRune(s, to)
    const scale = step.die === 'a2' ? cfg.BOSS_SECOND_DIE_MULT : 1
    const vuln = beastVuln(s, to)
    const variance = 1 - cfg.DAMAGE_VARIANCE + rng() * cfg.DAMAGE_VARIANCE * 2
    const unit = A.hit * cfg.DAMAGE_SCALE * fatigue * scale
    const freeze = (rune: string) => {
      A.nextFrozen = true
      ev.push({ t: 'rune', side: to, die: 'd', rune, fx: 'freeze', value: 1, focus: D.focus, hp: hp() })
    }

    if (c.out === 'blocked') {
      ev.push({ t: 'strike', ...base, out: 'blocked', dmg: 0, opens: false, runes, hp: hp() })
      // on_block — the defender's guard rune answers
      const onBlockFocus = (rune: string, n: number) => {
        gainFocus(to, n)
        ev.push({ t: 'rune', side: to, die: 'd', rune, fx: 'focus', value: n, focus: D.focus, hp: hp() })
      }
      const heal = (rune: string, pct: number) => {
        const h = Math.max(1, Math.round(D.maxHp * pct))
        D.hp = Math.min(D.maxHp, D.hp + h)
        ev.push({ t: 'rune', side: to, die: 'd', rune, fx: 'heal', value: h, focus: D.focus, hp: hp() })
      }
      const hurtAttacker = (rune: string, fx: RuneFx, dmg: number) => {
        const d = Math.max(1, Math.round(dmg))
        A.hp = Math.max(0, A.hp - d)
        ev.push({ t: 'rune', side: to, die: 'd', rune, fx, value: d, focus: D.focus, hp: hp() })
      }
      if (A.setState) A.setState.lastZone = null
      const palisade = setFx(D, 'living_palisade')
      if (palisade > 0) heal(broodSet('living_palisade').name, palisade)
      const mend = gearFx(D, 'belt')
      if (mend > 0 && D.hp < D.maxHp) heal('Belt', mend)
      const chill = setFx(D, 'permafrost')
      if (chill > 0) memo(A).chilled = chill
      if (gr === 'frost') freeze(gr)
      switch (gr) {
        case 'endurance': heal(gr, RP.endurance.healPct); break
        case 'fortify': heal(gr, RP.fortify.healPct); break
        case 'bulwark': heal(gr, RP.bulwark.healPct); onBlockFocus(gr, RP.bulwark.focus); break
        case 'evasion': onBlockFocus(gr, RP.evasion.focus); break
        case 'riposte': hurtAttacker(gr, 'counter', D.hit * cfg.DAMAGE_SCALE * fatigue * RP.riposte.counter); break
        case 'mirror': hurtAttacker(gr, 'reflect', unit * c.rawMult * RP.mirror.reflect); break
        case 'bastion': hurtAttacker(gr, 'reflect', unit * c.rawMult * RP.bastion.reflect); break
        default: break
      }
      const back = gearFx(D, 'accessory')
      if (back > 0 && A.hp > 0) hurtAttacker('Shield', 'reflect', unit * c.rawMult * sets.mult * back)
      if (A.hp <= 0) { finish(s, to); break }
      // Crush: the block holds, its answer lands, and some of the blow comes through.
      const crush = traitFx(A, 'crush')
      if (crush > 0) {
        const d = Math.max(1, Math.round(unit * c.rawMult * vuln * sets.mult * crush))
        D.hp = Math.max(0, D.hp - d)
        ev.push({ t: 'rune', side: from, die: 'a', rune: TRAITS.crush.name, fx: 'counter', value: d, focus: A.focus, hp: hp() })
        if (D.hp <= 0) { finish(s, from); break }
      }
      continue
    }

    // a hit (or a Dagger pierce)
    let dmg = Math.max(1, Math.round(unit * c.mult * vuln * variance * sets.mult))
    if (gr === 'unbreakable' && D.hp < D.maxHp * RP.unbreakable.hpBelow) {
      const cap = Math.max(1, Math.round(D.maxHp * RP.unbreakable.capPct))
      if (dmg > cap) { dmg = cap; runes.push('unbreakable') }
    }
    runes.push(...sets.fired)
    // Arcane Ward: the shield takes the strike before the body does. A strike it
    // swallows whole is a block to everyone: no wound, no sweep, nothing set off.
    if (D.ward && dmg > 0) {
      const soaked = Math.min(D.ward, dmg)
      D.ward -= soaked
      dmg -= soaked
      runes.push(WARD_NAME)
      if (dmg === 0) {
        if (A.setState) A.setState.lastZone = null
        ev.push({ t: 'strike', ...base, out: 'blocked', dmg: 0, opens: false, runes, hp: hp() })
        continue
      }
    }
    // Last Wall: once a fight a killing strike may not kill.
    const wall = setFx(D, 'last_wall')
    if (dmg >= D.hp && D.hp > 1 && wall > 0 && !D.setState?.stood && rng() < wall) {
      memo(D).stood = true
      dmg = D.hp - 1
      runes.push(broodSet('last_wall').name)
    }
    const charm = gearFx(D, 'amulet')
    if (dmg >= D.hp && D.hp > 1 && charm > 0 && !D.setState?.saved) {
      memo(D).saved = true
      if (rng() < charm) { dmg = D.hp - 1; runes.push('Amulet') }
    }
    D.hp = Math.max(0, D.hp - dmg)
    if (to === 'p' && dmg > 0 && s.drink?.scarTakes !== undefined) s.drink.scar ??= zoneOf(atkFace)
    if (setFx(D, 'seven_scars') > 0) memo(D).scarred = true
    let healed = 0
    const steal = A.lifesteal + (setFx(A, 'skargaths_hide') + traitFx(A, 'leech') + gearFx(A, 'necklace')) * 100
    if (steal > 0) {
      healed = Math.floor((dmg * steal) / 100)
      if (healed > 0) A.hp = Math.min(A.maxHp, A.hp + healed)
    }
    // Frozen Wrath: the second hit in a row in one place cracks the guard.
    let openRounds = c.opens
    const wrath = setFx(A, 'frozen_wrath')
    if (wrath > 0) {
      if (memo(A).lastZone === zoneOf(atkFace)) {
        openRounds = Math.max(openRounds, wrath)
        runes.push(broodSet('frozen_wrath').name)
        memo(A).lastZone = null
      } else memo(A).lastZone = zoneOf(atkFace)
    }
    const numb = traitFx(A, 'chill')
    if (numb > 0) { memo(D).chilled = Math.max(memo(D).chilled ?? 0, numb); runes.push(TRAITS.chill.name) }
    const opens = openRounds > 0 && D.hp > 0
    if (opens) D.nextOpened = Math.max(D.nextOpened, openRounds)
    ev.push({ t: 'strike', ...base, out: c.out, dmg, opens, halved: c.halved, runes, heal: healed, hp: hp() })
    if (D.hp <= 0) { finish(s, from); break }

    // on_take — Frost, Bastion, Thorns
    if (gr === 'frost') freeze(gr)
    if (gr === 'bastion') {
      const back = Math.max(1, Math.round(unit * c.rawMult * RP.bastion.reflect))
      A.hp = Math.max(0, A.hp - back)
      ev.push({ t: 'rune', side: to, die: 'd', rune: gr, fx: 'reflect', value: back, focus: D.focus, hp: hp() })
      if (A.hp <= 0) { finish(s, to); break }
    }
    if (gr === 'thorns') {
      const back = Math.max(1, Math.round(dmg * RP.thorns.reflect))
      A.hp = Math.max(0, A.hp - back)
      ev.push({ t: 'rune', side: to, die: 'd', rune: gr, fx: 'reflect', value: back, focus: D.focus, hp: hp() })
      if (A.hp <= 0) { finish(s, to); break }
    }

    // on_hit — the attacker's rune
    const ar = runeSlug(A.atk[atkFace])
    const dot = (rune: 'bloodletting' | 'venom' | 'flame', kind: Dot['kind']) => {
      const p = RP[rune]
      const tick = Math.max(1, Math.round(dmg * p.pct))
      D.dots.push({ kind, dmg: tick, rounds: p.rounds })
      ev.push({ t: 'rune', side: from, die: 'a', rune, fx: kind, value: tick, focus: A.focus, hp: hp() })
    }
    // Spore Whisper and Rotshade: the wound keeps eating.
    const rot = (key: 'spore_whisper' | 'rotshade', zone: Zone, kind: Dot['kind']) => {
      const power = setFx(A, key)
      if (power <= 0 || zoneOf(atkFace) !== zone || dmg <= 0) return
      const tick = Math.max(1, Math.round(dmg * power))
      D.dots.push({ kind, dmg: tick, rounds: ROT_ROUNDS })
      ev.push({ t: 'rune', side: from, die: 'a', rune: broodSet(key).name, fx: kind, value: tick, focus: A.focus, hp: hp() })
    }
    rot('spore_whisper', 'head', 'poison')
    rot('rotshade', 'legs', 'poison')
    // The weapon's own trait.
    const wound = (key: 'poison' | 'bleed' | 'burn') => {
      const power = traitFx(A, key)
      if (power <= 0 || (key === 'burn' && zoneOf(atkFace) !== 'head')) return
      const tick = Math.max(1, Math.round(dmg * power))
      D.dots.push({ kind: key, dmg: tick, rounds: TRAIT_ROUNDS[key] })
      ev.push({ t: 'rune', side: from, die: 'a', rune: TRAITS[key].name, fx: key, value: tick, focus: A.focus, hp: hp() })
    }
    wound('poison')
    wound('bleed')
    wound('burn')
    const clear = traitFx(A, 'focus')
    if (clear > 0 && rng() < clear) {
      gainFocus(from, 1)
      ev.push({ t: 'rune', side: from, die: 'a', rune: TRAITS.focus.name, fx: 'focus', value: 1, focus: A.focus, hp: hp() })
    }
    switch (ar) {
      case 'wrath':
        gainFocus(from, RP.wrath.focus)
        ev.push({ t: 'rune', side: from, die: 'a', rune: ar, fx: 'focus', value: RP.wrath.focus, focus: A.focus, hp: hp() })
        break
      case 'bloodletting': dot('bloodletting', 'bleed'); break
      case 'venom': dot('venom', 'poison'); break
      case 'flame': dot('flame', 'burn'); break
      case 'challenge':
        D.nextTaunt = zoneOf(s.roll[from].d)
        ev.push({ t: 'rune', side: from, die: 'a', rune: ar, fx: 'taunt', value: 1, focus: A.focus, hp: hp() })
        break
      case 'earthshatter':
        if (rng() >= RP.earthshatter.stunChance) break
        D.nextStunned = true
        ev.push({ t: 'rune', side: from, die: 'a', rune: ar, fx: 'stun', value: 1, focus: A.focus, hp: hp() })
        break
      default: break
    }
  }

  // 4. end of round: statuses roll forward, Focus ticks, next dice
  for (const id of ['p', 'o'] as SideId[]) {
    const me = s[id]
    me.opened = Math.max(me.opened - 1, me.nextOpened)
    me.nextOpened = 0
    me.stunned = me.nextStunned
    me.nextStunned = false
    me.frozen = me.nextFrozen
    me.nextFrozen = false
  }
  if (!s.finished) {
    gainFocus('p', cfg.FOCUS_PER_ROUND)
    gainFocus('o', cfg.FOCUS_PER_ROUND)
    for (const id of ['p', 'o'] as SideId[]) {
      const relic = gearFx(s[id], 'relic')
      if (relic > 0 && rng() < relic) gainFocus(id, 1)
    }
    s.round += 1
    if (s.round > cfg.MAX_ROUNDS) {
      finish(s, s.p.hp / s.p.maxHp >= s.o.hp / s.o.maxHp ? 'p' : 'o')
    } else {
      rollRound(s, nextRng)
    }
  }
  return ev
}

// --- client view ----------------------------------------------------------------

/**
 * What the client may see: everything except the AI's hidden pending action.
 *
 * `seat` is who is looking. The fight is stored once, with the one who opened
 * it as `p`; the second fighter of a live duel (live-duel.ts) gets the same
 * table turned round, so in every answer `p` is the reader and `o` his rival.
 */
export function publicView(s: DiceState, seat: SideId = 'p') {
  const rival = other(seat)
  const side = (x: DiceSide) => ({
    id: x.id,
    hp: x.hp,
    max_hp: x.maxHp,
    focus: x.focus,
    atk: x.atk,
    grd: x.grd,
    opened: x.opened > 0,
    stunned: x.stunned,
    frozen: x.frozen,
    dots: x.dots.map((d) => ({ kind: d.kind, dmg: d.dmg, rounds: d.rounds })),
    boss: x.boss,
    ward: x.ward ?? 0,
    trait: x.trait ? { key: x.trait.key, name: TRAITS[x.trait.key].name } : null,
    set: x.set?.effect ? { key: x.set.effect, name: broodSet(x.set.effect).name } : null,
  })
  const pPrev = s.finished ? null : previewStrike(s, seat)
  const oPrev = s.finished ? null : previewStrike(s, rival)
  const chip = (c: ReturnType<typeof previewStrike> | null) =>
    c ? { out: c.out, expected: c.expected, miss_chance: c.missChance, opens: c.opens > 0, halved: c.halved } : null
  const faces = s.finished ? null : previewFaces(s, seat)
  const winner: SideId | null = s.winner === null ? null : s.winner === seat ? 'p' : 'o'
  return {
    round: s.round,
    max_rounds: s.cfg.MAX_ROUNDS,
    finished: s.finished,
    winner,
    player_first: playerStrikesFirst(s) === (seat === 'p'),
    omen: !s.finished && isOmen(s),
    roll: {
      p: { a: s.roll[seat].a, d: s.roll[seat].d },
      // Only a boss rolls a second die, and a boss never sits at `p`.
      o: { a: s.roll[rival].a, d: s.roll[rival].d, a2: seat === 'p' ? s.roll.o.a2 ?? null : null },
    },
    // The far seat's own change of the round is kept by the live duel, not here.
    acted: seat === 'p' ? s.acted.p : null,
    boss_next: s.bossNext,
    courage: s.courage ?? null,
    // Rounds left in which the blood throws; where the foe's blows are remembered.
    drink: s.drink ? { id: s.drink.id, blood_throws: bloodThrows(s), head_rounds: s.drink.headRounds ?? 0, scar: s.drink.scar ?? null } : null,
    focus_potion: s.focusPotion ? { price: s.focusPotion.price, used: s.focusPotion.used } : null,
    p: side(s[seat]),
    o: side(s[rival]),
    // o2: the enraged boss's second strike (null while it has one die).
    preview: { p: chip(pPrev), o: chip(oPrev), o2: chip(s.finished || seat === 'o' ? null : previewSecondStrike(s)) },
    // The round choice modal: what each face of the player's attack / guard die would do.
    face_preview: faces ? { a: faces.a.map(chip), d: faces.d.map(chip), d2: faces.d2?.map(chip) ?? null } : null,
    rules: {
      reroll_cost: s.cfg.REROLL_COST,
      set_face_cost: s.cfg.SET_FACE_COST,
      focus_max: s.cfg.FOCUS_MAX,
      window_ms: s.cfg.WINDOW_MS,
      // /pvp/dice/resolve takes the round's action with it (one trip, not two).
      act_with_resolve: true,
      // /pvp/dice/skip: gems for the rest of the fight at once; null = not offered here.
      skip_gems: s.skip && !s.live && !s.finished ? s.skip.gems : null,
      // How often AUTO won this fight from its first throw, 0–100: the buyer is told before he pays.
      skip_chance: s.skip && !s.live && !s.finished ? s.skip.chance ?? null : null,
      // HP fraction at which a boss starts rolling a second attack die — the
      // client marks it on the boss HP bar (display only).
      boss_phase2_hp: s.cfg.BOSS_PHASE2_HP,
    },
  }
}
