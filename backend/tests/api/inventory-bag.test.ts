import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'
import { fakeBagDb } from '../helpers/bag-db'

// The routes of the bag's grid, the inventory read that moves a hero onto it,
// and the shop and the chest for a hero who is on it.

const { mockGetAuthUser, mockRateLimit, mockIsFeatureOpen, held } = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  mockRateLimit: vi.fn(),
  mockIsFeatureOpen: vi.fn(),
  held: { db: null as unknown },
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: mockGetAuthUser }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: mockRateLimit, shopRateLimit: mockRateLimit }))
vi.mock('@/lib/game/feature-flags', () => ({ isFeatureOpen: mockIsFeatureOpen }))
vi.mock('@/lib/prisma', () => ({
  prisma: new Proxy({}, { get: (_target, key) => (held.db as { prisma: Record<string | symbol, unknown> }).prisma[key] }),
}))
vi.mock('@/lib/game/daily-quests', () => ({ updateDailyQuestProgress: vi.fn(async () => {}) }))
vi.mock('@/lib/game/weekly-challenges', () => ({ updateWeeklyChallengeProgress: vi.fn(async () => {}) }))
vi.mock('@/lib/game/tutorial', () => ({ updateTutorialQuestProgress: vi.fn(async () => {}) }))
vi.mock('@/lib/game/item-discoveries', () => ({ rememberItems: vi.fn(async () => {}) }))
vi.mock('@/lib/game/item-balance', () => ({ getUpgradeStatBonus: vi.fn(async () => 0.05) }))

import { GET as readInventory } from '@/app/api/inventory/route'
import { POST as move } from '@/app/api/inventory/bag/move/route'
import { POST as sort } from '@/app/api/inventory/bag/sort/route'
import { POST as buyRow } from '@/app/api/inventory/bag/row/route'
import { POST as sellJunk } from '@/app/api/inventory/bag/sell-junk/route'
import { POST as leave } from '@/app/api/inventory/bag/leave/route'
import { POST as expand } from '@/app/api/inventory/expand/route'
import { POST as shopBuy } from '@/app/api/shop/buy/route'
import { POST as withdraw } from '@/app/api/stash/withdraw/route'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'

type Fake = ReturnType<typeof fakeBagDb>
type Route = (req: ReturnType<typeof makeNextRequest>) => Promise<Response>

function use(db: Fake): Fake {
  held.db = db
  return db
}

async function post(route: Route, body: Record<string, unknown>) {
  const res = await route(makeNextRequest('http://localhost/api/x', {
    method: 'POST',
    headers: { 'content-type': 'application/json' },
    body: JSON.stringify(body),
  }))
  return { status: res.status, body: await res.json() }
}

async function read(query: string) {
  const res = await readInventory(makeNextRequest(`http://localhost/api/inventory?${query}`))
  return { status: res.status, body: await res.json() }
}

beforeEach(() => {
  mockGetAuthUser.mockResolvedValue({ id: 'me' })
  mockRateLimit.mockResolvedValue(true)
  mockIsFeatureOpen.mockResolvedValue(true)
})

describe('the door of the grid\'s routes', () => {
  it('nobody, too often, no hero named', async () => {
    use(fakeBagDb({ grid: true, rows: 5 }))
    mockGetAuthUser.mockResolvedValueOnce(null)
    expect((await post(sort, { character_id: 'hero' })).status).toBe(401)
    mockRateLimit.mockResolvedValueOnce(false)
    expect((await post(sort, { character_id: 'hero' })).status).toBe(429)
    expect((await post(sort, {})).status).toBe(400)
  })

  it('is shut while the flag is: nothing is read and nothing is written', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 5, gold: 9999 }))
    mockIsFeatureOpen.mockResolvedValue(false)
    for (const route of [move, sort, buyRow, sellJunk, leave]) {
      expect(await post(route, { character_id: 'hero', id: 'x', x: 0, y: 0, inventory_id: 'x' }))
        .toMatchObject({ status: 403, body: { code: 'BAG_CLOSED' } })
    }
    expect(mockIsFeatureOpen).toHaveBeenCalledWith('bag_grid', 'me')
    expect(db.prisma.$transaction).not.toHaveBeenCalled()
    expect(db.user.gold).toBe(9999)
  })

  it('another player\'s hero, and a hero off the grid', async () => {
    use(fakeBagDb({ grid: true, rows: 5, owner: 'someone-else' }))
    expect(await post(sort, { character_id: 'hero' })).toMatchObject({ status: 403, body: { code: 'FORBIDDEN' } })
    use(fakeBagDb({ grid: false }))
    expect(await post(sort, { character_id: 'hero' })).toMatchObject({ status: 409, body: { code: 'BAG_OFF' } })
    expect(await post(sort, { character_id: 'nobody' })).toMatchObject({ status: 404, body: { code: 'NOT_FOUND' } })
  })

  it('a failure nobody named is a 500 with nothing of it shown', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 5 }))
    vi.spyOn(console, 'error').mockImplementation(() => {})
    db.prisma.$transaction.mockRejectedValueOnce(new Error('connection lost at 10.0.0.7'))
    expect(await post(sort, { character_id: 'hero' })).toEqual({ status: 500, body: { error: 'Something went wrong' } })
  })
})

