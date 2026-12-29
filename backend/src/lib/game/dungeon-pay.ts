// =============================================================================
// dungeon-pay.ts — what a slain dungeon boss pays (2026-12-29)
//
// One rule for every dungeon and for the world beasts: a share of an arena win
// at the boss's level, the deeper the more. The table "30 + floor × 10" lived in
// three routes, a simulator and the app, and knew nothing of the boss's level.
//
// Laps, the Charisma and Premium bonuses and the chest's part stay where they
// were (/pvp/match/complete); this is the gold and XP before them.
// =============================================================================

import { DUNGEON_PAY, GOLD_REWARDS, XP_REWARDS, levelScaledReward } from './balance'

export type DungeonPayConfig = { -readonly [K in keyof typeof DUNGEON_PAY]: number }

const DIFFICULTY_PAY: Record<string, number> = { easy: 0.7, normal: 1, hard: 1.5 }

/** The share of an arena win the boss on `floor` of `floors` pays. */
export function bossPayShare(floor: number, floors: number = 10, cfg: DungeonPayConfig = DUNGEON_PAY): number {
  const last = Math.max(1, Math.floor(floors))
  const at = last === 1 ? 1 : (Math.min(Math.max(1, Math.floor(floor)), last) - 1) / (last - 1)
  return Math.max(0, cfg.FIRST_FLOOR + (cfg.LAST_FLOOR - cfg.FIRST_FLOOR) * at)
}

export interface BossPay { gold: number; xp: number }

/** Gold and XP for a boss of `level` on `floor`, before laps and the hero's bonuses. */
export function bossPay(
  boss: { level: number; floor: number; floors?: number },
  difficulty: string = 'normal',
  cfg: DungeonPayConfig = DUNGEON_PAY,
): BossPay {
  const share = bossPayShare(boss.floor, boss.floors ?? 10, cfg) * (DIFFICULTY_PAY[difficulty] ?? 1)
  const level = Math.max(1, Math.floor(boss.level) || 1)
  return {
    gold: Math.round(levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, level) * share),
    xp: Math.round(levelScaledReward(XP_REWARDS.PVP_WIN_XP, level) * share),
  }
}

/** A world beast pays like the last boss of a dungeon of its level. */
export const beastPay = (level: number, cfg: DungeonPayConfig = DUNGEON_PAY): BossPay =>
  bossPay({ level, floor: 10, floors: 10 }, 'normal', cfg)
