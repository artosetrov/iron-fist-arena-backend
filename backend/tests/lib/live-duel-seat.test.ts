/**
 * Live duels: the far seat throws only once he has sat down.
 *
 * The match names him from the moment it is opened, so his app could reach
 * /pvp/live/act and /pvp/live/lock before /pvp/live/join. The rules refuse it:
 * a chair that is still kept is nobody's hand (found by tests/lab/live-soak).
 */
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
import { createDiceState, rollRound, type DiceState, type SideInit } from '@/lib/game/dice'
import { createSeededRng } from '@/lib/game/combat'
import { deriveCombatSeed } from '@/lib/game/combat-seed'
import { JOIN_MS, joinLive, liveAct, liveLock, openLive, readyLive, runClock } from '@/lib/game/live-duel'

const MATCH = 'match-live-seat'
const T0 = 1_800_000_000_000
const side = (id: string): SideInit => ({ id, name: id, maxHp: 900, hit: 100, agi: 30 })

function table(): DiceState {
  const s = createDiceState(side('hero'), side('rival'))
  rollRound(s, createSeededRng(deriveCombatSeed(MATCH, 1, 'roll')))
  openLive(s, T0, true)
  return s
}

describe('the far seat before he sits down', () => {
  it('can neither change a die nor say FIGHT, and leaves no mark on the table', () => {
    const s = table()
    const before = JSON.stringify(s)
    expect(liveAct(s, 'o', { type: 'reroll', die: 'a' }, MATCH)).toEqual({ ok: false, error: 'not_seated' })
    expect(liveLock(s, 'o', null, T0 + 1_000, MATCH)).toEqual({ ok: false, error: 'not_seated' })
    expect(liveLock(s, 'o', { type: 'set', die: 'd', face: (s.roll.o.d + 1) % 6 }, T0 + 1_000, MATCH))
      .toEqual({ ok: false, error: 'not_seated' })
    expect(JSON.stringify(s)).toBe(before)
  })

  it('throws as soon as he has sat down and both have said Ready', () => {
    const s = table()
    expect(joinLive(s, T0 + 2_000, true)).toBe('joined')
    // In the hall nobody throws yet.
    expect(liveAct(s, 'o', { type: 'reroll', die: 'a' }, MATCH)).toEqual({ ok: false, error: 'not_ready' })
    expect(readyLive(s, 'o', T0 + 2_500)).toBe('ready')
    expect(readyLive(s, 'p', T0 + 2_500)).toBe('begun')
    expect(liveAct(s, 'o', { type: 'reroll', die: 'a' }, MATCH)).toMatchObject({ ok: true })
    expect(liveLock(s, 'o', null, T0 + 3_000, MATCH)).toEqual({ ok: true, round: null })
  })

  it('is told his shadow has the seat once the chair is no longer kept', () => {
    const s = table()
    runClock(s, T0 + JOIN_MS + 1, MATCH)
    expect(liveAct(s, 'o', { type: 'reroll', die: 'a' }, MATCH)).toEqual({ ok: false, error: 'gone' })
  })

  it('does not hold the owner back: his FIGHT stands and is fought when the shadow sits', () => {
    const s = table()
    expect(liveLock(s, 'p', null, T0 + 1_000, MATCH)).toEqual({ ok: true, round: null })
    const tick = runClock(s, T0 + JOIN_MS + 1, MATCH)
    expect(tick.round?.round).toBe(1)
    expect(s.round).toBe(2)
  })
})
