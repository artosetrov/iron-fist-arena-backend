/**
 * Live duels (src/lib/game/live-duel.ts): two fighters throw at one table.
 * The rules are the dice engine's own; these pin what is new: the chair kept
 * for the rival, changes hidden until the clash, the clock, and the two readers.
 */
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
import {
  aiDecide, applyAction, createDiceState, publicView, resolveRound, rollRound, type DiceAction, type DiceEvent,
  type DiceState, type SideInit,
} from '@/lib/game/dice'
import { createSeededRng } from '@/lib/game/combat'
import { deriveCombatSeed } from '@/lib/game/combat-seed'
import {
  challengeRings, clash, findRound, FIRST_ROUND_MS, giveUpSeat, isOnline, JOIN_MS, joinLive, liveAct, liveInfo,
  liveLock, liveView, ONLINE_MS, openLive, READY_MS, readyLive, RING_MS, ROUND_MS, roundEvents, runClock,
  SHORT_ROUND_MS, tableWaits,
} from '@/lib/game/live-duel'

const MATCH = 'match-live-1'
const T0 = 1_800_000_000_000

const side = (id: string, extra: Partial<SideInit> = {}): SideInit => ({ id, name: id, maxHp: 900, hit: 100, agi: 30, ...extra })

/** A table opened by `p`, round 1 rolled, the chair kept for `o`. */
function table(p: Partial<SideInit> = {}, o: Partial<SideInit> = {}): DiceState {
  const s = createDiceState(side('hero', p), side('rival', o))
  rollRound(s, createSeededRng(deriveCombatSeed(MATCH, 1, 'roll')))
  openLive(s, T0, true)
  return s
}

/** The same table with the rival sat down: both stand in the hall. */
function inTheHall(p: Partial<SideInit> = {}, o: Partial<SideInit> = {}): DiceState {
  const s = table(p, o)
  expect(joinLive(s, T0 + 1_000, true)).toBe('joined')
  return s
}

/** And with both having said Ready at once: the fight is on, its first round's clock running from T0 + 1 s. */
function seated(p: Partial<SideInit> = {}, o: Partial<SideInit> = {}): DiceState {
  const s = inTheHall(p, o)
  expect(readyLive(s, 'p', T0 + 1_000)).toBe('ready')
  expect(readyLive(s, 'o', T0 + 1_000)).toBe('begun')
  return s
}

function setRoll(s: DiceState, p: [number, number], o: [number, number]) {
  s.roll = { p: { a: p[0], d: p[1] }, o: { a: o[0], d: o[1] } }
}

describe('the chair', () => {
  it('opens with nobody throwing for the rival and a time to come by', () => {
    const s = table()
    expect(s.acted.o).toBeNull()
    expect(s.live).toMatchObject({ joined: false, shadow: null, joinBy: T0 + JOIN_MS })
    expect(tableWaits(s, T0 + 1)).toBe(true)
    expect(tableWaits(s, T0 + JOIN_MS + 1)).toBe(false)
    expect(liveInfo(s, 'p', T0 + 5_000)).toMatchObject({ seat: 'p', joined: false, join_ms: JOIN_MS - 5_000, round_ms: null })
  })

  it('puts both in the hall when he sits down: no round is timed yet', () => {
    const s = table()
    expect(joinLive(s, T0 + 4_000, true)).toBe('joined')
    expect(s.live).toMatchObject({ readyBy: T0 + 4_000 + READY_MS, ready: { p: false, o: false }, ownerShadow: null })
    expect(joinLive(s, T0 + 5_000)).toBe('already')
    expect(tableWaits(s, T0 + 5_000)).toBe(false)
    for (const seat of ['p', 'o'] as const) {
      expect(liveInfo(s, seat, T0 + 5_000)).toMatchObject({
        seat, joined: true, join_ms: null, round_ms: null, ready_ms: READY_MS - 1_000, ready: false, rival_ready: false,
        shadow: null, gone: null,
      })
    }
  })

  it('is taken by his shadow when he comes too late', () => {
    const s = table()
    expect(joinLive(s, T0 + JOIN_MS + 1)).toBe('gone')
    expect(s.live?.shadow).toBe('absent')
    expect(joinLive(s, T0 + JOIN_MS + 2)).toBe('gone')
  })

  it('is taken by his shadow when the clock finds it empty', () => {
    const s = table()
    expect(runClock(s, T0 + JOIN_MS, MATCH)).toMatchObject({ changed: false })
    expect(runClock(s, T0 + JOIN_MS + 1, MATCH)).toMatchObject({ changed: true, round: null, walkout: false })
    expect(s.live?.shadow).toBe('absent')
    // With a shadow the owner's FIGHT fights the round at once.
    const fought = liveLock(s, 'p', null, T0 + JOIN_MS + 2_000, MATCH)
    expect(fought.ok && fought.round?.round).toBe(1)
    expect(s.round).toBe(2)
  })

  it('a refusal seats the shadow at once, and only before he has sat down', () => {
    const waiting = table()
    expect(giveUpSeat(waiting, 'declined', T0 + 2_000, MATCH)).toEqual({ round: null })
    expect(waiting.live?.shadow).toBe('declined')
    const fighting = seated()
    expect(giveUpSeat(fighting, 'declined', T0 + 2_000, MATCH)).toBeNull()
    expect(fighting.live?.shadow).toBeNull()
  })
})

