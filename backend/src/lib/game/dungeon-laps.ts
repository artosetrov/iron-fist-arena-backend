// =============================================================================
// dungeon-laps.ts — walking a cleared dungeon again
//
// `bossIndex` is the furthest boss ever beaten: it opens the next dungeon and
// never goes back. `lap` / `lapIndex` say which time through it is and how many
// are slain on it. A cleared dungeon wakes on the next UTC day, or at once for
// gold or gems, once a UTC day per dungeon.
// =============================================================================

import type { Prisma } from '@prisma/client'
import { GOLD_REWARDS as DEFAULT_GOLD, levelScaledReward } from './balance'

export interface LapState {
  bossIndex: number
  lap: number
  lapIndex: number
  clearedAt: Date | null
  paidWakeAt: Date | null
}

export const LAP_SELECT = { bossIndex: true, lap: true, lapIndex: true, clearedAt: true, paidWakeAt: true } as const

const utcDay = (d: Date) => Math.floor(d.getTime() / 86_400_000)

/** On the first lap the furthest boss is the same number, whoever wrote the row. */
export function slainOnLap(state: Pick<LapState, 'bossIndex' | 'lap' | 'lapIndex'> | null): number {
  if (!state) return 0
  return state.lap > 1 ? state.lapIndex : Math.max(state.lapIndex, state.bossIndex)
}

export function isAsleep(state: Pick<LapState, 'bossIndex' | 'lap' | 'lapIndex'> | null, bosses: number): boolean {
  return !!state && slainOnLap(state) >= bosses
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

/** The next UTC midnight after the last boss fell. */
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
  const before = await tx.dungeonProgress.findUnique({ where, select: { bossIndex: true, completed: true, lap: true } })
  const cleared = isComplete ? { clearedAt: now } : {}
  await tx.dungeonProgress.upsert({
    where,
    create: { characterId, dungeonId, bossIndex: floor, completed: isComplete, lapIndex: floor, ...cleared },
    update: {
      bossIndex: Math.max(before?.bossIndex ?? 0, floor),
      completed: (before?.completed ?? false) || isComplete,
      lapIndex: floor,
      ...cleared,
    },
  })
  return { isFirst: floor > (before?.bossIndex ?? 0), lap: before?.lap ?? 1 }
}

/** What the app shows of a dungeon's lap. */
export function lapView(dungeonId: string, state: LapState, bosses: number, now: Date, repeatStamina: number) {
  const asleep = isAsleep(state, bosses)
  return {
    dungeon_id: dungeonId,
    lap: state.lap,
    slain: Math.min(slainOnLap(state), bosses),
    /** Stamina each boss of this lap costs, on top of opening a run. */
    boss_stamina: state.lap > 1 ? repeatStamina : 0,
    is_asleep: asleep,
    wakes_free: asleep && wakesFree(state, now),
    wakes_at: asleep ? wakesAt(state).toISOString() : null,
    paid_wake_used: paidWakeUsed(state, now),
  }
}
