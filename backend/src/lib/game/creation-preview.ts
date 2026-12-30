import type { CharacterClass, CharacterOrigin } from '@prisma/client'
import { attackPower } from './combat'
import {
  BASE_STAT_VALUE, CLASS_BONUSES, ORIGIN_BONUSES, STAT_KEYS, baseStatsFor, type StatKey,
} from './creation-stats'
import { derivedStatsWith, loadDerivedStatsConfig, type DerivedStatsConfig } from './item-balance'

/**
 * What a hero of this origin and class stands at on level 1, before any gear:
 * the numbers on the back of the Forge card. They come from the same pipeline a
 * hero is counted with (`derivedStatsWith`, `attackPower`), so the client shows
 * the server's numbers and keeps no copy of the formulas.
 */
export interface CreationVitals {
  maxHp: number
  armor: number
  magicResist: number
  /** A blow before dice, armor and talents. Null until a class is chosen. */
  strike: number | null
}

/** The key of an origin with no class chosen yet (step 1 of the Forge). */
export const NO_CLASS = 'none'

export type CreationPreview = Record<string, Record<string, CreationVitals>>

function originOnlyStats(origin: CharacterOrigin): Record<StatKey, number> {
  const bonus = ORIGIN_BONUSES[origin] ?? {}
  const out = {} as Record<StatKey, number>
  for (const key of STAT_KEYS) out[key] = BASE_STAT_VALUE + (bonus[key] ?? 0)
  return out
}

async function vitalsOf(
  cfg: DerivedStatsConfig,
  stats: Record<StatKey, number>,
  characterClass: CharacterClass | null,
): Promise<CreationVitals> {
  const derived = derivedStatsWith(cfg, stats)
  // `attackPower` reads the class scaling once and keeps it: no config read per pair.
  const strike = characterClass
    ? await attackPower({ id: 'preview', name: 'preview', class: characterClass, level: 1, ...stats, ...derived })
    : null
  return { ...derived, strike }
}

/** origin → class (or `none`) → vitals, for every pair the Forge can show. */
export async function creationPreview(): Promise<CreationPreview> {
  const origins = Object.keys(ORIGIN_BONUSES) as CharacterOrigin[]
  const classes = Object.keys(CLASS_BONUSES) as CharacterClass[]
  const cfg = await loadDerivedStatsConfig()
  const preview: CreationPreview = {}
  for (const origin of origins) {
    const row: Record<string, CreationVitals> = {}
    row[NO_CLASS] = await vitalsOf(cfg, originOnlyStats(origin), null)
    for (const characterClass of classes) {
      row[characterClass] = await vitalsOf(cfg, baseStatsFor(characterClass, origin), characterClass)
    }
    preview[origin] = row
  }
  return preview
}
