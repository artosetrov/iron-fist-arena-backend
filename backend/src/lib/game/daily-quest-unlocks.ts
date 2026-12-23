// =============================================================================
// daily-quest-unlocks.ts — which daily quests a hero can be given
// =============================================================================

import type { QuestType } from '@prisma/client'
import { isBuildingUnlocked } from './tutorial'

/** Daily quests handed out per day. The daily bonus pays for all of them. */
export const DAILY_QUEST_COUNT = 3

/**
 * The hub building a daily quest is done in, for quests whose building opens
 * by level (BUILDING_UNLOCK_LEVELS in ./tutorial). The Arena, the Shop and the
 * Hero screen are open from level 1, so their quests are not listed.
 */
const DAILY_QUEST_BUILDING: Partial<Record<QuestType, string>> = {
  dungeons_complete: 'dungeon',
  gold_mine_collect: 'gold_mine',
  shell_game_play: 'tavern',
}

/** True when a hero of this level has opened the building the quest is done in. */
export function isDailyQuestOpenAt(questType: QuestType, characterLevel: number): boolean {
  const building = DAILY_QUEST_BUILDING[questType]
  return building === undefined || isBuildingUnlocked(building, characterLevel)
}

function shuffled<T>(items: readonly T[], random: () => number): T[] {
  const result = [...items]
  for (let i = result.length - 1; i > 0; i--) {
    const j = Math.floor(random() * (i + 1))
    ;[result[i], result[j]] = [result[j], result[i]]
  }
  return result
}

/**
 * Today's quests for a hero of this level: a random draw from the quests whose
 * building the hero has opened.
 *
 * The draw used to ignore level, so about four new heroes in five were handed
 * a dungeon or a mine quest while the hub still showed that building locked,
 * and the daily bonus needs every quest of the day. In the 60 days to
 * 2026-12-19 players completed 0 of 14 dungeon quests and 1 of 16 mine quests.
 *
 * A pool edited in the admin panel can leave fewer than DAILY_QUEST_COUNT open
 * quests; the rest of the pool then fills the day, as before.
 */
export function pickDailyQuests<T extends { questType: QuestType }>(
  pool: readonly T[],
  characterLevel: number,
  random: () => number = Math.random,
): T[] {
  const open = pool.filter((quest) => isDailyQuestOpenAt(quest.questType, characterLevel))
  const closed = pool.filter((quest) => !isDailyQuestOpenAt(quest.questType, characterLevel))
  return [...shuffled(open, random), ...shuffled(closed, random)].slice(0, DAILY_QUEST_COUNT)
}
