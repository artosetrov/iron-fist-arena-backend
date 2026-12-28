// =============================================================================
// face-door.ts — the door with a face: the quest that opens the Descent
// =============================================================================
//
// Art, 2026-12-28: at level 4 the Descent does not open by itself, a quest to
// open it does. Under the city is a door with a face pressed into it. It opens
// to a mask that was broken into seven; the lower jaw is enough for a start.
//
//   offered     level 4: Gretta waits in the tavern;
//   taken       the hero may go down the forty-second well, under the tavern;
//   knot_slain  the Knot is dead (/pvp/match/start, opponent_type `quest_boss`),
//               one half of the jaw came off its face;
//   jaw_whole   the other half was found in its nest, by torch;
//   open        both halves are in the door. For good.
//
// The first descent after that is free. The fight costs no stamina and nothing
// is lost with it: a quest must not stall on an empty bar. It pays XP once.
// Gold lies in the nest, in two purses, once per ACCOUNT: heroes can be deleted.
//
// Kept per hero in one minigame_sessions row with an id of its own, so it goes
// when the hero goes and needs no migration. Every step is taken under the
// hero's row lock.
//
// Nobody loses what he had. Heroes of level 4+ on the day this ships get an
// open door (migration 20261228c_face_door_open), and so does whoever starts a
// descent from an app that does not know of the door (it does not send `door`).

import type { Prisma, PrismaClient } from '@prisma/client'
import { ACCOUNT_ONCE, claimAccountOnce } from './account-once'
import { levelScaledReward } from './balance'
import type { Enemy } from './dungeon'

type Tx = Prisma.TransactionClient
type Reader = PrismaClient | Tx

export const FACE_DOOR_GAME_TYPE = 'face_door'
export const FACE_DOOR_LEVEL = 4
export const faceDoorRowId = (characterId: string): string => `face_door:${characterId}`

export const FACE_DOOR_STEPS = ['taken', 'knot_slain', 'jaw_whole', 'open'] as const
export type FaceDoorStep = (typeof FACE_DOOR_STEPS)[number]
export type FaceDoorStage = FaceDoorStep | 'locked' | 'offered'

interface FaceDoorState {
  step: FaceDoorStep
  /** The descent this quest has earned and the hero has not made yet. */
  freeDescent: boolean
}

/**
 * The Knot: rats that drank the forty-second well dry and grew together by the
 * tails. Between the camp's fourth and fifth boss in health, softer in its
 * blows: on auto play a hero of level 4 wins about two times in three in plain
 * gear and nearly always in good gear (tests/lib/face-door.test.ts).
 */
export const KNOT = {
  id: 'the_knot', name: 'The Knot', level: 4, hp: 300, damage: 16, defense: 12, speed: 12, xp: 60,
} as const

export function knotEnemy(): Enemy {
  return {
    id: KNOT.id, name: KNOT.name, level: KNOT.level, maxHp: KNOT.hp, str: KNOT.damage, agi: KNOT.speed,
    // Magic resist is 0.3 of the defence, as for dungeon bosses.
    armor: KNOT.defense, magicResist: Math.round(KNOT.defense * 0.3), isBoss: true,
  }
}

/** The purses in the nest, each worth this part of an arena win: what a purse in a dungeon holds. */
export const NEST_PURSES = 2
const PURSE_WINS = 0.3
const PURSE_MARKS = [ACCOUNT_ONCE['faceDoor:purse1'], ACCOUNT_ONCE['faceDoor:purse2']] as const
export const purseGold = (winBase: number, level: number): number => Math.round(levelScaledReward(winBase, level) * PURSE_WINS)

/** Null: the hero has not taken the quest. */
export function parseFaceDoor(data: unknown): FaceDoorState | null {
  const raw = data as { step?: unknown; freeDescent?: unknown } | null | undefined
  const step = FACE_DOOR_STEPS.find((s) => s === raw?.step)
  return step ? { step, freeDescent: raw?.freeDescent === true } : null
}

export async function loadFaceDoor(db: Reader, characterId: string): Promise<FaceDoorState | null> {
  const row = await db.minigameSession.findUnique({ where: { id: faceDoorRowId(characterId) }, select: { secretData: true } })
  return parseFaceDoor(row?.secretData)
}

export function faceDoorStage(state: FaceDoorState | null, level: number): FaceDoorStage {
  return state?.step ?? (level >= FACE_DOOR_LEVEL ? 'offered' : 'locked')
}

