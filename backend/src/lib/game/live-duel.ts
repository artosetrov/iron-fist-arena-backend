// =============================================================================
// live-duel.ts — two heroes at one table, each throwing his own dice
// =============================================================================
//
// A challenge and a duel by a friend's link are fought against the rival's
// shadow: the server throws for him (dice.ts, `aiDecide`). When the rival is in
// the game at that moment, the same duel is fought live instead. Nothing else
// about it changes: its kind, its pay and its rating are the plain duel's
// (pvp-match-kind.ts, friendly-duel.ts). "Live" only says who throws for `o`.
//
// How it goes:
//   1. Presence. The app says "I am in the city" every few seconds
//      (/pvp/live/presence writes `last_active_at`). A hero is online while
//      that mark is fresh.
//   2. The table. /pvp/match/start with `live: true` opens the match as always,
//      with the one who opened it as `p`, and keeps a chair for the other one:
//      `state.live`, not joined yet. He is told on his next presence call.
//   3. The chair. He joins (/pvp/live/join) before `joinBy`, or says no, or
//      never comes: then his shadow sits down and the duel is the plain one.
//   4. A round. Each fighter may change one die (unseen by the other) and says
//      FIGHT (/pvp/live/lock). When both have, or when the round's time is up,
//      the changes land together and the blows fall. Each reads the round from
//      his own side of the table: `p` is always the reader.
//   5. Going away. A fighter who lets two rounds run out is gone. The far seat
//      is taken by his shadow and the duel goes on at once. The owner of the
//      table loses it, as anyone who leaves a duel does (pvp-forfeit.ts).
//
// There is no socket: the apps ask. Nobody writes on a mere question, so the
// state's version (`updated_at`, dice-match.ts) only moves when the table does.

import {
  aiDecide, applyAction, publicView, resolveRound, validateAction,
  type ActionError, type DiceAction, type DiceEvent, type DiceRoll, type DiceState, type HpSnap, type SideId,
} from './dice'
import { createSeededRng } from './combat'
import { deriveCombatSeed } from './combat-seed'
import { storedDiceRound, type DiceStoredRound } from './dice-record'

export {
  ONLINE_MS, PRESENCE_EVERY_MS, PRESENCE_SHUT_EVERY_MS, PRESENCE_WRITE_MS, RING_MS, challengeRings, isOnline,
} from './live-presence'

/** How long a table waits for the one called to it. */
export const JOIN_MS = 30_000
/** The first round also holds the curtain and the first throw. */
export const FIRST_ROUND_MS = 50_000
/** A round: the last one's blows, the throw, fifteen seconds to choose, and the road there and back. */
export const ROUND_MS = 45_000
/** The round after one somebody let run out: he is probably gone. */
export const SHORT_ROUND_MS = 20_000
/** Rounds in a row a fighter may let run out before he is gone. */
export const ROUNDS_TO_BE_GONE = 2
/** A live duel may take longer than one fought alone (/pvp/match/start gives those ten minutes). */
export const LIVE_MATCH_TIMEOUT_MS = 20 * 60_000

/** Why the far seat is thrown by the server: he never came, said no, or went away. */
export type LiveGone = 'absent' | 'declined' | 'left'

/** A die change made this round and not shown to the other side yet. */
export interface LiveAct {
  action: DiceAction
  /** What the die shows after it: the picked face, or what the reroll gave. */
  face: number
}

export interface LiveDuel {
  v: 1
  /** The one called to the table has sat down. */
  joined: boolean
  /** Unix ms: until then the table waits for him. */
  joinBy: number
  /** Not null: his shadow fights from here on, and the duel is the plain one. */
  shadow: LiveGone | null
  /** Unix ms: past it the round is fought with what stands. */
  deadline: number
  acts: Record<SideId, LiveAct | null>
  /** Who has said FIGHT this round. */
  locked: Record<SideId, boolean>
  /** Rounds in a row each side let run out. */
  missed: Record<SideId, number>
}

const other = (seat: SideId): SideId => (seat === 'p' ? 'o' : 'p')
const SEATS: readonly SideId[] = ['p', 'o']

