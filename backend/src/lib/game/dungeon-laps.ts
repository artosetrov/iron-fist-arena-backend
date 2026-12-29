// =============================================================================
// dungeon-laps.ts — walking a cleared dungeon again
//
// `bossIndex` is the furthest boss ever beaten: it opens the next dungeon and
// never goes back. `lap` / `lapIndex` say which time through it is and how many
// are slain on it. A cleared dungeon wakes on the next UTC day, or at once for
// gold or gems, once a UTC day per dungeon.
//
// The first lap goes from boss to boss. From the second on the hero picks whom
// to fight (2026-12-26, Art), each once a lap: `lapMask` holds who is slain.
// Such a lap need not be finished: the slain stand up the next UTC day anyway.
// =============================================================================

import type { Prisma } from '@prisma/client'
import { GOLD_REWARDS as DEFAULT_GOLD, levelScaledReward, trainingXpMultiplier } from './balance'

export interface LapState {
  bossIndex: number
  lap: number
  lapIndex: number
  lapMask: number
  clearedAt: Date | null
  paidWakeAt: Date | null
}

export const LAP_SELECT = { bossIndex: true, lap: true, lapIndex: true, lapMask: true, clearedAt: true, paidWakeAt: true } as const

/** Enough of the row to know who is slain. */
export const SLAIN_SELECT = { bossIndex: true, lap: true, lapIndex: true, lapMask: true } as const
type SlainState = Pick<LapState, 'bossIndex' | 'lap' | 'lapIndex' | 'lapMask'>

const utcDay = (d: Date) => Math.floor(d.getTime() / 86_400_000)

/** On the first lap the furthest boss is the same number, whoever wrote the row. */
export function slainOnLap(state: SlainState | null): number {
  if (!state) return 0
  return state.lap > 1 ? state.lapIndex : Math.max(state.lapIndex, state.bossIndex)
}

const bitOf = (floor: number) => 1 << (floor - 1)
const bitsIn = (mask: number) => mask.toString(2).replaceAll('0', '').length

/** Who is slain on this lap, one bit per floor. A count without its bits was written by the server before them: the first so many. */
function slainMask(state: SlainState | null): number {
  const count = slainOnLap(state)
  return state && state.lap > 1 && bitsIn(state.lapMask) === count ? state.lapMask : (1 << count) - 1
}

export function isSlain(state: SlainState | null, floor: number): boolean {
  return (slainMask(state) & bitOf(floor)) !== 0
}

export function slainFloors(state: SlainState | null, bosses: number): number[] {
  return Array.from({ length: bosses }, (_, i) => i + 1).filter((floor) => isSlain(state, floor))
}

/** The hero picks whom to fight. */
export function isFreeLap(state: Pick<LapState, 'lap'> | null): boolean {
  return (state?.lap ?? 1) > 1
}

/**
 * How much of a boss's XP is paid. The daily cut (`TRAINING_XP_DR`) is against walking
 * the same bosses over and over; a boss of the first lap falls once in a hero's life and
 * pays in full. The fifth boss of a new dungeon gave 6 XP because old ones had fallen
 * that day (QA 2026-12-29).
 */
export function bossXpShare(
  state: Pick<LapState, 'lap'> | null, clearsToday: number, cut: Parameters<typeof trainingXpMultiplier>[1],
): number {
  return isFreeLap(state) ? trainingXpMultiplier(clearsToday, cut) : 1
}

/** Who stands next: the first one alive behind `after`, then from the start. Null when all are slain. */
export function nextAlive(state: SlainState | null, bosses: number, after = 0): number | null {
  const alive = Array.from({ length: bosses }, (_, i) => i + 1).filter((floor) => !isSlain(state, floor))
  return alive.find((floor) => floor > after) ?? alive[0] ?? null
}

/** The state once this floor has fallen. */
export function withSlain<T extends SlainState>(state: T, floor: number): T {
  const lapMask = slainMask(state) | bitOf(floor)
  return { ...state, bossIndex: Math.max(state.bossIndex, floor), lapMask, lapIndex: isFreeLap(state) ? bitsIn(lapMask) : floor }
}

