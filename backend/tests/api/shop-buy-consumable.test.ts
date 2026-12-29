import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

/**
 * The day's second large stamina potion costs more (Art, 2026-12-28). The app
 * sends what it showed; one that does not know the rule pays the flat price.
 */
const { tx, prismaMock } = vi.hoisted(() => {
  const tx = {
    $queryRawUnsafe: vi.fn(),
    character: { findUnique: vi.fn() },
    walletLedger: { findFirst: vi.fn() },
    user: { update: vi.fn() },
    consumableInventory: { upsert: vi.fn() },
  }
  return { tx, prismaMock: { $transaction: vi.fn((run: (t: typeof tx) => unknown) => run(tx)) } }
})

vi.mock('@prisma/client', () => ({ ConsumableType: {} }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'me' })) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true), shopRateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/daily-quests', () => ({ updateDailyQuestProgress: vi.fn() }))
vi.mock('@/lib/game/weekly-challenges', () => ({ updateWeeklyChallengeProgress: vi.fn() }))
vi.mock('@/lib/game/config', () => ({ getGameConfig: vi.fn(async (_key: string, fallback: unknown) => fallback) }))

import { POST } from '@/app/api/shop/buy-consumable/route'
import { dayPrice, dayTotal } from '@/lib/game/consumable-pricing'

const buy = (body: Record<string, unknown>) =>
  POST(makeNextRequest('http://localhost/api/shop/buy-consumable', {
    method: 'POST',
    body: JSON.stringify({ character_id: 'hero', ...body }),
  }))

const paid = () => tx.user.update.mock.calls[0]?.[0].data

beforeEach(() => {
  vi.clearAllMocks()
  tx.$queryRawUnsafe.mockResolvedValue([{ id: 'me', gold: 20_000 }])
  tx.character.findUnique.mockResolvedValue({ userId: 'me' })
  tx.walletLedger.findFirst.mockResolvedValue(null)
  tx.user.update.mockResolvedValue({ gold: 1, gems: 2 })
  tx.consumableInventory.upsert.mockResolvedValue({ quantity: 1 })
})

describe('the large stamina potion within a day', () => {
  it('adds up: the first at its price, the rest dearer', () => {
    expect(dayTotal(dayPrice(2000, 4000, false), 1)).toBe(2000)
    expect(dayTotal(dayPrice(2000, 4000, false), 3)).toBe(10_000)
    expect(dayTotal(dayPrice(2000, 4000, true), 2)).toBe(8000)
  })

  it('sells the first of the day for 2,000 under a reason of its own', async () => {
    const res = await buy({ consumable_type: 'stamina_potion_large', expected_cost: 2000 })
    expect(res.status).toBe(200)
    expect((await res.json()).cost).toBe(2000)
    expect(paid()).toMatchObject({ gold: { decrement: 2000 }, walletReason: 'shop_potion_large', walletCharacterId: 'hero' })
  })

  it('asks 4,000 for the second, and looks only at this hero since midnight UTC', async () => {
    tx.walletLedger.findFirst.mockResolvedValue({ id: 1n })
    const res = await buy({ consumable_type: 'stamina_potion_large', expected_cost: 4000 })
    expect(res.status).toBe(200)
    expect(paid().gold).toEqual({ decrement: 4000 })
    const { where } = tx.walletLedger.findFirst.mock.calls[0][0]
    expect(where).toMatchObject({ userId: 'me', characterId: 'hero', reason: 'shop_potion_large' })
    expect(where.createdAt.gte.getUTCHours()).toBe(0)
  })

  it('takes nothing when the app showed another price', async () => {
    tx.walletLedger.findFirst.mockResolvedValue({ id: 1n })
    const res = await buy({ consumable_type: 'stamina_potion_large', expected_cost: 2000 })
    expect(res.status).toBe(409)
    expect((await res.json()).code).toBe('PRICE_CHANGED')
    expect(tx.user.update).not.toHaveBeenCalled()
  })

  it('charges an older app the flat price it showed', async () => {
    tx.walletLedger.findFirst.mockResolvedValue({ id: 1n })
    const res = await buy({ consumable_type: 'stamina_potion_large', quantity: 2 })
    expect(res.status).toBe(200)
    expect(paid().gold).toEqual({ decrement: 4000 })
  })

  it('leaves the other potions flat', async () => {
    const res = await buy({ consumable_type: 'stamina_potion_medium', quantity: 3, expected_cost: 750 })
    expect(res.status).toBe(200)
    expect(paid()).toMatchObject({ gold: { decrement: 750 }, walletReason: 'shop_potion' })
    expect(tx.walletLedger.findFirst).not.toHaveBeenCalled()
  })

  it('refuses a purse that covers the first but not the pair', async () => {
    tx.$queryRawUnsafe.mockResolvedValue([{ id: 'me', gold: 5000 }])
    const res = await buy({ consumable_type: 'stamina_potion_large', quantity: 2, expected_cost: 6000 })
    expect(res.status).toBe(400)
    expect(tx.user.update).not.toHaveBeenCalled()
  })
})
