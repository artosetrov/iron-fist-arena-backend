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
    expect(LEVEL_GAP).toEqual({ FREE_LEVELS: 1, STEP: 0.05, CAP: 0.5 })
    expect(levelGap(19, 20).share).toBe(0)
    expect(levelGap(19, 20).levels).toBe(1)
    expect([2, 3, 4, 5, 7, 8, 10, 11, 12, 30].map((g) => levelGap(20, 20 + g).share)).toEqual([0.05, 0.1, 0.15, 0.2, 0.3, 0.35, 0.45, 0.5, 0.5, 0.5])
  })
  it('what the hero loses the monster gains, and a blow always lands', () => {
    const gap = levelGap(13, 20)
    expect(gap).toEqual({ levels: 7, share: 0.3, hero: 0.7, foe: 1.3 })
    expect(withLevelGap(100, 80, gap)).toEqual({ heroHit: 70, foeHit: 104 })
    expect(withLevelGap(1, 1, levelGap(1, 50))).toEqual({ heroHit: 1, foeHit: 2 })
    expect(levelGapView(gap)).toEqual({ levels: 7, hero_blow: -30, boss_blow: 30 })
  })
  it('a number from the admin cannot switch its sign or pass nine tenths', () => {
    expect(levelGap(10, 20, { FREE_LEVELS: 0, STEP: 0.5, CAP: 5 }).share).toBe(0.9)
    expect(levelGap(10, 20, { FREE_LEVELS: -3, STEP: -1, CAP: 0.5 }).share).toBe(0)
    expect(levelGap(10, 20, { FREE_LEVELS: 99, STEP: 0.05, CAP: 0.5 }).share).toBe(0)
    expect(levelGap(NaN, 20).share).toBe(0)
  })
})
