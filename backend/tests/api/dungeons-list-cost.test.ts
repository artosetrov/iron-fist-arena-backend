import { describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { findMany, items } = vi.hoisted(() => ({ findMany: vi.fn(), items: vi.fn() }))

vi.mock('@/lib/auth', () => ({ getAuthUser: async () => ({ id: 'user-1' }) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: async () => (true) }))
vi.mock('@/lib/prisma', () => ({ prisma: { dungeon: { findMany }, item: { findMany: items } } }))
vi.mock('@/lib/game/live-config', () => ({
  getStaminaConfig: async () => ({ DUNGEON_EASY: 15, DUNGEON_NORMAL: 20, DUNGEON_HARD: 25 }),
  getDropChancesConfig: async () => ({ dungeon_normal: 0.3, boss: 0.75 }),
}))

import { GET } from '@/app/api/dungeons/list/route'

describe('GET /api/dungeons/list', () => {
  it('sends the price /dungeons/start charges, not the table column (audit H1)', async () => {
    items.mockResolvedValue([])
    findMany.mockResolvedValue([
      { id: 'a', slug: 'training_camp', energyCost: 10, bosses: [], drops: [] },
      { id: 'b', slug: 'infernal_throne', energyCost: 30, bosses: [], drops: [] },
    ])
    const res = await GET(makeNextRequest('http://localhost/api/dungeons/list'))
    const body = await res.json()
    expect(body.dungeons.map((d: { energy_cost: number }) => d.energy_cost)).toEqual([20, 20])
  })

  it('sends the drops the server rolls, and leaves out items the catalog lacks', async () => {
    findMany.mockResolvedValue([])
    items.mockResolvedValue([{
      catalogId: 'trophy_wardens_blade', itemName: "Warden's Blade", itemType: 'weapon', rarity: 'epic',
      itemLevel: 10, baseStats: { str: 16 }, classRestriction: null, imageUrl: null, imageKey: 'loot-wardens-blade', description: null,
    }])
    const body = await (await GET(makeNextRequest('http://localhost/api/dungeons/list'))).json()
    const camp = body.loot_tables.find((t: { dungeon_id: string }) => t.dungeon_id === 'training_camp')
    expect(camp).toMatchObject({ gear_chance: 30, final_gear_chance: 75 })
    expect(camp.drops).toHaveLength(1)
    expect(camp.drops[0]).toMatchObject({ floor: 10, chance: 8, name: "Warden's Blade" })
    expect(body.nests).toContainEqual(expect.objectContaining({ dungeon_id: 'training_camp', floor: 3, key: 'n-spider', chance: 10 }))
  })
})
