// =============================================================================
// skargath/rules.ts — the raid on the Fate Dragon: a table of four
// =============================================================================
//
// Art, 2026-12-26: "in turn everybody throws the dice and strikes, then the
// dragon strikes". Four seats, one of each class. A circle: Skargath covers a
// place and shows how he will answer; the Warlock, the Guardian, the Warrior
// and the Assassin throw and strike in that order; he answers.
//
// The numbers of a seat are the seat's, not the hero's: the fight is the same
// for everybody who opened the door.
//
// The app's page draws the same fight from the same dice
// (Hexbound/Hexbound/Resources/SkargathRaid/js/rules.js). The two files must
// say the same: tests/lib/skargath-rules.test.ts plays hundreds of fights
// through both.
//
// Pure: no imports, and every die comes from `rnd`.

export type Seat = 'mage' | 'tank' | 'warrior' | 'rogue'
export type Zone = 'head' | 'chest' | 'legs'
export type Die = 'a' | 'g'
type Cover = Zone | 'maw'
type BoneFace = Zone | 'hand'

export const ORDER: readonly Seat[] = ['mage', 'tank', 'warrior', 'rogue']
const ZONES: readonly Zone[] = ['head', 'chest', 'legs']
export const FACE: readonly Zone[] = ['head', 'head', 'chest', 'chest', 'legs', 'legs']
const MAWFACE: readonly Cover[] = ['maw', 'maw', 'head', 'chest', 'legs', 'legs']
export const BONEFACE: readonly BoneFace[] = ['hand', 'hand', 'head', 'chest', 'chest', 'legs']
const MULT: Record<Zone, number> = { head: 1.6, chest: 1, legs: 0.9 }

export const SEATS: Record<Seat, { hp: number; ward: number; hit: number }> = {
  mage: { hp: 120, ward: 40, hit: 36 },
  tank: { hp: 210, ward: 0, hit: 26 },
  warrior: { hp: 160, ward: 0, hit: 40 },
  rogue: { hp: 130, ward: 0, hit: 32 },
}

export const RAID = {
  HP: 2300,
  /** Wrath falls on all four, Hunger on one. */
  BREATH: 28, BITE: 50, SECOND: 0.6,
  /** Health at which he opens the second eyes, and the Maw. */
  P2: 0.6, P3: 0.25,
  /** From this circle on he hits harder every circle; after the last he is fed. */
  HUNGER_FROM: 8, HUNGER_STEP: 0.15, LAST: 14,
  FOCUS0: 2, FOCUS_MAX: 5, REROLL: 2, SET: 4,
  CHAIN: 0.2, READ: 1.5, BURN: 0.5, AMBUSH: 1.6,
  /** Hexar's Bone: strikes that charge it, its force, what the Hand tears off. */
  BONE_NEED: 8, BONE_MULT: 2.5, TEAR: 0.12,
} as const

/** The set piece a torn place becomes. */
export type TornPiece = 'helmet' | 'chest' | 'boots'
const PIECE: Record<Zone, TornPiece> = { head: 'helmet', chest: 'chest', legs: 'boots' }

export interface Roll { a: number; g: number; bone: boolean }
export interface SeatState {
  hp: number; max: number; ward: number; focus: number
  down: boolean; guard: Zone | null
  /** Swept off his feet: the guard die is silent this circle. */
  off: boolean
  /** He has spent his one reroll or turn of this circle. */
  acted: boolean
  roll: Roll | null
}
export interface Omen { type: 'breath' | 'bite'; zone: Zone; share: number }
export type Over = 'win' | 'lose' | 'fed'
export interface RaidState {
  circle: number; phase: 1 | 2 | 3
  d: { hp: number; max: number; cover: Cover | null; broken: boolean; open: boolean; maw: boolean; held: boolean; omen: Omen[] }
  heroes: Record<Seat, SeatState>
  chain: number; read: Zone | null; bone: number
  tears: TornPiece[]
  over: Over | null
  /** Whose throw it is (index in ORDER), -1 between circles. */
  turn: number
}
export type Rnd = () => number

