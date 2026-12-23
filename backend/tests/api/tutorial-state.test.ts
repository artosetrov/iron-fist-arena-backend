import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { mockGetAuthUser, prismaMock } = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  prismaMock: {
    character: { findUnique: vi.fn() },
    tutorialQuest: { createMany: vi.fn(), findMany: vi.fn() },
    milestoneClaim: { findMany: vi.fn() },
  },
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: mockGetAuthUser }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/game/tutorial-analytics', () => ({ logTutorialEvent: vi.fn() }))

import { GET } from '@/app/api/tutorial/route'

const row = (questId: string, over: Record<string, unknown> = {}) => ({
  id: `row-${questId}`,
  characterId: 'char-1',
  questId,
  progress: 0,
  target: questId === 'win_3_pvp' ? 3 : 1,
  isCompleted: false,
  completedAt: null,
  rewardClaimed: false,
  createdAt: new Date('2026-12-10T00:00:00Z'),
  ...over,
})

const hero = (over: Record<string, unknown> = {}) => ({
  id: 'char-1',
  userId: 'user-1',
  level: 3,
  class: 'warrior',
  tutorialStep: 1,
  tutorialSkipped: false,
  referralCode: 'ABCDEFGH',
  prestigeLevel: 0,
  tutorialQuests: [row('equip_gear', { isCompleted: true, rewardClaimed: true }), row('win_3_pvp')],
  ...over,
})

const get = () => GET(makeNextRequest('http://localhost/api/tutorial?character_id=char-1'))

describe('GET /api/tutorial — the quest chain', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockGetAuthUser.mockResolvedValue({ id: 'user-1' })
    prismaMock.milestoneClaim.findMany.mockResolvedValue([])
    prismaMock.tutorialQuest.createMany.mockResolvedValue({ count: 1 })
  })

  it('hands a level-3 hero the dungeon quest', async () => {
    prismaMock.character.findUnique.mockResolvedValue(hero())
    // The table gives rows back in no particular order.
    prismaMock.tutorialQuest.findMany.mockResolvedValue([
      row('first_dungeon'),
      row('win_3_pvp'),
      row('equip_gear', { isCompleted: true, rewardClaimed: true }),
    ])

    const body = await (await get()).json()

    expect(prismaMock.tutorialQuest.createMany).toHaveBeenCalledWith({
      data: [{ characterId: 'char-1', questId: 'first_dungeon', target: 1 }],
      skipDuplicates: true,
    })
    expect(body.quests.map((q: { questId: string }) => q.questId)).toEqual([
      'equip_gear',
      'win_3_pvp',
      'first_dungeon',
    ])
    expect(body.quests[2].rewards).toEqual({ gold: 200, consumable_type: null, consumable_amount: 0 })
  })

  it('creates nothing below the unlock level', async () => {
    prismaMock.character.findUnique.mockResolvedValue(hero({ level: 2 }))

    const body = await (await get()).json()

    expect(prismaMock.tutorialQuest.createMany).not.toHaveBeenCalled()
    expect(body.quests).toHaveLength(2)
  })

  it('creates nothing once the hero has the quest', async () => {
    prismaMock.character.findUnique.mockResolvedValue(
      hero({ level: 4, tutorialQuests: [row('equip_gear'), row('win_3_pvp'), row('first_dungeon')] }),
    )

    await get()

    expect(prismaMock.tutorialQuest.createMany).not.toHaveBeenCalled()
  })

  it.each([
    ['before the welcome gift', { tutorialStep: 0, tutorialQuests: [] }],
    ['after a skip', { tutorialStep: 3, tutorialSkipped: true }],
    ['after prestige', { prestigeLevel: 1 }],
  ])('creates nothing %s', async (_name, over) => {
    prismaMock.character.findUnique.mockResolvedValue(hero({ level: 10, ...over }))

    const response = await get()

    expect(response.status).toBe(200)
    expect(prismaMock.tutorialQuest.createMany).not.toHaveBeenCalled()
  })

  it('hands a level-10 hero the mine and the battle pass, with gold on both', async () => {
    const have = [row('equip_gear'), row('win_3_pvp'), row('first_dungeon')]
    prismaMock.character.findUnique.mockResolvedValue(hero({ level: 10, tutorialQuests: have }))
    prismaMock.tutorialQuest.findMany.mockResolvedValue([row('explore_endgame'), ...have, row('start_mining')])

    const body = await (await get()).json()

    expect(prismaMock.tutorialQuest.createMany).toHaveBeenCalledWith({
      data: [
        { characterId: 'char-1', questId: 'start_mining', target: 1 },
        { characterId: 'char-1', questId: 'explore_endgame', target: 1 },
      ],
      skipDuplicates: true,
    })
    const quests = body.quests as Array<{ questId: string; rewards: { gold: number } }>
    expect(quests.map((q) => q.questId)).toEqual([
      'equip_gear', 'win_3_pvp', 'first_dungeon', 'start_mining', 'explore_endgame',
    ])
    expect(quests[3].rewards.gold).toBe(250)
    expect(quests[4].rewards.gold).toBe(400)
  })

  it('returns quests in chain order whatever the stored order is', async () => {
    prismaMock.character.findUnique.mockResolvedValue(
      hero({ level: 1, tutorialQuests: [row('win_3_pvp'), row('equip_gear')] }),
    )

    const body = await (await get()).json()

    expect(body.quests.map((q: { questId: string }) => q.questId)).toEqual(['equip_gear', 'win_3_pvp'])
  })
})