describe('the routes', () => {
  it('move', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 5 }))
    const helm = db.give('helm', [0, 0])
    db.give('sword', [3, 0])
    expect(await post(move, { character_id: 'hero', id: helm.id, x: 2, y: 0 })).toMatchObject({ status: 409, body: { code: 'NO_FIT' } })
    const moved = await post(move, { character_id: 'hero', id: helm.id, x: 4, y: 0 })
    expect(moved.status).toBe(200)
    expect(moved.body.gear).toContainEqual({ id: helm.id, x: 4, y: 0 })
    expect(moved.body.bag).toMatchObject({ cols: 6, rows: 5 })
  })

  it('a row: paid once, counted for the quests, and the quests cannot undo it', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 5, gold: 2500 }))
    vi.spyOn(console, 'error').mockImplementation(() => {})
    vi.mocked(updateDailyQuestProgress).mockRejectedValueOnce(new Error('quests are down'))
    const bought = await post(buyRow, { character_id: 'hero' })
    expect(bought).toMatchObject({ status: 200, body: { gold: 500, paid: 2000, bag: { rows: 6, nextRowPrice: 3000 } } })
    expect(updateDailyQuestProgress).toHaveBeenCalledWith(expect.anything(), 'hero', 'gold_spent', 2000)
    expect(await post(buyRow, { character_id: 'hero' })).toMatchObject({ status: 400, body: { code: 'NOT_ENOUGH_GOLD' } })
    expect(db.hero.bagRows).toBe(6)
  })

  it('sell junk and leave it', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 3 }))
    for (let col = 0; col < 6; col += 1) db.give('sword', [col, 0], { rarity: col < 2 ? 'common' : 'rare', sellPrice: 30 })
    const helm = db.give('helm')
    const plate = db.give('plate')
    const sold = await post(sellJunk, { character_id: 'hero' })
    expect(sold).toMatchObject({ status: 200, body: { sold: 2, soldFor: 60, gold: 60 } })
    expect(sold.body.catalogIds).toBeUndefined()
    // six cells came free: the bigger of the two at his feet takes them
    expect([plate.bagX, plate.bagY]).toEqual([0, 0])
    expect(sold.body.bag.loose.map((thing: { id: string }) => thing.id)).toEqual([helm.id])
    const left = await post(leave, { character_id: 'hero', inventory_id: helm.id })
    expect(left).toMatchObject({ status: 200, body: { shard: { tier: 'rare', amount: 1 }, bag: { loose: [] } } })
    expect(left.body.catalogId).toBeUndefined()
    expect(await post(leave, { character_id: 'hero', inventory_id: plate.id })).toMatchObject({ status: 409, body: { code: 'NOT_AT_FEET' } })
  })
})

