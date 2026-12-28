// =============================================================================
// story-quests.ts — the quest book: where the hero stands in the story
// =============================================================================
//
// Art, 2026-12-27/28: one book on the Library's table holds every quest. The
// story runs in order, one quest at a time; side jobs come as the hero takes
// them. This file knows the order and what makes each quest done. The words of
// the pages are the app's (EN and RU), by the ids below.
//
// Almost nothing is asked of the app: a quest is done when the server already
// knows the thing happened (fights won, a boss slain, a place's own game won),
// so a hero who did it before the book gets it at once. Only a talk leaves no
// trace, so the app says it was heard; a word costs and pays nothing.
//
// The book pays no gold, gems or XP: every step is paid where it happens.
//
// Kept per hero in one minigame_sessions row with an id of its own, like the
// door with a face: how many quests are behind him, and what he has heard.
// `done` never goes back.
//
// Closed to everybody until the `story_quests` flag opens it. Act I needs the
// places beyond the wall: open it no wider than `world_deeds`.

import type { Prisma, PrismaClient } from '@prisma/client'
import { loadFaceDoor } from './face-door'
import { DEED_GAME_TYPE, parseDeedGo } from './world-deeds'

type Tx = Prisma.TransactionClient
type Reader = PrismaClient | Tx

export const STORY_FLAG = 'story_quests'
export const STORY_GAME_TYPE = 'story_quests'
export const storyRowId = (characterId: string): string => `story:${characterId}`

/** What the hero can only have been told or shown. */
export const STORY_TALKS = ['velmor', 'grotmund', 'herald', 'season', 'names'] as const
export type StoryTalk = (typeof STORY_TALKS)[number]
export const isStoryTalk = (v: unknown): v is StoryTalk => STORY_TALKS.some((t) => t === v)

/** Lost this many times at a place, the story goes on without a win: a puzzle must not end it. */
export const STORY_LOSSES_PASS = 3

/** What the server knows of the hero, all the story asks about. */
export interface StoryFacts {
  arenaWins: number
  /** A piece of armor went on. */
  armor: boolean
  /** A reward was taken from the chronicler. */
  chronicle: boolean
  /** Gretta has given the quest of the door. */
  gretta: boolean
  /** The furthest boss slain in the Training Camp. */
  campBoss: number
  /** A cart was sent down the mine. */
  mine: boolean
  /** Places won, or lost often enough. */
  places: ReadonlySet<string>
  heard: ReadonlySet<StoryTalk>
}

/** How much of a quest is done. */
type Count = (f: StoryFacts) => { have: number; need: number }

const all = (...parts: Array<(f: StoryFacts) => boolean>): Count => (f) => ({
  have: parts.filter((p) => p(f)).length, need: parts.length,
})
const wins = (need: number): Count => (f) => ({ have: Math.min(f.arenaWins, need), need })
const boss = (floor: number): Count => (f) => ({ have: f.campBoss >= floor ? 1 : 0, need: 1 })
const place = (id: string) => (f: StoryFacts): boolean => f.places.has(id)
const heard = (id: StoryTalk) => (f: StoryFacts): boolean => f.heard.has(id)

export interface StoryQuest {
  id: string
  /** 0 is the prologue. */
  act: number
  level: number
  count: Count
}

export const STORY: readonly StoryQuest[] = [
  { id: 'first_blood', act: 0, level: 1, count: wins(1) },
  { id: 'borrowed_iron', act: 0, level: 1, count: all((f) => f.armor) },
  { id: 'nobody_dies', act: 0, level: 2, count: wins(3) },
  { id: 'two_books', act: 0, level: 2, count: all((f) => f.chronicle, heard('velmor')) },
  { id: 'the_pass', act: 0, level: 4, count: all((f) => f.gretta) },

  { id: 'five_backs', act: 1, level: 4, count: all(place('stones')) },
  { id: 'nobodys_sword', act: 1, level: 4, count: all(place('sword')) },
  { id: 'the_yard', act: 1, level: 4, count: boss(1) },
  { id: 'bones_by_the_fire', act: 1, level: 5, count: all(place('bones')) },
  { id: 'who_went_before', act: 1, level: 5, count: all(place('pines'), place('lantern')) },
  { id: 'the_backed', act: 1, level: 6, count: all(heard('grotmund')) },
  { id: 'night_shift', act: 1, level: 6, count: all((f) => f.mine, place('cart')) },
  { id: 'the_quota', act: 1, level: 8, count: all(heard('herald'), heard('season'), heard('names')) },
  { id: 'ten_times', act: 1, level: 8, count: wins(10) },
  { id: 'bonebreaker', act: 1, level: 9, count: boss(10) },
]

/** The level each act's seal breaks at. Acts II to V have no quests yet. */
export const ACT_LEVELS = [1, 4, 10, 30, 42, 50] as const

export interface StoryState {
  /** Quests behind the hero, from the first. */
  done: number
  heard: StoryTalk[]
}

