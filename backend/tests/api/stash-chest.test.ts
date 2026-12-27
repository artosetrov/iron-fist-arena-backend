import { beforeEach, describe, expect, it, vi } from 'vitest'
import type { NextRequest } from 'next/server'
import { makeNextRequest } from '../helpers/next-request'

const { auth, prismaMock } = vi.hoisted(() => ({
  auth: vi.fn(async (): Promise<{ id: string } | null> => ({ id: 'u1' })),
  prismaMock: { $transaction: vi.fn(), character: { findUnique: vi.fn(async () => ({ userId: 'u1' })) } },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: auth }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))

import { POST as buy } from '@/app/api/stash/buy/route'
import { POST as deposit } from '@/app/api/stash/deposit/route'
import { STASH_CHESTS } from '@/lib/game/balance'
import { chestCost, chestOffers, chestSlots } from '@/lib/game/stash-chest'

function account(gold: number, tier: number, stored = 0) {
  const db = { gold, tier, stored, bag: 1 }
  const tx = {
    $queryRawUnsafe: vi.fn(async (sql: string) =>
      sql.includes('equipment_inventory')
        ? [{ id: 'e1', character_id: 'c1', item_id: 'i1', upgrade_level: 3, durability: 50, max_durability: 100, rolled_stats: null, is_equipped: false }]
        : [{ gold: db.gold }]),
    stashChest: {
      findUnique: vi.fn(async () => (db.tier ? { tier: db.tier } : null)),
      upsert: vi.fn(async ({ update }: { update: { tier: number } }) => { db.tier = update.tier }),
    },
    stashItem: { count: vi.fn(async () => db.stored), create: vi.fn(async () => { db.stored++ }) },
    equipmentInventory: { delete: vi.fn(async () => { db.bag-- }) },
    user: { update: vi.fn(async ({ data }: { data: { gold: { decrement: number } } }) => ({ gold: (db.gold -= data.gold.decrement) })) },
  }
  prismaMock.$transaction.mockImplementation(async (fn: (t: typeof tx) => unknown) => fn(tx))
  return db
}
const post = (route: (req: NextRequest) => Promise<Response>, body: unknown) => route(makeNextRequest('http://t/api/stash', { method: 'POST', body: JSON.stringify(body) }))

beforeEach(() => auth.mockResolvedValue({ id: 'u1' }))

describe('the four chests', () => {
  it('grow, and stepping up costs the same as buying the big one at once', () => {
    for (let i = 1; i < STASH_CHESTS.length; i++) {
      expect(STASH_CHESTS[i].slots).toBeGreaterThan(STASH_CHESTS[i - 1].slots)
      expect(STASH_CHESTS[i].price).toBeGreaterThan(STASH_CHESTS[i - 1].price)
    }
    expect([1, 2, 3, 4].reduce((sum, t) => sum + (chestCost(t - 1, t) ?? 0), 0)).toBe(chestCost(0, 4))
    expect(chestSlots(4)).toBe(100) // what the free chest held: nothing falls out
  })
  it('offers nothing at or below the one owned', () => {
    expect(chestOffers(2).map((c) => c.cost)).toEqual([null, null, 12000, 39000])
    expect(chestCost(0, 5)).toBeNull()
    expect(chestSlots(0)).toBe(0)
  })
})

describe('POST /api/stash/buy', () => {
  it('takes the price and gives the chest', async () => {
    const db = account(2000, 0)
    const res = await post(buy, { tier: 1 })
    expect(res.status).toBe(200)
    expect(await res.json()).toMatchObject({ gold: 500, chestTier: 1, maxSlots: 20 })
    expect(db).toMatchObject({ gold: 500, tier: 1 })
  })
  it('charges the difference for a bigger one', async () => {
    const db = account(5000, 1)
    expect((await post(buy, { tier: 2 })).status).toBe(200)
    expect(db).toMatchObject({ gold: 500, tier: 2 })
  })
  it.each([
    ['too little gold', 1499, 0, 1, 'NOT_ENOUGH_GOLD'],
    ['the same chest twice', 99999, 1, 1, 'ALREADY_OWNED'],
    ['a smaller one', 99999, 3, 2, 'ALREADY_OWNED'],
  ])('refuses %s and takes nothing', async (_, gold, tier, wanted, code) => {
    const db = account(gold, tier)
    const res = await post(buy, { tier: wanted })
    expect(res.status).toBe(400)
    expect((await res.json()).code).toBe(code)
    expect(db).toMatchObject({ gold, tier })
  })
  it.each([0, 5, -1, 1.5, '1', null])('refuses the tier %s', async (tier) => {
    const db = account(99999, 0)
    expect((await post(buy, { tier })).status).toBe(400)
    expect(db.gold).toBe(99999)
  })
  it('needs a login', async () => {
    auth.mockResolvedValue(null)
    expect((await post(buy, { tier: 1 })).status).toBe(401)
  })
})

describe('POST /api/stash/deposit', () => {
  const body = { character_id: 'c1', equipment_id: 'e1' }
  it('needs a chest', async () => {
    const db = account(0, 0)
    expect((await (await post(deposit, body)).json()).code).toBe('NO_CHEST')
    expect(db.bag).toBe(1)
  })
  it('stops at the size of the chest', async () => {
    const db = account(0, 1, 20)
    expect((await (await post(deposit, body)).json()).code).toBe('STASH_FULL')
    expect(db.bag).toBe(1)
  })
  it('puts the thing in', async () => {
    const db = account(0, 1, 19)
    expect((await post(deposit, body)).status).toBe(200)
    expect(db).toMatchObject({ bag: 0, stored: 20 })
  })
})
