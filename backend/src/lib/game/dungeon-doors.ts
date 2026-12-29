// =============================================================================
// dungeon-doors.ts — what stands on a boss's door before the fight (2026-12-29)
//
// What he pays and, for this hero, how much his level weighs: the app shows the
// server's numbers and counts nothing itself (/api/dungeons/list, `doors`).
// =============================================================================

import { BUILT_IN_DUNGEONS, builtInBossLevels } from './dungeon'
import { beastPay, bossPay, type DungeonPayConfig } from './dungeon-pay'
import { levelGap, levelGapView, type LevelGapConfig } from './level-gap'
import { WORLD_BEASTS } from './world-beasts'

export interface DoorBoss {
  floor: number
  level: number
  /** Before laps, Charisma and Premium. */
  gold: number
  xp: number
  /** Null when he is not above the hero, or no hero was named. */
  level_gap: { levels: number; hero_blow: number; boss_blow: number } | null
}

export function doorBosses(
  bosses: Array<{ floor: number; level: number }>,
  heroLevel: number | null,
  pay: DungeonPayConfig,
  gap: LevelGapConfig,
): DoorBoss[] {
  return bosses.map((b) => ({
    floor: b.floor,
    level: b.level,
    ...bossPay({ level: b.level, floor: b.floor, floors: bosses.length }, 'normal', pay),
    level_gap: heroLevel === null ? null : levelGapView(levelGap(heroLevel, b.level, gap)),
  }))
}

/** The doors of the dungeons that live in the code. */
export function builtInDoors(heroLevel: number | null, pay: DungeonPayConfig, gap: LevelGapConfig) {
  return BUILT_IN_DUNGEONS.map((d) => ({
    dungeon_id: d.slug,
    bosses: doorBosses(builtInBossLevels(d.slug).map((level, i) => ({ floor: i + 1, level })), heroLevel, pay, gap),
  }))
}

/** The same for the beasts of the open world. */
export function beastDoors(heroLevel: number | null, pay: DungeonPayConfig, gap: LevelGapConfig) {
  return WORLD_BEASTS.map((b) => ({
    beast_id: b.id,
    level: b.level,
    ...beastPay(b.level, pay),
    level_gap: heroLevel === null ? null : levelGapView(levelGap(heroLevel, b.level, gap)),
  }))
}