describe('the hall', () => {
  it('begins the fight when both have said Ready, and the first round is timed from there', () => {
    const s = inTheHall()
    expect(readyLive(s, 'o', T0 + 6_000)).toBe('ready')
    expect(liveInfo(s, 'p', T0 + 6_000)).toMatchObject({ ready: false, rival_ready: true, ready_ms: READY_MS - 5_000 })
    expect(liveInfo(s, 'o', T0 + 6_000)).toMatchObject({ ready: true, rival_ready: false })
    expect(readyLive(s, 'o', T0 + 7_000)).toBe('already')
    expect(readyLive(s, 'p', T0 + 9_000)).toBe('begun')
    expect(s.live).toMatchObject({ readyBy: null, deadline: T0 + 9_000 + FIRST_ROUND_MS, shadow: null, ownerShadow: null })
    expect(liveInfo(s, 'o', T0 + 10_000)).toMatchObject({ ready_ms: null, round_ms: FIRST_ROUND_MS - 1_000, ready: false })
    // Said again once the fight is on: nothing to say.
    expect(readyLive(s, 'p', T0 + 10_000)).toBe('already')
  })

  it('has nobody throwing: a change and FIGHT are refused and leave no mark', () => {
    const s = inTheHall()
    s.p.focus = 5
    s.o.focus = 5
    const before = JSON.stringify(s)
    for (const seat of ['p', 'o'] as const) {
      expect(liveAct(s, seat, { type: 'reroll', die: 'a' }, MATCH)).toEqual({ ok: false, error: 'not_ready' })
      expect(liveLock(s, seat, null, T0 + 2_000, MATCH)).toEqual({ ok: false, error: 'not_ready' })
    }
    expect(JSON.stringify(s)).toBe(before)
    // And the clock leaves it alone while its time lasts.
    expect(runClock(s, T0 + 1_000 + READY_MS, MATCH)).toMatchObject({ changed: false })
  })

  it('is only there when both apps know of it: with an older one the fight begins as he sits down', () => {
    for (const [owner, guest] of [[false, true], [true, false], [false, false]]) {
      const s = createDiceState(side('hero'), side('rival'))
      rollRound(s, createSeededRng(deriveCombatSeed(MATCH, 1, 'roll')))
      openLive(s, T0, owner)
      expect(joinLive(s, T0 + 4_000, guest)).toBe('joined')
      expect(s.live).toMatchObject({ readyBy: null, deadline: T0 + 4_000 + FIRST_ROUND_MS })
      expect(liveInfo(s, 'o', T0 + 5_000)).toMatchObject({ ready_ms: null, round_ms: FIRST_ROUND_MS - 1_000 })
      // Nobody is asked for a word, and nobody is taken for not saying it.
      expect(readyLive(s, 'p', T0 + 5_000)).toBe('already')
      expect(runClock(s, T0 + 40_000, MATCH)).toMatchObject({ changed: false })
      expect(liveLock(s, 'o', null, T0 + 41_000, MATCH)).toEqual({ ok: true, round: null })
    }
  })

  it("takes the word of one who came ready as said: the fight waits for the owner's alone", () => {
    const s = table()
    expect(joinLive(s, T0 + 1_000, true, true)).toBe('joined')
    // The hall is there all the same, with its own time.
    expect(s.live).toMatchObject({ readyBy: T0 + 1_000 + READY_MS, ready: { p: false, o: true }, shadow: null })
    expect(liveInfo(s, 'o', T0 + 2_000)).toMatchObject({ ready: true, rival_ready: false, ready_ms: READY_MS - 1_000 })
    expect(liveInfo(s, 'p', T0 + 2_000)).toMatchObject({ ready: false, rival_ready: true })
    // His app may say it again (one that has the button): nothing to add.
    expect(readyLive(s, 'o', T0 + 3_000)).toBe('already')
    expect(readyLive(s, 'p', T0 + 9_000)).toBe('begun')
    expect(s.live).toMatchObject({ readyBy: null, deadline: T0 + 9_000 + FIRST_ROUND_MS, shadow: null, ownerShadow: null })
  })

  it('never takes one who came ready for keeping silent: an owner who does is taken instead', () => {
    const s = table()
    expect(joinLive(s, T0 + 1_000, true, true)).toBe('joined')
    const late = T0 + 1_000 + READY_MS + 1
    expect(runClock(s, late, MATCH)).toMatchObject({ changed: true, round: null, walkout: false })
    expect(s.live).toMatchObject({ shadow: null, ownerShadow: 'unready', readyBy: null, deadline: late + FIRST_ROUND_MS })
    expect(liveInfo(s, 'o', late)).toMatchObject({ gone: null, shadow: 'unready' })
  })

  it('has nobody come ready to a table without a hall: there the fight begins as he sits down, as before', () => {
    const s = createDiceState(side('hero'), side('rival'))
    rollRound(s, createSeededRng(deriveCombatSeed(MATCH, 1, 'roll')))
    openLive(s, T0, false)
    expect(joinLive(s, T0 + 4_000, true, true)).toBe('joined')
    expect(s.live).toMatchObject({ readyBy: null, ready: { p: false, o: false }, deadline: T0 + 4_000 + FIRST_ROUND_MS })
  })

  it('cannot be answered before he has sat down', () => {
    const s = table()
    expect(readyLive(s, 'p', T0 + 1_000)).toBe('early')
    expect(readyLive(s, 'o', T0 + 1_000)).toBe('early')
    // Nor is there a hall when his shadow sat down instead.
    runClock(s, T0 + JOIN_MS + 1, MATCH)
    expect(readyLive(s, 'p', T0 + JOIN_MS + 2)).toBe('already')
    expect(readyLive(s, 'o', T0 + JOIN_MS + 2)).toBe('gone')
    expect(liveInfo(s, 'p', T0 + JOIN_MS + 2)).toMatchObject({ ready_ms: null, shadow: 'absent' })
  })

  it("seats the far seat's shadow when he kept silent, and the owner fights it at once", () => {
    const s = inTheHall()
    expect(readyLive(s, 'p', T0 + 3_000)).toBe('ready')
    const tick = runClock(s, T0 + 1_000 + READY_MS + 1, MATCH)
    expect(tick).toMatchObject({ changed: true, round: null, walkout: false })
    expect(s.live).toMatchObject({ shadow: 'unready', ownerShadow: null, readyBy: null })
    expect(liveInfo(s, 'p', T0 + 40_000)).toMatchObject({ shadow: 'unready', gone: null, ready_ms: null, round_ms: null })
    expect(liveInfo(s, 'o', T0 + 40_000)).toMatchObject({ shadow: null, gone: 'unready' })
    expect(liveAct(s, 'o', { type: 'reroll', die: 'a' }, MATCH)).toEqual({ ok: false, error: 'gone' })
    expect(readyLive(s, 'o', T0 + 40_000)).toBe('gone')
    const fought = liveLock(s, 'p', null, T0 + 41_000, MATCH)
    expect(fought.ok && fought.round?.round).toBe(1)
  })

  it("seats the owner's shadow when he kept silent: the far seat's FIGHT fights each round", () => {
    const s = inTheHall()
    expect(readyLive(s, 'o', T0 + 3_000)).toBe('ready')
    const tick = runClock(s, T0 + 1_000 + READY_MS + 1, MATCH)
    expect(tick).toMatchObject({ changed: true, round: null, walkout: false })
    expect(s.live).toMatchObject({ shadow: null, ownerShadow: 'unready', readyBy: null, locked: { p: true, o: false } })
    const at = T0 + 1_000 + READY_MS + 1
    expect(liveInfo(s, 'o', at)).toMatchObject({ shadow: 'unready', gone: null, rival_locked: false, round_ms: FIRST_ROUND_MS })
    expect(liveInfo(s, 'p', at)).toMatchObject({ shadow: null, gone: 'unready' })
    // The table is no longer the owner's hand.
    expect(liveAct(s, 'p', { type: 'reroll', die: 'a' }, MATCH)).toEqual({ ok: false, error: 'gone' })
    expect(liveLock(s, 'p', null, at + 1, MATCH)).toEqual({ ok: false, error: 'gone' })
    expect(readyLive(s, 'p', at + 1)).toBe('gone')
    const fought = liveLock(s, 'o', null, at + 5_000, MATCH)
    expect(fought.ok && fought.round?.round).toBe(1)
    expect(s.round).toBe(2)
    expect(s.live?.locked).toEqual({ p: true, o: false })
  })

  it("lets the owner's shadow change a die as the far seat's shadow would, and shows it to the one who fights it", () => {
    const s = inTheHall()
    readyLive(s, 'o', T0 + 2_000)
    runClock(s, T0 + 1_000 + READY_MS + 1, MATCH)
    s.p.focus = 5
    // Dice the engine's own hand would not leave as they fell.
    let wanted: DiceAction | null = null
    for (let faces = 0; faces < 36 && !wanted; faces++) {
      setRoll(s, [faces % 6, Math.floor(faces / 6)], [5, 5])
      wanted = aiDecide(s, 'p')
    }
    expect(wanted).not.toBeNull()
    const fought = liveLock(s, 'o', null, T0 + 60_000, MATCH)
    expect(fought.ok && fought.round?.round).toBe(1)
    if (!fought.ok || !fought.round) return
    // The far seat reads the shadow's change first, as his rival's.
    const told = roundEvents(fought.round.stored, 'o')
    expect(told[0]).toMatchObject({ t: 'act', side: 'o', action: wanted })
    // The owner's own record keeps it as his round's change.
    expect(roundEvents(fought.round.stored, 'p').some((e) => e.t === 'act')).toBe(false)
    expect(fought.round.stored).toMatchObject({ idx: 0 })
  })

  it('is lost by the owner when nobody said a word: nobody is there', () => {
    const s = inTheHall()
    expect(runClock(s, T0 + 1_000 + READY_MS + 1, MATCH)).toMatchObject({ changed: true, round: null, walkout: true })
  })

  it('is over at once when the far seat gets up in it', () => {
    const s = inTheHall()
    readyLive(s, 'p', T0 + 2_000)
    expect(giveUpSeat(s, 'left', T0 + 3_000, MATCH)).toEqual({ round: null })
    expect(s.live).toMatchObject({ shadow: 'left', readyBy: null })
    expect(liveInfo(s, 'p', T0 + 3_000)).toMatchObject({ shadow: 'left', ready_ms: null })
    const fought = liveLock(s, 'p', null, T0 + 4_000, MATCH)
    expect(fought.ok && fought.round?.round).toBe(1)
  })

  it("against the owner's shadow, a far seat who lets two rounds run out leaves nobody: the table is lost", () => {
    const s = inTheHall()
    readyLive(s, 'o', T0 + 2_000)
    const begun = T0 + 1_000 + READY_MS + 1
    runClock(s, begun, MATCH)
    const first = runClock(s, begun + FIRST_ROUND_MS + 1, MATCH)
    expect(first).toMatchObject({ walkout: false })
    expect(first.round?.round).toBe(1)
    expect(s.live?.missed).toEqual({ p: 0, o: 1 })
    expect(runClock(s, begun + FIRST_ROUND_MS + SHORT_ROUND_MS + 2, MATCH)).toMatchObject({ walkout: true })
  })

  it("is fought to the end by one hand against the owner's shadow, and ends for both readers alike", () => {
    const s = inTheHall()
    readyLive(s, 'o', T0 + 2_000)
    let now = T0 + 1_000 + READY_MS + 1
    runClock(s, now, MATCH)
    for (let i = 0; i < 40 && !s.finished; i++) {
      now += 3_000
      expect(runClock(s, now, MATCH)).toMatchObject({ changed: false })
      const out = liveLock(s, 'o', null, now, MATCH)
      expect(out.ok && out.round?.round).toBe(i + 1)
    }
    expect(s.finished).toBe(true)
    const mine = liveView(s, 'p'), his = liveView(s, 'o')
    expect(mine.winner === 'p').toBe(his.winner === 'o')
    expect(mine.p.hp).toBe(his.o.hp)
  })
})