export function newRaid(): RaidState {
  const seat = (k: Seat): SeatState => ({
    hp: SEATS[k].hp, max: SEATS[k].hp, ward: SEATS[k].ward, focus: RAID.FOCUS0,
    down: false, guard: null, off: false, acted: false, roll: null,
  })
  return {
    circle: 0, phase: 1,
    d: { hp: RAID.HP, max: RAID.HP, cover: null, broken: false, open: false, maw: false, held: false, omen: [] },
    heroes: { mage: seat('mage'), tank: seat('tank'), warrior: seat('warrior'), rogue: seat('rogue') },
    chain: 0, read: null, bone: 0, tears: [], over: null, turn: -1,
  }
}

const alive = (s: RaidState) => ORDER.filter((k) => !s.heroes[k].down)
const d6 = (rnd: Rnd) => Math.min(5, Math.floor(rnd() * 6))
const phaseOf = (s: RaidState): 1 | 2 | 3 => (s.d.hp <= s.d.max * RAID.P3 ? 3 : s.d.hp <= s.d.max * RAID.P2 ? 2 : 1)
const hunger = (s: RaidState) => 1 + Math.max(0, s.circle - RAID.HUNGER_FROM + 1) * RAID.HUNGER_STEP
export const boneReady = (s: RaidState) => s.bone >= RAID.BONE_NEED || (s.phase === 3 && s.d.hp <= 1)

/** He stirs: what he covers and how he will answer. */
export function beginCircle(s: RaidState, rnd: Rnd): void {
  s.circle++
  s.phase = phaseOf(s)
  s.chain = 0
  s.read = null
  Object.assign(s.d, { broken: false, open: false, maw: false, held: false })
  s.d.cover = s.phase === 3 ? MAWFACE[d6(rnd)] : FACE[d6(rnd)]
  const first = s.phase === 1 && s.circle % 2 === 0 ? 'bite' : 'breath'
  s.d.omen = [{ type: first, zone: FACE[d6(rnd)], share: 1 }]
  if (s.phase >= 2) s.d.omen.push({ type: 'bite', zone: FACE[d6(rnd)], share: RAID.SECOND })
  for (const k of ORDER) Object.assign(s.heroes[k], { guard: null, acted: false, roll: null })
}

export function throwDice(s: RaidState, k: Seat, bone: boolean, rnd: Rnd): void {
  const a = d6(rnd)
  s.heroes[k].roll = { a, g: d6(rnd), bone }
}
const strikeFace = (r: Roll): BoneFace => (r.bone ? BONEFACE[r.a] : FACE[r.a])
const canAct = (s: RaidState, k: Seat, cost: number) => !s.heroes[k].acted && s.heroes[k].focus >= cost

export function reroll(s: RaidState, k: Seat, die: Die, rnd: Rnd): boolean {
  const h = s.heroes[k]
  if (!h.roll || !canAct(s, k, RAID.REROLL)) return false
  h.focus -= RAID.REROLL
  h.acted = true
  h.roll[die] = d6(rnd)
  return true
}

export function setFace(s: RaidState, k: Seat, die: Die, face: number): boolean {
  const h = s.heroes[k]
  if (!h.roll || !Number.isInteger(face) || face < 0 || face > 5 || !canAct(s, k, RAID.SET)) return false
  h.focus -= RAID.SET
  h.acted = true
  h.roll[die] = face
  return true
}

/** Would he catch this strike, as things stand? */
function caught(s: RaidState, k: Seat, zone: Zone): boolean {
  if (k === 'rogue') return false
  if (s.d.cover === 'maw') return !s.d.maw
  return zone === s.d.cover && !s.d.broken && !s.d.open
}