export function isAsleep(state: SlainState | null, bosses: number): boolean {
  return !!state && slainOnLap(state) >= bosses
}

/** Somebody can be woken: everyone is slain, or on a repeated lap at least one. */
export function canWake(state: SlainState | null, bosses: number): boolean {
  return isAsleep(state, bosses) || (isFreeLap(state) && slainOnLap(state) > 0)
}

/** From the second time through on, every boss costs stamina (DUNGEON_LAPS.REPEAT_STAMINA). */
export async function isRepeatLap(
  db: Pick<Prisma.TransactionClient, 'dungeonProgress'>, characterId: string, dungeonId: string,
): Promise<boolean> {
  const row = await db.dungeonProgress.findUnique({
    where: { characterId_dungeonId: { characterId, dungeonId } }, select: { lap: true },
  })
  return (row?.lap ?? 1) > 1
}

/** The next UTC midnight after the last win. */
export function wakesAt(state: LapState): Date {
  return new Date((utcDay(state.clearedAt ?? new Date(0)) + 1) * 86_400_000)
}

export function wakesFree(state: LapState, now: Date): boolean {
  return now >= wakesAt(state)
}

export function paidWakeUsed(state: LapState, now: Date): boolean {
  return !!state.paidWakeAt && utcDay(state.paidWakeAt) === utcDay(now)
}

/** What waking it now costs: arena wins at the hero's level, or gems. */
export function wakePrice(level: number, laps: { WAKE_WINS: number; WAKE_GEMS: number }, winBase: number = DEFAULT_GOLD.PVP_WIN_BASE) {
  return { gold: Math.round(levelScaledReward(winBase, level) * laps.WAKE_WINS), gems: Math.round(laps.WAKE_GEMS) }
}

/**
 * A boss has fallen. Call inside the transaction that holds the run's row, so
 * two wins of one dungeon cannot overlap. `isFirst`: never beaten before by
 * this hero.
 */
export async function recordBossWin(
  tx: Prisma.TransactionClient,
  win: { characterId: string; dungeonId: string; floor: number; isComplete: boolean; now: Date },
): Promise<{ isFirst: boolean; lap: number }> {
  const { characterId, dungeonId, floor, isComplete, now } = win
  const where = { characterId_dungeonId: { characterId, dungeonId } }
  const before = await tx.dungeonProgress.findUnique({ where, select: { completed: true, ...SLAIN_SELECT } })
  const isFree = isFreeLap(before)
  const cleared = isComplete || isFree ? { clearedAt: now } : {}
  const after = before && isFree ? withSlain(before, floor) : null
  await tx.dungeonProgress.upsert({
    where,
    create: { characterId, dungeonId, bossIndex: floor, completed: isComplete, lapIndex: floor, ...cleared },
    update: {
      bossIndex: Math.max(before?.bossIndex ?? 0, floor),
      completed: (before?.completed ?? false) || isComplete,
      lapIndex: after?.lapIndex ?? floor,
      ...(after ? { lapMask: after.lapMask } : {}),
      ...cleared,
    },
  })
  return { isFirst: floor > (before?.bossIndex ?? 0), lap: before?.lap ?? 1 }
}

/** What the app shows of a dungeon's lap. */
export function lapView(dungeonId: string, state: LapState, bosses: number, now: Date, repeatStamina: number) {
  const asleep = isAsleep(state, bosses)
  const wakes = canWake(state, bosses)
  return {
    dungeon_id: dungeonId,
    lap: state.lap,
    slain: Math.min(slainOnLap(state), bosses),
    /** Whom, floor by floor: on a free lap not the first so many. */
    slain_floors: slainFloors(state, bosses),
    /** The hero picks whom to fight. */
    is_free: isFreeLap(state),
    /** Stamina each boss of this lap costs, on top of opening a run. */
    boss_stamina: state.lap > 1 ? repeatStamina : 0,
    is_asleep: asleep,
    wakes_free: wakes && wakesFree(state, now),
    wakes_at: wakes ? wakesAt(state).toISOString() : null,
    paid_wake_used: paidWakeUsed(state, now),
  }
}