describe('a round', () => {
  it('is fought only when both have said FIGHT', () => {
    const s = seated()
    const first = liveLock(s, 'p', null, T0 + 9_000, MATCH)
    expect(first).toEqual({ ok: true, round: null })
    expect(liveInfo(s, 'o', T0 + 9_000)).toMatchObject({ locked: false, rival_locked: true })
    expect(s.round).toBe(1)

    const second = liveLock(s, 'o', null, T0 + 12_000, MATCH)
    expect(second.ok && second.round?.round).toBe(1)
    expect(s.round).toBe(2)
    expect(s.live).toMatchObject({ acts: { p: null, o: null }, locked: { p: false, o: false }, missed: { p: 0, o: 0 } })
    expect(s.live?.deadline).toBe(T0 + 12_000 + ROUND_MS)
    // The engine threw for `o` when it rolled round 2: a living rival throws for himself.
    expect(s.acted.o).toBeNull()
  })

  it('with nobody changing a die is the round the engine fights alone', () => {
    const live = seated()
    const alone: DiceState = structuredClone(live)
    delete alone.live
    alone.acted.o = null

    liveLock(live, 'p', null, T0 + 5_000, MATCH)
    const fought = liveLock(live, 'o', null, T0 + 6_000, MATCH)
    const events = resolveRound(
      alone,
      createSeededRng(deriveCombatSeed(MATCH, 1, 'resolve')),
      createSeededRng(deriveCombatSeed(MATCH, 2, 'roll')),
    )
    expect(fought.ok && roundEvents(fought.round!.stored, 'p')).toEqual(events)
    expect(live.p.hp).toBe(alone.p.hp)
    expect(live.o.hp).toBe(alone.o.hp)
    expect(live.roll).toEqual(alone.roll)
  })

  it('keeps a change from the other side until the clash', () => {
    const s = seated()
    setRoll(s, [2, 2], [4, 0])
    const focus = s.p.focus
    const acted = liveAct(s, 'p', { type: 'reroll', die: 'a' }, MATCH)
    expect(acted.ok).toBe(true)
    const face = acted.ok ? acted.face : -1

    // The table itself has not moved.
    expect(s.roll.p.a).toBe(2)
    expect(s.p.focus).toBe(focus)
    // He sees his die turned and his Focus spent.
    const mine = liveView(s, 'p')
    expect(mine.roll.p.a).toBe(face)
    expect(mine.p.focus).toBe(focus - s.cfg.REROLL_COST)
    expect(mine.acted).toEqual({ type: 'reroll', die: 'a' })
    // The rival sees the dice as they fell and a full purse.
    const theirs = liveView(s, 'o')
    expect(theirs.roll.o.a).toBe(2)
    expect(theirs.o.focus).toBe(focus)
    expect(theirs.acted).toBeNull()
  })

  it('lands the face each fighter was shown', () => {
    const s = seated()
    setRoll(s, [2, 2], [4, 0])
    const mine = liveAct(s, 'p', { type: 'reroll', die: 'd' }, MATCH)
    const theirs = liveAct(s, 'o', { type: 'reroll', die: 'a' }, MATCH)
    expect(mine.ok && theirs.ok).toBe(true)
    liveLock(s, 'p', null, T0 + 5_000, MATCH)
    const fought = liveLock(s, 'o', null, T0 + 6_000, MATCH)
    const record = (fought.ok && fought.round!.stored.dice) as { roll: { p: { d: number }; o: { a: number } } }
    expect(record.roll.p.d).toBe(mine.ok && mine.face)
    expect(record.roll.o.a).toBe(theirs.ok && theirs.face)
  })

  it('takes one change a round from each, none after FIGHT, and a picked face with FIGHT', () => {
    const s = seated()
    setRoll(s, [2, 2], [4, 0])
    s.p.focus = 5
    s.o.focus = 5
    expect(liveAct(s, 'p', { type: 'reroll', die: 'a' }, MATCH).ok).toBe(true)
    expect(liveAct(s, 'p', { type: 'reroll', die: 'd' }, MATCH)).toEqual({ ok: false, error: 'already_acted' })
    expect(liveAct(s, 'o', { type: 'set', die: 'd', face: 0 }, MATCH)).toEqual({ ok: false, error: 'same_face' })

    liveLock(s, 'p', null, T0 + 5_000, MATCH)
    expect(liveAct(s, 'p', { type: 'reroll', die: 'd' }, MATCH)).toEqual({ ok: false, error: 'locked' })
    const fought = liveLock(s, 'o', { type: 'set', die: 'd', face: 2 }, T0 + 6_000, MATCH)
    const record = (fought.ok && fought.round!.stored.dice) as { roll: { o: { d: number } } }
    expect(record.roll.o.d).toBe(2)
  })

  it('refuses a change the fighter has no Focus for, and FIGHT stays unsaid', () => {
    const s = seated()
    setRoll(s, [2, 2], [4, 0])
    s.o.focus = 1
    expect(liveLock(s, 'o', { type: 'set', die: 'a', face: 0 }, T0 + 5_000, MATCH)).toEqual({ ok: false, error: 'not_enough_focus' })
    expect(s.live?.locked.o).toBe(false)
  })

  it("pays the far seat's Time rune for a change of his attack die, as it pays the owner's", () => {
    // Guard face 1 carries Time: +1 Focus on land and the attack-die action back.
    const grd = [null, 'mage.time', null, null, null, null]
    const ownerHas = seated({ grd }, {})
    const rivalHas = seated({}, { grd })
    for (const [s, seat] of [[ownerHas, 'p'], [rivalHas, 'o']] as const) {
      const far = seat === 'p' ? 'o' : 'p'
      setRoll(s, [2, 1], [2, 1])
      s[seat].focus = 4
      s[far].focus = 0
      expect(liveLock(s, seat, { type: 'set', die: 'a', face: 4 }, T0 + 5_000, MATCH).ok).toBe(true)
      const fought = liveLock(s, far, null, T0 + 6_000, MATCH)
      const events = fought.ok ? roundEvents(fought.round!.stored, seat) : []
      const time = events.find((e) => e.t === 'rune' && e.rune === 'time' && e.side === 'p')
      // 4 spent on the attack die come back, plus the rune's own 1.
      expect(time).toMatchObject({ fx: 'focus', value: 5 })
    }
  })
})

