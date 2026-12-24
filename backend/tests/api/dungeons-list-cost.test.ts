import { describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { findMany } = vi.hoisted(() => ({ findMany: vi.fn() }))

vi.mock('@/lib/auth', () => ({ getAuthUser: async () => ({ id: 'user-1' }) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: async () => (true) }))
vi.mock('@/lib/prisma', () => ({ prisma: { dungeon: { findMany } } }))
vi.mock('@/lib/game/live-config', () => ({
  getStaminaConfig: async () => ({ DUNGEON_EASY: 15, DUNGEON_NORMAL: 20, DUNGEON_HARD: 25 }),
}))

import { GET } from '@/app/api/dungeons/list/route'

describe('GET /api/dungeons/list', () => {
  it('sends the price /dungeons/start charges, not the table column (audit H1)', async () => {
    findMany.mockResolvedValue([
      { id: 'a', slug: 'training_camp', energyCost: 10, bosses: [], drops: [] },
      { id: 'b', slug: 'infernal_throne', energyCost: 30, bosses: [], drops: [] },
    ])
    const res = await GET(makeNextRequest('http://localhost/api/dungeons/list'))
    const body = await res.json()
    expect(body.dungeons.map((d: { energy_cost: number }) => d.energy_cost)).toEqual([20, 20])
  })
})
