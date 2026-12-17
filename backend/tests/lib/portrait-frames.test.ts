/**
 * Portrait frames — src/lib/game/portrait-frames.ts.
 * Spec: docs/06_game_systems/PORTRAIT_FRAMES.md.
 */
import { describe, expect, it, vi } from 'vitest'
import {
  PORTRAIT_FRAMES,
  dungeonFrameFor,
  grantDungeonClearFrame,
  rankFramesForRating,
  syncEarnedFrames,
  wearableFrame,
} from '@/lib/game/portrait-frames'
import { minRatingForTier } from '@/lib/game/tier'

function fakeDb(opts: { owned?: string[]; heroes?: Array<{ id: string; pvpRating: number; highestPvpRank: number }>; cleared?: string[] } = {}) {
  const owned = new Set(opts.owned ?? [])
  return {
    owned,
    cosmetic: {
      findMany: vi.fn(async ({ where }: { where: { refId?: { in: string[] } } }) => {
        const keys = where.refId?.in ?? [...owned]
        return keys.filter((k) => owned.has(k)).map((refId) => ({ refId }))
      }),
      createMany: vi.fn(async ({ data }: { data: Array<{ refId: string }> }) => {
        data.forEach((d) => owned.add(d.refId))
        return { count: data.length }
      }),
    },
    character: { findMany: vi.fn(async () => opts.heroes ?? []) },
    dungeonProgress: { findMany: vi.fn(async () => (opts.cleared ?? []).map((dungeonId) => ({ dungeonId }))) },
  }
}

describe('portrait frame catalog', () => {
  it('has nine unique keys: three shop, three dungeon, three rank', () => {
    expect(new Set(PORTRAIT_FRAMES.map((f) => f.key)).size).toBe(9)
    const kinds = PORTRAIT_FRAMES.map((f) => f.source.kind)
    expect(kinds.filter((k) => k === 'shop')).toHaveLength(3)
    expect(kinds.filter((k) => k === 'dungeon')).toHaveLength(3)
    expect(kinds.filter((k) => k === 'rank')).toHaveLength(3)
  })

  it('wears only known keys', () => {
    expect(wearableFrame('dragon-hoard')).toBe('dragon-hoard')
    expect(wearableFrame('retired-frame')).toBeNull()
    expect(wearableFrame(null)).toBeNull()
  })
})

describe('earning frames', () => {
  it('pays rank frames from the tier floor up', () => {
    expect(rankFramesForRating(minRatingForTier('gold') - 1)).toEqual([])
    expect(rankFramesForRating(minRatingForTier('gold'))).toEqual(['arena-gold'])
    expect(rankFramesForRating(minRatingForTier('grandmaster'))).toEqual(['arena-gold', 'arena-diamond', 'arena-grandmaster'])
  })

  it('maps a dungeon slug to its frame', () => {
    expect(dungeonFrameFor('frozen_abyss')).toBe('frozen-abyss')
    expect(dungeonFrameFor('training_camp')).toBeNull()
  })

  it('grants a dungeon frame once', async () => {
    const db = fakeDb()
    expect(await grantDungeonClearFrame(db as never, 'u1', 'fungal_grotto')).toEqual(['fungal-grotto'])
    expect(await grantDungeonClearFrame(db as never, 'u1', 'fungal_grotto')).toEqual([])
    expect(db.cosmetic.createMany).toHaveBeenCalledTimes(1)
  })

  it('catches up from the peak rating and completed dungeons', async () => {
    const db = fakeDb({
      owned: ['iron-warden'],
      heroes: [
        { id: 'h1', pvpRating: 1200, highestPvpRank: minRatingForTier('diamond') },
        { id: 'h2', pvpRating: 900, highestPvpRank: 1000 },
      ],
      cleared: ['infernal_throne'],
    })
    const owned = await syncEarnedFrames(db as never, 'u1')
    expect([...owned].sort()).toEqual(['arena-diamond', 'arena-gold', 'infernal-throne', 'iron-warden'])
  })
})