describe('the two readers', () => {
  it('turn the table round: the reader is always p', () => {
    const s = seated({ agi: 40 }, { agi: 20 })
    setRoll(s, [0, 2], [4, 5])
    const mine = publicView(s, 'p')
    const theirs = publicView(s, 'o')
    expect(theirs.roll).toEqual({ p: { a: 4, d: 5 }, o: { a: 0, d: 2, a2: null } })
    expect(theirs.p.id).toBe('rival')
    expect(theirs.o.id).toBe('hero')
    expect(theirs.preview.p).toEqual(mine.preview.o)
    expect(theirs.preview.o).toEqual(mine.preview.p)
    expect(mine.player_first).toBe(true)
    expect(theirs.player_first).toBe(false)
    // His own six faces: what his strike does, and what he takes on each guard face.
    expect(theirs.face_preview?.a[4]).toEqual(mine.preview.o)
    expect(theirs.face_preview?.d[5]).toEqual(mine.preview.p)
  })

  it('agree on who strikes first when they are equally quick', () => {
    const s = seated({ agi: 30 }, { agi: 30 })
    expect(publicView(s, 'p').player_first).toBe(true)
    expect(publicView(s, 'o').player_first).toBe(false)
  })

  it('name the winner from their own seat', () => {
    const s = seated()
    s.finished = true
    s.winner = 'o'
    expect(publicView(s, 'p').winner).toBe('o')
    expect(publicView(s, 'o').winner).toBe('p')
  })

  it("read a round mirrored, with the rival's change first and always as o's", () => {
    const s = seated()
    setRoll(s, [0, 2], [4, 5])
    s.p.focus = 5
    s.o.focus = 5
    liveLock(s, 'p', { type: 'set', die: 'a', face: 2 }, T0 + 5_000, MATCH)
    const fought = liveLock(s, 'o', { type: 'set', die: 'd', face: 3 }, T0 + 6_000, MATCH)
    const stored = fought.ok ? fought.round!.stored : null
    const mine = roundEvents(stored!, 'p')
    const theirs = roundEvents(stored!, 'o')

    expect(mine[0]).toMatchObject({ t: 'act', side: 'o', action: { type: 'set', die: 'd', face: 3 }, face: 3, focus: 1 })
    expect(theirs[0]).toMatchObject({ t: 'act', side: 'o', action: { type: 'set', die: 'a', face: 2 }, face: 2, focus: 1 })
    expect(mine.filter((e) => e.t === 'act')).toHaveLength(1)
    expect(theirs.filter((e) => e.t === 'act')).toHaveLength(1)

    const strikes = (events: DiceEvent[]) => events.filter((e): e is Extract<DiceEvent, { t: 'strike' }> => e.t === 'strike')
    const [a, b] = [strikes(mine), strikes(theirs)]
    expect(a).toHaveLength(b.length)
    a.forEach((strike, i) => {
      expect(b[i].from).toBe(strike.from === 'p' ? 'o' : 'p')
      expect(b[i].hp).toEqual({ p: strike.hp.o, o: strike.hp.p })
      expect(b[i].dmg).toBe(strike.dmg)
    })
  })

  it('find a fought round among the match rounds', () => {
    const s = seated()
    liveLock(s, 'p', null, T0 + 5_000, MATCH)
    const fought = liveLock(s, 'o', null, T0 + 6_000, MATCH)
    const rounds = [fought.ok && fought.round!.stored]
    expect(findRound(rounds, 1)).toBe(rounds[0])
    expect(findRound(rounds, 2)).toBeNull()
    expect(findRound(null, 1)).toBeNull()
  })
})

