/**
 * Live duels are shut until the `live_duel` flag opens them, and a live duel
 * takes two (lib/game/live-flag.ts).
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'

const { flags } = vi.hoisted(() => ({ flags: { rows: [] as Array<Record<string, unknown>> } }))
vi.mock('@/lib/prisma', () => ({ prisma: { featureFlag: { findMany: vi.fn(async () => flags.rows) } } }))

import { invalidateFlagCache } from '@/lib/game/feature-flags'
import { LIVE_DUEL_FLAG, liveDuelsOpen, liveDuelsOpenForBoth } from '@/lib/game/live-flag'

const flag = (over: Record<string, unknown> = {}) => ({
  key: LIVE_DUEL_FLAG, flagType: 'boolean', value: true, targeting: null, environment: 'all', ...over,
})

describe('the live_duel flag', () => {
  beforeEach(() => {
    flags.rows = []
    invalidateFlagCache()
  })

  it('is shut for everybody while nobody has made it', async () => {
    expect(await liveDuelsOpen('art')).toBe(false)
    expect(await liveDuelsOpenForBoth('art', 'daria')).toBe(false)
  })

  it('is shut while it says false, and while another flag says true', async () => {
    flags.rows = [flag({ value: false }), flag({ key: 'courage' })]
    expect(await liveDuelsOpen('art')).toBe(false)
  })

  it('opens for everybody once it says true', async () => {
    flags.rows = [flag()]
    expect(await liveDuelsOpen('art')).toBe(true)
    expect(await liveDuelsOpenForBoth('art', 'daria')).toBe(true)
  })

  it('aimed at a few players, lets them call each other and nobody else', async () => {
    flags.rows = [flag({ targeting: { userIds: ['art', 'daria'] } })]
    expect(await liveDuelsOpenForBoth('art', 'daria')).toBe(true)
    expect(await liveDuelsOpenForBoth('daria', 'art')).toBe(true)
    expect(await liveDuelsOpenForBoth('art', 'stranger')).toBe(false)
    expect(await liveDuelsOpenForBoth('stranger', 'art')).toBe(false)
    expect(await liveDuelsOpen('stranger')).toBe(false)
  })

  it('has nobody to wait for when there is no rival', async () => {
    flags.rows = [flag()]
    expect(await liveDuelsOpenForBoth('art', null)).toBe(false)
    expect(await liveDuelsOpenForBoth('art', undefined)).toBe(false)
  })
})
