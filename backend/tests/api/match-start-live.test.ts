/**
 * /pvp/match/start with `live: true`: the duel a friend's link (or a challenge)
 * opens anyway, with a chair kept for the rival (lib/game/live-duel.ts).
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { prismaMock, made, rival, flag } = vi.hoisted(() => {
  /** The players live duels are open for (the `live_duel` flag, live-flag.ts). */
  const flag = { open: new Set<string>(['u1', 'u2']) }
  const made: { data: Record<string, unknown> | null } = { data: null }
  /** When the rival's app last said "I am here". */
  const rival: { seen: Date | null } = { seen: new Date() }
  const tx = {
    $queryRawUnsafe: vi.fn(async () => [{
      id: 'c1', current_hp: 900, max_hp: 900, current_stamina: 180, max_stamina: 180,
      last_stamina_update: new Date(), free_pvp_today: 3, free_pvp_date: new Date(),
    }]),
    character: { update: vi.fn(async () => ({})) },
    pvpMatch: { create: vi.fn(async ({ data }: { data: Record<string, unknown> }) => { made.data = data; return { id: data.id } }) },
  }
  const hero = (id: string, userId: string, name: string, code: string) => ({
    id, userId, characterName: name, class: 'warrior', origin: 'orc', level: 12, maxHp: 900, currentHp: 900,
    lastHpUpdate: new Date(), currentStamina: 180, maxStamina: 180, lastStaminaUpdate: new Date(),
    freePvpToday: 3, freePvpDate: new Date(), pvpRating: 1000, pvpWins: 4, pvpLosses: 4, avatar: null,
    portraitFrame: null, heroHall: null, diceNest: null, referralCode: code, user: {},
    lastActiveAt: id === 'c2' ? rival.seen : new Date(),
  })
  return {
    made,
    rival,
    flag,
    prismaMock: {
      character: {
        findFirst: vi.fn(async () => ({ id: 'c1' })),
        findUnique: vi.fn(async (args: { where: { id: string } }) =>
          (args.where.id === 'c1' ? hero('c1', 'u1', 'Varga', 'VARGA234') : hero('c2', 'u2', 'Mora', 'MORA2345'))),
      },
      pvpMatch: { count: vi.fn(async () => 0), findMany: vi.fn(async () => []), findFirst: vi.fn(async () => null) },
      equipmentInventory: { findMany: vi.fn(async () => []) },
      $transaction: vi.fn(async (run: (t: typeof tx) => unknown) => run(tx)),
    },
  }
})
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/auth', () => ({ getAuthUser: vi.fn(async () => ({ id: 'u1' })) }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
// Courage (a ranked duel's own rule) stays shut here; live duels are open for whoever `flag` names.
vi.mock('@/lib/game/feature-flags', () => ({
  isKillSwitchOn: vi.fn(async () => true),
  isFeatureOpen: vi.fn(async (key: string, userId: string) => key === 'live_duel' && flag.open.has(userId)),
}))
vi.mock('@/lib/game/guest-bind', () => ({ refuseWalledGuest: vi.fn(async () => null) }))
vi.mock('@/lib/game/pvp-forfeit', () => ({ forfeitAbandonedMatches: vi.fn() }))
vi.mock('@/lib/game/blocks', () => ({ isBlockedPair: vi.fn(async () => false) }))
vi.mock('@/lib/after-response', () => ({ afterResponse: vi.fn() }))
vi.mock('@/lib/game/config', () => ({
  getGameConfigs: vi.fn(async (d: Record<string, unknown>) => d),
  getGameConfig: vi.fn(async (_k: string, d: unknown) => d),
}))
vi.mock('@/lib/game/dice-loadout', async (original) => {
  const actual = await original<typeof import('@/lib/game/dice-loadout')>()
  return { ...actual, loadDiceLoadout: vi.fn(async () => actual.emptyLoadout()) }
})
vi.mock('@/lib/game/combat-loader', () => ({
  loadCombatCharacter: vi.fn(async (id: string) => ({
    id, name: id === 'c1' ? 'Varga' : 'Mora', class: 'warrior', level: 12, str: 60, agi: 30, vit: 60, end: 30, int: 10, wis: 10,
    luk: 10, cha: 10, maxHp: 900, armor: 90, magicResist: 20, combatStance: { attack: 'chest', defense: 'chest' },
  })),
}))

import { POST } from '@/app/api/pvp/match/start/route'
import type { DiceState } from '@/lib/game/dice'
import { JOIN_MS, LIVE_MATCH_TIMEOUT_MS, ONLINE_MS } from '@/lib/game/live-duel'