describe('the clock', () => {
  it('fights the round with what stands when its time is up', () => {
    const s = seated()
    const deadline = s.live!.deadline
    liveLock(s, 'p', null, T0 + 9_000, MATCH)
    expect(runClock(s, deadline, MATCH)).toMatchObject({ changed: false })
    const late = runClock(s, deadline + 1, MATCH)
    expect(late).toMatchObject({ changed: true, walkout: false })
    expect(late.round?.round).toBe(1)
    expect(s.round).toBe(2)
    expect(s.live?.missed).toEqual({ p: 0, o: 1 })
    expect(s.live?.shadow).toBeNull()
    // He is probably gone: the next round waits less.
    expect(s.live?.deadline).toBe(deadline + 1 + SHORT_ROUND_MS)
  })

  it('lands a change paid for before the time ran out', () => {
    const s = seated()
    setRoll(s, [2, 2], [4, 0])
    s.o.focus = 5
    liveAct(s, 'o', { type: 'set', die: 'a', face: 1 }, MATCH)
    const late = runClock(s, s.live!.deadline + 1, MATCH)
    const record = late.round!.stored.dice as { roll: { o: { a: number } } }
    expect(record.roll.o.a).toBe(1)
  })

  it('seats his shadow after two rounds he let run out, and then waits for nobody', () => {
    const s = seated()
    liveLock(s, 'p', null, T0 + 9_000, MATCH)
    runClock(s, s.live!.deadline + 1, MATCH)
    expect(s.live?.shadow).toBeNull()
    liveLock(s, 'p', null, s.live!.deadline - 5_000, MATCH)
    runClock(s, s.live!.deadline + 1, MATCH)
    expect(s.live?.shadow).toBe('left')
    expect(s.round).toBe(3)
    expect(liveInfo(s, 'p', T0)).toMatchObject({ shadow: 'left', round_ms: null, rival_locked: false })

    const fought = liveLock(s, 'p', null, T0, MATCH)
    expect(fought.ok && fought.round?.round).toBe(3)
    expect(runClock(s, T0 + 10 * ROUND_MS, MATCH)).toMatchObject({ changed: false })
    // The one who left is not let back to the dice.
    expect(liveLock(s, 'o', null, T0, MATCH)).toEqual({ ok: false, error: 'gone' })
    expect(liveAct(s, 'o', { type: 'reroll', die: 'a' }, MATCH)).toEqual({ ok: false, error: 'gone' })
  })

  it("the shadow's rounds are the engine's own, change and all", () => {
    const s = seated()
    giveUpSeat(s, 'left', T0 + 2_000, MATCH)
    const alone: DiceState = structuredClone(s)
    delete alone.live
    // What the engine would have decided for him on this roll.
    rollRound(alone, createSeededRng(deriveCombatSeed(MATCH, 1, 'roll')))

    const fought = liveLock(s, 'p', null, T0 + 3_000, MATCH)
    const events = resolveRound(
      alone,
      createSeededRng(deriveCombatSeed(MATCH, 1, 'resolve')),
      createSeededRng(deriveCombatSeed(MATCH, 2, 'roll')),
    )
    expect(fought.ok && roundEvents(fought.round!.stored, 'p')).toEqual(events)
    expect(s.roll).toEqual(alone.roll)
    expect(s.acted.o).toEqual(alone.acted.o)
  })

  it('calls it a walkout when the owner lets two rounds run out', () => {
    const s = seated()
    liveLock(s, 'o', null, T0 + 9_000, MATCH)
    expect(runClock(s, s.live!.deadline + 1, MATCH)).toMatchObject({ changed: true, walkout: false })
    liveLock(s, 'o', null, s.live!.deadline - 5_000, MATCH)
    const round = s.round
    expect(runClock(s, s.live!.deadline + 1, MATCH)).toEqual({ changed: true, round: null, walkout: true })
    // Nothing more is fought: the route settles the duel as his loss.
    expect(s.round).toBe(round)
  })

  it('forgets a missed round once the fighter says FIGHT again', () => {
    const s = seated()
    liveLock(s, 'p', null, T0 + 9_000, MATCH)
    runClock(s, s.live!.deadline + 1, MATCH)
    expect(s.live?.missed.o).toBe(1)
    liveLock(s, 'p', null, T0, MATCH)
    liveLock(s, 'o', null, T0, MATCH)
    expect(s.live?.missed).toEqual({ p: 0, o: 0 })
  })

  it('leaves a duel that is over alone', () => {
    const s = seated()
    s.finished = true
    s.winner = 'p'
    expect(runClock(s, T0 + 100 * ROUND_MS, MATCH)).toMatchObject({ changed: false })
    expect(liveLock(s, 'p', null, T0, MATCH)).toEqual({ ok: false, error: 'finished' })
    expect(giveUpSeat(s, 'left', T0, MATCH)).toBeNull()
  })
})

