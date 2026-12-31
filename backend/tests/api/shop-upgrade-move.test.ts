/**
 * POST /api/shop/upgrade/move — the upgrade outlives the item (2026-12-31).
 * The two items swap levels for a share of what the moved levels cost.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'
import { upgradeMoveCost } from '@/lib/game/item-balance'

const { mockGetAuthUser, mockRateLimit, prismaMock } = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  mockRateLimit: vi.fn(() => true),
  prismaMock: { $transaction: vi.fn() },
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: mockGetAuthUser }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: mockRateLimit, shopRateLimit: mockRateLimit }))
vi.mock('@/lib/game/config', () => ({
  getGameConfig: vi.fn(async (_key: string, fallback: unknown) => fallback),
  getGameConfigs: vi.fn(async () => ({})),
}))
vi.mock('@/lib/game/daily-quests', () => ({ updateDailyQuestProgress: vi.fn() }))
vi.mock('@/lib/game/weekly-challenges', () => ({ updateWeeklyChallengeProgress: vi.fn() }))
vi.mock('@/lib/game/equipment-stats', () => ({ recalculateDerivedStats: vi.fn() }))
vi.mock('@/lib/game/combat-loader', () => ({ invalidateSkillCache: vi.fn(), invalidatePassiveCache: vi.fn() }))
vi.mock('@/lib/analytics', () => ({ track: vi.fn() }))

import { POST } from '@/app/api/shop/upgrade/move/route'
import { recalculateDerivedStats } from '@/lib/game/equipment-stats'

type Row = { id: string; character_id: string; upgrade_level: number; is_equipped: boolean; item_type: string }

function makeTx(rows: Row[], gold = 50_000) {
  const tx = {
    $queryRawUnsafe: vi.fn(async (sql: string) => {
      if (sql.includes('FROM users')) return [{ id: 'user-1', gold }]
      if (sql.includes('FROM equipment_inventory')) return rows
      throw new Error(`unexpected raw query: ${sql}`)
    }),
    character: { findUnique: vi.fn(async () => ({ userId: 'user-1' })) },
    user: { update: vi.fn(async ({ data }: { data: { gold: { decrement: number } } }) => ({ gold: gold - data.gold.decrement, gems: 7 })) },
    equipmentInventory: {
      update: vi.fn(async ({ where, data }: { where: { id: string }; data: { upgradeLevel: number } }) => ({ id: where.id, upgradeLevel: data.upgradeLevel })),
    },
  }
  prismaMock.$transaction.mockImplementation(async (fn: (t: typeof tx) => Promise<unknown>) => fn(tx))
  return tx
}

function move(body: Record<string, unknown> = {}) {
  return POST(
    makeNextRequest('http://localhost/api/shop/upgrade/move', {
      method: 'POST',
      body: JSON.stringify({ character_id: 'char-1', from_inventory_id: 'old', to_inventory_id: 'new', ...body }),
    }),
  )
}

const old = (level: number, extra: Partial<Row> = {}): Row => ({ id: 'old', character_id: 'char-1', upgrade_level: level, is_equipped: true, item_type: 'weapon', ...extra })
const fresh = (level: number, extra: Partial<Row> = {}): Row => ({ id: 'new', character_id: 'char-1', upgrade_level: level, is_equipped: false, item_type: 'weapon', ...extra })

describe('POST /api/shop/upgrade/move', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockGetAuthUser.mockResolvedValue({ id: 'user-1' })
    mockRateLimit.mockResolvedValue(true)
  })

  it('swaps the levels and charges a quarter of what the levels cost', async () => {
    const tx = makeTx([fresh(0), old(5)])
    const response = await move()
    expect(response.status).toBe(200)
    // +1…+5 at the anvil: 150 + 396 + 698 + 1045 + 1428 = 3717; a quarter is 929.
    await expect(response.json()).resolves.toMatchObject({ success: true, cost: 929, gold: 49_071 })
    expect(tx.user.update.mock.calls[0][0]).toMatchObject({ data: { gold: { decrement: 929 }, walletReason: 'upgrade_move' } })
    expect(tx.equipmentInventory.update).toHaveBeenCalledWith(expect.objectContaining({ where: { id: 'new' }, data: { upgradeLevel: 5 } }))
    expect(tx.equipmentInventory.update).toHaveBeenCalledWith(expect.objectContaining({ where: { id: 'old' }, data: { upgradeLevel: 0 } }))
    expect(recalculateDerivedStats).toHaveBeenCalledWith('char-1')
  })

  it('prices only the levels that change hands', async () => {
    makeTx([fresh(2), old(5)])
    const response = await move()
    // levels 3 to 5: (698 + 1045 + 1428) / 4 = 792.75, as the difference of two rounded sums: 929 - 137
    await expect(response.json()).resolves.toMatchObject({ cost: 792 })
  })

  it('locks both rows', async () => {
    const tx = makeTx([fresh(0), old(3)])
    await move()
    expect(tx.$queryRawUnsafe.mock.calls.some(([sql]) => sql.includes('equipment_inventory') && sql.includes('FOR UPDATE'))).toBe(true)
  })

  it('a necklace takes the upgrade of an amulet, a helmet does not take a sword\'s', async () => {
    makeTx([fresh(0, { item_type: 'necklace' }), old(3, { item_type: 'amulet' })])
    expect((await move()).status).toBe(200)
    const tx = makeTx([fresh(0, { item_type: 'helmet' }), old(3)])
    expect((await move()).status).toBe(400)
    expect(tx.user.update).not.toHaveBeenCalled()
  })

  it.each([
    ['nothing to move', [fresh(4), old(4)], {}, 400],
    ['a stranger\'s item', [fresh(0, { character_id: 'char-2' }), old(4)], {}, 404],
    ['an item that is gone', [old(4)], {}, 404],
    ['the same item twice', [old(4)], { to_inventory_id: 'old' }, 400],
    ['a price the player did not see', [fresh(0), old(5)], { expected_cost: 100 }, 409],
  ])('refuses %s and takes no gold', async (_name, rows, body, status) => {
    const tx = makeTx(rows as Row[])
    expect((await move(body)).status).toBe(status)
    expect(tx.user.update).not.toHaveBeenCalled()
  })

  it('refuses when gold is short', async () => {
    const tx = makeTx([fresh(0), old(5)], 900)
    expect((await move()).status).toBe(400)
    expect(tx.equipmentInventory.update).not.toHaveBeenCalled()
  })
})

describe('upgradeMoveCost', () => {
  const costs = [150, 396, 698, 1045, 1428, 1843, 2287, 2757, 3251, 3768]
  it('a whole +10 moves for 4,406 gold', () => {
    expect(upgradeMoveCost(costs, 10, 0.25)).toBe(4406)
    expect(upgradeMoveCost(costs, 0, 0.25)).toBe(0)
  })
})
