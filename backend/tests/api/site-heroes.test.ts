import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { mockGetAuthUser, mockRateLimit, prismaMock } = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  mockRateLimit: vi.fn(),
  prismaMock: {
    user: { findUnique: vi.fn() },
    character: { findMany: vi.fn() },
  },
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: mockGetAuthUser }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: mockRateLimit }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/game/hp-regen', () => ({ calculateCurrentHp: async () => ({ hp: 90, updated: true }) }))
vi.mock('@/lib/game/stamina', () => ({ calculateCurrentStamina: async () => ({ stamina: 60, updated: true }) }))
vi.mock('@/lib/game/combat-loader', () => ({
  loadCombatCharacter: async () => ({ str: 31.6, agi: 12, vit: 20, end: 14, int: 8, wis: 9, luk: 10, cha: 11 }),
}))

import { GET } from '@/app/api/site/heroes/route'

const hero = {
  id: 'char-1', userId: 'user-1', characterName: 'Degon', class: 'warrior', origin: 'human', avatar: 'human_m_knight',
  heroHall: 'warcamp', level: 22, prestigeLevel: 0, currentXp: 40, currentHp: 10, maxHp: 170, lastHpUpdate: null,
  currentStamina: 5, maxStamina: 180, lastStaminaUpdate: null, armor: 40, magicResist: 12,
  pvpRating: 1483, pvpWins: 50, pvpLosses: 20, pvpWinStreak: 3, combatStance: { attack: 'head' },
  equipment: [{
    equippedSlot: 'helmet', upgradeLevel: 2,
    item: { itemName: 'Dragon Visage', itemType: 'helmet', rarity: 'rare', itemLevel: 20, imageKey: 'helm_dragon_visage', imageUrl: null },
  }],
}

describe('GET /api/site/heroes', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockGetAuthUser.mockResolvedValue({ id: 'user-1' })
    mockRateLimit.mockResolvedValue(true)
    prismaMock.user.findUnique.mockResolvedValue({ username: 'art', role: 'player', gold: 100, gems: 5 })
    prismaMock.character.findMany.mockResolvedValue([hero])
  })

  it('refuses a caller without a session', async () => {
    mockGetAuthUser.mockResolvedValue(null)
    expect((await GET(makeNextRequest('https://api.test/api/site/heroes'))).status).toBe(401)
    expect(prismaMock.character.findMany).not.toHaveBeenCalled()
  })

  it('answers only with the heroes of the caller', async () => {
    const res = await GET(makeNextRequest('https://api.test/api/site/heroes'))
    const body = await res.json()
    expect(prismaMock.character.findMany.mock.calls[0][0].where).toEqual({ userId: 'user-1' })
    expect(res.headers.get('Cache-Control')).toContain('no-store')
    expect(body.account).toEqual({ name: 'art', gold: 100, gems: 5, staff: false })
    expect(body.heroes[0]).toMatchObject({ name: 'Degon', hall: 'warcamp', hp: 90, stamina: 60, attributes: { str: 32 } })
    expect(body.heroes[0].gear[0]).toMatchObject({ slot: 'helmet', imageKey: 'helm_dragon_visage', upgrade: 2 })
  })

  it('never sends the stance, the role or the account id', async () => {
    const text = JSON.stringify(await (await GET(makeNextRequest('https://api.test/api/site/heroes'))).json())
    expect(text).not.toContain('tance')
    expect(text).not.toContain('role')
    expect(text).not.toContain('user-1')
  })

  it('marks staff, so the page can show the way to the admin hall', async () => {
    prismaMock.user.findUnique.mockResolvedValue({ username: 'art', role: 'admin', gold: 0, gems: 0 })
    expect((await (await GET(makeNextRequest('https://api.test/api/site/heroes'))).json()).account.staff).toBe(true)
  })
})
