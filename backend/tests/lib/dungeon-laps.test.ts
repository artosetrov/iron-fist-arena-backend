import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { bossXpShare, canWake, isAsleep, isSlain, lapView, nextAlive, paidWakeUsed, recordBossWin, slainFloors, slainOnLap, wakePrice, wakesFree, withSlain } from '@/lib/game/dungeon-laps'
import { CRYSTAL_FLOORS, chestCount, splitGold } from '@/lib/game/dungeon-room'
import { DUNGEON_LOOT, HAD, pickBossTrophy, trophyChance, SURE_FIRST_TROPHY } from '@/lib/game/dungeon-loot'
import { ACCOUNT_ONCE, crystalMark } from '@/lib/game/account-once'
import { DUNGEON_LAPS, TRAINING_XP_DR } from '@/lib/game/balance'

const at = (s: string) => new Date(s)
const state = (o = {}) => ({ bossIndex: 10, lap: 1, lapIndex: 10, lapMask: 0, clearedAt: at('2026-12-25T21:00:00Z'), paidWakeAt: null, ...o })

describe('laps', () => {
  it('a dungeon cleared before laps existed sleeps, and wakes free', () => {
    const old = state({ lapIndex: 0, clearedAt: null })
    expect(isAsleep(old, 10)).toBe(true)
    expect(wakesFree(old, at('2026-12-25T00:00:01Z'))).toBe(true)
  })

  it('wakes at the next UTC midnight', () => {
    expect(wakesFree(state(), at('2026-12-25T23:59:59Z'))).toBe(false)
    expect(wakesFree(state(), at('2026-12-26T00:00:00Z'))).toBe(true)
  })

  it('the second lap counts its own slain, the furthest boss stays', () => {
    const second = state({ lap: 2, lapIndex: 3, lapMask: 0b111, clearedAt: at('2026-12-26T00:00:00Z') })
    expect(slainOnLap(second)).toBe(3)
    expect(lapView('x', second, 10, at('2026-12-26T00:00:00Z'), 10)).toMatchObject({ lap: 2, boss_stamina: 10, slain: 3, slain_floors: [1, 2, 3], is_free: true, is_asleep: false, wakes_free: false, wakes_at: '2026-12-27T00:00:00.000Z' })
  })

  it('a boss met for the first time pays all his XP, however many fell today', () => {
    for (const clears of [0, 6, 12, 40]) {
      expect(bossXpShare(null, clears, TRAINING_XP_DR)).toBe(1)
      expect(bossXpShare({ lap: 1 }, clears, TRAINING_XP_DR)).toBe(1)
    }
    expect([0, 6, 12].map((clears) => bossXpShare({ lap: 2 }, clears, TRAINING_XP_DR))).toEqual([1, 0.5, TRAINING_XP_DR.FLOOR_MULTIPLIER])
  })

  it('bosses of a repeated lap fall in any order', () => {
    let lap = state({ lap: 2, lapIndex: 0, clearedAt: null })
    expect(canWake(lap, 10)).toBe(false)
    for (const floor of [7, 10, 1]) lap = withSlain(lap, floor)
    expect(slainFloors(lap, 10)).toEqual([1, 7, 10])
    expect([slainOnLap(lap), isAsleep(lap, 10), canWake(lap, 10)]).toEqual([3, false, true])
    expect([nextAlive(lap, 10), nextAlive(lap, 10, 6), nextAlive(lap, 10, 10)]).toEqual([2, 8, 2])
    for (let floor = 1; floor <= 10; floor++) lap = withSlain(lap, floor)
    expect([isAsleep(lap, 10), nextAlive(lap, 10)]).toEqual([true, null])
  })

  it('a lap begun on the server before the bits counts from the first boss', () => {
    const old = state({ lap: 2, lapIndex: 4, lapMask: 0 })
    expect(slainFloors(old, 10)).toEqual([1, 2, 3, 4])
    expect(slainFloors(withSlain(old, 9), 10)).toEqual([1, 2, 3, 4, 9])
    expect(isSlain(state({ lap: 1, bossIndex: 2, lapIndex: 2 }), 3)).toBe(false)
  })

  it('a paid wake counts for its UTC day', () => {
    const woken = state({ paidWakeAt: at('2026-12-25T01:00:00Z') })
    expect(paidWakeUsed(woken, at('2026-12-25T23:00:00Z'))).toBe(true)
    expect(paidWakeUsed(woken, at('2026-12-26T00:00:00Z'))).toBe(false)
  })

  it('costs more gold at a higher level and the same gems', () => {
    expect(wakePrice(30, DUNGEON_LAPS).gold).toBeGreaterThan(wakePrice(4, DUNGEON_LAPS).gold)
    expect(wakePrice(30, DUNGEON_LAPS).gems).toBe(wakePrice(4, DUNGEON_LAPS).gems)
  })

  it('a win on a repeat lap never moves the furthest boss back', async () => {
    const upsert = vi.fn()
    const tx = { dungeonProgress: { findUnique: vi.fn(async () => ({ bossIndex: 10, completed: true, lap: 2, lapIndex: 0, lapMask: 0 })), upsert } }
    const win = await recordBossWin(tx as never, { characterId: 'c', dungeonId: 'd', floor: 1, isComplete: false, now: at('2026-12-26T10:00:00Z') })
    expect(win).toEqual({ isFirst: false, lap: 2 })
    expect(upsert.mock.calls[0][0].update).toEqual({ bossIndex: 10, completed: true, lapIndex: 1, lapMask: 1, clearedAt: at('2026-12-26T10:00:00Z') })
  })
})

