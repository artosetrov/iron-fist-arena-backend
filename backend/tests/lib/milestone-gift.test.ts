/** The Level Up card names what the level has just paid, and only that. */
import { describe, expect, it, vi } from 'vitest'
import { freshMilestoneGift } from '../../src/lib/game/milestones'

const NOW = new Date('2026-12-29T00:04:00Z')
type Claim = { characterId: string; milestoneLevel: number; claimedAt: Date }

const prisma = (claims: Claim[]) => ({
  milestoneClaim: {
    findMany: vi.fn(async ({ where }: { where: { characterId: string; milestoneLevel: { gt: number }; claimedAt: { gte: Date } } }) =>
      claims.filter((c) => c.characterId === where.characterId && c.milestoneLevel > where.milestoneLevel.gt && c.claimedAt >= where.claimedAt.gte)),
  },
}) as never
const claim = (milestoneLevel: number, secondsAgo: number, characterId = 'orc'): Claim =>
  ({ characterId, milestoneLevel, claimedAt: new Date(NOW.getTime() - secondsAgo * 1000) })

describe('freshMilestoneGift', () => {
  it('names the gift of level 10', async () => {
    expect(await freshMilestoneGift(prisma([claim(10, 4)]), 'orc', 9, NOW)).toEqual({ gold: 1000, gems: 20 })
  })

  it('adds up two levels taken at once', async () => {
    expect(await freshMilestoneGift(prisma([claim(10, 4), claim(12, 4)]), 'orc', 9, NOW)).toEqual({ gold: 1400, gems: 30 })
  })

  it('is silent when the level paid nothing, paid long ago, or paid another hero', async () => {
    expect(await freshMilestoneGift(prisma([claim(10, 4)]), 'orc', 10, NOW)).toBeNull()
    expect(await freshMilestoneGift(prisma([claim(10, 3600)]), 'orc', 9, NOW)).toBeNull()
    expect(await freshMilestoneGift(prisma([claim(10, 4, 'elder')]), 'orc', 9, NOW)).toBeNull()
  })
})
