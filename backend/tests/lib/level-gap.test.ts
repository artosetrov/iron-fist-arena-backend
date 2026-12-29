import { describe, expect, it } from 'vitest'
import { LEVEL_GAP } from '@/lib/game/balance'
import { levelGap, levelGapView, withLevelGap } from '@/lib/game/level-gap'

describe('a monster above the hero', () => {
  it('at his level or under it nothing changes', () => {
    for (const [hero, foe] of [[20, 20], [20, 14], [50, 1], [1, 1]]) {
      expect(levelGap(hero, foe)).toEqual({ levels: 0, share: 0, hero: 1, foe: 1 })
      expect(levelGapView(levelGap(hero, foe))).toBeNull()
    }
    expect(withLevelGap(100, 80, levelGap(20, 20))).toEqual({ heroHit: 100, foeHit: 80 })
  })
  it('the first level above is free, every next one takes five in a hundred, to half at most', () => {
    expect(LEVEL_GAP).toEqual({ FREE_LEVELS: 1, STEP: 0.05, CAP: 0.5, FROM_LEVEL: 11 })
    expect(levelGap(19, 20).share).toBe(0)
    expect(levelGap(19, 20).levels).toBe(1)
    expect([2, 3, 4, 5, 7, 8, 10, 11, 12, 30].map((g) => levelGap(20, 20 + g).share)).toEqual([0.05, 0.1, 0.15, 0.2, 0.3, 0.35, 0.45, 0.5, 0.5, 0.5])
  })
  it('what the hero loses the monster gains, and a blow always lands', () => {
    const gap = levelGap(13, 20)
    expect(gap).toEqual({ levels: 7, share: 0.3, hero: 0.7, foe: 1.3, even: 19 })
    expect(withLevelGap(100, 80, gap)).toEqual({ heroHit: 70, foeHit: 104 })
    expect(withLevelGap(1, 1, levelGap(1, 50))).toEqual({ heroHit: 1, foeHit: 2 })
    expect(levelGapView(gap)).toEqual({ levels: 7, hero_blow: -30, boss_blow: 30, even_level: 19 })
  })
  it('the level that evens them is the one at which the rule takes nothing, whatever the admin sets', () => {
    for (const FREE_LEVELS of [0, 1, 4]) {
      const cfg = { ...LEVEL_GAP, FREE_LEVELS }
      const even = levelGapView(levelGap(14, 30, cfg))!.even_level!
      expect(levelGap(even, 30, cfg).share).toBe(0)
      expect(levelGap(even - 1, 30, cfg).share).toBeGreaterThan(0)
    }
  })
  it('the Training Camp is left as it is: the rule starts with monsters of level eleven', () => {
    // A new hero of 3 before the Arena Warden of 10: seven levels, and nothing taken.
    for (const [hero, foe] of [[3, 10], [1, 4], [2, 5], [8, 10]]) {
      expect(levelGap(hero, foe)).toEqual({ levels: 0, share: 0, hero: 1, foe: 1 })
      expect(levelGapView(levelGap(hero, foe))).toBeNull()
    }
    expect(levelGap(8, 11)).toEqual({ levels: 3, share: 0.1, hero: 0.9, foe: 1.1, even: 10 })
    // The admin may start it anywhere, from the first boss too.
    expect(levelGap(2, 5, { ...LEVEL_GAP, FROM_LEVEL: 1 }).share).toBe(0.1)
    expect(levelGap(14, 20, { ...LEVEL_GAP, FROM_LEVEL: 21 }).share).toBe(0)
  })
  it('a number from the admin cannot switch its sign or pass nine tenths', () => {
    expect(levelGap(10, 20, { FREE_LEVELS: 0, STEP: 0.5, CAP: 5, FROM_LEVEL: 11 }).share).toBe(0.9)
    expect(levelGap(10, 20, { FREE_LEVELS: -3, STEP: -1, CAP: 0.5, FROM_LEVEL: 11 }).share).toBe(0)
    expect(levelGap(10, 20, { FREE_LEVELS: 99, STEP: 0.05, CAP: 0.5, FROM_LEVEL: 11 }).share).toBe(0)
    expect(levelGap(NaN, 20).share).toBe(0)
  })
})