describe('the room', () => {
  it('the chest keeps the average of the old random drop', () => {
    for (const [chance, two] of [[0.3, 0.05], [0.75, 0.1], [0.04, 0.05]]) {
      let items = 0
      for (let i = 0; i < 100_000; i++) items += chestCount((i + 0.5) / 100_000, chance, two)
      expect(items / 100_000).toBeCloseTo(chance, 3)
    }
  })

  it('grave and sack are the boss gold, no more', () => {
    expect(splitGold(61, true)).toEqual({ grave: 31, sack: 30 })
    expect(splitGold(30, false)).toEqual({ grave: 30, sack: 0 })
  })

  it('every crystal has a mark of its own', () => {
    const marks = Object.keys(DUNGEON_LOOT).flatMap((id) => CRYSTAL_FLOORS.map((f) => crystalMark(id, f)))
    expect(marks).not.toContain(null)
    expect(new Set(marks).size).toBe(marks.length)
    for (const m of Object.values(ACCOUNT_ONCE)) expect(marks).not.toContain(m)
  })
})

describe('trophy pity', () => {
  const [dungeon, drops] = Object.entries(DUNGEON_LOOT)[0]
  // drops[0] is the very first trophy: sure until had, see below.
  const drop = drops[1]

  it('the first boss of all gives his trophy until the hero has had it, then as printed', () => {
    const first = drops[0]
    expect(first).toMatchObject({ floor: 1, catalogId: SURE_FIRST_TROPHY })
    expect(trophyChance(first, {}, 5)).toBe(100)
    expect(trophyChance(first, { [first.catalogId]: 3 }, 5)).toBe(100)
    expect(trophyChance(first, { [first.catalogId]: HAD }, 5)).toBe(first.chance)
    expect(pickBossTrophy(dungeon, 1, () => 0.9999, (d) => trophyChance(d, {}, 5))?.catalogId).toBe(first.catalogId)
  })

  it('grows by the lap, stops at 100, and ends once the hero has had it', () => {
    expect(trophyChance(drop, {}, 5)).toBe(drop.chance)
    expect(trophyChance(drop, { [drop.catalogId]: 2 }, 5)).toBe(drop.chance + 10)
    expect(trophyChance(drop, { [drop.catalogId]: 99 }, 5)).toBe(100)
    expect(trophyChance(drop, { [drop.catalogId]: HAD }, 5)).toBe(drop.chance)
  })

  it('the roll uses the grown chance', () => {
    const roll = () => (drop.chance + 4) / 100
    const only = (d: { catalogId: string; chance: number }) => (d.catalogId === drop.catalogId ? drop.chance + 5 : 0)
    expect(pickBossTrophy(dungeon, drop.floor, roll, only)?.catalogId).toBe(drop.catalogId)
  })
})