describe('GET /api/inventory', () => {
  it('flag shut: the answer it always gave, whatever the app asks', async () => {
    const db = use(fakeBagDb())
    db.give('helm')
    db.give('plate', 'worn')
    db.stackOf(2)
    mockIsFeatureOpen.mockResolvedValue(false)
    const { status, body } = await read('character_id=hero&grid=1')
    expect(status).toBe(200)
    expect(Object.keys(body).sort()).toEqual(['consumables', 'equipment', 'inventorySlots'])
    expect(body.inventorySlots).toBe(28)
    expect(body.equipment.length).toBe(2)
    expect(body.equipment[0].bagW).toBeUndefined()
    expect(db.writes).toEqual([])
    expect(db.prisma.$transaction).not.toHaveBeenCalled()
    expect(db.hero.bagGrid).toBe(false)
  })

  it('flag open and an app that asks: the hero comes onto the grid', async () => {
    const db = use(fakeBagDb())
    db.give('helm')
    db.give('plate', 'worn')
    const { body } = await read('character_id=hero&grid=1')
    expect(body.bag).toMatchObject({ cols: 6, rows: 5, nextRowPrice: 2000, loose: [] })
    const helm = body.equipment.find((row: { isEquipped: boolean }) => !row.isEquipped)
    expect(helm).toMatchObject({ bagX: 0, bagY: 0, bagW: 2, bagH: 2 })
    const worn = body.equipment.find((row: { isEquipped: boolean }) => row.isEquipped)
    expect(worn).toMatchObject({ bagX: null, bagY: null, bagW: 2, bagH: 3 })
    expect(db.hero.bagGrid).toBe(true)
  })

  it('flag open and an app that does not ask: a hero stays where he is', async () => {
    const off = use(fakeBagDb())
    off.give('helm')
    expect((await read('character_id=hero')).body.bag).toBeUndefined()
    expect(off.hero.bagGrid).toBe(false)
    const on = use(fakeBagDb({ grid: true, rows: 5 }))
    on.give('helm', [0, 0])
    expect((await read('character_id=hero')).body.bag).toMatchObject({ rows: 5 })
    expect(on.hero.bagGrid).toBe(true)
  })

  it('flag shut on a hero of the grid: he is taken off it', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 6 }))
    db.give('helm', [0, 0])
    mockIsFeatureOpen.mockResolvedValue(false)
    const { body } = await read('character_id=hero&grid=1')
    expect(body.bag).toBeUndefined()
    expect(db.hero.bagGrid).toBe(false)
    expect(db.hero.bagRows).toBe(6)
  })

  it('a flag that cannot be read moves nobody and breaks no bag', async () => {
    vi.spyOn(console, 'error').mockImplementation(() => {})
    const on = use(fakeBagDb({ grid: true, rows: 5 }))
    on.give('helm', [0, 0])
    mockIsFeatureOpen.mockRejectedValue(new Error('flags table is away'))
    const grid = await read('character_id=hero&grid=1')
    expect(grid.status).toBe(200)
    expect(grid.body.bag).toMatchObject({ rows: 5 })
    expect(on.hero.bagGrid).toBe(true)
    const off = use(fakeBagDb())
    off.give('helm')
    const list = await read('character_id=hero&grid=1')
    expect(list.status).toBe(200)
    expect(list.body.bag).toBeUndefined()
    expect(off.hero.bagGrid).toBe(false)
  })

  it('is still only the owner\'s', async () => {
    use(fakeBagDb({ owner: 'someone-else' }))
    expect((await read('character_id=hero&grid=1')).status).toBe(403)
  })
})

describe('a hero on the grid at the shop and at the chest', () => {
  it('the shop sells him what he has cells for and puts it in them', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 3, gold: 1000 }))
    for (let col = 0; col < 5; col += 1) db.give('sword', [col, 0])
    db.item('helm', { catalogId: 'helm_shop', buyPrice: 100 })
    db.item('ring', { catalogId: 'ring_shop', buyPrice: 100 })
    expect((await post(shopBuy, { character_id: 'hero', item_catalog_id: 'helm_shop' })).status).toBe(409)
    expect(db.user.gold).toBe(1000)
    const bought = await post(shopBuy, { character_id: 'hero', item_catalog_id: 'ring_shop' })
    expect(bought.status).toBe(200)
    expect(bought.body.inventoryItem).toMatchObject({ bagX: 5, bagY: 0 })
    expect(db.user.gold).toBe(900)
  })

  it('the shop sells him nothing while gear lies at his feet', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 3, gold: 1000 }))
    for (let col = 0; col < 5; col += 1) db.give('sword', [col, 0])
    db.give('helm')
    db.item('ring', { catalogId: 'ring_shop', buyPrice: 100 })
    expect((await post(shopBuy, { character_id: 'hero', item_catalog_id: 'ring_shop' })).status).toBe(409)
    expect(db.user.gold).toBe(1000)
  })

  it('the chest gives back what he has cells for', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 3 }))
    for (let col = 0; col < 5; col += 1) db.give('sword', [col, 0])
    const helm = db.item('helm')
    const ring = db.item('ring')
    const row = { user_id: 'me', upgrade_level: 2, durability: 90, max_durability: 100, rolled_stats: null }
    db.stash.push({ id: 'in-chest-1', item_id: helm.id, ...row }, { id: 'in-chest-2', item_id: ring.id, ...row })
    expect((await post(withdraw, { character_id: 'hero', stash_item_id: 'in-chest-1' })).status).toBe(400)
    expect(db.stash.length).toBe(2)
    expect((await post(withdraw, { character_id: 'hero', stash_item_id: 'in-chest-2' })).status).toBe(200)
    expect(db.stash.length).toBe(1)
    expect(db.gear.at(-1)).toMatchObject({ itemId: ring.id, upgradeLevel: 2, bagX: 5, bagY: 0 })
  })

  it('the old +10 slots are not sold to him', async () => {
    const db = use(fakeBagDb({ grid: true, rows: 5, gold: 99999 }))
    expect((await post(expand, { character_id: 'hero' })).status).toBe(409)
    expect(db.user.gold).toBe(99999)
    expect(db.hero.inventorySlots).toBe(28)
  })
})