/** While he is not held by the Hand nothing takes his last health point. */
function hurt(s: RaidState, damage: number, canKill: boolean): void {
  let v = Math.round(damage)
  if (s.d.hp - v <= 0 && !canKill) v = s.d.hp - 1
  s.d.hp = Math.max(0, s.d.hp - v)
}

/** The throw lands on him. */
export function resolveStrike(s: RaidState, k: Seat, rnd: Rnd): void {
  const h = s.heroes[k], d = s.d, r = h.roll as Roll, hit = SEATS[k].hit
  h.guard = h.off ? null : FACE[r.g]
  const face = strikeFace(r), chain = 1 + RAID.CHAIN * s.chain
  if (face === 'hand') {
    s.bone = 0
    d.held = true
    d.maw = true
    d.broken = true
    const zone = d.cover === 'maw' ? 'head' : ZONES[Math.min(2, Math.floor(rnd() * 3))]
    hurt(s, d.max * RAID.TEAR * chain, true)
    s.tears.push(PIECE[zone])
    s.chain++
    d.open = false
    if (d.hp <= 0) s.over = 'win'
    return
  }
  if (r.bone) {
    s.bone = 0
    hurt(s, hit * RAID.BONE_MULT * MULT[face] * chain * (s.read === face ? RAID.READ : 1), d.held)
    s.chain++
    d.open = face === 'legs'
    // The Hand may already hold him: then the Bone can be the last strike too.
    if (d.hp <= 0) s.over = 'win'
    return
  }
  let mult = MULT[face]
  const missed = () => {
    s.chain = 0
    d.open = false
  }
  if (d.cover === 'maw' && !d.maw && k !== 'rogue') return missed()
  if (d.cover !== 'maw' && face === d.cover && !d.broken && !d.open) {
    if (k === 'rogue') mult = RAID.AMBUSH
    else if (k === 'warrior') {
      mult *= RAID.BURN
      d.broken = true
    } else return missed()
  }
  if (d.maw && mult < MULT.head) mult = MULT.head
  if (s.read === face) mult *= RAID.READ
  hurt(s, hit * mult * chain, d.held)
  s.chain++
  s.bone = Math.min(RAID.BONE_NEED, s.bone + 1)
  d.open = face === 'legs'
  if (k === 'mage') s.read = face
  if (d.hp <= 0) s.over = 'win'
}

/** He answers, and the circle ends. */
export function dragonAnswer(s: RaidState): void {
  if (s.over) return
  const swept = new Set<Seat>()
  const wound = (k: Seat, damage: number, zone: Zone) => {
    const h = s.heroes[k]
    if (h.guard === zone) return
    let v = Math.round(damage)
    const ward = Math.min(h.ward, v)
    h.ward -= ward
    v -= ward
    h.hp = Math.max(0, h.hp - v)
    if (zone === 'legs') swept.add(k)
    if (h.hp <= 0) h.down = true
  }
  if (!s.d.held) {
    const force = hunger(s)
    for (const o of s.d.omen) {
      const live = alive(s)
      if (!live.length) break
      const tank = s.heroes.tank
      if (o.type === 'breath') {
        // The Guardian who guards the right place catches it for all four.
        if (!tank.down && tank.guard === o.zone) continue
        for (const k of live) wound(k, RAID.BREATH * MULT[o.zone] * force * o.share, o.zone)
      } else {
        const target: Seat = !tank.down ? 'tank'
          : live.filter((k) => k !== 'rogue').sort((a, b) => s.heroes[b].hp - s.heroes[a].hp)[0] ?? 'rogue'
        wound(target, RAID.BITE * MULT[o.zone] * force * o.share, o.zone)
      }
    }
  }
  for (const k of ORDER) {
    const h = s.heroes[k]
    h.off = swept.has(k)
    if (!h.down) h.focus = Math.min(RAID.FOCUS_MAX, h.focus + 1)
  }
  if (!alive(s).length) s.over = 'lose'
  else if (s.circle >= RAID.LAST) s.over = 'fed'
}

