/**
 * GET /api/social/duel-link: `online` tells the app the duel will be fought live,
 * so it is true only for a hero who is in the game right now and only while live
 * duels are open for both players (lib/game/live-flag.ts).
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { hero, flag } = vi.hoisted(() => ({
  hero: { seen: new Date() as Date | null },
  flag: { open: new Set<string>() },
}))
vi.mock('@/lib/prisma', () => ({
  prisma: {
    character: {
      findUnique: vi.fn(async () => ({
        id: 'c2', userId: 'u2', characterName: 'Mora', class: 'rogue', level: 9, avatar: null, maxHp: 650, lastActiveAt: hero.seen,
      })),
    },
  },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'u1' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({
  isFeatureOpen: vi.fn(async (key: string, userId: string) => key === 'live_duel' && flag.open.has(userId)),
}))

import { GET } from '@/app/api/social/duel-link/route'
import { ONLINE_MS } from '@/lib/game/live-presence'

const open = async (signedIn = true) => {
  const res = await GET(makeNextRequest('http://t/api/social/duel-link?code=MRAB2345', {
    headers: signedIn ? { authorization: 'Bearer t' } : {},
  }) as never)
  return { status: res.status, body: await res.json() }
}

describe('GET /api/social/duel-link: online', () => {
  beforeEach(() => {
    hero.seen = new Date()
    flag.open = new Set(['u1', 'u2'])
  })

  it('is true for a hero in the game, with live duels open for both', async () => {
    const got = await open()
    expect(got.status, JSON.stringify(got.body)).toBe(200)
    expect(got.body.hero).toMatchObject({ id: 'c2', is_own: false, online: true })
  })

  it('is false while live duels are shut for either of the two', async () => {
    for (const who of [[], ['u1'], ['u2']]) {
      flag.open = new Set(who)
      expect((await open()).body.hero.online, `open for ${who.join(' ') || 'nobody'}`).toBe(false)
    }
  })

  it('is false for a hero who is away', async () => {
    hero.seen = new Date(Date.now() - ONLINE_MS - 1_000)
    expect((await open()).body.hero.online).toBe(false)
    hero.seen = null
    expect((await open()).body.hero.online).toBe(false)
  })

  it('is not told to a visitor who is not signed in', async () => {
    const got = await open(false)
    expect(got.status).toBe(200)
    expect(got.body.hero).toEqual({ character_name: 'Mora', class: 'rogue', level: 9, avatar: null })
  })
})
