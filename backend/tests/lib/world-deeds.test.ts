import { readFileSync } from 'node:fs'
import path from 'node:path'
import { describe, expect, it } from 'vitest'
import { GOLD_REWARDS, levelScaledReward } from '../../src/lib/game/balance'
import {
  DEED_MIN_SHARE, DEED_NOTCHES, WORLD_DEEDS, deedDayStart, deedPay, deedRound, deedShare, deedTable, parseDeedGo, worldDeed,
} from '../../src/lib/game/world-deeds'

const repo = path.resolve(__dirname, '../../..')
const read = (file: string) => readFileSync(path.join(repo, file), 'utf8')

describe('the deeds table', () => {
  it('names every place once', () => {
    expect(new Set(WORLD_DEEDS.map((d) => d.id)).size).toBe(WORLD_DEEDS.length)
    expect(new Set(WORLD_DEEDS.map((d) => d.spot)).size).toBe(WORLD_DEEDS.length)
  })

  it('has a row for every spot of the app\'s map, under the name the app shows', () => {
    // WorldSpot("Standing Stones", "stones", …); two spots go by another id on the page (WorldDeed.ids).
    const other: Record<string, string> = { chest: 'wreck', dice: 'cross' }
    const map = [...read('Hexbound/Hexbound/Views/Dungeon/OpenWorld/WorldMap.swift')
      .matchAll(/WorldSpot\("([^"]+)", "([^"]+)",/g)]
      .map(([, name, art]) => ({ id: other[art] ?? art, spot: name }))
    expect(map.length).toBeGreaterThan(20)
    const table = WORLD_DEEDS.map(({ id, spot }) => ({ id, spot }))
    const byId = (a: { id: string }, b: { id: string }) => a.id.localeCompare(b.id)
    expect([...table].sort(byId)).toEqual([...map].sort(byId))
  })

  it('opens each place at the level the page opens it and asks the page\'s stamina', () => {
    const page = read('Hexbound/Hexbound/Resources/Deeds/js/data.js')
    const rows = page.split(/\n {4}\{ id: '/).slice(1).map((row) => ({
      id: row.slice(0, row.indexOf("'")),
      level: Number(/\blvl: (\d+)/.exec(row)?.[1]),
      stamina: Number(/\bcost: (\d+), pay:/.exec(row)?.[1]),
    }))
    for (const deed of WORLD_DEEDS) {
      const row = rows.find((r) => r.id === deed.id)
      expect(row, deed.id).toBeDefined()
      expect({ level: deed.level, stamina: deed.stamina }, deed.id).toEqual({ level: row?.level, stamina: row?.stamina })
    }
  })

  it('finds a place by its id and reads back what a go remembers', () => {
    expect(worldDeed('cross')?.spot).toBe('The Crossroads')
    expect(worldDeed('nowhere')).toBeUndefined()
    expect(parseDeedGo({ deed: 'cross', pays: true, level: 30, stamina: 10 })).toEqual({ deed: 'cross', pays: true, level: 30, stamina: 10 })
    expect(parseDeedGo({ deed: 'cross', level: 30 })).toMatchObject({ pays: false, stamina: 0 })
    expect(parseDeedGo({ wall: true, tier: 'gold' })).toBeNull()
    expect(parseDeedGo(null)).toBeNull()
  })
})

