/**
 * Daily rewards are the account's (2026-12-28): a hero who is deleted does not
 * take the memory of them with him, and nothing pays twice in a day.
 */
import { describe, expect, it } from 'vitest'
import {
  ACCOUNT_DAY, ACCOUNT_USES, ANY_NOTCH_MARK, claimAccountDay, claimAccountUse, deedNotchMark, deedPaidMark, MOST_USES_A_DAY,
  readNotchMark, takenToday, usesToday,
} from '@/lib/game/account-day'
import { ACCOUNT_ONCE, crystalMark, findMark } from '@/lib/game/account-once'
import { FIND_PLACES } from '@/lib/game/dungeon-finds'
import { HEROES_A_DAY, HERO_SLOTS, takeHeroSlot } from '@/lib/game/hero-slots'
import { countRidesToday, markRideUsed } from '@/lib/game/runaway-cart-store'
import { DEED_NOTCHES, WORLD_DEEDS } from '@/lib/game/world-deeds'
import { FIND_KINDS, PAYING_WALKERS, findMark as roadMark } from '@/lib/game/world-finds'
import { markTable } from '../helpers/account-marks'

const DUNGEONS = [
  'training_camp', 'desecrated_catacombs', 'volcanic_forge', 'fungal_grotto', 'scorched_mines', 'frozen_abyss',
  'realm_of_light', 'shadow_realm', 'clockwork_citadel', 'abyssal_depths', 'infernal_throne',
]
const evening = new Date('2026-12-28T23:59:59Z')
const midnight = new Date('2026-12-29T00:00:00Z')

describe('a day\'s reward', () => {
  it('is had once a UTC day, and again the next', async () => {
    const milestoneClaim = markTable()
    const tx = { milestoneClaim } as never
    expect(await claimAccountDay(tx, 'me', ACCOUNT_DAY.tavernVial, evening)).toBe(true)
    expect(await claimAccountDay(tx, 'me', ACCOUNT_DAY.tavernVial, evening)).toBe(false)
    expect(await claimAccountDay(tx, 'me', ACCOUNT_DAY.tavernFind, evening)).toBe(true)
    expect(await claimAccountDay(tx, 'somebody', ACCOUNT_DAY.tavernVial, evening)).toBe(true)
    expect([...await takenToday(tx, 'me', [ACCOUNT_DAY.tavernVial, ACCOUNT_DAY.tribute], evening)]).toEqual([ACCOUNT_DAY.tavernVial])

    expect((await takenToday(tx, 'me', [ACCOUNT_DAY.tavernVial], midnight)).size).toBe(0)
    expect(await claimAccountDay(tx, 'me', ACCOUNT_DAY.tavernVial, midnight)).toBe(true)
    // The date moved: no second row.
    expect(milestoneClaim.rows.filter((r) => r.userId === 'me')).toHaveLength(2)
  })

  it('a few times a day: counted, stopped at the limit, counted anew at midnight', async () => {
    const tx = { milestoneClaim: markTable() } as never
    const use = (now: Date) => claimAccountUse(tx, 'me', ACCOUNT_USES.mineRide, 3, now)
    expect([await use(evening), await use(evening), await use(evening), await use(evening)]).toEqual([true, true, true, false])
    expect(await usesToday(tx, 'me', ACCOUNT_USES.mineRide, evening)).toBe(3)
    expect(await usesToday(tx, 'me', ACCOUNT_USES.heroMade, evening)).toBe(0)
    expect(await usesToday(tx, 'me', ACCOUNT_USES.mineRide, midnight)).toBe(0)
    expect(await use(midnight)).toBe(true)
  })

  it('gives every mark a number of its own', () => {
    const uses = Object.values(ACCOUNT_USES).flatMap((first) => Array.from({ length: MOST_USES_A_DAY }, (_, i) => first - i))
    const notches = WORLD_DEEDS.flatMap((d) => Array.from({ length: DEED_NOTCHES }, (_, i) => deedNotchMark(d.mark, i + 1)))
    const once = [
      ...Object.values(ACCOUNT_ONCE),
      ...DUNGEONS.flatMap((d) => Array.from({ length: 10 }, (_, i) => crystalMark(d, i + 1)!)),
      ...DUNGEONS.flatMap((d) => Array.from({ length: FIND_PLACES + 1 }, (_, i) => findMark(d, i)!)),
    ]
    const road = [...FIND_KINDS.flatMap((kind) => Array.from({ length: kind.places }, (_, i) => `${kind.id}-${i}`)), ...PAYING_WALKERS]
    const all = [
      ...once, ...Object.values(ACCOUNT_DAY), ...uses, ...WORLD_DEEDS.map((d) => deedPaidMark(d.mark)), ...notches,
      ...road.map((id) => roadMark(id)!),
    ]
    expect(new Set(all).size).toBe(all.length)
    expect(Math.max(...all)).toBeLessThan(0)
    for (const d of WORLD_DEEDS) expect(d.mark > 0 && d.mark < 100, d.id).toBe(true)
    for (const kind of FIND_KINDS) expect(kind.places, kind.id).toBeLessThanOrEqual(10)
    // Every notch reads back, and only notches are read as notches.
    expect(readNotchMark(deedNotchMark(99, 10))).toEqual({ place: 99, notch: 10 })
    const isNotchMark = (n: number) => n < ANY_NOTCH_MARK.lt && n > ANY_NOTCH_MARK.gt
    expect(all.filter(isNotchMark)).toEqual(notches)
  })
})

describe('the mine\'s rides', () => {
  it('counts the paid ones on the account and the open ones on its heroes', async () => {
    const open = { count: async () => 1 }
    const tx = { milestoneClaim: markTable(), minigameSession: open, $queryRawUnsafe: async () => [] } as never
    await markRideUsed(tx, 'me', evening)
    await markRideUsed(tx, 'me', evening)
    expect(await countRidesToday(tx, 'me', evening, { open: false })).toBe(2)
    expect(await countRidesToday(tx, 'me', evening, { open: true })).toBe(3)
    expect(await countRidesToday(tx, 'me', midnight, { open: false })).toBe(0)
  })
})

describe('a place for a new hero', () => {
  const tx = (alive: number, milestoneClaim = markTable()) =>
    ({ milestoneClaim, character: { count: async () => alive }, $queryRawUnsafe: async () => [] }) as never

  it('is there while a slot is free, whoever was deleted, ten times a day', async () => {
    const day = markTable()
    expect(await takeHeroSlot(tx(HERO_SLOTS, day), 'me', evening)).toBe('full')
    for (let i = 0; i < HEROES_A_DAY; i++) expect(await takeHeroSlot(tx(0, day), 'me', evening)).toBe('ok')
    expect(await takeHeroSlot(tx(0, day), 'me', evening)).toBe('enough_today')
    expect(await takeHeroSlot(tx(0, day), 'me', midnight)).toBe('ok')
  })
})
