/**
 * The progression simulator replays balance.ts on a catalog snapshot. These
 * checks fail when its mirrored constants drift from the live ones, when the
 * snapshot stops being a usable catalog, or when the pace it reports moves.
 */
import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('@/lib/game/config', () => ({
  getGameConfig: vi.fn(async (_key: string, fallback: unknown) => fallback),
}))

import { REPAIR_GOLD_PER_POINT, REPAIR_RARITY_MULTIPLIERS } from '@/lib/game/item-balance'
import {
  BASELINE,
  SIM_REPAIR_GOLD_PER_POINT,
  SIM_REPAIR_RARITY_MULTIPLIERS,
  loadCatalog,
  runScenario,
} from '../../scripts/simulate-progression'

describe('progression simulator', () => {
  it('mirrors the live repair price', () => {
    expect(SIM_REPAIR_GOLD_PER_POINT).toBe(REPAIR_GOLD_PER_POINT)
    expect(SIM_REPAIR_RARITY_MULTIPLIERS).toEqual(REPAIR_RARITY_MULTIPLIERS)
  })

  it('reads a catalog with a price on every item and all twelve slots', () => {
    const catalog = loadCatalog()
    expect(catalog.length).toBeGreaterThan(100)
    expect(new Set(catalog.map((c) => c.type)).size).toBe(12)
    expect(catalog.every((c) => c.buy > 0 && c.sell > 0)).toBe(true)
  })

  it('is deterministic for a seed and never spends more than it earns', () => {
    const scenario = { ...BASELINE, days: 30 }
    const first = runScenario(scenario, { players: 20, seed: 7 })
    const second = runScenario(scenario, { players: 20, seed: 7 })
    expect(first).toEqual(second)
    expect(first.sinkRatio).toBeGreaterThan(0)
    expect(first.sinkRatio).toBeLessThanOrEqual(1)
  })

  // Tripwire on pace: a full-stamina player caps in under five weeks today.
  // Changing the XP curve should fail here and be re-pinned on purpose.
  it('reaches the level cap in under five weeks on the live curve', () => {
    const result = runScenario({ ...BASELINE, days: 40 }, { players: 20, seed: 7 })
    expect(result.dayReached[50]).not.toBeNull()
    expect(result.dayReached[50] as number).toBeLessThan(35)
  })
})
