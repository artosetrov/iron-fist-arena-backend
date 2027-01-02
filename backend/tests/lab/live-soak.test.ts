/**
 * The soak of the live duel's rules (src/lib/game/live-duel.ts): thousands of
 * duels fought by two random hands that say Ready or do not, act, say FIGHT,
 * keep silent, come late, refuse and walk away. Checked after every move:
 *   - no duel hangs: each ends fought or as a table lost (the owner's walkout,
 *     or nobody left at it);
 *   - nobody throws in the hall, and a seat taken by a shadow is nobody's hand;
 *   - a change is never seen from the other seat before the clash;
 *   - the two readers tell the same round;
 *   - numbers stay inside their bounds.
 */
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
import { createDiceState, rollRound, type DiceAction, type DiceState, type SideId, type SideInit } from '@/lib/game/dice'
import { RUNES } from '@/lib/game/runes'
import { createSeededRng } from '@/lib/game/combat'
import { deriveCombatSeed } from '@/lib/game/combat-seed'
import {
  giveUpSeat, JOIN_MS, joinLive, liveAct, liveInfo, liveLock, liveView, openLive, readyLive, roundEvents, runClock,
  type LiveRound,
} from '@/lib/game/live-duel'

// 400 on every run (about half a second); `npm run sim:live` fights 20 000.
const DUELS = Number(process.env.LIVE_SOAK ?? 400)