/** A fixed face for `applyAction`: the die was thrown when the change was made. */
const showing = (face: number) => () => (face + 0.5) / 6

/** /pvp/match/start: the duel is opened with a chair kept for the rival. */
export function openLive(s: DiceState, now: number): void {
  // Nobody throws for him yet: he may come and throw for himself.
  s.acted.o = null
  s.live = {
    v: 1,
    joined: false,
    joinBy: now + JOIN_MS,
    shadow: null,
    deadline: now + JOIN_MS + FIRST_ROUND_MS,
    acts: { p: null, o: null },
    locked: { p: false, o: false },
    missed: { p: 0, o: 0 },
  }
}

/** The far seat is the server's from now on. A change he has paid for still lands. */
export function seatShadow(s: DiceState, why: LiveGone): void {
  const live = s.live
  if (!live || live.shadow) return
  live.shadow = why
  live.locked.o = true
}

export type JoinOutcome = 'joined' | 'already' | 'gone'

/** The one called sits down. The first round's clock starts with him. */
export function joinLive(s: DiceState, now: number): JoinOutcome {
  const live = s.live
  if (!live || live.shadow || s.finished) return 'gone'
  if (live.joined) return 'already'
  if (now > live.joinBy) {
    seatShadow(s, 'absent')
    return 'gone'
  }
  live.joined = true
  live.deadline = now + FIRST_ROUND_MS
  return 'joined'
}

/**
 * The far seat is given up: he said no to the call, the owner stopped waiting
 * for him, or he got up from the table mid-duel. A round the owner has already
 * said FIGHT to is fought at once. Null: there was nothing to give up.
 */
export function giveUpSeat(s: DiceState, why: LiveGone, now: number, matchId: string): { round: LiveRound | null } | null {
  const live = s.live
  if (!live || live.shadow || s.finished) return null
  // Only an empty chair can be refused or left waiting.
  if (why !== 'left' && live.joined) return null
  seatShadow(s, why)
  return { round: live.locked.p ? clash(s, now, matchId) : null }
}

export type LiveActError = ActionError | 'locked' | 'gone' | 'not_seated'

/** The far seat throws only once he has sat down (/pvp/live/join): a chair still kept is nobody's hand. */
const notSeated = (live: LiveDuel, seat: SideId): boolean => seat === 'o' && !live.joined

/**
 * One die change by a fighter. It is thrown here and now, with the match's own
 * seed, and kept aside: the table the other one sees does not move until the clash.
 */
export function liveAct(
  s: DiceState, seat: SideId, action: DiceAction, matchId: string,
): { ok: true; face: number } | { ok: false; error: LiveActError } {
  const live = s.live
  if (!live || s.finished) return { ok: false, error: 'finished' }
  if (seat === 'o' && live.shadow) return { ok: false, error: 'gone' }
  if (notSeated(live, seat)) return { ok: false, error: 'not_seated' }
  if (live.locked[seat]) return { ok: false, error: 'locked' }
  if (live.acts[seat]) return { ok: false, error: 'already_acted' }
  const invalid = validateAction(s, seat, action)
  if (invalid) return { ok: false, error: invalid }
  const tried: DiceState = structuredClone(s)
  const face = applyAction(tried, seat, action, createSeededRng(deriveCombatSeed(matchId, s.round, `${seat}-act`)))
  live.acts[seat] = { action, face }
  return { ok: true, face }
}

/** A change that landed with the clash, as the other side is told of it. */
export interface LandedAct extends LiveAct {
  /** The Focus its owner had left after it. */
  focus: number
}

export interface LiveRound {
  round: number
  /** What /pvp/match/complete reads, from the owner's side as always. */
  stored: DiceStoredRound
}

/** What a stored round keeps for the two readers (`stored.dice.live`). */
interface StoredLive {
  landed: Record<SideId, LandedAct | null>
  hp_before: HpSnap
}

/**
 * The clash: both changes land, the blows fall, the next round is rolled.
 * The same engine and the same seeds as a duel fought alone; only `o`'s change
 * comes from a hand and not from `aiDecide`.
 */