describe('a whole duel', () => {
  it('is fought to the end by two hands and ends for both readers alike', () => {
    const s = seated({ hit: 260 }, { hit: 240 })
    let now = T0 + 2_000
    let rounds = 0
    const fought = []
    while (!s.finished && rounds < 40) {
      now += 3_000
      expect(runClock(s, now, MATCH).changed).toBe(false)
      liveLock(s, rounds % 2 === 0 ? 'p' : 'o', null, now, MATCH)
      const done = liveLock(s, rounds % 2 === 0 ? 'o' : 'p', null, now + 500, MATCH)
      expect(done.ok && done.round).toBeTruthy()
      if (done.ok && done.round) fought.push(done.round.stored)
      rounds += 1
    }
    expect(s.finished).toBe(true)
    expect(fought.map((r) => r.idx)).toEqual(fought.map((_, i) => i))
    const [mine, theirs] = [liveView(s, 'p'), liveView(s, 'o')]
    expect(mine.winner).not.toBe(theirs.winner)
    expect(mine.p.hp).toBe(theirs.o.hp)
    // The record /pvp/match/complete reads ends on the same HP.
    const last = fought[fought.length - 1]
    expect(last.attacker_hp_after).toBe(s.p.hp)
    expect(last.defender_hp_after).toBe(s.o.hp)
  })
})

