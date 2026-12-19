import { describe, expect, it } from 'vitest'
import { HERO_HALLS, heroHallByKey, levelHall, shownHall } from '../../src/lib/game/hero-halls'

describe('hero halls', () => {
  it('opens a hall every ten levels', () => {
    expect(levelHall(1)).toBe('cell')
    expect(levelHall(9)).toBe('cell')
    expect(levelHall(10)).toBe('barracks')
    expect(levelHall(25)).toBe('war-chamber')
    expect(levelHall(39)).toBe('throne')
    expect(levelHall(50)).toBe('hoard')
  })
  it('shows the worn hall, falling back to the level hall', () => {
    expect(shownHall(null, 18)).toBe('barracks')
    expect(shownHall('crypt', 3)).toBe('crypt')
    expect(shownHall('cell', 30)).toBe('cell')
    expect(shownHall('throne', 12)).toBe('barracks')
    expect(shownHall('retired-key', 12)).toBe('barracks')
  })
  it('has unique keys and priced shop halls', () => {
    expect(new Set(HERO_HALLS.map((h) => h.key)).size).toBe(HERO_HALLS.length)
    for (const h of HERO_HALLS) {
      if (h.source.kind === 'shop') expect(h.source.price).toBeGreaterThan(0)
    }
    expect(heroHallByKey('sanctum')?.source.kind).toBe('shop')
  })
})