function rand(seed: number) {
  let a = seed >>> 0
  return () => {
    a = (a + 0x6d2b79f5) >>> 0
    let t = a
    t = Math.imul(t ^ (t >>> 15), t | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

const ATK = RUNES.filter((r) => r.die === 'atk').map((r) => r.key)
const GRD = RUNES.filter((r) => r.die === 'grd').map((r) => r.key)

function fighter(id: string, r: () => number): SideInit {
  const dice = (keys: string[]) => Array.from({ length: 6 }, () => (r() < 0.35 ? keys[Math.floor(r() * keys.length)] : null))
  return {
    id, name: id,
    maxHp: 300 + Math.floor(r() * 1200),
    hit: 40 + Math.floor(r() * 220),
    agi: 5 + Math.floor(r() * 80),
    lifesteal: r() < 0.2 ? r() * 0.2 : 0,
    atk: dice(ATK),
    grd: dice(GRD),
  }
}

const other = (seat: SideId): SideId => (seat === 'p' ? 'o' : 'p')
const someAction = (r: () => number): DiceAction => {
  const die = r() < 0.5 ? 'a' : 'd'
  return r() < 0.5 ? { type: 'reroll', die } : { type: 'set', die, face: Math.floor(r() * 6) }
}

interface Tally {
  fought: number; walkouts: number; shadows: Record<string, number>; ownerShadows: number; halls: number
  rounds: number; acts: number; refused: number; timeouts: number
}

function fight(n: number, tally: Tally): void {
  const r = rand(n * 7919 + 13)
  const match = `soak-${n}`
  let now = 1_800_000_000_000
  const s: DiceState = createDiceState(fighter('owner', r), fighter('guest', r))
  rollRound(s, createSeededRng(deriveCombatSeed(match, 1, 'roll')))
  // Now and then one of the two apps is an older one that knows no hall.
  const ownerKnows = r() < 0.9, guestKnows = r() < 0.9
  // And every third guest is a challenge's sender on an app with no Ready button for
  // him: he is counted as Ready when he sits down (the join route). By the duel's
  // number, not by the dice, so the other duels are fought as they always were.
  const cameReady = n % 3 === 0
  openLive(s, now, ownerKnows)
  const live = s.live!
  let walkout = false
  const rounds: LiveRound[] = []

  const check = (round: LiveRound | null) => {
    if (!round) return
    rounds.push(round)
    tally.rounds++
    // The round's record is the round that was open.
    expect(round.stored.idx).toBe(round.round - 1)
    expect(live.acts).toEqual({ p: null, o: null })
    expect(live.locked.p).toBe(live.ownerShadow != null)
    expect(live.locked.o).toBe(live.shadow !== null)
    // A round is never fought in the hall.
    expect(live.readyBy ?? null).toBeNull()
    for (const seat of ['p', 'o'] as SideId[]) {
      expect(s[seat].hp).toBeGreaterThanOrEqual(0)
      expect(s[seat].hp).toBeLessThanOrEqual(s[seat].maxHp)
      expect(s[seat].focus).toBeGreaterThanOrEqual(0)
      expect(s[seat].focus).toBeLessThanOrEqual(s.cfg.FOCUS_MAX)
    }
    expect(s.round).toBeLessThanOrEqual(s.cfg.MAX_ROUNDS + 1)
    if (!s.finished) expect(s.round).toBe(round.round + 1)
    // Two readers, one round: the same blows, each from his own side.
    const mine = roundEvents(round.stored, 'p').filter((e) => e.t !== 'act')
    const his = roundEvents(round.stored, 'o').filter((e) => e.t !== 'act')
    expect(his.length).toBe(mine.length)
    mine.forEach((e, i) => {
      expect(his[i].t).toBe(e.t)
      expect(his[i].hp).toEqual({ p: e.hp.o, o: e.hp.p })
    })
    // The table after it, from both seats.
    const a = liveView(s, 'p'), b = liveView(s, 'o')
    expect(a.p.hp).toBe(b.o.hp)
    expect(a.o.hp).toBe(b.p.hp)
    expect(a.roll.p).toEqual({ a: b.roll.o.a, d: b.roll.o.d })
    if (s.finished) expect(a.winner === 'p').toBe(b.winner === 'o')
  }

  /** Both are there and the fight has not begun. */
  const hall = () => live.joined && !live.shadow && live.readyBy != null
  /** The seat's own fighter is at it. */
  const sits = (seat: SideId) => (seat === 'p' ? live.ownerShadow == null : live.joined && !live.shadow)

  // --- the chair ---
  const come = r()
  if (come < 0.78) {
    now += 500 + Math.floor(r() * (JOIN_MS - 1_000))
    expect(joinLive(s, now, guestKnows, cameReady)).toBe('joined')
    expect(hall()).toBe(ownerKnows && guestKnows)
    expect(live.ready?.o === true).toBe(hall() && cameReady)
    if (hall()) tally.halls++
  } else if (come < 0.86) {
    now += JOIN_MS + 1 + Math.floor(r() * 5_000)
    expect(joinLive(s, now, guestKnows)).toBe('gone')
  } else if (come < 0.93) {
    now += 2_000
    check(giveUpSeat(s, r() < 0.5 ? 'declined' : 'absent', now, match)?.round ?? null)
  } // else: nobody says anything, the clock finds the chair empty

  for (let step = 0; step < 200 && !s.finished && !walkout; step++) {
    const tick = runClock(s, now, match)
    if (tick.walkout) { walkout = true; break }
    check(tick.round)
    if (s.finished) break

    const seats: SideId[] = r() < 0.5 ? ['p', 'o'] : ['o', 'p']
    for (const seat of seats) {
      if (s.finished) break
      const here = sits(seat)
      // A chair still kept is nobody's hand: whatever is tried from it is refused and leaves no mark.
      if (seat === 'o' && !live.joined && !live.shadow) {
        const before = JSON.stringify(s)
        expect(liveAct(s, 'o', someAction(r), match)).toEqual({ ok: false, error: 'not_seated' })
        expect(liveLock(s, 'o', null, now, match)).toEqual({ ok: false, error: 'not_seated' })
        expect(readyLive(s, 'o', now)).toBe('early')
        expect(JSON.stringify(s)).toBe(before)
        continue
      }
      // A seat its shadow has taken is nobody's hand either.
      if (!here) {
        const before = JSON.stringify(s)
        expect(liveAct(s, seat, someAction(r), match)).toEqual({ ok: false, error: 'gone' })
        expect(liveLock(s, seat, null, now, match)).toEqual({ ok: false, error: 'gone' })
        expect(readyLive(s, seat, now)).toBe('gone')
        expect(JSON.stringify(s)).toBe(before)
        continue
      }
      // The hall: nobody throws; each says Ready, or keeps silent and is taken.
      if (hall()) {
        const before = JSON.stringify(s)
        expect(liveAct(s, seat, someAction(r), match)).toEqual({ ok: false, error: 'not_ready' })
        expect(liveLock(s, seat, null, now, match)).toEqual({ ok: false, error: 'not_ready' })
        expect(JSON.stringify(s)).toBe(before)
        const word = r()
        if (seat === 'o' && word > 0.97) check(giveUpSeat(s, 'left', now, match)?.round ?? null)
        else if (word < 0.6) {
          const said = readyLive(s, seat, now)
          expect(['ready', 'begun', 'already']).toContain(said)
          if (said === 'begun') expect(hall()).toBe(false)
        }
        now += Math.floor(r() * 4_000)
        continue
      }
      const mood = r()
      // The far seat gets up now and then.
      if (seat === 'o' && here && mood > 0.985) {
        check(giveUpSeat(s, 'left', now, match)?.round ?? null)
        continue
      }
      if (mood < 0.14) continue // keeps silent this time
      const roundBefore = s.round
      if (mood < 0.5) {
        const seenBefore = JSON.stringify([liveView(s, other(seat)), liveInfo(s, other(seat), now)])
        const acted = liveAct(s, seat, someAction(r), match)
        if (acted.ok) {
          tally.acts++
          expect(here).toBe(true)
          // Hidden until the clash: the other seat reads the very same table.
          expect(JSON.stringify([liveView(s, other(seat)), liveInfo(s, other(seat), now)])).toBe(seenBefore)
          // His own table shows the die as he was told it fell.
          const die = live.acts[seat]!.action.die
          expect(liveView(s, seat).roll.p[die]).toBe(acted.face)
          // And it cannot be thrown again.
          expect(liveAct(s, seat, someAction(r), match)).toMatchObject({ ok: false })
        } else {
          tally.refused++
        }
      }
      if (r() < 0.9) {
        const out = liveLock(s, seat, r() < 0.15 ? someAction(r) : null, now, match)
        if (out.ok) check(out.round)
        // A shadow at the table: the owner's FIGHT is the round.
        if (out.ok && seat === 'p' && live.shadow && roundBefore === s.round && !s.finished) {
          throw new Error('the owner said FIGHT with a shadow at the table and no round was fought')
        }
        // And so is the far seat's, against the owner's shadow.
        if (out.ok && seat === 'o' && live.ownerShadow != null && roundBefore === s.round && !s.finished) {
          throw new Error("the far seat said FIGHT against the owner's shadow and no round was fought")
        }
      }
      now += Math.floor(r() * 6_000)
    }
    // Sometimes everybody just lets the time go.
    if (r() < 0.2) { now = Math.max(now, live.deadline, live.joinBy, live.readyBy ?? 0) + 1 + Math.floor(r() * 30_000); tally.timeouts++ }
    else now += 1_000 + Math.floor(r() * 12_000)
  }

  // Nobody is left at a table that goes nowhere.
  if (!s.finished && !walkout) {
    // Whoever still has a hand at it keeps saying FIGHT (the owner, or the far seat against the owner's
    // shadow): it must end in at most the rounds that are left.
    for (let i = 0; i < 2 * s.cfg.MAX_ROUNDS + 6 && !s.finished && !walkout; i++) {
      now += 1_000
      if (hall()) now = (live.readyBy as number) + 1
      const tick = runClock(s, now, match)
      if (tick.walkout) { walkout = true; break }
      check(tick.round)
      if (s.finished) break
      const hand: SideId = live.ownerShadow != null ? 'o' : 'p'
      const out = liveLock(s, hand, null, now, match)
      if (out.ok) check(out.round)
      if (!live.shadow && live.ownerShadow == null) now = live.deadline + 1
    }
  }
  expect(s.finished || walkout).toBe(true)
  if (s.finished) { tally.fought++; expect(s.winner === 'p' || s.winner === 'o').toBe(true) } else tally.walkouts++
  tally.shadows[live.shadow ?? 'none'] = (tally.shadows[live.shadow ?? 'none'] ?? 0) + 1
  if (live.ownerShadow != null) tally.ownerShadows++
  // Every round was written once and in order.
  rounds.forEach((round, i) => expect(round.round).toBe(i + 1))
}

describe('live duels, soaked', () => {
  it(`${DUELS} duels by two random hands: none hangs, nothing is seen early`, () => {
    const tally: Tally = { fought: 0, walkouts: 0, shadows: {}, ownerShadows: 0, halls: 0, rounds: 0, acts: 0, refused: 0, timeouts: 0 }
    for (let n = 1; n <= DUELS; n++) fight(n, tally)
    console.log('[live soak]', JSON.stringify(tally))
    expect(tally.fought + tally.walkouts).toBe(DUELS)
    // The soak is worth something only if every way through the hall was walked.
    if (DUELS >= 400) {
      expect(tally.fought).toBeGreaterThan(DUELS / 2)
      expect(tally.ownerShadows).toBeGreaterThan(0)
      expect(tally.shadows.unready ?? 0).toBeGreaterThan(0)
      expect(tally.shadows.none ?? 0).toBeGreaterThan(DUELS / 10)
    }
  }, 180_000)
})
