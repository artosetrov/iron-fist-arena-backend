/**
 * The soak of the live duel's rules (src/lib/game/live-duel.ts): thousands of
 * duels fought by two random hands that act, say FIGHT, keep silent, come
 * late, refuse and walk away. Checked after every move:
 *   - no duel hangs: each ends fought or as the owner's walkout;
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
  giveUpSeat, JOIN_MS, joinLive, liveAct, liveInfo, liveLock, liveView, openLive, roundEvents, runClock,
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

interface Tally { fought: number; walkouts: number; shadows: Record<string, number>; rounds: number; acts: number; refused: number; timeouts: number }

function fight(n: number, tally: Tally): void {
  const r = rand(n * 7919 + 13)
  const match = `soak-${n}`
  let now = 1_800_000_000_000
  const s: DiceState = createDiceState(fighter('owner', r), fighter('guest', r))
  rollRound(s, createSeededRng(deriveCombatSeed(match, 1, 'roll')))
  openLive(s, now)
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
    expect(live.locked.p).toBe(false)
    expect(live.locked.o).toBe(live.shadow !== null)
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

  // --- the chair ---
  const come = r()
  if (come < 0.78) {
    now += 500 + Math.floor(r() * (JOIN_MS - 1_000))
    expect(joinLive(s, now)).toBe('joined')
  } else if (come < 0.86) {
    now += JOIN_MS + 1 + Math.floor(r() * 5_000)
    expect(joinLive(s, now)).toBe('gone')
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
      const here = seat === 'p' || (live.joined && !live.shadow)
      // A chair still kept is nobody's hand: whatever is tried from it is refused and leaves no mark.
      if (seat === 'o' && !live.joined && !live.shadow) {
        const before = JSON.stringify(s)
        expect(liveAct(s, 'o', someAction(r), match)).toEqual({ ok: false, error: 'not_seated' })
        expect(liveLock(s, 'o', null, now, match)).toEqual({ ok: false, error: 'not_seated' })
        expect(JSON.stringify(s)).toBe(before)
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
      }
      now += Math.floor(r() * 6_000)
    }
    // Sometimes everybody just lets the time go.
    if (r() < 0.2) { now = Math.max(now, live.deadline, live.joinBy) + 1 + Math.floor(r() * 30_000); tally.timeouts++ }
    else now += 1_000 + Math.floor(r() * 12_000)
  }

  // Nobody is left at a table that goes nowhere.
  if (!s.finished && !walkout) {
    // The owner alone keeps saying FIGHT: it must end in at most the rounds that are left.
    for (let i = 0; i < 2 * s.cfg.MAX_ROUNDS + 4 && !s.finished && !walkout; i++) {
      now += 1_000
      const tick = runClock(s, now, match)
      if (tick.walkout) { walkout = true; break }
      check(tick.round)
      if (s.finished) break
      const out = liveLock(s, 'p', null, now, match)
      if (out.ok) check(out.round)
      if (!live.shadow) now = live.deadline + 1
    }
  }
  expect(s.finished || walkout).toBe(true)
  if (s.finished) { tally.fought++; expect(s.winner === 'p' || s.winner === 'o').toBe(true) } else tally.walkouts++
  tally.shadows[live.shadow ?? 'none'] = (tally.shadows[live.shadow ?? 'none'] ?? 0) + 1
  // Every round was written once and in order.
  rounds.forEach((round, i) => expect(round.round).toBe(i + 1))
}

describe('live duels, soaked', () => {
  it(`${DUELS} duels by two random hands: none hangs, nothing is seen early`, () => {
    const tally: Tally = { fought: 0, walkouts: 0, shadows: {}, rounds: 0, acts: 0, refused: 0, timeouts: 0 }
    for (let n = 1; n <= DUELS; n++) fight(n, tally)
    console.log('[live soak]', JSON.stringify(tally))
    expect(tally.fought + tally.walkouts).toBe(DUELS)
  }, 180_000)
})
