import { NextRequest, NextResponse } from 'next/server'
import type { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { refuseOldFight } from '@/lib/game/old-fights'
import { refuseWalledGuest } from '@/lib/game/guest-bind'
import { prisma } from '@/lib/prisma'
import { minFightHp } from '@/lib/game/fight-hp'
import { rateLimit } from '@/lib/rate-limit'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import { isNpcBot, generateBotCombatStats } from '@/lib/game/npc-bots'
import { BOT_TICKET_SECRET_MISSING, createBotBattleTicketId, deterministicBattleSeed, seedOpponentKey } from '@/lib/game/bot-ticket'
// HP regen intentionally NOT used in Arena — players must use potions
import {
  getStaminaConfig,
  getCombatConfig,
} from '@/lib/game/live-config'
import { STANCE_ZONES } from '@/lib/game/balance'
import { freePvpPerDay, PREMIUM_ENTITLEMENT_USER_SELECT } from '@/lib/game/premium'
import { sameOwner, selfFarmResponse } from '@/lib/game/pvp-opponent'

const BATTLE_TICKET_TTL_MS = 5 * 60_000

/**
 * POST /api/pvp/prepare
 * Body: { character_id, opponent_id } OR { character_id, revenge_id }
 *
 * Returns everything the client needs to simulate combat locally:
 * - player_stats (full combat stats)
 * - enemy_stats (full combat stats)
 * - battle_seed (deterministic seed for client-side simulation)
 * - balance constants (for client combat engine)
 * - stamina validation (reject early if insufficient)
 *
 * Does NOT run combat or update any state — that happens in /api/pvp/resolve.
 */
export async function POST(req: NextRequest) {
  const old = refuseOldFight()
  if (old) return old

  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`pvp-prepare:${user.id}`, 10, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const walled = await refuseWalledGuest(user.id)
    if (walled) return walled

    const [STAMINA, COMBAT] = await Promise.all([
      getStaminaConfig(),
      getCombatConfig(),
    ])

    const body = await req.json()
    const { character_id, opponent_id, revenge_id } = body

    if (!character_id || (!opponent_id && !revenge_id)) {
      console.warn('pvp prepare: missing params', { character_id: !!character_id, opponent_id: !!opponent_id, revenge_id: !!revenge_id })
      return NextResponse.json(
        { error: 'character_id and opponent_id (or revenge_id) are required' },
        { status: 400 }
      )
    }

    // Resolve opponent from revenge entry if revenge_id provided
    let resolvedOpponentId = opponent_id
    let isRevenge = false

    if (revenge_id) {
      const revenge = await prisma.revengeQueue.findUnique({ where: { id: revenge_id } })
      if (!revenge) return NextResponse.json({ error: 'Revenge entry not found' }, { status: 404 })
      if (revenge.victimId !== character_id) return NextResponse.json({ error: 'This revenge does not belong to your character' }, { status: 403 })
      if (revenge.isUsed) return NextResponse.json({ error: 'Revenge has already been used' }, { status: 400 })
      if (new Date() > revenge.expiresAt) return NextResponse.json({ error: 'Revenge has expired' }, { status: 400 })
      resolvedOpponentId = revenge.attackerId
      isRevenge = true
    }

    if (character_id === resolvedOpponentId) {
      console.warn('pvp prepare: self-fight attempted', { characterId: character_id })
      return NextResponse.json(
        { error: 'Cannot fight yourself' },
        { status: 400 }
      )
    }

    // Validate ownership + stamina in a single query
    const attacker = await prisma.character.findUnique({
      where: { id: character_id },
      select: {
        id: true,
        userId: true,
        currentStamina: true,
        maxStamina: true,
        lastStaminaUpdate: true,
        freePvpToday: true,
        freePvpDate: true,
        pvpRating: true,
        pvpCalibrationGames: true,
        firstWinToday: true,
        firstWinDate: true,
        level: true,
        cha: true,
        user: { select: PREMIUM_ENTITLEMENT_USER_SELECT },
        luk: true,
        maxHp: true,
        currentHp: true,
        lastHpUpdate: true,
      },
    })

    if (!attacker) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }
    if (attacker.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    // Calculate current stamina with regen (HP does NOT regen in Arena — use potions)
    const staminaResult = await calculateCurrentStamina(
      attacker.currentStamina,
      attacker.maxStamina,
      attacker.lastStaminaUpdate ?? new Date()
    )
    const currentStamina = staminaResult.stamina
    const currentHp = attacker.currentHp

    // Persist stamina regen to DB if changed
    if (staminaResult.updated) {
      await prisma.character.update({
        where: { id: character_id },
        data: {
          currentStamina,
          lastStaminaUpdate: staminaResult.since,
        },
      })
    }

    const isNewDay = !attacker.freePvpDate || isNewUtcDay(attacker.freePvpDate)
    const freePvpUsed = isNewDay ? 0 : attacker.freePvpToday
    const freePvpAllowance = freePvpPerDay(attacker.user, STAMINA.FREE_PVP_PER_DAY)
    const hasFreePvp = isRevenge ? false : freePvpUsed < freePvpAllowance

    if (!hasFreePvp && currentStamina < STAMINA.PVP_COST) {
      console.warn('pvp prepare: stamina check failed', { characterId: character_id, currentStamina, required: STAMINA.PVP_COST, hasFreePvp, freePvpUsed })
      return NextResponse.json(
        { error: 'Not enough stamina', currentStamina, required: STAMINA.PVP_COST },
        { status: 400 }
      )
    }

    // Check minimum HP threshold (30% of maxHp) — block fights when low HP, use potions to heal
    const minHpRequired = minFightHp(attacker.maxHp)
    console.log(`[HP-SYNC] pvp/prepare: currentHp=${currentHp}, maxHp=${attacker.maxHp}, minRequired=${minHpRequired}`)
    if (currentHp < minHpRequired) {
      console.warn('pvp prepare: HP check failed', { characterId: character_id, currentHp, minHpRequired, maxHp: attacker.maxHp })
      return NextResponse.json(
        {
          error: 'Not enough health to fight. Use a health potion first!',
          currentHp,
          minHealthRequired: minHpRequired,
          maxHp: attacker.maxHp,
        },
        { status: 400 }
      )
    }

    // Load both combat characters — bot opponents are generated, not loaded from DB
    const isBotFight = isNpcBot(resolvedOpponentId)

    // A ticket issued here is what /resolve later honours, so the self-farm
    // check has to happen before the ticket exists, not only at resolve time.
    if (!isBotFight) {
      const defenderOwner = await prisma.character.findUnique({
        where: { id: resolvedOpponentId },
        select: { userId: true },
      })
      if (!defenderOwner) {
        return NextResponse.json({ error: 'Opponent not found' }, { status: 404 })
      }
      if (sameOwner(attacker, defenderOwner)) {
        console.warn(`[pvp] self-farm blocked on prepare: user ${user.id}, ${character_id} vs ${resolvedOpponentId}`)
        return selfFarmResponse()
      }
    }

    const playerStats = await loadCombatCharacter(character_id)

    const totalFights = await prisma.character.findUnique({
      where: { id: character_id },
      select: { pvpWins: true, pvpLosses: true },
    }).then(c => (c?.pvpWins ?? 0) + (c?.pvpLosses ?? 0))

    const enemyStats = isBotFight
      ? generateBotCombatStats(resolvedOpponentId, playerStats, totalFights)
      : await loadCombatCharacter(resolvedOpponentId)

    // Generate a server-issued battle ticket so /resolve cannot be replayed or forged.
    // Bot fights skip the DB ticket (bot IDs have no FK target) and use a hash instead.
    // Same fight for the same attacker, opponent and stance until one is
    // recorded — see deterministicBattleSeed. Asking again cannot reroll it.
    const stanceKey = JSON.stringify(playerStats.combatStance ?? null)
    let battleSeed =
      deterministicBattleSeed(character_id, seedOpponentKey(resolvedOpponentId, revenge_id), totalFights, stanceKey)
      ?? ((Math.random() * 0x7FFFFFFF) | 0)
    let battleTicketId: string

    if (isBotFight) {
      // Lightweight ticket for bot fights: a hash bound to the fight counter.
      battleTicketId = createBotBattleTicketId(character_id, resolvedOpponentId, battleSeed, totalFights)
    } else {
      const expiresAt = new Date(Date.now() + BATTLE_TICKET_TTL_MS)
      // (characterId, battleSeed) is unique: a repeat /prepare reuses the
      // open ticket for this seed instead of creating a second one.
      const existing = await prisma.pvpBattleTicket.findUnique({
        where: { characterId_battleSeed: { characterId: character_id, battleSeed } },
        select: { id: true, consumedAt: true },
      })
      if (existing && !existing.consumedAt) {
        // revenge_id is part of the seed key, so this ticket already carries it.
        await prisma.pvpBattleTicket.update({
          where: { id: existing.id },
          data: { expiresAt },
        })
        battleTicketId = existing.id
      } else {
        if (existing) {
          // The seed was already fought but the counter did not move (should
          // not happen): fall back to a fresh random seed.
          battleSeed = (Math.random() * 0x7FFFFFFF) | 0
        }
        // Two parallel prepares for the same fight would both try to create
        // this ticket: the loser of the race reuses the winner's row.
        await prisma.pvpBattleTicket.createMany({
          data: [{
            characterId: character_id,
            opponentId: resolvedOpponentId,
            revengeId: revenge_id ?? null,
            battleSeed,
            // Lock the attacker's stance to the ticket — see the schema note.
            ...(playerStats.combatStance
              ? { attackerStance: playerStats.combatStance as Prisma.InputJsonValue }
              : {}),
            expiresAt,
          }],
          skipDuplicates: true,
        })
        const battleTicket = await prisma.pvpBattleTicket.findUnique({
          where: { characterId_battleSeed: { characterId: character_id, battleSeed } },
          select: { id: true },
        })
        if (!battleTicket) throw new Error('Battle ticket was not created')
        battleTicketId = battleTicket.id
      }
    }

    // Serialize skills for client
    const serializeSkills = (stats: typeof playerStats) =>
      (stats.equippedSkills ?? []).map(s => ({
        id: s.id,
        skill_key: s.skillKey,
        name: s.name,
        damage_base: s.damageBase,
        damage_scaling: s.damageScaling,
        damage_type: s.damageType,
        target_type: s.targetType,
        cooldown: s.cooldown,
        effect_json: s.effectJson,
        rank: s.rank,
        rank_scaling: s.rankScaling,
      }))

    const serializePassives = (stats: typeof playerStats) => ({
      flat_damage: stats.passiveBonuses?.flatDamage ?? 0,
      percent_damage: stats.passiveBonuses?.percentDamage ?? 0,
      flat_crit_chance: stats.passiveBonuses?.flatCritChance ?? 0,
      flat_dodge_chance: stats.passiveBonuses?.flatDodgeChance ?? 0,
      lifesteal: stats.passiveBonuses?.lifesteal ?? 0,
      damage_reduction: stats.passiveBonuses?.damageReduction ?? 0,
      flat_hp: stats.passiveBonuses?.flatHp ?? 0,
      flat_armor: stats.passiveBonuses?.flatArmor ?? 0,
      flat_magic_resist: stats.passiveBonuses?.flatMagicResist ?? 0,
      percent_hp: stats.passiveBonuses?.percentHp ?? 0,
      percent_armor: stats.passiveBonuses?.percentArmor ?? 0,
      percent_magic_resist: stats.passiveBonuses?.percentMagicResist ?? 0,
    })

    return NextResponse.json({
      battle_ticket_id: battleTicketId,
      battle_seed: battleSeed,
      player_stats: {
        id: playerStats.id,
        name: playerStats.name,
        class: playerStats.class,
        level: playerStats.level,
        avatar: playerStats.avatar,
        str: playerStats.str,
        agi: playerStats.agi,
        vit: playerStats.vit,
        end: playerStats.end,
        int: playerStats.int,
        wis: playerStats.wis,
        luk: playerStats.luk,
        cha: playerStats.cha,
        max_hp: playerStats.maxHp,
        armor: playerStats.armor,
        magic_resist: playerStats.magicResist,
        combat_stance: playerStats.combatStance,
        equipped_skills: serializeSkills(playerStats),
        passive_bonuses: serializePassives(playerStats),
      },
      enemy_stats: {
        id: enemyStats.id,
        name: enemyStats.name,
        class: enemyStats.class,
        level: enemyStats.level,
        avatar: enemyStats.avatar,
        str: enemyStats.str,
        agi: enemyStats.agi,
        vit: enemyStats.vit,
        end: enemyStats.end,
        int: enemyStats.int,
        wis: enemyStats.wis,
        luk: enemyStats.luk,
        cha: enemyStats.cha,
        max_hp: enemyStats.maxHp,
        armor: enemyStats.armor,
        magic_resist: enemyStats.magicResist,
        combat_stance: enemyStats.combatStance,
        equipped_skills: serializeSkills(enemyStats),
        passive_bonuses: serializePassives(enemyStats),
      },
      combat_config: {
        max_turns: COMBAT.MAX_TURNS,
        min_damage: COMBAT.MIN_DAMAGE,
        crit_multiplier: COMBAT.CRIT_MULTIPLIER,
        max_crit_chance: COMBAT.MAX_CRIT_CHANCE,
        max_dodge_chance: COMBAT.MAX_DODGE_CHANCE,
        rogue_dodge_bonus: COMBAT.ROGUE_DODGE_BONUS,
        tank_damage_reduction: COMBAT.TANK_DAMAGE_REDUCTION,
        damage_variance: COMBAT.DAMAGE_VARIANCE,
        poison_armor_penetration: COMBAT.POISON_ARMOR_PENETRATION,
        // 2026-10-14 — the client replays the fight locally with this config
        // and the server reruns it at /resolve; a cap on one side only means
        // two winners.
        max_resist_reduction: COMBAT.MAX_RESIST_REDUCTION,
        crit_per_luk: COMBAT.CRIT_PER_LUK,
        crit_per_agi: COMBAT.CRIT_PER_AGI,
        dodge_per_agi: COMBAT.DODGE_PER_AGI,
        dodge_per_luk: COMBAT.DODGE_PER_LUK,
        // W3.D1 — CHA miss chance replaces intimidation damage reduction
        cha_miss_per_point: COMBAT.CHA_MISS_PER_POINT,
        cha_miss_cap: COMBAT.CHA_MISS_CAP,
        // W3.D2 — Rogue Execute
        rogue_execute_hp_threshold: COMBAT.ROGUE_EXECUTE_HP_THRESHOLD,
        rogue_execute_damage_bonus: COMBAT.ROGUE_EXECUTE_DAMAGE_BONUS,
        // Zone stance constants
        stance_attack_zones: STANCE_ZONES.ATTACK_ZONE,
        stance_defense_zones: STANCE_ZONES.DEFENSE_ZONE,
        stance_mismatch_offense_bonus: STANCE_ZONES.MISMATCH_OFFENSE_BONUS,
        stance_match_defense_bonus: STANCE_ZONES.MATCH_DEFENSE_BONUS,
      },
      stamina: {
        current: currentStamina,
        cost: hasFreePvp ? 0 : STAMINA.PVP_COST,
        has_free_pvp: hasFreePvp,
        free_pvp_remaining: Math.max(0, freePvpAllowance - freePvpUsed),
      },
      // Authoritative HP at prepare time — iOS syncs this to fix stale-cache HP display
      current_hp: currentHp,
      max_hp: attacker.maxHp,
      is_revenge: isRevenge,
      is_bot_fight: isBotFight,
      ...(revenge_id ? { revenge_id } : {}),
    })
  } catch (error) {
    if (error instanceof Error && error.message === BOT_TICKET_SECRET_MISSING) {
      console.error('pvp prepare bot ticket secret is not configured')
      return NextResponse.json(
        { error: 'Bot fights are temporarily unavailable.' },
        { status: 503 }
      )
    }

    const message = error instanceof Error ? error.message : String(error)
    const stack = error instanceof Error ? error.stack : undefined
    console.error('pvp prepare error:', message, stack)
    return NextResponse.json(
      { error: `Failed to prepare battle: ${message}` },
      { status: 500 }
    )
  }
}

function isNewUtcDay(date: Date | null): boolean {
  if (!date) return true
  const today = new Date()
  today.setUTCHours(0, 0, 0, 0)
  const d = new Date(date)
  d.setUTCHours(0, 0, 0, 0)
  return d.getTime() < today.getTime()
}
