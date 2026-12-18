/**
 * The tutorial quest chain, as the server runs it.
 *
 * Two breaks shipped unnoticed (funnel 2026-12-18): no dice route counted a
 * win toward "win 3 arena fights", and nothing created the quests after the
 * two level-1 ones. These tests pin the rules that close both.
 */
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'
import {
  LIVE_TUTORIAL_QUEST_IDS,
  TUTORIAL_QUESTS,
  tutorialQuestForWin,
  tutorialQuestsToUnlock,
} from '@/lib/game/tutorial'

const API = join(__dirname, '../../src/app/api')
const source = (route: string) => readFileSync(join(API, route), 'utf8')

describe('tutorialQuestForWin', () => {
  it('counts an arena win against a bot the same as against a player', () => {
    expect(tutorialQuestForWin('bot')).toBe('win_3_pvp')
    expect(tutorialQuestForWin('pvp')).toBe('win_3_pvp')
  })

  it('counts a boss win toward the dungeon quest', () => {
    expect(tutorialQuestForWin('dungeon_boss')).toBe('first_dungeon')
  })
})

describe('tutorialQuestsToUnlock', () => {
  const ids = (level: number, existing: string[]) =>
    tutorialQuestsToUnlock(level, existing).map((quest) => quest.id)

  it('adds nothing for a new hero who holds the two starter quests', () => {
    expect(ids(1, ['equip_gear', 'win_3_pvp'])).toEqual([])
    expect(ids(2, ['equip_gear', 'win_3_pvp'])).toEqual([])
  })

  it('adds the dungeon quest at level 3, the mine at 5, the battle pass at 10', () => {
    expect(ids(3, ['equip_gear', 'win_3_pvp'])).toEqual(['first_dungeon'])
    expect(ids(4, ['equip_gear', 'win_3_pvp', 'first_dungeon'])).toEqual([])
    expect(ids(5, ['equip_gear', 'win_3_pvp', 'first_dungeon'])).toEqual(['start_mining'])
    expect(ids(10, ['equip_gear', 'win_3_pvp', 'first_dungeon', 'start_mining'])).toEqual(['explore_endgame'])
  })

  it('never adds a quest twice, and never one that is not live', () => {
    const all = ['equip_gear', 'win_3_pvp', 'first_dungeon', 'start_mining', 'explore_endgame']
    expect(ids(50, all)).toEqual([])
    // "Join a guild" unlocks at 15 and has no guild to join.
    expect(ids(50, [])).not.toContain('join_guild')
  })

  it('returns quests in chain order', () => {
    const order = TUTORIAL_QUESTS.map((quest) => quest.id)
    const unlocked = ids(50, [])
    expect(unlocked).toEqual(order.filter((id) => unlocked.includes(id)))
    expect(unlocked.slice(0, 3)).toEqual(['equip_gear', 'win_3_pvp', 'first_dungeon'])
  })
})

describe('live tutorial quests', () => {
  // Where each live quest is counted. A quest listed as live with no counter
  // would sit on the Hub at 0/N forever.
  const COUNTERS: Record<string, string[]> = {
    equip_gear: ['inventory/equip/route.ts'],
    win_3_pvp: ['pvp/resolve/route.ts', 'pvp/fight/route.ts', 'pvp/revenge/[id]/route.ts'],
    first_dungeon: ['dungeons/fight/route.ts', 'dungeons/run/[id]/fight/route.ts'],
    start_mining: ['minigames/gold-mine/start/route.ts'],
    try_tavern: ['minigames/shell-game/guess/route.ts'],
    explore_endgame: ['battle-pass/route.ts'],
  }

  it('each one is counted on a route', () => {
    expect(Object.keys(COUNTERS).sort()).toEqual([...LIVE_TUTORIAL_QUEST_IDS].sort())
    for (const [questId, routes] of Object.entries(COUNTERS)) {
      for (const route of routes) {
        expect(source(route), `${route} counts ${questId}`).toMatch(
          new RegExp(`updateTutorialQuestProgress\\(\\s*prisma,\\s*\\w[\\w.]*,\\s*'${questId}'`),
        )
      }
    }
  })

  it('dice matches count every win, by opponent kind', () => {
    const complete = source('pvp/match/complete/route.ts')
    expect(complete).toMatch(
      /attackerWon\s*\?\s*afterCommit\('tutorial quest', updateTutorialQuestProgress\(prisma, attacker\.id, tutorialQuestForWin\(opponentType\)\)/,
    )
  })

  it('each one promises only what the claim can pay', () => {
    const payable = new Set(['gold', 'consumable_type', 'consumable_amount', 'item_catalog_id'])
    for (const quest of TUTORIAL_QUESTS.filter((q) => LIVE_TUTORIAL_QUEST_IDS.has(q.id))) {
      expect(Object.keys(quest.rewards).filter((kind) => !payable.has(kind)), quest.id).toEqual([])
    }
  })

  it('the app cannot report progress itself', () => {
    const quest = source('tutorial/quest/route.ts')
    expect(quest).not.toMatch(/handleProgress/)
  })
})
