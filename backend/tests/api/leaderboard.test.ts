import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock } = vi.hoisted(() => ({
  prismaMock: { character: { findMany: vi.fn() }, user: { findMany: vi.fn() } },
}))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/cache', () => ({ cacheGet: vi.fn(async () => null), cacheSet: vi.fn() }))
vi.mock('@/lib/game/live-config', () => ({ getPvpLadderRanges: vi.fn(async () => undefined) }))

import { GET } from '@/app/api/leaderboard/route'

describe('GET /api/leaderboard', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    prismaMock.character.findMany.mockResolvedValue([])
    prismaMock.user.findMany.mockResolvedValue([])
  })

  it('leaves the test heroes out of all three tables', async () => {
    const res = await GET(makeNextRequest('http://t/api/leaderboard') as never)
    expect(res.status).toBe(200)
    const tables = prismaMock.character.findMany.mock.calls.map(([q]) => q).filter((q) => q.orderBy)
    expect(tables).toHaveLength(2)
    for (const q of tables) expect(q.where).toEqual({ characterName: { notIn: ['QATester40'] } })
    expect(prismaMock.user.findMany.mock.calls[0][0].where)
      .toEqual({ characters: { none: { characterName: { in: ['QATester40'] } } } })
  })
})
