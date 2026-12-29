// =============================================================================
// level-gap.ts — a monster above the hero's level (2026-12-29)
//
// A level gave a hero three stat points; one epic piece gives twenty-three. So
// a hero of 13 in good gear fought a boss of 20 as his equal, and the number on
// the boss's plate told nothing. Now it does: for every level the monster stands
// above the hero, past the free ones, the hero's blows land weaker and the
// monster's harder by the same share. A monster at or below his level is not
// touched, and neither is a duel with another hero or an arena bot.
//
// Dungeon bosses and world beasts only: their level is on the map and on the
// door, and the player chooses to go there. The Descent, the Rush and quest
// bosses set their foes from the hero's own level.
//
// Not under level 11 (FROM_LEVEL): the Training Camp is the first hour, and its
// bosses already answer a level by themselves.
//
// Numbers: LEVEL_GAP in balance.ts, live as `level_gap.*` (getLevelGapConfig).
// =============================================================================

import { LEVEL_GAP } from './balance'

export type LevelGapConfig = { -readonly [K in keyof typeof LEVEL_GAP]: number }

export interface LevelGap {
  /** Levels the monster stands above the hero; 0 when it does not. */
  levels: number
  /** What is taken from the hero's blow and added to the monster's, 0…CAP. */
  share: number
  /** The hero's blow is multiplied by this. */
  hero: number
  /** The monster's blow is multiplied by this. */
  foe: number
  /** The lowest hero level at which nothing is taken; set only with a gap. */
  even?: number
}

const NONE: LevelGap = { levels: 0, share: 0, hero: 1, foe: 1 }

export function levelGap(heroLevel: number, foeLevel: number, cfg: LevelGapConfig = LEVEL_GAP): LevelGap {
  const levels = Math.floor(foeLevel) - Math.floor(heroLevel)
  if (!Number.isFinite(levels) || levels <= 0) return NONE
  // The school of the first levels is left as it is: there a level decides by itself.
  if (Number.isFinite(cfg.FROM_LEVEL) && Math.floor(foeLevel) < cfg.FROM_LEVEL) return NONE
  const step = Math.max(0, cfg.STEP), cap = Math.max(0, Math.min(0.9, cfg.CAP))
  // Whole percents: the app shows the share as it is.
  const free = Math.floor(Math.max(0, cfg.FREE_LEVELS))
  const share = Math.round(Math.min(cap, step * Math.max(0, levels - free)) * 100) / 100
  if (share <= 0) return { levels, share: 0, hero: 1, foe: 1 }
  return { levels, share, hero: 1 - share, foe: 1 + share, even: Math.floor(foeLevel) - free }
}

/** The fighters' blows with the gap in them. Never under 1: a blow always lands. */
export function withLevelGap(heroHit: number, foeHit: number, gap: LevelGap): { heroHit: number; foeHit: number } {
  if (gap.share <= 0) return { heroHit, foeHit }
  return { heroHit: Math.max(1, Math.round(heroHit * gap.hero)), foeHit: Math.max(1, Math.round(foeHit * gap.foe)) }
}

export interface LevelGapView {
  levels: number
  hero_blow: number
  boss_blow: number
  /** The hero level at which the gap costs nothing. The numbers are live, so the app never works it out. */
  even_level?: number
}

/** What the app shows on a boss's door: the levels, both blows in percent and the level that evens them; null without a gap. */
export function levelGapView(gap: LevelGap): LevelGapView | null {
  if (gap.share <= 0) return null
  const percent = Math.round(gap.share * 100)
  return { levels: gap.levels, hero_blow: -percent, boss_blow: percent, even_level: gap.even }
}
