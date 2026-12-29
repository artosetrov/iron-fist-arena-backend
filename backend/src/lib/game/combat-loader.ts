// =============================================================================
// combat-loader.ts — Load character data for combat including skills & passives
// =============================================================================

import { prisma } from '@/lib/prisma'
import { cacheDelete } from '@/lib/cache'
import type { CharacterStats, DamageType } from './combat'
import type { SkillDefinition } from './skills'
import { aggregatePassiveBonuses, emptyPassiveBonuses, type PassiveBonuses } from './passives'
import { fightingStats } from './build-stats'
import { calculateCurrentHp } from './hp-regen'
import { policyForCharacter } from './zone-policy'

/**
 * Load a character with all combat-relevant data: attributes with worn gear, equipped skills, passive bonuses.
 * Returns a fully populated CharacterStats object ready for runCombat().
 *
 * Uses caching for skills and passive bonuses to avoid heavy queries during repeated combat.
 */
export async function loadCombatCharacter(characterId: string): Promise<CharacterStats> {
  const character = await prisma.character.findUnique({
    where: { id: characterId },
    select: {
      id: true,
      characterName: true,
      class: true,
      level: true,
      str: true, agi: true, vit: true, end: true,
      int: true, wis: true, luk: true, cha: true,
      prestigeLevel: true,
      equipment: {
        where: { isEquipped: true },
        select: { upgradeLevel: true, rolledStats: true, durability: true, item: { select: { baseStats: true } } },
      },
      maxHp: true, currentHp: true, lastHpUpdate: true,
      armor: true, magicResist: true,
      avatar: true,
      combatStance: true,
      zoneProfile: true,
      characterSkills: {
        where: { isEquipped: true },
        orderBy: { slotIndex: 'asc' },
        select: {
          rank: true,
          skill: {
            select: {
              id: true,
              skillKey: true,
              name: true,
              isActive: true,
              damageBase: true,
              damageScaling: true,
              damageType: true,
              targetType: true,
              cooldown: true,
              effectJson: true,
              rankScaling: true,
            },
          },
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

  // Apply HP regen based on time since last update
  const hpRegen = await calculateCurrentHp(
    character.currentHp,
    character.maxHp,
    character.lastHpUpdate ?? new Date(),
  )

  // Persist regen-applied HP to DB so it is not stale on next read
  if (hpRegen.updated) {
    await prisma.character.update({
      where: { id: characterId },
      data: { currentHp: hpRegen.hp, lastHpUpdate: new Date() },
    })
  }

  // Build equipped skills array
  const equippedSkills: SkillDefinition[] = character.characterSkills
    .filter((cs) => cs.skill.isActive)
    .map((cs) => ({
      id: cs.skill.id,
      skillKey: cs.skill.skillKey,
      name: cs.skill.name,
      damageBase: cs.skill.damageBase,
      damageScaling: cs.skill.damageScaling as Record<string, number> | null,
      damageType: cs.skill.damageType as DamageType,
      targetType: cs.skill.targetType as 'single_enemy' | 'self_buff' | 'aoe',
      cooldown: cs.skill.cooldown,
      effectJson: cs.skill.effectJson,
      rank: cs.rank,
      rankScaling: cs.skill.rankScaling,
    }))

  // Aggregate passive bonuses
  // Talents v2 (2026-04-19): bonusValue is the PER-RANK magnitude — multiply by
  // currentRank so rank 2/3 actually affect combat. Keystones/ultimates stay at
  // rank=1 so they're unchanged; legacy single-rank rows default to rank=1.
  const passiveBonuses: PassiveBonuses = character.characterPassives.length > 0
    ? aggregatePassiveBonuses(
        character.characterPassives.map((cp) => ({
          bonusType: cp.node.bonusType,
          bonusStat: cp.node.bonusStat,
          bonusValue: cp.node.bonusValue * Math.max(1, cp.currentRank),
        }))
      )
    : emptyPassiveBonuses()

  // His own attributes, his worn gear's and his talents': what he hits, dodges and
  // strikes first with. Max HP, armor and resist are stored with the gear in them.
  const stats = await fightingStats(character, passiveBonuses)

  return {
    id: character.id,
    name: character.characterName,
    class: character.class as CharacterStats['class'],
    level: character.level,
    ...stats,
    maxHp: character.maxHp,
    currentHp: hpRegen.hp,
    armor: character.armor,
    magicResist: character.magicResist,
    avatar: character.avatar,
    combatStance: character.combatStance as Record<string, unknown> | null,
    equippedSkills,
    passiveBonuses,
    // Combat v2 — how this character fights when nobody is tapping for them
    // (ghost of their recorded zone habits, else a stable personality).
    zonePolicy: policyForCharacter(character.id, character.zoneProfile),
  }
}

// --- Cache invalidation helpers ---

export async function invalidateSkillCache(characterId: string): Promise<void> {
  await cacheDelete(`skills:char:${characterId}`)
}

export async function invalidatePassiveCache(characterId: string): Promise<void> {
  await Promise.all([
    cacheDelete(`passives:char:${characterId}`),
    cacheDelete(`passives:char:v2:${characterId}`),
  ])
}
