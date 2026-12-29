import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { refuseOldFight } from '@/lib/game/old-fights'
import { refuseWalledGuest } from '@/lib/game/guest-bind'
import { prisma } from '@/lib/prisma'
import { defenseIsPaid } from '@/lib/game/defender-reward'
import { restHpAfterFight } from '@/lib/game/fight-hp'
import { rateLimit } from '@/lib/rate-limit'
import { runCombat } from '@/lib/game/combat'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import { getKFactor } from '@/lib/game/elo'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import {
  getStaminaConfig,
  getGoldRewardsConfig,
  getXpRewardsConfig,
  getFirstWinBonusConfig,
} from '@/lib/game/live-config'
import {
  chaGoldBonus,
} from '@/lib/game/balance'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateTutorialQuestProgress } from '@/lib/game/tutorial'
import { applyLevelUp } from '@/lib/game/progression'
import { rollAndPersistLoot, type LootResponseItem } from '@/lib/game/loot'
import { degradeEquipment } from '@/lib/game/durability'
import { updateMultipleAchievements } from '@/lib/game/achievements'
import { goldBonusMultiplier, xpBonusMultiplier, PREMIUM_ENTITLEMENT_USER_SELECT } from '@/lib/game/premium'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { sameOwner, selfFarmResponse } from '@/lib/game/pvp-opponent'
import { claimRevenge, REVENGE_USED } from '@/lib/game/revenge-claim'
import { walletNote } from '@/lib/wallet-ledger'

function isFirstWinOfDay(firstWinDate: Date | null): boolean {
  if (!firstWinDate) return true
  const today = new Date()
  today.setUTCHours(0, 0, 0, 0)
  const winDate = new Date(firstWinDate)
  winDate.setUTCHours(0, 0, 0, 0)
  return winDate.getTime() < today.getTime()
}

/**
 * POST /api/pvp/revenge/[id]
 * Conducts a revenge fight for revenge entry with the given id.
 * Body: { character_id }
 */