describe('what a win pays', () => {
  const cross = worldDeed('cross')!

  it('counts in arena wins at the hero\'s level, gold in fives', () => {
    for (const level of [1, 10, 30, 50]) {
      const pay = deedPay(cross, level)
      expect(pay.gold % 5).toBe(0)
      expect(Math.abs(pay.gold - levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level) * cross.gold)).toBeLessThanOrEqual(2.5)
    }
    expect(deedPay(cross, 30).gold).toBeGreaterThan(deedPay(cross, 1).gold)
  })

  it('pays a banked win its share of the gold and never under half the XP', () => {
    const full = deedPay(cross, 30)
    const third = deedPay(cross, 30, 0.34)
    expect(third.gold).toBeLessThan(full.gold * 0.4)
    expect(third.gold).toBeGreaterThan(0)
    expect(Math.abs(third.xp - full.xp / 2)).toBeLessThanOrEqual(1)
  })

  it('pays a banked win exactly what the page shows in the pot', () => {
    // g-dice.js, the bridge: Math.round(pot * SRV.gold / 5) * 5, with SRV.gold the clean win the app was told.
    const camp = worldDeed('camp')!
    for (let level = 20; level <= 50; level++) {
      for (const notch of [1, 5, 10]) {
        const clean = deedPay(camp, level, 1, notch).gold
        for (const pot of [0.1, 0.25, 0.35, 0.56, 1]) {
          expect(deedPay(camp, level, pot, notch).gold, `level ${level}, notch ${notch}, pot ${pot}`).toBe(Math.round(pot * clean / 5) * 5)
        }
      }
    }
  })

  it('bounds what the app reports', () => {
    expect(deedShare(7)).toBe(1)
    expect(deedShare(-3)).toBe(DEED_MIN_SHARE)
    expect(deedShare(0)).toBe(DEED_MIN_SHARE)
    expect(deedShare(0.6)).toBe(0.6)
    expect(deedShare(Number.NaN)).toBe(1)
    expect(deedShare('1e9')).toBe(1)
    expect(deedShare(undefined)).toBe(1)
    expect(deedPay(cross, 30, 1e9)).toEqual(deedPay(cross, 30))
  })

  it('pays the lantern no gold at all', () => {
    expect(deedPay(worldDeed('lantern')!, 50).gold).toBe(0)
    expect(deedPay(worldDeed('lantern')!, 50).xp).toBeGreaterThan(0)
  })

  it('adds up a round from the places the hero can reach', () => {
    expect(deedRound(1).gold).toBeLessThan(deedRound(10).gold)
    expect(deedRound(50).gold).toBe(WORLD_DEEDS.reduce((sum, d) => sum + deedPay(d, 50).gold, 0))
    expect(deedRound(50).stamina).toBe(WORLD_DEEDS.reduce((sum, d) => sum + d.stamina, 0))
    expect(deedRound(1)).toMatchObject({ stamina: 10 })
  })
})

describe('the table the app is shown', () => {
  it('shows a place that has paid today as free and empty', () => {
    const rows = deedTable(12, new Set(['cross']))
    const cross = rows.find((r) => r.id === 'cross')!
    expect(cross).toMatchObject({ paid_today: true, stamina_cost: 0, gold: 0, xp: 0, unlocked: true })
    const stones = rows.find((r) => r.id === 'stones')!
    expect(stones).toMatchObject({ paid_today: false, stamina_cost: 5, unlocked: true })
    expect(stones.gold).toBe(deedPay(worldDeed('stones')!, 12).gold)
  })

  it('keeps a far place locked', () => {
    expect(deedTable(12, new Set()).find((r) => r.id === 'bell')).toMatchObject({ unlocked: false, unlock_level: 45 })
  })

  it('shows a closed place with the pay of the level it opens at', () => {
    const tower = worldDeed('tower')!
    const shown = (level: number) => deedTable(level, new Set()).find((r) => r.id === 'tower')!
    expect(shown(20)).toMatchObject({ unlocked: false, ...deedPay(tower, 45) })
    expect(shown(50)).toMatchObject({ unlocked: true, ...deedPay(tower, 50) })
  })

  it('starts the day at UTC midnight', () => {
    expect(deedDayStart(new Date('2026-12-26T23:59:59Z')).toISOString()).toBe('2026-12-26T00:00:00.000Z')
  })
})

describe('the ten notches', () => {
  it('shows how many are open, whether one more may open today, and the gold of each', () => {
    const climbs = new Map([['stones', { open: 4, climbedToday: true }], ['pines', { open: 10, climbedToday: false }]])
    const rows = deedTable(30, new Set(['sword']), climbs)
    const row = (id: string) => rows.find((r) => r.id === id)!
    expect(row('stones')).toMatchObject({ notch_open: 4, notch_today: false })
    expect(row('pines')).toMatchObject({ notch_open: 10, notch_today: false })
    expect(row('burrow')).toMatchObject({ notch_open: 1, notch_today: true })
    expect(row('burrow').notch_gold).toHaveLength(10)
    expect(row('burrow').notch_gold[0]).toBe(row('burrow').gold)
    expect(row('burrow').notch_gold[9]).toBe(deedPay(worldDeed('burrow')!, 30, 1, 10).gold)
    // Paid today: nothing on any of them, but a notch may still be opened.
    expect(row('sword')).toMatchObject({ notch_today: true, notch_gold: Array(10).fill(0) })
    // One button and nothing to be good at.
    for (const id of ['lantern', 'rock']) expect(row(id)).toMatchObject({ notch_open: 0, notch_today: false, notch_gold: [] })
  })

  it('the page has a game for every notch of every place that has them', () => {
    const window: { HX: { NOTCH?: Record<string, { at?: unknown[] }>; TOP?: number } } = { HX: {} }
    new Function('window', read('Hexbound/Hexbound/Resources/Deeds/js/notches.js'))(window)
    expect(window.HX.TOP).toBe(DEED_NOTCHES)
    for (const [id, game] of Object.entries(window.HX.NOTCH!)) {
      if (game.at) expect(game.at, id).toHaveLength(DEED_NOTCHES)
    }
  })
})
