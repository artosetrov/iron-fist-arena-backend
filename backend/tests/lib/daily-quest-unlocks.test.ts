/**
 * A daily quest is only handed to a hero who has opened its building
 * (2026-12-19). The levels come from BUILDING_UNLOCK_LEVELS, the table the
 * hub locks buildings by, so the two cannot drift.
 */
import { describe, expect, it } from 'vitest'
import type { QuestType } from '@prisma/client'
import {
  DAILY_QUEST_COUNT,
  FIGHT_QUEST_BELOW_LEVEL,
  isDailyQuestOpenAt,
  pickDailyQuests,
} from '@/lib/game/daily-quest-unlocks'
import { BUILDING_UNLOCK_LEVELS } from '@/lib/game/tutorial'

/** The quest types the store build offers (the Shell Game one is filtered out). */
const STORE_POOL: { questType: QuestType }[] = [
  { questType: 'pvp_wins' },
  { questType: 'dungeons_complete' },
  { questType: 'gold_spent' },
  { questType: 'item_upgrade' },
  { questType: 'consumable_use' },
  { questType: 'gold_mine_collect' },
]

const FROM_LEVEL_ONE: QuestType[] = ['pvp_wins', 'gold_spent', 'item_upgrade', 'consumable_use']

/** Deterministic stand-in for Math.random (mulberry32). */
function seededRandom(seed: number): () => number {
  let state = seed
  return () => {
    state = (state + 0x6d2b79f5) | 0
    let t = Math.imul(state ^ (state >>> 15), state | 1)
    t ^= t + Math.imul(t ^ (t >>> 7), t | 61)
    return ((t ^ (t >>> 14)) >>> 0) / 4294967296
  }
}

const typesOf = (quests: { questType: QuestType }[]) => quests.map((quest) => quest.questType)

describe('isDailyQuestOpenAt', () => {
  it('opens arena, shop and hero quests at level 1', () => {
    for (const questType of FROM_LEVEL_ONE) {
      expect(isDailyQuestOpenAt(questType, 1)).toBe(true)
    }
  })

  it('opens the dungeon quest with the Dungeon', () => {
    const level = BUILDING_UNLOCK_LEVELS.dungeon
    expect(level).toBeGreaterThan(1)
    expect(isDailyQuestOpenAt('dungeons_complete', level - 1)).toBe(false)
    expect(isDailyQuestOpenAt('dungeons_complete', level)).toBe(true)
  })

  it('opens the mine quest with the Gold Mine', () => {
    const level = BUILDING_UNLOCK_LEVELS.gold_mine
    expect(level).toBeGreaterThan(1)
    expect(isDailyQuestOpenAt('gold_mine_collect', level - 1)).toBe(false)
    expect(isDailyQuestOpenAt('gold_mine_collect', level)).toBe(true)
  })

  it('opens the Shell Game quest with the Tavern', () => {
    const level = BUILDING_UNLOCK_LEVELS.tavern
    expect(isDailyQuestOpenAt('shell_game_play', level - 1)).toBe(false)
    expect(isDailyQuestOpenAt('shell_game_play', level)).toBe(true)
  })
})

describe('pickDailyQuests', () => {
  it('gives a new hero three different quests, none of them behind a locked building', () => {
    for (let seed = 1; seed <= 500; seed++) {
      const types = typesOf(pickDailyQuests(STORE_POOL, 1, seededRandom(seed)))
      expect(types).toHaveLength(DAILY_QUEST_COUNT)
      expect(new Set(types).size).toBe(DAILY_QUEST_COUNT)
      for (const questType of types) expect(FROM_LEVEL_ONE).toContain(questType)
    }
  })

  it('adds the dungeon quest at the Dungeon level and the mine quest at the Mine level', () => {
    const seen = (level: number) => {
      const types = new Set<QuestType>()
      for (let seed = 1; seed <= 500; seed++) {
        for (const questType of typesOf(pickDailyQuests(STORE_POOL, level, seededRandom(seed)))) {
          types.add(questType)
        }
      }
      return types
    }

    const atDungeon = seen(BUILDING_UNLOCK_LEVELS.dungeon)
    expect(atDungeon.has('dungeons_complete')).toBe(true)
    expect(atDungeon.has('gold_mine_collect')).toBe(BUILDING_UNLOCK_LEVELS.gold_mine <= BUILDING_UNLOCK_LEVELS.dungeon)

    const atMine = seen(BUILDING_UNLOCK_LEVELS.gold_mine)
    expect(atMine).toEqual(new Set(typesOf(STORE_POOL)))
  })

  it('always gives a newcomer a quest about won fights', () => {
    for (let level = 1; level < FIGHT_QUEST_BELOW_LEVEL; level++) {
      for (let seed = 1; seed <= 300; seed++) {
        const types = typesOf(pickDailyQuests(STORE_POOL, level, seededRandom(seed)))
        expect(types).toContain('pvp_wins')
        expect(new Set(types).size).toBe(DAILY_QUEST_COUNT)
      }
    }
    const later = Array.from({ length: 300 }, (_, seed) =>
      typesOf(pickDailyQuests(STORE_POOL, FIGHT_QUEST_BELOW_LEVEL, seededRandom(seed + 1))))
    expect(later.some((types) => !types.includes('pvp_wins'))).toBe(true)
  })

  it('gives a newcomer no fight quest when the admin took it out of the pool', () => {
    const pool = STORE_POOL.filter((quest) => quest.questType !== 'pvp_wins')
    const types = typesOf(pickDailyQuests(pool, 1, seededRandom(1)))
    expect(types).toHaveLength(DAILY_QUEST_COUNT)
    expect(types).not.toContain('pvp_wins')
  })

  it('draws the other open quests about equally often', () => {
    const counts = new Map<QuestType, number>()
    const draws = 6000
    const random = seededRandom(20261219)
    for (let i = 0; i < draws; i++) {
      for (const questType of typesOf(pickDailyQuests(STORE_POOL, 1, random))) {
        counts.set(questType, (counts.get(questType) ?? 0) + 1)
      }
    }
    // The fight quest every day, two of the other three beside it.
    expect(counts.get('pvp_wins')).toBe(draws)
    for (const questType of FROM_LEVEL_ONE.filter((type) => type !== 'pvp_wins')) {
      expect((counts.get(questType) ?? 0) / draws).toBeGreaterThan(0.64)
      expect((counts.get(questType) ?? 0) / draws).toBeLessThan(0.7)
    }
  })

  it('fills the day from the rest of the pool when too few quests are open', () => {
    const customPool: { questType: QuestType }[] = [
      { questType: 'dungeons_complete' },
      { questType: 'gold_mine_collect' },
      { questType: 'pvp_wins' },
    ]
    for (let seed = 1; seed <= 50; seed++) {
      const types = typesOf(pickDailyQuests(customPool, 1, seededRandom(seed)))
      expect(types).toHaveLength(DAILY_QUEST_COUNT)
      // The open quest always makes the cut, ahead of the locked ones.
      expect(types[0]).toBe('pvp_wins')
    }
  })

  it('returns what there is when the pool is smaller than a day', () => {
    expect(typesOf(pickDailyQuests([{ questType: 'pvp_wins' }], 1))).toEqual(['pvp_wins'])
    expect(pickDailyQuests([], 30)).toEqual([])
  })
})
