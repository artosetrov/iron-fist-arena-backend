// =============================================================================
// build-stats.ts — Full stat calculation pipeline including passives
// =============================================================================

import { prisma } from '@/lib/prisma'
import type { PrismaClient } from '@prisma/client'
import { getPrestigeConfig } from './live-config'
import { hpAtNewMax } from './fight-hp'
import { aggregatePassiveBonuses, emptyPassiveBonuses, type PassiveBonuses } from './passives'
import { calculateDerivedStatsFromConfig, getUpgradeStatBonus } from './item-balance'
import { calculateEffectiveItemPower, sumCoreEquipmentStats } from './item-stats'

type TransactionClient = Parameters<Parameters<PrismaClient['$transaction']>[0]>[0]

const STAT_KEYS = ['str', 'agi', 'vit', 'end', 'int', 'wis', 'luk', 'cha'] as const

export interface StatBlock {
  str: number
  agi: number
  vit: number
  end: number
  int: number
  wis: number
  luk: number
  cha: number
}

export interface FullDerivedStats {
  maxHp: number
  armor: number
  magicResist: number
  totalStats: StatBlock
}

// --- Equipment Bonuses ---

async function sumEquipmentBonuses(
  equippedItems: Array<{
    item: { baseStats: unknown }
    rolledStats: unknown
    upgradeLevel: number
    durability: number
  }>
): Promise<StatBlock> {
  const upgradeStatBonus = await getUpgradeStatBonus()
  const bonus: StatBlock = { str: 0, agi: 0, vit: 0, end: 0, int: 0, wis: 0, luk: 0, cha: 0 }

  for (const eq of equippedItems) {
    if (eq.durability <= 0) continue
    const effectiveCoreStats = sumCoreEquipmentStats(
      eq.item.baseStats,
      eq.rolledStats,
      eq.upgradeLevel,
      upgradeStatBonus,
    )
    for (const [key, value] of Object.entries(effectiveCoreStats) as Array<[keyof StatBlock, number]>) {
      bonus[key] += value
    }
  }

  return bonus
}

/** What `fightingStats` needs of a hero; a row without gear or prestige fights bare. */
export interface FightingHero extends StatBlock {
  prestigeLevel?: number | null
  equipment?: Parameters<typeof sumEquipmentBonuses>[0]
}

/**
 * The attributes a hero fights with: his own, his worn gear's and his talents'.
 *
 * Until 2026-12-28 a fight read the bare columns (`characters.str` and the rest).
 * Gear reached it only through max HP, armor and magic resist, so a sword with
 * +16 STR added no damage at all, while the Status screen, the boss curve and
 * every balance simulation counted it.
 */
export async function fightingStats(hero: FightingHero, passiveBonuses: PassiveBonuses): Promise<StatBlock> {
  const gear = await sumEquipmentBonuses(hero.equipment ?? [])
  return (await calculateFullStats(hero, gear, passiveBonuses, hero.prestigeLevel ?? 0)).totalStats
}

// --- Full Stat Calculation ---

/**
 * Calculate complete character stats with passives.
 *
 * Order:
 * 1. Base character stats
 * 2. + Equipment flat bonuses
 * 3. + Passive flat stat bonuses
 * 4. × Passive percent stat bonuses
 * 5. × Prestige bonus (+5% per level)
 * 6. Derive HP/armor/MR from total stats
 * 7. + Passive flat HP/armor/MR
 * 8. × Passive percent HP/armor/MR
 */
export async function calculateFullStats(
  baseStats: StatBlock,
  equipmentBonuses: StatBlock,
  passiveBonuses: PassiveBonuses,
  prestigeLevel: number,
): Promise<FullDerivedStats> {
  // Steps 1-3: base + equipment + passive flat
  const withFlat: StatBlock = { str: 0, agi: 0, vit: 0, end: 0, int: 0, wis: 0, luk: 0, cha: 0 }
  for (const key of STAT_KEYS) {
    withFlat[key] = baseStats[key] + equipmentBonuses[key] + (passiveBonuses.flatStats[key] ?? 0)
  }

  // Step 4: apply passive percent stat bonuses
  const withPercent: StatBlock = { str: 0, agi: 0, vit: 0, end: 0, int: 0, wis: 0, luk: 0, cha: 0 }
  for (const key of STAT_KEYS) {
    const pct = passiveBonuses.percentStats[key] ?? 0
    withPercent[key] = Math.floor(withFlat[key] * (1 + pct / 100))
  }

  // Step 5: apply prestige bonus. One config read for all eight stats —
  // `applyPrestigeBonus` re-read the prestige config per stat, i.e. eight
  // sequential cache round trips inside every equip / allocate transaction.
  // Same formula as `applyPrestigeBonus` (progression.ts).
  const prestigeConfig = await getPrestigeConfig()
  const prestigeMultiplier = 1 + prestigeLevel * prestigeConfig.STAT_BONUS_PER_PRESTIGE
  const totalStats: StatBlock = { str: 0, agi: 0, vit: 0, end: 0, int: 0, wis: 0, luk: 0, cha: 0 }
  for (const key of STAT_KEYS) {
    totalStats[key] = Math.floor(withPercent[key] * prestigeMultiplier)
  }

  // Step 6: derive base HP/armor/MR — from the same config the equipment
  // pipeline reads (item_balance.hp_base / hp_per_vit / …). This used to be a
  // hardcoded 80/5/3 copy, so an admin HP retune moved one pipeline and not
  // the other.
  const base = await calculateDerivedStatsFromConfig(totalStats)
  let maxHp = base.maxHp
  let armor = base.armor
  let magicResist = base.magicResist

  // Step 7: add passive flat HP/armor/MR
  maxHp += passiveBonuses.flatHp
  armor += passiveBonuses.flatArmor
  magicResist += passiveBonuses.flatMagicResist

  // Step 8: apply passive percent HP/armor/MR
  maxHp = Math.floor(maxHp * (1 + passiveBonuses.percentHp / 100))
  armor = Math.floor(armor * (1 + passiveBonuses.percentArmor / 100))
  magicResist = Math.floor(magicResist * (1 + passiveBonuses.percentMagicResist / 100))

  return { maxHp, armor, magicResist, totalStats }
}

