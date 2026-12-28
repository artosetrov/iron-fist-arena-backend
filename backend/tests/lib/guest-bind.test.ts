import { beforeEach, describe, expect, it, vi } from 'vitest'

const { mockConfig, prismaMock } = vi.hoisted(() => ({
  mockConfig: vi.fn(),
  prismaMock: { user: { findUnique: vi.fn() }, character: { aggregate: vi.fn() } },
}))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/game/live-config', () => ({ getGuestBindConfig: mockConfig }))

import { guestBindOffer, guestWall, refuseWalledGuest, wallDay } from '@/lib/game/guest-bind'
import { GUEST_BIND, IAP_PRODUCTS } from '@/lib/game/balance'

const config = { ...GUEST_BIND, WALL_FROM_DAY: 20270110 } as { -readonly [K in keyof typeof GUEST_BIND]: number }
const day = (text: string) => new Date(`${text}T12:00:00.000Z`)
const old = (topLevel: number) => ({ createdAt: day('2026-12-01'), topLevel })
const fresh = (topLevel: number) => ({ createdAt: day('2027-01-11'), topLevel })

describe('wallDay', () => {
  it('reads a day and nothing else', () => {
    expect(wallDay(20270110)?.toISOString()).toBe('2027-01-10T00:00:00.000Z')
    for (const junk of [0, 5, 20271340, 20270230, 20270110.5, NaN]) expect(wallDay(junk)).toBeNull()
  })
})

describe('guestWall', () => {
  it('ships switched off', () => {
    expect(GUEST_BIND.WALL_FROM_DAY).toBe(0)
    expect(guestWall(fresh(50), GUEST_BIND as never, day('2027-02-01')).closed).toBe(false)
  })
  it('does not stand before its day', () => {
    expect(guestWall(old(9), config, day('2027-01-09'))).toEqual({ level: null, graceEndsAt: null, closed: false })
  })
  it('stops a new guest at the level, not before', () => {
    expect(guestWall(fresh(4), config, day('2027-01-12'))).toMatchObject({ level: 5, closed: false })
    expect(guestWall(fresh(5), config, day('2027-01-12'))).toMatchObject({ level: 5, closed: true })
  })
  it('gives an old guest a week with the gift, then closes', () => {
    const during = guestBindOffer(old(9), config, day('2027-01-16'))
    expect(during).toMatchObject({ closed: false, wallLevel: null, giftGold: 1500, giftGems: 50, giftEndsAt: '2027-01-17T00:00:00.000Z' })
    expect(guestBindOffer(old(9), config, day('2027-01-17'))).toMatchObject({ closed: true, giftGold: 0, giftGems: 0, giftEndsAt: null })
  })
})

describe('the gift stays small beside what is sold', () => {
  it('is under the starter bundle in gold and in gems', () => {
    expect(GUEST_BIND.GIFT_GOLD).toBeLessThan(IAP_PRODUCTS.starter_bundle.gold)
    expect(GUEST_BIND.GIFT_GEMS).toBeLessThan(IAP_PRODUCTS.starter_bundle.gems)
  })
})

describe('refuseWalledGuest', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockConfig.mockResolvedValue(config)
    prismaMock.user.findUnique.mockResolvedValue({ authProvider: 'anonymous', createdAt: day('2027-01-11') })
    prismaMock.character.aggregate.mockResolvedValue({ _max: { level: 5 } })
  })
  const now = day('2027-01-12')

  it('answers 403 with a code the app knows', async () => {
    const answer = await refuseWalledGuest('u', now)
    expect(answer?.status).toBe(403)
    await expect(answer?.json()).resolves.toMatchObject({ code: 'GUEST_BIND_REQUIRED' })
  })
  it('never stops an account', async () => {
    prismaMock.user.findUnique.mockResolvedValue({ authProvider: 'apple', createdAt: day('2027-01-11') })
    await expect(refuseWalledGuest('u', now)).resolves.toBeNull()
  })
  it('asks the database nothing while the wall is off', async () => {
    mockConfig.mockResolvedValue(GUEST_BIND)
    await expect(refuseWalledGuest('u', now)).resolves.toBeNull()
    expect(prismaMock.user.findUnique).not.toHaveBeenCalled()
  })
  it('lets the player through when it cannot be read', async () => {
    mockConfig.mockRejectedValue(new Error('down'))
    await expect(refuseWalledGuest('u', now)).resolves.toBeNull()
  })
})
