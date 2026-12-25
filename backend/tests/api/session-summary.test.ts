import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { mockGetAuthUser, prismaMock } = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  prismaMock: {
    character: { findUnique: vi.fn() },
    pvpMatch: { findMany: vi.fn() },
    equipmentInventory: { findMany: vi.fn() },
    dailyQuest: { findMany: vi.fn() },
  },
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: mockGetAuthUser }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: async () => true }))
vi.mock('@/lib/game/config', () => ({
  getGameConfig: async (_key: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import { GET } from '@/app/api/session-summary/route'

const at = (minutesAgo: number) => new Date(Date.now() - minutesAgo * 60_000)

describe('GET /api/session-summary', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockGetAuthUser.mockResolvedValue({ id: 'user-1' })
    prismaMock.character.findUnique.mockResolvedValue({ userId: 'user-1', level: 5, currentXp: 0, pvpRating: 1000, pvpWins: 1, pvpLosses: 0 })
    prismaMock.equipmentInventory.findMany.mockResolvedValue([])
    prismaMock.dailyQuest.findMany.mockResolvedValue([])
  })

  // The card is headed "Arena session": three hunts on the world map used to
  // come back as "Hard-Fought · 1 - 2" (audit 2026-12-25).
  it('counts arena duels only, never bosses or hunts', async () => {
    prismaMock.pvpMatch.findMany.mockResolvedValue([
      { playedAt: at(2), updatedAt: at(1), winnerId: 'hero', goldReward: 40, xpReward: 20, player1RatingBefore: 1000, player1RatingAfter: 1012 },
    ])
    const response = await GET(makeNextRequest('http://localhost/api/session-summary?character_id=hero'))
    expect(response.status).toBe(200)
    const where = prismaMock.pvpMatch.findMany.mock.calls[0][0].where
    expect(where.opponentType).toEqual({ in: ['pvp', 'bot'] })
    const body = await response.json()
    expect(body.session.matchesPlayed).toBe(1)
    expect(body.session.wins).toBe(1)
  })
})
