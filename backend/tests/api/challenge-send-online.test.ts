/**
 * POST /api/social/challenges (send): `defenderOnline` sends the app to wait for
 * an answer at the duel's curtain, so it is true only for a hero who is in the
 * game right now and only while live duels are open for both players
 * (lib/game/live-flag.ts). The challenge itself is sent either way.
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, target, flag, sent } = vi.hoisted(() => {
  const target = { seen: new Date() as Date | null }
  const flag = { open: new Set<string>() }
  const sent: Array<Record<string, unknown>> = []
  const heroes: Record<string, () => Record<string, unknown>> = {
    me: () => ({
      id: 'me', userId: 'u1', characterName: 'Varga', class: 'warrior', level: 12, avatar: null, pvpRating: 1200,
      currentStamina: 100, maxStamina: 180, lastStaminaUpdate: new Date(), pvpCalibrationGames: 20, freePvpToday: 0,
      freePvpDate: null, firstWinToday: false, firstWinDate: null, highestPvpRank: 1200, cha: 5, luk: 5,
      pvpWins: 1, pvpLosses: 1, pvpWinStreak: 0, pvpLossStreak: 0, currentHp: 500,
    }),
    her: () => ({
      id: 'her', userId: 'u2', characterName: 'Mora', class: 'rogue', level: 9, avatar: null, pvpRating: 1500,
      lastActiveAt: target.seen, user: { authProvider: 'email' },
    }),
  }
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{ current_stamina: 100, max_stamina: 180, last_stamina_update: new Date() }]),
    challenge: {
      count: vi.fn(async () => 0),
      findFirst: vi.fn(async () => null),
      create: vi.fn(async ({ data }: { data: Record<string, unknown> }) => {
        sent.push(data)
        return { id: `c${sent.length}`, message: null, ...data }
      }),
    },
    character: { update: vi.fn(async () => ({})) },
  }
  const prismaMock = {
    character: { findUnique: vi.fn(async ({ where }: { where: { id: string } }) => heroes[where.id]?.() ?? null) },
    friendship: { findFirst: vi.fn(async () => null), count: vi.fn(async () => 0) },
    $transaction: vi.fn(async (run: (t: typeof tx) => unknown) => run(tx)),
  }
  return { prismaMock, target, flag, sent }
})

vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'u1' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/after-response', () => ({ afterResponse: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
vi.mock('@/lib/game/feature-flags', () => ({
  isKillSwitchOn: vi.fn(async () => true),
  isFeatureOpen: vi.fn(async (key: string, userId: string) => key === 'live_duel' && flag.open.has(userId)),
}))

import { POST } from '@/app/api/social/challenges/route'
import { ONLINE_MS } from '@/lib/game/live-presence'

const send = async () => {
  const res = await POST(makeNextRequest('http://t/api/social/challenges', {
    method: 'POST', body: JSON.stringify({ character_id: 'me', action: 'send', target_id: 'her' }),
  }))
  return { status: res.status, body: await res.json() }
}

describe('POST /api/social/challenges send: defenderOnline', () => {
  beforeEach(() => {
    target.seen = new Date()
    flag.open = new Set(['u1', 'u2'])
    sent.length = 0
  })

  it('is true for a hero in the game, with live duels open for both', async () => {
    const got = await send()
    expect(got.status, JSON.stringify(got.body)).toBe(200)
    expect(got.body.challenge).toMatchObject({ defenderId: 'her', defenderName: 'Mora', status: 'pending', defenderOnline: true })
  })

  it('is false while live duels are shut for either of the two, and the challenge is sent all the same', async () => {
    for (const who of [[], ['u1'], ['u2']]) {
      flag.open = new Set(who)
      const got = await send()
      expect(got.status, JSON.stringify(got.body)).toBe(200)
      expect(got.body.challenge.defenderOnline, `open for ${who.join(' ') || 'nobody'}`).toBe(false)
    }
    expect(sent).toHaveLength(3)
  })

  it('is false for a hero who is away', async () => {
    target.seen = new Date(Date.now() - ONLINE_MS - 1_000)
    expect((await send()).body.challenge.defenderOnline).toBe(false)
    target.seen = null
    expect((await send()).body.challenge.defenderOnline).toBe(false)
  })
})
