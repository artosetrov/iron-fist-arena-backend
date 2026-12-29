/** A hero below the shown hundred still learns his place on each board. */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, cache } = vi.hoisted(() => ({
  cache: { list: null as object | null },
  prismaMock: {
    character: { findUnique: vi.fn(), count: vi.fn(), findMany: vi.fn(async () => []) },
    user: { count: vi.fn(), findMany: vi.fn(async () => []) },
  },
}))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/cache', () => ({ cacheGet: vi.fn(async () => cache.list), cacheSet: vi.fn(async (_k: string, v: object) => { cache.list = v }) }))
vi.mock('@/lib/game/live-config', () => ({ getPvpLadderRanges: vi.fn(async () => []) }))

import { GET } from '@/app/api/leaderboard/route'
import { RANKED_HEROES, TEST_HERO_NAMES } from '@/lib/game/test-heroes'

const ask = async (query = '') => (await GET(makeNextRequest(`http://t/api/leaderboard?limit=100${query}`))).json()

describe('the place of the hero who asks', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    cache.list = null
    prismaMock.character.findUnique.mockResolvedValue({ characterName: 'Bloodtooth', pvpRating: 1234, level: 10, user: { gold: 9342 } })
    prismaMock.character.count.mockImplementation(async ({ where }: { where: { pvpRating?: unknown; level?: unknown } }) => (where.pvpRating ? 106 : 121))
    prismaMock.user.count.mockResolvedValue(2)
  })

  it('is one past everybody above him', async () => {
    expect((await ask('&character_id=me')).mine).toEqual({ rating: 107, level: 122, gold: 3 })
    expect(prismaMock.character.count).toHaveBeenCalledWith({ where: { ...RANKED_HEROES, pvpRating: { gt: 1234 } } })
  })

  it('is not given to the team\'s own test hero, and he takes nobody\'s place', async () => {
    prismaMock.character.findUnique.mockResolvedValue({ characterName: TEST_HERO_NAMES[0], pvpRating: 1900, level: 40, user: { gold: 5 } })
    expect((await ask('&character_id=tester')).mine).toBeNull()
  })

  it('is his own: it never goes into the list everybody shares', async () => {
    await ask('&character_id=me')
    expect(cache.list).not.toHaveProperty('mine')
    expect((await ask()).mine).toBeNull()
    expect((await ask('&character_id=me')).mine).toEqual({ rating: 107, level: 122, gold: 3 })
  })

  it('is empty for a hero who is not there', async () => {
    prismaMock.character.findUnique.mockResolvedValue(null)
    expect((await ask('&character_id=ghost')).mine).toBeNull()
  })
})