export function clash(s: DiceState, now: number, matchId: string): LiveRound {
  const live = s.live as LiveDuel
  const round = s.round
  const landed: Record<SideId, LandedAct | null> = { p: null, o: null }
  // A shadow decides on the dice as they fell, before the owner's change (as rollRound does).
  const shadowThrows = live.shadow !== null && !live.acts.o
  if (shadowThrows && s.acted.o === null) s.acted.o = aiDecide(s, 'o')

  const hpBefore: HpSnap = { p: s.p.hp, o: s.o.hp }
  for (const seat of SEATS) {
    const act = live.acts[seat]
    if (!act || validateAction(s, seat, act.action)) continue
    applyAction(s, seat, act.action, showing(act.face))
    // The engine asks what was changed (the Time rune); the change itself is on the die.
    if (seat === 'o') s.acted.o = act.action
    landed[seat] = { ...act, focus: s[seat].focus }
  }
  const before: { p: DiceRoll; o: DiceRoll } = { p: { ...s.roll.p }, o: { ...s.roll.o } }
  const ownerAction = s.acted.p
  const events = resolveRound(
    s,
    createSeededRng(deriveCombatSeed(matchId, round, 'resolve')),
    createSeededRng(deriveCombatSeed(matchId, round + 1, 'roll')),
    { oActLanded: !shadowThrows },
  )
  // The shadow's change landed inside the engine: the record wants the faces after it.
  const shadowAct = events.find((e): e is Extract<DiceEvent, { t: 'act' }> => e.t === 'act' && e.side === 'o')
  const final = { p: before.p, o: { ...before.o, ...(shadowAct ? { [shadowAct.action.die]: shadowAct.face } : {}) } }
  const kept: StoredLive = { landed, hp_before: hpBefore }
  const stored = storedDiceRound(s, round, final, ownerAction, events, { live: kept })

  live.acts = { p: null, o: null }
  live.locked = { p: false, o: live.shadow !== null }
  if (!s.finished) {
    // The engine has rolled the next round and thrown for `o`: a living rival throws for himself.
    if (!live.shadow) s.acted.o = null
    live.deadline = now + (live.missed.p > 0 || live.missed.o > 0 ? SHORT_ROUND_MS : ROUND_MS)
  }
  return { round, stored }
}

export type LockOutcome =
  | { ok: false; error: LiveActError }
  /** `round` is null while the other one has not said FIGHT. */
  | { ok: true; round: LiveRound | null }

/** FIGHT, with the round's change if it is a picked face. The round is fought when both have said it. */
export function liveLock(
  s: DiceState, seat: SideId, action: DiceAction | null, now: number, matchId: string,
): LockOutcome {
  const live = s.live
  if (!live || s.finished) return { ok: false, error: 'finished' }
  if (seat === 'o' && live.shadow) return { ok: false, error: 'gone' }
  if (notSeated(live, seat)) return { ok: false, error: 'not_seated' }
  if (action && !live.locked[seat]) {
    const acted = liveAct(s, seat, action, matchId)
    if (!acted.ok) return acted
  }
  live.locked[seat] = true
  if (!live.locked.p || !live.locked.o) return { ok: true, round: null }
  live.missed = { p: 0, o: 0 }
  return { ok: true, round: clash(s, now, matchId) }
}

export interface ClockOutcome {
  /** The state moved and has to be written. */
  changed: boolean
  /** The round the clock has just fought, if it did. */
  round: LiveRound | null
  /** The owner of the table is gone: the duel is his loss (the route settles it). */
  walkout: boolean
}

/**
 * What time has done to the table. Called before anything else by every route
 * that touches a live duel, whoever asks: there is no clock but the fighters.
 */
export function runClock(s: DiceState, now: number, matchId: string): ClockOutcome {
  const live = s.live
  const still: ClockOutcome = { changed: false, round: null, walkout: false }
  if (!live || s.finished) return still
  if (!live.joined && !live.shadow) {
    if (now <= live.joinBy) return still
    // He never came: his shadow fights, and the owner's FIGHT fights each round.
    seatShadow(s, 'absent')
    return { changed: true, round: live.locked.p ? clash(s, now, matchId) : null, walkout: false }
  }
  // With a shadow at the table nothing waits for anybody.
  if (live.shadow || now <= live.deadline) return still

  for (const seat of SEATS) live.missed[seat] = live.locked[seat] ? 0 : live.missed[seat] + 1
  if (live.missed.p >= ROUNDS_TO_BE_GONE) return { changed: true, round: null, walkout: true }
  if (live.missed.o >= ROUNDS_TO_BE_GONE) seatShadow(s, 'left')
  return { changed: true, round: clash(s, now, matchId), walkout: false }
}