/** What a shade does with its dice. */
export function shadeActs(s: RaidState, k: Seat, rnd: Rnd): void {
  const h = s.heroes[k], r = h.roll as Roll, d = s.d
  if (r.bone) {
    if (strikeFace(r) === 'hand' || setFace(s, k, 'a', 0)) return
    if (s.phase === 3) reroll(s, k, 'a', rnd)
    return
  }
  const wasted = caught(s, k, FACE[r.a])
  const breath = d.omen.find((o) => o.type === 'breath'), bite = d.omen.find((o) => o.type === 'bite')
  const mine = k === 'tank' ? breath ?? bite : breath
  const open = !!mine && !h.off && FACE[r.g] !== mine.zone
  const saving = s.bone >= RAID.BONE_NEED - 3 || s.phase === 3
  if (k === 'tank' && mine && open) {
    if (!saving && setFace(s, k, 'g', FACE.indexOf(mine.zone))) return
    if (h.focus >= 3 && reroll(s, k, 'g', rnd)) return
  }
  if (wasted) {
    if (d.cover !== 'maw' && !(saving && h.focus === 4)) reroll(s, k, 'a', rnd)
    return
  }
  if (open && h.hp < h.max * 0.45 && !saving) reroll(s, k, 'g', rnd)
}

// --- The table, as one living player sits at it ------------------------------

export type RaidAction =
  | { type: 'throw'; bone: boolean }
  | { type: 'reroll'; die: Die }
  | { type: 'set'; die: Die; face: number }
  | { type: 'strike' }

/**
 * Plays everything that is not the player's to decide: the shades, Skargath,
 * the next circle. Stops at the player's throw, or at the end. If he is down,
 * the shades finish without him.
 */
export function playOn(s: RaidState, you: Seat, rnd: Rnd): void {
  while (!s.over) {
    if (s.turn < 0) {
      beginCircle(s, rnd)
      s.turn = 0
    }
    while (s.turn < ORDER.length && !s.over) {
      const k = ORDER[s.turn]
      if (!s.heroes[k].down) {
        if (k === you) return
        throwDice(s, k, boneReady(s), rnd)
        shadeActs(s, k, rnd)
        resolveStrike(s, k, rnd)
      }
      s.turn++
    }
    if (s.over) return
    dragonAnswer(s)
    s.turn = -1
  }
}

/** One decision of the player. False, and nothing changed, when it is not his to take now. */
export function act(s: RaidState, you: Seat, action: RaidAction, rnd: Rnd): boolean {
  if (s.over || ORDER[s.turn] !== you) return false
  const thrown = s.heroes[you].roll !== null
  switch (action.type) {
    case 'throw':
      if (thrown || (action.bone && !boneReady(s))) return false
      throwDice(s, you, action.bone, rnd)
      return true
    case 'reroll':
      return thrown && reroll(s, you, action.die, rnd)
    case 'set':
      return thrown && setFace(s, you, action.die, action.face)
    case 'strike':
      if (!thrown) return false
      resolveStrike(s, you, rnd)
      s.turn++
      playOn(s, you, rnd)
      return true
  }
}

/** Reads an action off the wire; null for anything else. */
export function parseAction(raw: unknown): RaidAction | null {
  if (!raw || typeof raw !== 'object') return null
  const a = raw as Record<string, unknown>
  const die: Die | null = a.die === 'a' || a.die === 'g' ? a.die : null
  if (a.type === 'strike') return { type: 'strike' }
  if (a.type === 'throw') return { type: 'throw', bone: a.bone === true }
  if (a.type === 'reroll' && die) return { type: 'reroll', die }
  if (a.type === 'set' && die && typeof a.face === 'number' && Number.isInteger(a.face) && a.face >= 0 && a.face <= 5) {
    return { type: 'set', die, face: a.face }
  }
  return null
}