describe('who is online', () => {
  it('a hero is online while his last call is fresh', () => {
    expect(isOnline(new Date(T0 - ONLINE_MS), T0)).toBe(true)
    expect(isOnline(new Date(T0 - ONLINE_MS - 1), T0)).toBe(false)
    expect(isOnline(null, T0)).toBe(false)
  })

  it('a challenge rings while it is fresh and its sender is still there', () => {
    const fresh = { createdAt: new Date(T0 - 10_000), expiresAt: new Date(T0 + 3_600_000), status: 'pending' }
    const here = new Date(T0 - 2_000)
    expect(challengeRings(fresh, here, T0)).toBe(true)
    expect(challengeRings(fresh, new Date(T0 - ONLINE_MS - 1), T0)).toBe(false)
    expect(challengeRings({ ...fresh, createdAt: new Date(T0 - RING_MS - 1) }, here, T0)).toBe(false)
    expect(challengeRings({ ...fresh, status: 'declined' }, here, T0)).toBe(false)
    expect(challengeRings({ ...fresh, expiresAt: new Date(T0 - 1) }, here, T0)).toBe(false)
  })
})

describe('the plain duel', () => {
  it('reads as before when nobody passes a seat', () => {
    const s = createDiceState(side('hero'), side('rival'))
    rollRound(s, createSeededRng(7))
    const view = publicView(s)
    expect(view.p.id).toBe('hero')
    expect(view.acted).toBeNull()
    applyAction(s, 'p', { type: 'set', die: 'a', face: (s.roll.p.a + 2) % 6 }, createSeededRng(1))
    expect(publicView(s).acted).toEqual(s.acted.p)
    expect(liveView(s, 'p')).toEqual(publicView(s))
    expect(liveInfo(s, 'p', T0)).toBeNull()
  })
})