const start = async (extra: object = {}) => {
  made.data = null
  const res = await POST(makeNextRequest('http://t/api/pvp/match/start', {
    method: 'POST',
    body: JSON.stringify({ character_id: 'c1', opponent_id: 'c2', opponent_type: 'pvp', friend_code: 'MORA2345', ...extra }),
  }))
  // `made.data = null` above narrows it to null for the compiler; the route fills it in between.
  const row = made.data as Record<string, unknown> | null
  return {
    status: res.status,
    body: await res.json(),
    row,
    dice: (row?.interactiveActives as { dice: DiceState } | undefined)?.dice,
  }
}

describe('POST /api/pvp/match/start with live: true', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    rival.seen = new Date()
    flag.open = new Set(['u1', 'u2'])
  })

  it('opens the same friendly duel and keeps a chair for the rival', async () => {
    const before = Date.now()
    const got = await start({ live: true })
    expect(got.status, JSON.stringify(got.body)).toBe(200)
    expect(got.row).toMatchObject({ matchType: 'friendly', player1Id: 'c1', player2Id: 'c2', status: 'in_progress' })
    expect(got.dice?.live).toMatchObject({ joined: false, shadow: null, locked: { p: false, o: false } })
    // An app that says nothing of the hall is not made to stand in one.
    expect(got.dice?.live).toMatchObject({ hall: false, readyBy: null, ownerShadow: null })
    expect((await start({ live: true, hall: true })).dice?.live).toMatchObject({ hall: true, readyBy: null })
    expect((await start({ live: true, hall: 'yes' })).dice?.live).toMatchObject({ hall: false })
    // Nobody throws for him while his chair is kept.
    expect(got.dice?.acted.o).toBeNull()
    expect(got.body.live).toMatchObject({ seat: 'p', joined: false, shadow: null, over: null })
    expect(got.body.live.join_ms).toBeGreaterThan(JOIN_MS - 2_000)
    expect(got.body.dice.p.id).toBe('c1')
    // Two fighters take longer than one.
    const timeout = (got.row?.interactiveTimeoutAt as Date).getTime()
    expect(timeout).toBeGreaterThanOrEqual(before + LIVE_MATCH_TIMEOUT_MS)
    // Even sides, as in any friendly duel.
    expect(got.dice?.p.hit).toBe(got.dice?.o.hit)
    expect(got.dice?.p.maxHp).toBe(got.dice?.o.maxHp)
  })

  it('without it is the duel against his shadow, as before', async () => {
    const got = await start()
    expect(got.status, JSON.stringify(got.body)).toBe(200)
    expect(got.dice?.live).toBeUndefined()
    expect(got.body.live).toBeUndefined()
    expect((got.row?.interactiveTimeoutAt as Date).getTime()).toBeLessThan(Date.now() + LIVE_MATCH_TIMEOUT_MS)
  })

  it('keeps no chair while live duels are shut for either of the two: the duel is the one it always was', async () => {
    for (const open of [[], ['u1'], ['u2']]) {
      flag.open = new Set(open)
      const got = await start({ live: true })
      expect(got.status, JSON.stringify(got.body)).toBe(200)
      expect(got.row?.matchType).toBe('friendly')
      expect(got.dice?.live, `open for ${open.join(' ') || 'nobody'}`).toBeUndefined()
      expect(got.body.live).toBeUndefined()
      expect((got.row?.interactiveTimeoutAt as Date).getTime()).toBeLessThan(Date.now() + LIVE_MATCH_TIMEOUT_MS)
    }
  })

  it('keeps no chair for a rival who is not in the game: his shadow fights at once', async () => {
    for (const seen of [null, new Date(Date.now() - ONLINE_MS - 1_000)]) {
      rival.seen = seen
      const got = await start({ live: true })
      expect(got.status, JSON.stringify(got.body)).toBe(200)
      expect(got.row?.matchType).toBe('friendly')
      expect(got.dice?.live).toBeUndefined()
      expect(got.body.live).toBeUndefined()
    }
  })

  it('is asked for in vain in an arena fight: nobody is called to those', async () => {
    const got = await start({ friend_code: undefined, live: true })
    expect(got.status, JSON.stringify(got.body)).toBe(200)
    expect(got.row?.matchType).toBe('ranked')
    expect(got.dice?.live).toBeUndefined()
    expect(got.body.live).toBeUndefined()
  })
})