// --- what each fighter reads ------------------------------------------------------

/** The table from a seat: his own change of the round is on it, the rival's is not. */
export function liveView(s: DiceState, seat: SideId) {
  const mine = s.live?.acts[seat] ?? null
  let table = s
  if (mine && !s.finished && !validateAction(s, seat, mine.action)) {
    table = structuredClone(s)
    applyAction(table, seat, mine.action, showing(mine.face))
  }
  const view = publicView(table, seat)
  // The far seat's own change is kept here, not in the engine's `acted`.
  return s.live ? { ...view, acted: mine?.action ?? null } : view
}

/** The state of the chairs and the clocks, for the reader in `seat`. */
export function liveInfo(s: DiceState, seat: SideId, now: number) {
  const live = s.live
  if (!live) return null
  const waitsForRival = seat === 'p' && !live.joined && !live.shadow
  return {
    seat,
    joined: live.joined,
    /** Why the rival's shadow fights, or null while he is here himself (or still awaited). */
    shadow: live.shadow,
    locked: live.locked[seat],
    rival_locked: live.shadow === null && live.joined && live.locked[other(seat)],
    /** Until the round is fought with what stands; null when nothing is timed. */
    round_ms: live.joined && !live.shadow && !s.finished ? Math.max(0, live.deadline - now) : null,
    /** How long the table still waits for the rival; null once that is settled. */
    join_ms: waitsForRival ? Math.max(0, live.joinBy - now) : null,
  }
}

const mirrorHp = (hp: HpSnap): HpSnap => ({ p: hp.o, o: hp.p })

/** An event read from the far seat: every `p` is an `o` there. */
function mirrored(e: DiceEvent): DiceEvent {
  const hp = mirrorHp(e.hp)
  switch (e.t) {
    case 'omen': return { ...e, hp }
    case 'strike': return { ...e, from: other(e.from), hp }
    case 'dot': return { ...e, side: other(e.side), hp }
    case 'stance': return { ...e, side: other(e.side), hp }
    case 'act': return { ...e, side: other(e.side), hp }
    case 'rune': return { ...e, side: other(e.side), hp }
  }
}

/**
 * A fought round as the reader in `seat` sees it played: first the rival's
 * change comes to light (always as `o`'s), then the engine's events in order.
 */
export function roundEvents(stored: DiceStoredRound, seat: SideId): DiceEvent[] {
  const dice = stored.dice as { events?: DiceEvent[]; live?: StoredLive } | null
  const events = dice?.events ?? []
  const theirs = dice?.live?.landed[other(seat)] ?? null
  const hpBefore = dice?.live?.hp_before ?? { p: 0, o: 0 }
  const out: DiceEvent[] = []
  if (theirs) {
    out.push({
      t: 'act', side: 'o', action: theirs.action, face: theirs.face, focus: theirs.focus,
      hp: seat === 'p' ? hpBefore : mirrorHp(hpBefore),
    })
  }
  for (const e of events) {
    // A shadow's change, told by the engine itself: only the owner is there to read it.
    if (e.t === 'act') {
      if (seat === 'p') out.push(e)
      continue
    }
    out.push(seat === 'p' ? e : mirrored(e))
  }
  return out
}

/** The record of round `round` among the match's fought rounds, if it has been fought. */
export function findRound(choices: unknown, round: number): DiceStoredRound | null {
  if (!Array.isArray(choices)) return null
  return (choices as DiceStoredRound[]).find((r) => r?.idx === round - 1) ?? null
}

/** A table that still keeps a chair for the one called to it. */
export function tableWaits(state: DiceState | null | undefined, now: number): boolean {
  const live = state?.live
  return !!live && !state?.finished && !live.joined && !live.shadow && live.joinBy > now
}