export function parseStory(data: unknown): StoryState {
  const raw = (data ?? {}) as { done?: unknown; heard?: unknown }
  const done = typeof raw.done === 'number' && Number.isInteger(raw.done) ? raw.done : 0
  return {
    done: Math.min(STORY.length, Math.max(0, done)),
    heard: Array.isArray(raw.heard) ? STORY_TALKS.filter((t) => (raw.heard as unknown[]).includes(t)) : [],
  }
}

export async function loadStory(db: Reader, characterId: string): Promise<StoryState> {
  const row = await db.minigameSession.findUnique({ where: { id: storyRowId(characterId) }, select: { secretData: true } })
  return parseStory(row?.secretData)
}

async function save(tx: Tx, characterId: string, state: StoryState): Promise<void> {
  const secretData = { ...state } as unknown as Prisma.InputJsonValue
  await tx.minigameSession.upsert({
    where: { id: storyRowId(characterId) },
    create: { id: storyRowId(characterId), characterId, gameType: STORY_GAME_TYPE, status: 'quest', secretData },
    update: { secretData },
  })
}

const PLACES = ['stones', 'sword', 'bones', 'pines', 'lantern', 'cart']

/** Places this hero has won, or lost STORY_LOSSES_PASS times. */
export function placesBehind(goes: ReadonlyArray<{ status: string; secretData: unknown }>): Set<string> {
  const losses = new Map<string, number>()
  const behind = new Set<string>()
  for (const go of goes) {
    const deed = parseDeedGo(go.secretData)?.deed
    if (!deed) continue
    if (go.status !== 'lost') behind.add(deed)
    else {
      const lost = (losses.get(deed) ?? 0) + 1
      losses.set(deed, lost)
      if (lost >= STORY_LOSSES_PASS) behind.add(deed)
    }
  }
  return behind
}

/** `heard` is the caller's: it lives in the story's own row. */
export async function loadStoryFacts(db: Reader, characterId: string, arenaWins: number): Promise<Omit<StoryFacts, 'heard'>> {
  const [gear, worn, reward, door, camp, cart, goes] = await Promise.all([
    db.tutorialQuest.findFirst({ where: { characterId, questId: 'equip_gear', isCompleted: true }, select: { id: true } }),
    // Heroes older than that quest: whatever they wear now.
    db.equipmentInventory.findFirst({
      where: { characterId, isEquipped: true, item: { itemType: { not: 'weapon' } } }, select: { id: true },
    }),
    db.achievement.findFirst({ where: { characterId, rewardClaimed: true }, select: { id: true } }),
    loadFaceDoor(db, characterId),
    db.dungeonProgress.findUnique({
      where: { characterId_dungeonId: { characterId, dungeonId: 'training_camp' } }, select: { bossIndex: true },
    }),
    db.goldMineSession.findFirst({ where: { characterId }, select: { id: true } }),
    db.minigameSession.findMany({
      where: {
        characterId, gameType: DEED_GAME_TYPE, status: { in: ['claimed', 'played', 'lost'] },
        OR: PLACES.map((deed) => ({ secretData: { path: ['deed'], equals: deed } })),
      },
      select: { status: true, secretData: true },
    }),
  ])
  return {
    arenaWins, armor: Boolean(gear ?? worn), chronicle: Boolean(reward), gretta: door !== null,
    campBoss: camp?.bossIndex ?? 0, mine: Boolean(cart), places: placesBehind(goes),
  }
}

const isDone = (q: StoryQuest, f: StoryFacts): boolean => {
  const { have, need } = q.count(f)
  return have >= need
}

/** How far the hero is: in order, and never past a quest his level has not reached. */
export function storyDone(from: number, level: number, facts: StoryFacts): number {
  let done = from
  while (done < STORY.length && level >= STORY[done].level && isDone(STORY[done], facts)) done++
  return done
}

/** The book as the app is told of it. */
export function storyView(state: StoryState, level: number, facts: StoryFacts) {
  const now = STORY[state.done]
  return {
    done: STORY.slice(0, state.done).map((q) => q.id),
    // The one quest on the open page; none when the written acts are over.
    current: now ? { id: now.id, act: now.act, level: now.level, open: level >= now.level, ...now.count(facts) } : null,
    /** How many quests each written act has: the empty sheets of the contents. */
    acts: ACT_LEVELS.map((at, act) => ({ act, level: at, quests: STORY.filter((q) => q.act === act).length })),
    heard: state.heard,
  }
}

/**
 * Where the story stands, moved on as far as the facts allow. The caller holds
 * the hero's row. `talk`: something the hero has just been told.
 */
export async function advanceStory(
  tx: Tx, characterId: string, hero: { level: number; arenaWins: number }, talk?: StoryTalk,
): Promise<ReturnType<typeof storyView>> {
  const state = await loadStory(tx, characterId)
  const heardNow = talk && !state.heard.includes(talk) ? [...state.heard, talk] : state.heard
  const facts: StoryFacts = { ...(await loadStoryFacts(tx, characterId, hero.arenaWins)), heard: new Set(heardNow) }
  const next: StoryState = { done: storyDone(state.done, hero.level, facts), heard: heardNow }
  if (next.done !== state.done || heardNow !== state.heard) await save(tx, characterId, next)
  return storyView(next, hero.level, facts)
}
