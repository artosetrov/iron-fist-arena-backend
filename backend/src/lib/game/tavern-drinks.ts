// =============================================================================
// tavern-drinks.ts — what Grotmund sells for the next fight (ECONOMY_RULES R22.1)
// =============================================================================
//
// Art, 2026-12-30: the barkeep sells swill, clean water and the blood of the
// Remembering, each with its own effect and price. A drink works in ONE fight,
// against a dungeon boss or a beast of the world, never in the Arena (R17).
//
// Beer is drunk mug after mug: the more, the less the hero steers and the more
// his blood does. Nothing else mixes. Numbers were tuned on the real engine
// (10 fights cells x 12,000, `bossDuel`): a full round of beer is worth about as
// much as the Focus potion and costs the same ten wins.
//
// What a hero holds is one minigame_sessions row, `tavern_drink:<hero>`: bought
// again after the fight it was spent on, it is the same row, so nothing grows.

import type { Prisma, PrismaClient } from '@prisma/client'
import { ACCOUNT_DAY } from './account-day'
import { GOLD_REWARDS, levelScaledReward } from './balance'
import type { FightDrink } from './dice'

type Reader = PrismaClient | Prisma.TransactionClient

export const DRINK_IDS = ['beer_1', 'beer_2', 'beer_3', 'water', 'blood'] as const
export type DrinkId = (typeof DRINK_IDS)[number]
export const isDrinkId = (v: unknown): v is DrinkId => DRINK_IDS.includes(v as DrinkId)

/** Prices in Arena wins of the hero's level. */
export const DRINK_WINS: Record<DrinkId, number> = { beer_1: 2, beer_2: 3, beer_3: 5, water: 10, blood: 8 }

/** What each does in the fight (dice.ts reads it). A mug replaces the one before it. */
export const DRINK_EFFECTS: Record<DrinkId, FightDrink> = {
  beer_1: { id: 'beer_1', focusStart: 3 },
  beer_2: { id: 'beer_2', focusStart: 4 },
  beer_3: { id: 'beer_3', focusStart: 5, headRounds: 3, foeHit: 1.1 },
  water: { id: 'water', foeSleeps: true },
  blood: { id: 'blood', scarTakes: 0.5 },
}

/** One a day for the account, whichever of its heroes drinks. */
export const DRINK_MARKS: Partial<Record<DrinkId, number>> = { water: ACCOUNT_DAY.tavernWater, blood: ACCOUNT_DAY.tavernBlood }

export const drinkPrice = (id: DrinkId, level: number): number =>
  levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level) * DRINK_WINS[id]

/** Why it is not poured. */
export type DrinkRefusal = 'drunk' | 'no_mixing' | 'too_early' | 'tomorrow' | 'nobody_killed_you'

const BEER: readonly DrinkId[] = ['beer_1', 'beer_2', 'beer_3']

/** `held`: what he has in him now. `takenToday`: the account had its one. `killed`: some boss has beaten him. */
export function drinkRefusal(id: DrinkId, o: { held: DrinkId | null; takenToday: boolean; killed: boolean }): DrinkRefusal | null {
  const mug = BEER.indexOf(id), had = o.held ? BEER.indexOf(o.held) : -1
  if (o.held === id || (mug >= 0 && had > mug)) return 'drunk'
  if (o.held && (mug < 0 || had < 0)) return 'no_mixing'
  if (mug > had + 1) return 'too_early'
  if (o.takenToday) return 'tomorrow'
  if (id === 'blood' && !o.killed) return 'nobody_killed_you'
  return null
}

// --- the row ---------------------------------------------------------------------

export const DRINK_GAME = 'tavern_drink'
export const drinkRowId = (characterId: string): string => `${DRINK_GAME}:${characterId}`

export function heldDrink(row: { status: string; secretData: unknown } | null): DrinkId | null {
  if (!row || row.status !== 'held') return null
  const id = (row.secretData as { drink?: unknown } | null)?.drink
  return isDrinkId(id) ? id : null
}

export async function readDrink(db: Reader, characterId: string): Promise<DrinkId | null> {
  return heldDrink(await db.minigameSession.findUnique({
    where: { id: drinkRowId(characterId) }, select: { status: true, secretData: true },
  }))
}

export async function holdDrink(tx: Prisma.TransactionClient, characterId: string, drink: DrinkId, price: number): Promise<void> {
  const data = { status: 'held', betAmount: price, secretData: { drink } }
  await tx.minigameSession.upsert({
    where: { id: drinkRowId(characterId) },
    update: data,
    create: { id: drinkRowId(characterId), characterId, gameType: DRINK_GAME, ...data },
  })
}

/** Spends the drink on this fight. False when it is gone already: two fights cannot be fought on one. */
export async function spendDrink(tx: Prisma.TransactionClient, characterId: string, drink: DrinkId, matchId: string): Promise<boolean> {
  const spent = await tx.minigameSession.updateMany({
    where: { id: drinkRowId(characterId), status: 'held', secretData: { path: ['drink'], equals: drink } },
    data: { status: 'spent', result: { match: matchId } },
  })
  return spent.count === 1
}

// --- who has killed him ------------------------------------------------------------

/** Fights a drink works in. */
export const DRINK_FIGHTS = ['dungeon_boss', 'world_beast'] as const
export const drinkWorksIn = (opponentType: string): boolean => (DRINK_FIGHTS as readonly string[]).includes(opponentType)

const lostTo = (characterId: string) => ({ player1Id: characterId, loserId: characterId, status: 'completed', opponentType: { in: [...DRINK_FIGHTS] } })

/** A dungeon's boss gets a new id every run: he is known by his name. */
export async function hasKilled(db: Reader, characterId: string, bossName: string): Promise<boolean> {
  const row = await db.pvpMatch.findFirst({
    where: { ...lostTo(characterId), opponentSnapshot: { path: ['character_name'], equals: bossName } }, select: { id: true },
  })
  return row !== null
}

/** The latest of them, newest first, each once. */
export async function killersOf(db: Reader, characterId: string, most = 3): Promise<string[]> {
  const rows = await db.pvpMatch.findMany({
    where: lostTo(characterId), orderBy: { playedAt: 'desc' }, take: 40, select: { opponentSnapshot: true },
  })
  const names = rows.map((r) => (r.opponentSnapshot as { character_name?: unknown } | null)?.character_name)
  return [...new Set(names.filter((n): n is string => typeof n === 'string'))].slice(0, most)
}

/** The drink that goes into this fight, or null. Blood waits for the one who killed him and is not wasted on another. */
export async function drinkForFight(db: Reader, characterId: string, opponentType: string, foeName: string): Promise<DrinkId | null> {
  if (!drinkWorksIn(opponentType)) return null
  const held = await readDrink(db, characterId)
  return held === 'blood' && !(await hasKilled(db, characterId, foeName)) ? null : held
}

// --- the counter ---------------------------------------------------------------------

/** What the app shows on the counter: every drink with its price and why it is not poured, if it is not. */
export function barView(level: number, held: DrinkId | null, killers: string[], taken: ReadonlySet<number>) {
  return {
    held,
    killers,
    drinks: DRINK_IDS.map((id) => ({
      id,
      price: drinkPrice(id, level),
      refusal: drinkRefusal(id, { held, takenToday: taken.has(DRINK_MARKS[id] ?? NaN), killed: killers.length > 0 }),
    })),
  }
}
