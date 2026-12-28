import { describe, expect, it, vi } from 'vitest'
import {
  HERO_HALLS, dungeonHallFor, foughtUnderBloodMoon, grantDungeonClearHall, grantHalls, heroHallByKey, isBloodMoon,
  levelHall, shownHall, syncEarnedHalls, wornHall,
} from '../../src/lib/game/hero-halls'
import { IAP_PRODUCTS } from '../../src/lib/game/balance'
import { APPLE_TO_INTERNAL_PRODUCT_ID } from '../../src/lib/apple-iap'
import { WORLD_DEEDS } from '../../src/lib/game/world-deeds'

/** An account's halls, dungeons and deeds, enough for the grants. */
function fakeDb(o: { halls?: string[]; cleared?: string[]; open?: string[]; deeds?: string[] } = {}) {
  const halls = new Set(o.halls ?? [])
  return {
    halls,
    db: {
      cosmetic: {
        findMany: vi.fn(async (q: { where: { refId?: { in: string[] } } }) =>
          [...halls].filter((k) => !q.where.refId || q.where.refId.in.includes(k)).map((refId) => ({ refId }))),
        createMany: vi.fn(async ({ data }: { data: { refId: string }[] }) => { data.forEach((d) => halls.add(d.refId)) }),
      },
      dungeonProgress: { findMany: vi.fn(async () => (o.cleared ?? []).map((dungeonId) => ({ dungeonId }))) },
      dungeon: { findMany: vi.fn(async () => (o.open ?? []).map((slug) => ({ slug }))) },
      minigameSession: { findMany: vi.fn(async () => (o.deeds ?? []).map((deed) => ({ secretData: { deed, level: 50 } }))) },
    } as never,
  }
}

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
  it('holds the 38 halls the server hands out (the four class rooms are the app\'s)', () => {
    expect(HERO_HALLS).toHaveLength(38)
  })
  it('knows the hall a hero really wears', () => {
    expect(wornHall(null, 30)).toBeNull()
    expect(wornHall('cell', 30)).toBe('cell')
    expect(wornHall('throne', 12)).toBeNull()
    expect(wornHall('spider', 1)).toBe('spider')
    expect(wornHall('retired-key', 12)).toBeNull()
  })
  it('ties every real-money hall to a product, and back', () => {
    for (const h of HERO_HALLS) {
      if (h.source.kind !== 'iap') continue
      const product = IAP_PRODUCTS[h.source.productId]
      expect(product?.hall).toBe(h.key)
      expect(product?.gems).toBe(0)
      expect(product?.gold).toBe(0)
      expect(Object.values(APPLE_TO_INTERNAL_PRODUCT_ID)).toContain(h.source.productId)
    }
    const sold = Object.values(IAP_PRODUCTS).flatMap((p) => p.hall ?? [])
    expect(sold).toHaveLength(6)
    for (const key of sold) expect(heroHallByKey(key)?.source.kind).toBe('iap')
  })
  it('gives a cleared dungeon\'s lair once', async () => {
    expect(dungeonHallFor('frozen_abyss')).toBe('frozen-abyss')
    const { db, halls } = fakeDb()
    expect(await grantDungeonClearHall(db, 'u', 'frozen_abyss')).toEqual([{ key: 'frozen-abyss', name: 'Frozen Abyss' }])
    expect(await grantDungeonClearHall(db, 'u', 'frozen_abyss')).toEqual([])
    expect(await grantDungeonClearHall(db, 'u', 'no_such_place')).toEqual([])
    expect([...halls]).toEqual(['frozen-abyss'])
  })
  it('never grants an unknown key', async () => {
    const { db } = fakeDb()
    expect(await grantHalls(db, 'u', ['nope'])).toEqual([])
  })
  it('catches up: lairs, then every dungeon, then every deed', async () => {
    const some = fakeDb({ cleared: ['training_camp'], open: ['training_camp', 'frozen_abyss'] })
    expect([...await syncEarnedHalls(some.db, 'u')]).toEqual(['training-camp'])
    // A dungeon without a lair hall does not stand in the way.
    const all = fakeDb({ cleared: ['training_camp', 'frozen_abyss'], open: ['training_camp', 'frozen_abyss', 'seasonal_x'] })
    expect(await syncEarnedHalls(all.db, 'u')).toContain('dragon')
    const almost = fakeDb({ deeds: WORLD_DEEDS.slice(1).map((d) => d.id) })
    expect(await syncEarnedHalls(almost.db, 'u')).not.toContain('eyes')
    const deeds = fakeDb({ deeds: WORLD_DEEDS.map((d) => d.id) })
    expect(await syncEarnedHalls(deeds.db, 'u')).toContain('eyes')
  })
  it('sees the same Blood Moon as the city', () => {
    const at = (slot: number, s = 0) => new Date((slot * 180 + s) * 1000)
    // CityWeather.order: skull, storm, skull, BLOOD, skull, fog, skull, ash.
    expect([0, 1, 2, 3, 4, 5, 6, 7, 11].map((s) => isBloodMoon(at(s)))).toEqual(
      [false, false, false, true, false, false, false, false, true])
    expect(foughtUnderBloodMoon(at(3, 170), at(4, 60))).toBe(true)
    expect(foughtUnderBloodMoon(at(2, 10), at(4, 60))).toBe(true)
    expect(foughtUnderBloodMoon(at(4), at(6))).toBe(false)
  })
})