// --- Database Integration ---

/**
 * Recalculate and persist derived stats for a character, including passive bonuses.
 * Replaces the original recalculateDerivedStats when passives are involved.
 */
export async function recalculateFullDerivedStats(
  characterId: string,
  tx?: TransactionClient,
): Promise<FullDerivedStats> {
  const db = tx ?? prisma

  const character = await db.character.findUnique({
    where: { id: characterId },
    select: {
      str: true, agi: true, vit: true, end: true,
      int: true, wis: true, luk: true, cha: true,
      prestigeLevel: true,
      currentHp: true,
      maxHp: true,
      equipment: {
        where: { isEquipped: true },
        select: {
          upgradeLevel: true,
          rolledStats: true,
          durability: true,
          item: { select: { baseStats: true } },
        },
      },
      characterPassives: {
        select: {
          currentRank: true,
          node: {
            select: { bonusType: true, bonusStat: true, bonusValue: true },
          },
        },
      },
    },
  })

  if (!character) throw new Error('Character not found')

  const baseStats: StatBlock = {
    str: character.str, agi: character.agi, vit: character.vit, end: character.end,
    int: character.int, wis: character.wis, luk: character.luk, cha: character.cha,
  }

  const eqBonus = await sumEquipmentBonuses(
    character.equipment.map((e) => ({
      item: { baseStats: e.item.baseStats },
      rolledStats: e.rolledStats,
      upgradeLevel: e.upgradeLevel,
      durability: e.durability,
    }))
  )

  // Talents v2 (2026-04-19): PassiveNode.bonusValue is the PER-RANK magnitude.
  // For a 3-rank [1,2,3]-SP node, rank=2 applies 2× the base value; keystones
  // and ultimates stay at rank=1 so they're unchanged. Legacy single-rank rows
  // default to currentRank=1 per migration, so behavior is preserved.
  const passiveBonuses = character.characterPassives.length > 0
    ? aggregatePassiveBonuses(
        character.characterPassives.map((cp) => ({
          bonusType: cp.node.bonusType,
          bonusStat: cp.node.bonusStat,
          bonusValue: cp.node.bonusValue * Math.max(1, cp.currentRank),
        }))
      )
    : emptyPassiveBonuses()

  const derived = await calculateFullStats(
    baseStats,
    eqBonus,
    passiveBonuses,
    character.prestigeLevel ?? 0,
  )

  // Calculate gear score from merged base + rolled stats with config-driven upgrade bonuses.
  const gearScore = await calculateGearScore(
    character.equipment.map((e) => ({
      item: { baseStats: e.item.baseStats },
      rolledStats: e.rolledStats,
      upgradeLevel: e.upgradeLevel,
      durability: e.durability,
    }))
  )

  await db.character.update({
    where: { id: characterId },
    data: {
      maxHp: derived.maxHp,
      // The share of health stays when the bar grows or shrinks (fight-hp.ts).
      ...(character.maxHp !== derived.maxHp
        ? { currentHp: hpAtNewMax(character.currentHp, character.maxHp, derived.maxHp) }
        : {}),
      armor: derived.armor,
      magicResist: derived.magicResist,
      gearScore,
    },
  })

  return derived
}

/**
 * Calculate a gear score based on total equipment bonuses.
 * Used for matchmaking to pair similarly-geared players.
 */
async function calculateGearScore(
  equippedItems: Array<{
    item: { baseStats: unknown }
    rolledStats: unknown
    upgradeLevel: number
    durability: number
  }>
): Promise<number> {
  const upgradeStatBonus = await getUpgradeStatBonus()
  let score = 0
  for (const eq of equippedItems) {
    if (eq.durability <= 0) continue
    score += calculateEffectiveItemPower(
      eq.item.baseStats,
      eq.rolledStats,
      eq.upgradeLevel,
      upgradeStatBonus,
    )
  }
  return score
}
