import { describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { findMany, items, hero, progress, held } = vi.hoisted(() => ({
  findMany: vi.fn(), items: vi.fn(), hero: vi.fn(), progress: vi.fn(async () => [] as object[]), held: vi.fn(async () => [] as object[]),
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: async () => ({ id: 'user-1' }) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: async () => (true) }))
vi.mock('@/lib/prisma', () => ({ prisma: {
  dungeon: { findMany }, item: { findMany: items }, character: { findFirst: hero },
  dungeonProgress: { findMany: progress }, equipmentInventory: { findMany: held },
} }))
vi.mock('@/lib/game/live-config', () => ({
  getStaminaConfig: async () => ({ DUNGEON_EASY: 15, DUNGEON_NORMAL: 20, DUNGEON_HARD: 25 }),
  getDropChancesConfig: async () => ({ dungeon_normal: 0.3, boss: 0.75 }),
  getDungeonLapsConfig: async () => ({ PITY_POINTS: 5 }),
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

  describe('with a hero', () => {
    const blade = async (id = 'me') => {
      findMany.mockResolvedValue([])
      items.mockResolvedValue([{ catalogId: 'trophy_wardens_blade', itemName: "Warden's Blade", itemType: 'weapon', rarity: 'epic', itemLevel: 10, baseStats: {} }])
      const body = await (await GET(makeNextRequest(`http://localhost/api/dungeons/list?character_id=${id}`))).json()
      return body.loot_tables.find((t: { dungeon_id: string }) => t.dungeon_id === 'training_camp').drops[0].chance
    }

    it('says his own chance, as the wake sheet and the roll do', async () => {
      hero.mockResolvedValue({ id: 'me' })
      progress.mockResolvedValue([{ dungeonId: 'training_camp', trophyMisses: { trophy_wardens_blade: 1 } }])
      expect(await blade()).toBe(13)
    })

    it('says the printed one once the trophy is in the bag, and to a stranger', async () => {
      hero.mockResolvedValue({ id: 'me' })
      progress.mockResolvedValue([{ dungeonId: 'training_camp', trophyMisses: { trophy_wardens_blade: 3 } }])
      held.mockResolvedValue([{ item: { catalogId: 'trophy_wardens_blade' } }])
      expect(await blade()).toBe(8)
      held.mockResolvedValue([])
      hero.mockResolvedValue(null)
      expect(await blade('somebody-else')).toBe(8)
    })
  })
})
