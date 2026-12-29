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
  getDungeonPayConfig: async () => ({ FIRST_FLOOR: 0.4, LAST_FLOOR: 1 }),
  getLevelGapConfig: async () => ({ FREE_LEVELS: 1, STEP: 0.05, CAP: 0.5, FROM_LEVEL: 11 }),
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

    it('puts on every door what the boss pays and what the hero\'s level weighs', async () => {
      findMany.mockResolvedValue([{ id: 'g', slug: 'fungal_grotto', bosses: [{ floorNumber: 1, level: 30 }, { floorNumber: 2, level: 34 }], drops: [] }])
      items.mockResolvedValue([])
      hero.mockResolvedValue({ id: 'me', level: 14 })
      const body = await (await GET(makeNextRequest('http://localhost/api/dungeons/list?character_id=me'))).json()
      const door = (slug: string) => body.doors.find((d: { dungeon_id: string }) => d.dungeon_id === slug).bosses
      expect(body.doors.map((d: { dungeon_id: string }) => d.dungeon_id)).toEqual(['training_camp', 'desecrated_catacombs', 'volcanic_forge', 'fungal_grotto'])
      // The Lich King, level 20, six above the hero: an arena win of level 20, blows by a quarter.
      expect(door('desecrated_catacombs')[9]).toEqual({ floor: 10, level: 20, gold: 264, xp: 264, level_gap: { levels: 6, hero_blow: -25, boss_blow: 25, even_level: 19 } })
      expect(door('training_camp').every((b: { level_gap: unknown }) => b.level_gap === null)).toBe(true)
      expect(door('fungal_grotto')[1].level_gap).toMatchObject({ levels: 20, hero_blow: -50, boss_blow: 50 })
      // Nobody named: the pay stands, the level line does not.
      hero.mockResolvedValue(null)
      const open = await (await GET(makeNextRequest('http://localhost/api/dungeons/list'))).json()
      expect(open.doors[1].bosses[9]).toMatchObject({ gold: 264, level_gap: null })
    })
  })
})
