import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const {
  mockGetAuthUser,
  prismaMock,
} = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  prismaMock: {
    character: {
      findUnique: vi.fn(),
    },
    pvpMatch: {
      findMany: vi.fn(),
    },
  },
}))

vi.mock('@/lib/auth', () => ({
  getAuthUser: mockGetAuthUser,
}))

vi.mock('@/lib/prisma', () => ({
  prisma: prismaMock,
}))

import { GET } from '@/app/api/pvp/history/route'

describe('GET /api/pvp/history', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockGetAuthUser.mockResolvedValue({ id: 'user-1' })
    prismaMock.character.findUnique.mockResolvedValue({ userId: 'user-1' })
    prismaMock.pvpMatch.findMany.mockResolvedValue([])
  })

  it('skips history rows whose opponent relation is missing instead of crashing the whole response', async () => {
    prismaMock.pvpMatch.findMany.mockResolvedValueOnce([
      {
        id: 'match-bot',
        player1Id: 'char-1',
        player2Id: null,
        player1RatingBefore: 1000,
        player1RatingAfter: 1010,
        player2RatingBefore: 0,
        player2RatingAfter: 0,
        winnerId: 'char-1',
        goldReward: 10,
        xpReward: 20,
        turnsTaken: 5,
        matchType: 'bot',
        isRevenge: false,
        playedAt: new Date('2026-04-18T10:00:00.000Z'),
        player1: {
          id: 'char-1',
          characterName: 'Hero',
          class: 'warrior',
          level: 10,
        },
        player2: null,
      },
      {
        id: 'match-pvp',
        player1Id: 'char-1',
        player2Id: 'char-2',
        player1RatingBefore: 1010,
        player1RatingAfter: 1020,
        player2RatingBefore: 990,
        player2RatingAfter: 980,
        winnerId: 'char-1',
        goldReward: 15,
        xpReward: 25,
        turnsTaken: 6,
        matchType: 'ranked',
        isRevenge: false,
        playedAt: new Date('2026-04-18T11:00:00.000Z'),
        player1: {
          id: 'char-1',
          characterName: 'Hero',
          class: 'warrior',
          level: 10,
        },
        player2: {
          id: 'char-2',
          characterName: 'Villain',
          class: 'mage',
          level: 11,
        },
      },
    ])

    const response = await GET(
      makeNextRequest('http://localhost/api/pvp/history?character_id=char-1'),
    )

    expect(response.status).toBe(200)
    await expect(response.json()).resolves.toMatchObject({
      total: 1,
      history: [
        {
          matchId: 'match-pvp',
          opponent: {
            id: 'char-2',
            name: 'Villain',
          },
        },
      ],
    })
  })

  it('lists starter bots from the match snapshot when the client asks for them', async () => {
    prismaMock.pvpMatch.findMany.mockResolvedValue([
      {
        id: 'match-bot',
        player1Id: 'char-1',
        player2Id: null,
        player1RatingBefore: 1000,
        player1RatingAfter: 1014,
        player2RatingBefore: 1000,
        player2RatingAfter: 1000,
        winnerId: 'char-1',
        goldReward: 10,
        xpReward: 20,
        turnsTaken: 5,
        matchType: 'bot',
        opponentType: 'bot',
        opponentSnapshot: { kind: 'bot', id: 'npc_mage_0_1_3', character_name: 'Grim', class: 'mage', level: 2, avatar: 'orc_m_shaman' },
        isRevenge: false,
        playedAt: new Date('2026-12-24T18:00:00.000Z'),
        player1: { id: 'char-1', characterName: 'Hero', class: 'warrior', level: 2 },
        player2: null,
      },
    ])

    const asked = await GET(
      makeNextRequest('http://localhost/api/pvp/history?character_id=char-1&include_bots=1'),
    )
    await expect(asked.json()).resolves.toMatchObject({
      total: 1,
      history: [{ matchId: 'match-bot', won: true, ratingChange: 14, opponent: { id: 'npc_mage_0_1_3', name: 'Grim', level: 2 } }],
    })

    const older = await GET(
      makeNextRequest('http://localhost/api/pvp/history?character_id=char-1'),
    )
    await expect(older.json()).resolves.toMatchObject({ total: 0, history: [] })
  })

  it("says which rival has no player behind him, and never the account's provider", async () => {
    const fight = (id: string, name: string, authProvider: string | null) => ({
      id: `m-${id}`, player1Id: 'char-1', player2Id: id, winnerId: 'char-1',
      player1RatingBefore: 1000, player1RatingAfter: 1010, player2RatingBefore: 1000, player2RatingAfter: 990,
      goldReward: 1, xpReward: 1, turnsTaken: 1, matchType: 'ranked', isRevenge: false, playedAt: new Date(),
      player1: { id: 'char-1', characterName: 'Hero', class: 'warrior', level: 11, user: { authProvider: 'google' } },
      player2: { id, characterName: name, class: 'tank', level: 11, avatar: null, user: { authProvider } },
    })
    prismaMock.pvpMatch.findMany.mockResolvedValue([fight('bot', 'ShadowEdge', 'bot'), fight('man', 'Ann', 'apple')])
    const res = await GET(makeNextRequest('http://localhost/api/pvp/history?character_id=char-1'))
    const text = JSON.stringify(await res.json())
    expect(JSON.parse(text).history.map((m: { opponent: { isBot: boolean } }) => m.opponent.isBot)).toEqual([true, false])
    expect(text).not.toContain('authProvider')
  })
})
