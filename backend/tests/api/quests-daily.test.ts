/**
 * GET /api/quests/daily — the day's quests are drawn for the hero's level:
 * no dungeon or mine quest before that building opens (2026-12-19).
 */
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { mockGetAuthUser, prismaMock } = vi.hoisted(() => ({
  mockGetAuthUser: vi.fn(),
  prismaMock: {
    character: { findUnique: vi.fn() },
    dailyQuest: { findMany: vi.fn(), createMany: vi.fn() },
    questDefinition: { findMany: vi.fn() },
    $queryRawUnsafe: vi.fn(),
    $transaction: vi.fn(),
  },
}))

vi.mock('@/lib/auth', () => ({ getAuthUser: mockGetAuthUser }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/game/combat-loader', () => ({
  invalidatePassiveCache: vi.fn(),
  invalidateSkillCache: vi.fn(),
}))
vi.mock('@/lib/game/battle-pass', () => ({ awardBattlePassXp: vi.fn() }))
vi.mock('@/lib/game/live-config', () => ({ getBattlePassConfig: vi.fn() }))
vi.mock('@/lib/game/reward-grants', () => ({ grantRewardEntries: vi.fn() }))

import { GET } from '@/app/api/quests/daily/route'
import { BUILDING_UNLOCK_LEVELS } from '@/lib/game/tutorial'

type CreatedQuest = {
  characterId: string
  questType: string
  target: number
  rewardGold: number
  rewardXp: number
  rewardGems: number
  day: string
}

const get = () => GET(makeNextRequest('http://localhost/api/quests/daily?character_id=char-1'))

/** Runs GET for a hero with no quests today and returns the rows it created. */
async function questsCreatedAt(level: number): Promise<CreatedQuest[]> {
  prismaMock.character.findUnique.mockResolvedValue({
    id: 'char-1',
    userId: 'user-1',
    level,
    dailyBonusDate: null,
  })
  let created: CreatedQuest[] = []
  prismaMock.dailyQuest.createMany.mockImplementation(async ({ data }: { data: CreatedQuest[] }) => {
    created = data
    return { count: data.length }
  })
  prismaMock.dailyQuest.findMany
    .mockResolvedValueOnce([])
    .mockResolvedValueOnce([]) // once more under the hero's lock
    .mockImplementationOnce(async () =>
      created.map((quest, index) => ({
        id: `quest-${index}`,
        ...quest,
        progress: 0,
        completed: false,
        createdAt: new Date(),
        updatedAt: new Date(),
      })),
    )

  const response = await get()
  expect(response.status).toBe(200)
  const body = await response.json()
  expect(body.quests).toHaveLength(created.length)
  return created
}

describe('GET /api/quests/daily — the draw follows the hero level', () => {
  beforeEach(() => {
    vi.clearAllMocks()
    mockGetAuthUser.mockResolvedValue({ id: 'user-1' })
    prismaMock.$transaction.mockImplementation(async (run: (tx: typeof prismaMock) => unknown) => run(prismaMock))
    // No admin quest definitions: the built-in pool is used.
    prismaMock.questDefinition.findMany.mockResolvedValue([])
  })

  it('reads the hero level', async () => {
    await questsCreatedAt(1)
    expect(prismaMock.character.findUnique).toHaveBeenCalledWith(
      expect.objectContaining({ select: expect.objectContaining({ level: true }) }),
    )
  })

  it('never gives a level-1 hero a dungeon, mine or Shell Game quest', async () => {
    for (let i = 0; i < 60; i++) {
      const created = await questsCreatedAt(1)
      const types = created.map((quest) => quest.questType)
      expect(types).toHaveLength(3)
      expect(new Set(types).size).toBe(3)
      expect(types).not.toContain('dungeons_complete')
      expect(types).not.toContain('gold_mine_collect')
      expect(types).not.toContain('shell_game_play')
    }
  })

  it('keeps the mine quest back until the Gold Mine opens', async () => {
    const level = BUILDING_UNLOCK_LEVELS.gold_mine - 1
    for (let i = 0; i < 60; i++) {
      const types = (await questsCreatedAt(level)).map((quest) => quest.questType)
      expect(types).not.toContain('gold_mine_collect')
    }
  })

  it('offers the dungeon and the mine quest once both buildings are open', async () => {
    const level = Math.max(BUILDING_UNLOCK_LEVELS.dungeon, BUILDING_UNLOCK_LEVELS.gold_mine)
    const seen = new Set<string>()
    for (let i = 0; i < 200; i++) {
      for (const quest of await questsCreatedAt(level)) seen.add(quest.questType)
    }
    expect(seen.has('dungeons_complete')).toBe(true)
    expect(seen.has('gold_mine_collect')).toBe(true)
  })

  it('keeps targets and rewards as the pool defines them', async () => {
    for (let i = 0; i < 40; i++) {
      for (const quest of await questsCreatedAt(1)) {
        if (quest.questType === 'pvp_wins') {
          expect(quest.target).toBeGreaterThanOrEqual(2)
          expect(quest.target).toBeLessThanOrEqual(5)
          expect(quest).toMatchObject({ rewardGold: 300, rewardXp: 150, rewardGems: 0 })
        }
        if (quest.questType === 'consumable_use') {
          expect(quest.target).toBeGreaterThanOrEqual(1)
          expect(quest.target).toBeLessThanOrEqual(3)
          expect(quest).toMatchObject({ rewardGold: 150, rewardXp: 80, rewardGems: 0 })
        }
      }
    }
  })

  it('takes the hand another look has just dealt, and deals no second one', async () => {
    prismaMock.character.findUnique.mockResolvedValue({ id: 'char-1', userId: 'user-1', level: 1, dailyBonusDate: null })
    const dealt = [{ id: 'q', questType: 'pvp_wins', target: 2, progress: 0, completed: false, rewardGold: 300, rewardXp: 150, rewardGems: 0 }]
    prismaMock.dailyQuest.findMany.mockResolvedValueOnce([]).mockResolvedValueOnce(dealt)
    const body = await (await get()).json()
    expect(body.quests.map((q: { id: string }) => q.id)).toEqual(['q'])
    expect(prismaMock.$queryRawUnsafe).toHaveBeenCalledWith(expect.stringContaining('FOR UPDATE'), 'char-1')
    expect(prismaMock.dailyQuest.createMany).not.toHaveBeenCalled()
  })

  it('leaves the day alone when the hero already has quests', async () => {
    prismaMock.character.findUnique.mockResolvedValue({
      id: 'char-1',
      userId: 'user-1',
      level: 1,
      dailyBonusDate: null,
    })
    prismaMock.dailyQuest.findMany.mockResolvedValue([
      {
        id: 'quest-old',
        characterId: 'char-1',
        questType: 'dungeons_complete',
        target: 2,
        progress: 0,
        completed: false,
        rewardGold: 250,
        rewardXp: 200,
        rewardGems: 0,
        day: new Date().toISOString().slice(0, 10),
      },
    ])

    const body = await (await get()).json()

    expect(prismaMock.dailyQuest.createMany).not.toHaveBeenCalled()
    expect(body.quests.map((quest: { type: string }) => quest.type)).toEqual(['dungeons_complete'])
  })
})