export async function POST(
  req: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  const old = refuseOldFight()
  if (old) return old

  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`revenge:${user.id}`, 10, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const walled = await refuseWalledGuest(user.id)
    if (walled) return walled

    const [STAMINA, GOLD_REWARDS, XP_REWARDS, FIRST_WIN_BONUS] = await Promise.all([
      getStaminaConfig(),
      getGoldRewardsConfig(),
      getXpRewardsConfig(),
      getFirstWinBonusConfig(),
    ])

    const body = await req.json()
    const { character_id } = body
    const { id: revenge_id } = await params

    if (!character_id) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    const revenge = await prisma.revengeQueue.findUnique({ where: { id: revenge_id } })

    if (!revenge) {
      return NextResponse.json({ error: 'Revenge entry not found' }, { status: 404 })
    }

    if (revenge.victimId !== character_id) {
      return NextResponse.json(
        { error: 'This revenge does not belong to your character' },
        { status: 403 }
      )
    }

    if (revenge.isUsed) {
      return NextResponse.json({ error: 'Revenge has already been used' }, { status: 400 })
    }

    if (new Date() > revenge.expiresAt) {
      return NextResponse.json({ error: 'Revenge has expired' }, { status: 400 })
    }

    const [attacker, defender] = await Promise.all([
      prisma.character.findUnique({
        where: { id: revenge.victimId },
        // Premium entitlement (Forever or active subscription) for gold bonus
        include: { user: { select: PREMIUM_ENTITLEMENT_USER_SELECT } },
      }),
      prisma.character.findUnique({ where: { id: revenge.attackerId } }),
    ])

    if (!attacker || !defender) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    if (attacker.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    // Revenge is a full payout path of its own — prepare/resolve guard their
    // revenge flow, but this route is reachable directly, and revenge rows
    // created before the guards shipped are still claimable through it.
    if (sameOwner(attacker, defender)) {
      console.warn(`[pvp] self-farm blocked on revenge: user ${user.id}`)
      return selfFarmResponse()
    }

    const staminaResult = await calculateCurrentStamina(
      attacker.currentStamina,
      attacker.maxStamina,
      attacker.lastStaminaUpdate ?? new Date()
    )
    const currentStamina = staminaResult.stamina

    if (currentStamina < STAMINA.PVP_COST) {
      return NextResponse.json(
        { error: 'Not enough stamina', current: currentStamina, required: STAMINA.PVP_COST },
        { status: 400 }
      )
    }

    // Load combat-ready characters with skills + passives
    const [attackerStats, defenderStats] = await Promise.all([
      loadCombatCharacter(attacker.id),
      loadCombatCharacter(defender.id),
    ])

    const combatResult = await runCombat(attackerStats, defenderStats)
    const attackerWon = combatResult.winnerId === attacker.id
    const winnerId = combatResult.winnerId
    const loserId = combatResult.loserId

    // ELO calculation — independent K-factor per player
    const winnerRatingBefore = attackerWon ? attacker.pvpRating : defender.pvpRating
    const loserRatingBefore = attackerWon ? defender.pvpRating : attacker.pvpRating
    const kWinner = await getKFactor(attackerWon ? attacker.pvpCalibrationGames : defender.pvpCalibrationGames)
    const kLoser = await getKFactor(attackerWon ? defender.pvpCalibrationGames : attacker.pvpCalibrationGames)
    const expectedWinner = 1 / (1 + Math.pow(10, (loserRatingBefore - winnerRatingBefore) / 400))
    const expectedLoser = 1 - expectedWinner
    const newWinnerRating = Math.max(0, Math.round(winnerRatingBefore + kWinner * (1 - expectedWinner)))
    const newLoserRating = Math.max(0, Math.round(loserRatingBefore + kLoser * (0 - expectedLoser)))

    let goldReward = attackerWon
      ? Math.floor(GOLD_REWARDS.PVP_WIN_BASE * GOLD_REWARDS.REVENGE_MULTIPLIER)
      : GOLD_REWARDS.PVP_LOSS_BASE
    let xpReward = attackerWon ? XP_REWARDS.PVP_WIN_XP : XP_REWARDS.PVP_LOSS_XP

    // CHA gold bonus: +0.5% per CHA point
    goldReward = chaGoldBonus(goldReward, attacker.cha)

    const firstWin = attackerWon && isFirstWinOfDay(attacker.firstWinDate)

    if (firstWin) {
      goldReward = goldReward * FIRST_WIN_BONUS.GOLD_MULT
      xpReward = xpReward * FIRST_WIN_BONUS.XP_MULT
    }

    // W3.D5 — Premium Forever +10% gold (applied LAST — don't compound with CHA cap)
    goldReward = Math.floor(goldReward * goldBonusMultiplier(attacker.user))
    xpReward = Math.floor(xpReward * xpBonusMultiplier(attacker.user))

    const now = new Date()

    const attackerNewRating = attackerWon ? newWinnerRating : newLoserRating
    const defenderNewRating = attackerWon ? newLoserRating : newWinnerRating

    const attackerFinalHp = Math.max(combatResult.finalHp[attacker.id] ?? 0, 0)
    const attackerRestHp = restHpAfterFight(attackerFinalHp, attacker.maxHp)
    const attackerUpdate: Record<string, unknown> = {
      currentHp: attackerRestHp,
      lastHpUpdate: now,
      pvpRating: attackerNewRating,
      pvpCalibrationGames: { increment: 1 },
      currentXp: { increment: xpReward },
      lastPlayed: now,
    }

    if (attackerWon) {
      attackerUpdate.pvpWins = { increment: 1 }
      attackerUpdate.pvpWinStreak = { increment: 1 }
      attackerUpdate.pvpLossStreak = 0
      if (attackerNewRating > attacker.highestPvpRank) {
        attackerUpdate.highestPvpRank = attackerNewRating
      }
      if (firstWin) {
        attackerUpdate.firstWinToday = true
        attackerUpdate.firstWinDate = now
      }
    } else {
      attackerUpdate.pvpLosses = { increment: 1 }
      attackerUpdate.pvpLossStreak = { increment: 1 }
      attackerUpdate.pvpWinStreak = 0
    }

    // The first few defenses of a day pay the defender; after that an attack
    // mints nothing for them (lib/game/defender-reward.ts).
    const defenderShare = (await defenseIsPaid(prisma, defender.id, now, GOLD_REWARDS.DEFENDER_PAID_PER_DAY))
      ? GOLD_REWARDS.DEFENDER_REWARD_SHARE
      : 0
    const defenderGoldReward = Math.floor((attackerWon ? GOLD_REWARDS.PVP_LOSS_BASE : GOLD_REWARDS.PVP_WIN_BASE) * defenderShare)
    const defenderXpReward = Math.floor((attackerWon ? XP_REWARDS.PVP_LOSS_XP : XP_REWARDS.PVP_WIN_XP) * defenderShare)
    // The defender's HP is left alone: they did not play this fight, and an
    // attack while they were away used to leave them unable to start one.
    const defenderUpdate: Record<string, unknown> = {
      pvpRating: defenderNewRating,
      pvpCalibrationGames: { increment: 1 },
      currentXp: { increment: defenderXpReward },
    }

    if (!attackerWon) {
      defenderUpdate.pvpWins = { increment: 1 }
      defenderUpdate.pvpWinStreak = { increment: 1 }
      defenderUpdate.pvpLossStreak = 0
      if (defenderNewRating > defender.highestPvpRank) {
        defenderUpdate.highestPvpRank = defenderNewRating
      }
    } else {
      defenderUpdate.pvpLosses = { increment: 1 }
      defenderUpdate.pvpLossStreak = { increment: 1 }
      defenderUpdate.pvpWinStreak = 0
    }

    const { updatedAttacker, pvpMatch, newStamina } = await prisma.$transaction(async (tx) => {
      await claimRevenge(tx, revenge_id, attacker.id, now)

      // Stamina from the locked row: a parallel fight may have spent it.
      const [locked] = await tx.$queryRaw<Array<{
        current_stamina: number; max_stamina: number; last_stamina_update: Date | null
      }>>`SELECT current_stamina, max_stamina, last_stamina_update
          FROM characters WHERE id = ${attacker.id} FOR UPDATE`
      if (!locked) throw new Error('ATTACKER_NOT_FOUND')
      const { stamina, since } = await calculateCurrentStamina(
        locked.current_stamina, locked.max_stamina, locked.last_stamina_update ?? now,
      )
      if (stamina < STAMINA.PVP_COST) throw new Error('NOT_ENOUGH_STAMINA')
      const newStamina = stamina - STAMINA.PVP_COST

      const updatedAttacker = await tx.character.update({
        where: { id: attacker.id },
        data: { ...attackerUpdate, currentStamina: newStamina, lastStaminaUpdate: since },
      })
      await tx.character.update({ where: { id: defender.id }, data: defenderUpdate })
      // Gold rewards on user level (shared wallet)
      await tx.user.update({ where: { id: attacker.userId }, data: { gold: { increment: goldReward }, ...walletNote('fight_revenge', attacker.id) } })
      await tx.user.update({ where: { id: defender.userId }, data: { gold: { increment: defenderGoldReward }, ...walletNote('fight_defense', defender.id) } })
      const pvpMatch = await tx.pvpMatch.create({
        data: {
          player1Id: attacker.id,
          player2Id: defender.id,
          player1RatingBefore: attacker.pvpRating,
          player1RatingAfter: attackerNewRating,
          player2RatingBefore: defender.pvpRating,
          player2RatingAfter: defenderNewRating,
          winnerId,
          loserId,
          combatLog: JSON.parse(JSON.stringify(combatResult.turns)),
          turnsTaken: combatResult.totalTurns,
          goldReward,
          xpReward,
          matchType: 'revenge',
          isRevenge: true,
        },
      })
      return { updatedAttacker, pvpMatch, newStamina }
    })

    // Check for level-up after XP award
    await applyLevelUp(prisma, attacker.id)
    await applyLevelUp(prisma, defender.id)

    // Update daily quest progress + weekly BP challenge
    if (attackerWon) {
      await Promise.all([
        updateDailyQuestProgress(prisma, attacker.id, 'pvp_wins'),
        updateTutorialQuestProgress(prisma, attacker.id, 'win_3_pvp'),
        // W3.D5 — Weekly BP challenges
        updateWeeklyChallengeProgress(prisma, attacker.id, 'pvp_wins'),
      ])
    }

    // Roll for loot drop and persist to inventory
    const loot: LootResponseItem[] = []
    if (attackerWon) {
      const lootItem = await rollAndPersistLoot(prisma, attacker.id, attacker.level, 'pvp', attacker.luk)
      if (lootItem) loot.push(lootItem)
    }

    // Degrade attacker's equipped items after combat
    const durabilityResult = await degradeEquipment(prisma, attacker.id)

    // Track PvP + revenge + ranking achievements (fire-and-forget)
    try {
      const achievementUpdates: { key: string; increment: number; absolute?: boolean }[] = []
      if (attackerWon) {
        const newStreak = attacker.pvpWinStreak + 1
        achievementUpdates.push(
          { key: 'pvp_first_blood', increment: 1 },
          { key: 'pvp_wins_10', increment: 1 },
          { key: 'pvp_wins_50', increment: 1 },
          { key: 'pvp_wins_100', increment: 1 },
          { key: 'pvp_wins_500', increment: 1 },
          { key: 'pvp_streak_5', increment: newStreak, absolute: true },
          { key: 'pvp_streak_10', increment: newStreak, absolute: true },
          { key: 'revenge_first', increment: 1 },
          { key: 'revenge_wins_10', increment: 1 },
        )
      }
      // Ranking achievements — absolute rating
      achievementUpdates.push(
        { key: 'rank_silver', increment: attackerNewRating, absolute: true },
        { key: 'rank_gold', increment: attackerNewRating, absolute: true },
        { key: 'rank_diamond', increment: attackerNewRating, absolute: true },
        { key: 'rank_grandmaster', increment: attackerNewRating, absolute: true },
      )
      await updateMultipleAchievements(prisma, attacker.id, achievementUpdates)
    } catch (e) {
      console.error('Achievement tracking error (pvp/revenge):', e)
    }

    return NextResponse.json({
      loot,
      player: {
        id: attacker.id,
        character_name: attacker.characterName,
        class: attacker.class,
        origin: attacker.origin,
        level: attacker.level,
        max_hp: attacker.maxHp,
        avatar: attacker.avatar,
      },
      enemy: {
        id: defender.id,
        character_name: defender.characterName,
        class: defender.class,
        origin: defender.origin,
        level: defender.level,
        max_hp: defender.maxHp,
        avatar: defender.avatar,
      },
      combat: {
        winnerId: combatResult.winnerId,
        loserId: combatResult.loserId,
        totalTurns: combatResult.totalTurns,
        turns: combatResult.turns,
      },
      rewards: {
        gold: goldReward,
        xp: xpReward,
        firstWinBonus: firstWin,
        revengeMultiplier: GOLD_REWARDS.REVENGE_MULTIPLIER,
      },
      ratings: {
        attacker: {
          before: attacker.pvpRating,
          after: attackerNewRating,
          change: attackerNewRating - attacker.pvpRating,
        },
        defender: {
          before: defender.pvpRating,
          after: defenderNewRating,
          change: defenderNewRating - defender.pvpRating,
        },
      },
      matchId: pvpMatch.id,
      attackerWon,
      isRevenge: true,
      stamina: {
        current: newStamina,
        max: updatedAttacker.maxStamina,
      },
      durability_changes: durabilityResult.degraded,
    })
  } catch (error) {
    if (error instanceof Error && error.message === REVENGE_USED) {
      return NextResponse.json({ error: 'Revenge has already been used' }, { status: 409 })
    }
    if (error instanceof Error && error.message === 'NOT_ENOUGH_STAMINA') {
      return NextResponse.json({ error: 'Not enough stamina' }, { status: 400 })
    }
    console.error('pvp revenge [id] error:', error)
    return NextResponse.json({ error: 'Failed to process revenge match' }, { status: 500 })
  }
}