async function save(tx: Tx, characterId: string, state: FaceDoorState): Promise<void> {
  const secretData = { ...state } as unknown as Prisma.InputJsonValue
  await tx.minigameSession.upsert({
    where: { id: faceDoorRowId(characterId) },
    create: { id: faceDoorRowId(characterId), characterId, gameType: FACE_DOOR_GAME_TYPE, status: 'quest', secretData },
    update: { secretData },
  })
}

/** Why the Knot may not be fought now, or null when it may. */
export function knotRefusal(opponentId: string, state: FaceDoorState | null): string | null {
  if (opponentId !== KNOT.id) return 'Nothing hides there'
  if (!state) return 'Speak to Gretta in the tavern first'
  return state.step === 'taken' ? null : 'The Knot is dead'
}

export type FaceDoorAction = 'take' | 'shard' | 'open'
const MOVES: Record<FaceDoorAction, { from: FaceDoorStage; to: FaceDoorStep }> = {
  take: { from: 'offered', to: 'taken' },
  shard: { from: 'knot_slain', to: 'jaw_whole' },
  open: { from: 'jaw_whole', to: 'open' },
}
export const isFaceDoorAction = (v: unknown): v is FaceDoorAction => typeof v === 'string' && Object.hasOwn(MOVES, v)

/**
 * One step of the quest. The caller holds the hero's row. A step already taken
 * answers with where the quest stands, so a lost answer can be asked for again;
 * null: it is not time for it yet.
 */
export async function moveFaceDoor(
  tx: Tx, characterId: string, level: number, action: FaceDoorAction,
): Promise<FaceDoorState | null> {
  const { from, to } = MOVES[action]
  const state = await loadFaceDoor(tx, characterId)
  if (state && FACE_DOOR_STEPS.indexOf(state.step) >= FACE_DOOR_STEPS.indexOf(to)) return state
  if (faceDoorStage(state, level) !== from) return null
  const next: FaceDoorState = { step: to, freeDescent: to === 'open' }
  await save(tx, characterId, next)
  return next
}

/** The Knot has fallen. The caller holds the hero's row. False: it was dead already, and pays nothing. */
export async function slayKnot(tx: Tx, characterId: string): Promise<boolean> {
  if ((await loadFaceDoor(tx, characterId))?.step !== 'taken') return false
  await save(tx, characterId, { step: 'knot_slain', freeDescent: false })
  return true
}

/** Whether a purse of the nest may be picked up, and if so marks it as this account's. */
export async function claimPurse(tx: Tx, userId: string, characterId: string, place: number): Promise<'paid' | 'gone' | 'early'> {
  const state = await loadFaceDoor(tx, characterId)
  if (!state || state.step === 'taken') return 'early'
  return (await claimAccountOnce(tx, userId, PURSE_MARKS[place], characterId)) ? 'paid' : 'gone'
}

/**
 * A new descent begins. `knowsDoor`: the app shows the door. The caller holds
 * the hero's row.
 */
export async function enterFaceDoor(tx: Tx, characterId: string, knowsDoor: boolean): Promise<{ shut: boolean; free: boolean }> {
  const state = await loadFaceDoor(tx, characterId)
  if (state?.step !== 'open') {
    if (knowsDoor) return { shut: true, free: false }
    await save(tx, characterId, { step: 'open', freeDescent: false })
    return { shut: false, free: false }
  }
  if (state.freeDescent) await save(tx, characterId, { step: 'open', freeDescent: false })
  return { shut: false, free: state.freeDescent }
}

/** The quest as the app is told of it. */
export function faceDoorView(state: FaceDoorState | null, level: number, pursesTaken: readonly boolean[]) {
  const stage = faceDoorStage(state, level)
  const at = state ? FACE_DOOR_STEPS.indexOf(state.step) : -1
  return {
    stage,
    level: FACE_DOOR_LEVEL,
    /** The halves of the jaw: the one the Knot wore, the one in the nest. */
    shards: [at >= FACE_DOOR_STEPS.indexOf('knot_slain'), at >= FACE_DOOR_STEPS.indexOf('jaw_whole')],
    purses: [...pursesTaken],
    free_descent: state?.freeDescent ?? false,
    boss: { id: KNOT.id, name: KNOT.name, level: KNOT.level, hp: KNOT.hp },
  }
}

export async function pursesTaken(db: Reader, userId: string): Promise<boolean[]> {
  const rows = await db.milestoneClaim.findMany({
    where: { userId, milestoneLevel: { in: [...PURSE_MARKS] } }, select: { milestoneLevel: true },
  })
  const taken = new Set(rows.map((r) => r.milestoneLevel))
  return PURSE_MARKS.map((m) => taken.has(m))
}
