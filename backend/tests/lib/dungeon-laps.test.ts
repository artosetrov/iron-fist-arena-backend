import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { isAsleep, lapView, paidWakeUsed, recordBossWin, slainOnLap, wakePrice, wakesFree } from '@/lib/game/dungeon-laps'
import { CRYSTAL_FLOORS, chestCount, splitGold } from '@/lib/game/dungeon-room'
import { DUNGEON_LOOT, HAD, pickBossTrophy, trophyChance } from '@/lib/game/dungeon-loot'
import { ACCOUNT_ONCE, crystalMark } from '@/lib/game/account-once'
import { DUNGEON_LAPS } from '@/lib/game/balance'

const at = (s: string) => new Date(s)
const state = (o = {}) => ({ bossIndex: 10, lap: 1, lapIndex: 10, clearedAt: at('2026-12-25T21:00:00Z'), paidWakeAt: null, ...o })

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
    const second = state({ lap: 2, lapIndex: 3, clearedAt: null })
    expect(slainOnLap(second)).toBe(3)
    expect(lapView('x', second, 10, at('2026-12-26T00:00:00Z'), 10)).toMatchObject({ lap: 2, boss_stamina: 10, slain: 3, is_asleep: false, wakes_at: null })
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
    const tx = { dungeonProgress: { findUnique: vi.fn(async () => ({ bossIndex: 10, completed: true, lap: 2 })), upsert } }
    const win = await recordBossWin(tx as never, { characterId: 'c', dungeonId: 'd', floor: 1, isComplete: false, now: at('2026-12-26T10:00:00Z') })
    expect(win).toEqual({ isFirst: false, lap: 2 })
    expect(upsert.mock.calls[0][0].update).toEqual({ bossIndex: 10, completed: true, lapIndex: 1 })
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
  const drop = drops[0]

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
