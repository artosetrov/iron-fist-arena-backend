import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/prisma', () => ({ prisma: {} }))
vi.mock('@prisma/client', () => ({ Prisma: {}, PrismaClient: class {} }))
vi.mock('../../src/lib/game/config', () => ({
  getGameConfig: async (_k: string, fallback: unknown) => fallback,
  getGameConfigs: async (defaults: Record<string, unknown>) => defaults,
}))

import {
  ACT_LEVELS, STORY, STORY_LOSSES_PASS, STORY_TALKS, parseStory, placesBehind, storyDone, storyView, type StoryFacts,
} from '@/lib/game/story-quests'
import { worldDeed } from '@/lib/game/world-deeds'
import { FACE_DOOR_LEVEL } from '@/lib/game/face-door'
import { BUILDING_UNLOCK_LEVELS } from '@/lib/game/tutorial'

const NOTHING: StoryFacts = {
  arenaWins: 0, armor: false, chronicle: false, gretta: false, campBoss: 0, mine: false, places: new Set(), heard: new Set(),
}
const EVERYTHING: StoryFacts = {
  arenaWins: 99, armor: true, chronicle: true, gretta: true, campBoss: 10, mine: true,
  places: new Set(['stones', 'sword', 'bones', 'pines', 'lantern', 'cart']), heard: new Set(STORY_TALKS),
}
const at = (id: string) => STORY.findIndex((q) => q.id === id)

describe('the story', () => {
  it('has five quests in the prologue and ten in act I, in the order of levels', () => {
    expect(STORY.filter((q) => q.act === 0)).toHaveLength(5)
    expect(STORY.filter((q) => q.act === 1)).toHaveLength(10)
    expect(new Set(STORY.map((q) => q.id)).size).toBe(STORY.length)
    for (let i = 1; i < STORY.length; i++) expect(STORY[i].level).toBeGreaterThanOrEqual(STORY[i - 1].level)
  })

  it('never sends a hero to a door that is still shut at that level', () => {
    const quest = (id: string) => STORY[at(id)].level
    expect(quest('two_books')).toBeGreaterThanOrEqual(BUILDING_UNLOCK_LEVELS.achievements)
    expect(quest('the_pass')).toBeGreaterThanOrEqual(FACE_DOOR_LEVEL)
    expect(quest('the_yard')).toBeGreaterThanOrEqual(BUILDING_UNLOCK_LEVELS.dungeon)
    expect(quest('the_backed')).toBeGreaterThanOrEqual(BUILDING_UNLOCK_LEVELS.tavern)
    expect(quest('night_shift')).toBeGreaterThanOrEqual(BUILDING_UNLOCK_LEVELS.gold_mine)
    expect(quest('the_quota')).toBeGreaterThanOrEqual(Math.max(BUILDING_UNLOCK_LEVELS.battle_pass, BUILDING_UNLOCK_LEVELS.leaderboard))
    for (const [id, spot] of [['five_backs', 'stones'], ['nobodys_sword', 'sword'], ['bones_by_the_fire', 'bones'],
      ['who_went_before', 'pines'], ['who_went_before', 'lantern'], ['night_shift', 'cart']]) {
      expect(worldDeed(spot)?.level, spot).toBeLessThanOrEqual(quest(id))
    }
  })

  it('stands on the first quest till something is done, and nothing done late is skipped', () => {
    expect(storyDone(0, 50, NOTHING)).toBe(0)
    // Ten wins, but no armor: the second quest waits.
    expect(storyDone(0, 50, { ...NOTHING, arenaWins: 10 })).toBe(1)
  })

  it('counts at once what was done before the book, up to the hero\'s level', () => {
    expect(storyDone(0, 50, EVERYTHING)).toBe(STORY.length)
    expect(storyDone(0, 3, EVERYTHING)).toBe(at('the_pass'))
    expect(storyDone(0, 4, EVERYTHING)).toBe(at('bones_by_the_fire'))
  })

  it('never goes back', () => {
    expect(storyDone(6, 1, NOTHING)).toBe(6)
  })

  it('wants every part of a quest that has parts', () => {
    const from = at('who_went_before')
    expect(storyDone(from, 9, { ...NOTHING, places: new Set(['pines']) })).toBe(from)
    expect(storyDone(from, 9, { ...NOTHING, places: new Set(['pines', 'lantern']) })).toBe(from + 1)
  })
})

describe('the places beyond the wall', () => {
  const go = (deed: string, status: string) => ({ status, secretData: { deed, pays: true, level: 4, stamina: 0 } })

  it('are behind the hero when won, paid or not', () => {
    expect([...placesBehind([go('stones', 'claimed'), go('sword', 'played')])]).toEqual(['stones', 'sword'])
  })

  it('let the story by after enough defeats', () => {
    const lost = (n: number) => placesBehind(Array.from({ length: n }, () => go('stones', 'lost')))
    expect(lost(STORY_LOSSES_PASS - 1).size).toBe(0)
    expect(lost(STORY_LOSSES_PASS).has('stones')).toBe(true)
  })

  it('are not made up by a row that is not one', () => {
    expect(placesBehind([{ status: 'claimed', secretData: null }]).size).toBe(0)
  })
})

describe('the book', () => {
  it('shows one quest, its count, and whether the level is there', () => {
    const v = storyView({ done: at('ten_times'), heard: [] }, 7, { ...NOTHING, arenaWins: 6 })
    expect(v.current).toEqual({ id: 'ten_times', act: 1, level: 8, open: false, have: 6, need: 10 })
    expect(v.done).toHaveLength(at('ten_times'))
    expect(v.acts.map((a) => a.level)).toEqual([...ACT_LEVELS])
  })

  it('has no quest on the page when the written acts are over', () => {
    expect(storyView({ done: STORY.length, heard: [] }, 9, EVERYTHING).current).toBeNull()
  })

  it('reads a row it did not write as an empty book', () => {
    for (const bad of [null, 5, { done: 'x', heard: 'y' }, { done: -3 }]) expect(parseStory(bad)).toEqual({ done: 0, heard: [] })
    expect(parseStory({ done: 99, heard: ['velmor', 'nobody'] })).toEqual({ done: STORY.length, heard: ['velmor'] })
  })
})
