/**
 * The defender of an attack is paid for the first few defenses of a UTC day.
 * Without a cap, an alt that loses to its main on purpose mints gold for the
 * main on every fight its stamina allows (2026-10-16 audit; the loser stopped
 * being locked out after a fight on 2026-12-18, which removed the last brake).
 */
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it, vi } from 'vitest'
import { GOLD_REWARDS } from '@/lib/game/balance'
import { defenseIsPaid } from '@/lib/game/defender-reward'

const db = (defensesToday: number) => {
  const count = vi.fn(async () => defensesToday)
  return { prisma: { pvpMatch: { count } } as unknown as Parameters<typeof defenseIsPaid>[0], count }
}
const NOW = new Date('2026-12-18T19:45:00Z')

describe('defenseIsPaid', () => {
  it('pays the first five defenses of the day', async () => {
    expect(GOLD_REWARDS.DEFENDER_PAID_PER_DAY).toBe(5)
    for (const done of [0, 1, 4]) {
      expect(await defenseIsPaid(db(done).prisma, 'hero', NOW, 5)).toBe(true)
    }
  })

  it('pays nothing from the sixth on', async () => {
    for (const done of [5, 6, 21]) {
      expect(await defenseIsPaid(db(done).prisma, 'hero', NOW, 5)).toBe(false)
    }
  })

  it('counts completed fights against this hero since UTC midnight', async () => {
    const { prisma, count } = db(0)
    await defenseIsPaid(prisma, 'hero', NOW, 5)
    expect(count).toHaveBeenCalledWith({
      // A friendly duel pays nobody and the Crossroads has no witnesses: neither uses up a paid defense.
      where: {
        player2Id: 'hero', status: 'completed', matchType: { notIn: ['friendly', 'deed'] },
        playedAt: { gte: new Date('2026-12-18T00:00:00Z') },
      },
    })
  })

  it('pays as before when no cap is configured, without asking the database', async () => {
    const { prisma, count } = db(99)
    expect(await defenseIsPaid(prisma, 'hero', NOW, undefined as unknown as number)).toBe(true)
    expect(count).not.toHaveBeenCalled()
  })
})

describe('arena routes', () => {
  const API = join(__dirname, '../../src/app/api/pvp')

  it.each(['match/complete/route.ts', 'fight/route.ts', 'resolve/route.ts', 'revenge/[id]/route.ts'])(
    '%s pays the defender through the cap',
    (route) => {
      const text = readFileSync(join(API, route), 'utf8')
      expect(text).toMatch(/defenseIsPaid\(prisma, defender\.id, now, GOLD_REWARDS\.DEFENDER_PAID_PER_DAY\)/)
      // Gold and XP both follow the capped share.
      expect(text).toMatch(/const defenderGoldReward = Math\.floor\(.+\* defenderShare\)/)
      expect(text).toMatch(/const defenderXpReward\s+= Math\.floor\(.+\* defenderShare\)/)
    },
  )
})
