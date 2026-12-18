/**
 * POST /api/shop/buy-gems: gold no longer buys gems (GOLD_GEM_PACKS_ENABLED,
 * 2026-12-18). The route must refuse before it opens a transaction.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { mockGetAuthUser, mockRateLimit, prismaMock } = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  mockRateLimit: vi.fn(() => true),
  prismaMock: { $transaction: vi.fn() },
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: mockGetAuthUser }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: mockRateLimit, shopRateLimit: mockRateLimit }))
vi.mock('@/lib/game/daily-quests', () => ({ updateDailyQuestProgress: vi.fn() }))
vi.mock('@/lib/game/weekly-challenges', () => ({ updateWeeklyChallengeProgress: vi.fn() }))

import { POST } from '@/app/api/shop/buy-gems/route'
import { GEM_PACKS, GOLD_GEM_PACKS_ENABLED } from '@/lib/game/gem-packs'

describe('POST /api/shop/buy-gems with the gold conversion off', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockGetAuthUser.mockResolvedValue({ id: 'user-1' })
    mockRateLimit.mockResolvedValue(true)
  })

  it('ships with the conversion off', () => {
    expect(GOLD_GEM_PACKS_ENABLED).toBe(false)
  })

  it('refuses every pack with 410 and never opens a transaction', async () => {
    for (const catalog_id of Object.keys(GEM_PACKS)) {
      const res = await POST(
        makeNextRequest('http://localhost/api/shop/buy-gems', {
          method: 'POST',
          body: JSON.stringify({ character_id: 'char-1', catalog_id }),
        }),
      )
      expect(res.status).toBe(410)
      expect((await res.json()).code).toBe('GEM_PACKS_DISABLED')
    }
    expect(prismaMock.$transaction).not.toHaveBeenCalled()
  })
})
