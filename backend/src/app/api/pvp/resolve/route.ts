import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { refuseOldFight } from '@/lib/game/old-fights'
import { prisma } from '@/lib/prisma'
import { defenseIsPaid } from '@/lib/game/defender-reward'
import { restHpAfterFight } from '@/lib/game/fight-hp'
import { rateLimit } from '@/lib/rate-limit'
import { runCombat, initCombatConfig } from '@/lib/game/combat'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import { getKFactor } from '@/lib/game/elo'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import { rollAndPersistLoot, type LootResponseItem } from '@/lib/game/loot'
import {
  getStaminaConfig,
  getGoldRewardsConfig,
  getXpRewardsConfig,
  getFirstWinBonusConfig,
  getBattlePassConfig,
  getPvpLadderRanges,
} from '@/lib/game/live-config'
import { describeTierChange } from '@/lib/game/tier-change'
import {
  chaGoldBonus,
  streakGoldMultiplier,
  lossStreakGoldMultiplier,
  levelScaledReward,
} from '@/lib/game/balance'
import { applyLevelUp } from '@/lib/game/progression'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateTutorialQuestProgress } from '@/lib/game/tutorial'
import { awardBattlePassXp } from '@/lib/game/battle-pass'
import { degradeEquipment } from '@/lib/game/durability'
import { cacheDeletePrefix } from '@/lib/cache'
import { updateMultipleAchievements } from '@/lib/game/achievements'
import { createBattleResultMail } from '@/lib/game/battle-mail'
import { isNpcBot, generateBotCombatStats } from '@/lib/game/npc-bots'
import { freePvpPerDay, goldBonusMultiplier, xpBonusMultiplier, PREMIUM_ENTITLEMENT_USER_SELECT } from '@/lib/game/premium'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { claimRevenge, REVENGE_USED } from '@/lib/game/revenge-claim'
import { BOT_TICKET_SECRET_MISSING, createBotBattleTicketId } from '@/lib/game/bot-ticket'
import { sameOwner, selfFarmResponse } from '@/lib/game/pvp-opponent'
import { afterResponse } from '@/lib/after-response'
import { walletNote } from '@/lib/wallet-ledger'

function isNewUtcDay(date: Date | null): boolean {
  if (!date) return true
  const today = new Date()
  today.setUTCHours(0, 0, 0, 0)
  const d = new Date(date)
  d.setUTCHours(0, 0, 0, 0)
  return d.getTime() < today.getTime()
}

function isFirstWinOfDay(firstWinToday: boolean, firstWinDate: Date | null): boolean {
  return isNewUtcDay(firstWinDate)
}

/**
 * POST /api/pvp/resolve
 * Body: { character_id, opponent_id, battle_seed, client_winner_id, revenge_id? }
 *
 * Server re-runs the combat with the same seed to verify the client's result,
 * then applies all rewards/penalties. The client has already shown the battle
 * animation and rewards optimistically — this call finalizes state.
 *
 * When revenge_id is provided, applies revenge-specific rewards (x1.5 gold)
 * and marks the revenge entry as used.
 *
 * Returns: confirmed rewards, rating changes, loot, level-up info.
 */
export async function POST(req: NextRequest) {
  const old = refuseOldFight()
  if (old) return old

  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`pvp-resolve:${user.id}`, 10, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const [STAMINA, GOLD_REWARDS, XP_REWARDS, FIRST_WIN_BONUS, BATTLE_PASS] = await Promise.all([
      getStaminaConfig(),
      getGoldRewardsConfig(),
      getXpRewardsConfig(),
      getFirstWinBonusConfig(),
      getBattlePassConfig(),
    ])

    const body = await req.json()
    const { character_id, opponent_id, battle_seed, battle_ticket_id, client_winner_id, revenge_id } = body
    const isRevenge = !!revenge_id

    if (!character_id || !opponent_id || battle_seed == null || !battle_ticket_id) {
      return NextResponse.json(
        { error: 'character_id, opponent_id, battle_seed, and battle_ticket_id are required' },
        { status: 400 }
      )
    }

    // Validate revenge entry if provided
    if (revenge_id) {
      const revenge = await prisma.revengeQueue.findUnique({ where: { id: revenge_id } })
      if (!revenge) return NextResponse.json({ error: 'Revenge entry not found' }, { status: 404 })
      if (revenge.victimId !== character_id) return NextResponse.json({ error: 'This revenge does not belong to your character' }, { status: 403 })
      if (revenge.isUsed) return NextResponse.json({ error: 'Revenge has already been used' }, { status: 400 })
      if (new Date() > revenge.expiresAt) return NextResponse.json({ error: 'Revenge has expired' }, { status: 400 })
    }

    // === NPC BOT FIGHT — simplified flow, no defender DB updates ===
    if (isNpcBot(opponent_id)) {
      return await resolveBotFight(
        req, character_id, opponent_id, battle_seed, battle_ticket_id, client_winner_id,
        STAMINA, GOLD_REWARDS, XP_REWARDS, FIRST_WIN_BONUS, BATTLE_PASS,
      )
    }

    // Load characters
    const pvpCharacterSelect = {
      id: true,
      userId: true,
      currentStamina: true,
      maxStamina: true,
      lastStaminaUpdate: true,
      pvpRating: true,
      pvpCalibrationGames: true,
      freePvpToday: true,
      freePvpDate: true,
      firstWinToday: true,
      firstWinDate: true,
      highestPvpRank: true,
      cha: true,
      level: true,
      luk: true,
      characterName: true,
      class: true,
      origin: true,
      avatar: true,
      maxHp: true,
      pvpWins: true,
      pvpLosses: true,
      pvpWinStreak: true,
      pvpLossStreak: true,
      // Premium entitlement (Forever or active subscription) for gold bonus
      user: { select: PREMIUM_ENTITLEMENT_USER_SELECT },
    } as const

    const [attacker, defender] = await Promise.all([
      prisma.character.findUnique({ where: { id: character_id }, select: pvpCharacterSelect }),
      prisma.character.findUnique({ where: { id: opponent_id }, select: pvpCharacterSelect }),
    ])

    if (!attacker) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (attacker.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    if (!defender) return NextResponse.json({ error: 'Opponent not found' }, { status: 404 })
    if (sameOwner(attacker, defender)) {
      console.warn(`[pvp] self-farm blocked on resolve: user ${user.id}, ${character_id} vs ${opponent_id}`)
      return selfFarmResponse()
    }

    const freePvpAllowance = freePvpPerDay(attacker.user, STAMINA.FREE_PVP_PER_DAY)

    // Stamina pre-check (fast early-exit) — authoritative check happens inside transaction with row lock
    {
      const staminaResultPre = await calculateCurrentStamina(
        attacker.currentStamina,
        attacker.maxStamina,
        attacker.lastStaminaUpdate ?? new Date()
      )
      const freePvpUsedPre = isNewUtcDay(attacker.freePvpDate) ? 0 : attacker.freePvpToday
      const hasFreePvpPre = isRevenge ? false : freePvpUsedPre < freePvpAllowance
      if (!hasFreePvpPre && staminaResultPre.stamina < STAMINA.PVP_COST) {
        return NextResponse.json(
          { error: 'Not enough stamina', currentStamina: staminaResultPre.stamina, required: STAMINA.PVP_COST },
          { status: 400 }
        )
      }
    }

    // Server re-runs combat with the SAME seed for verification
    await initCombatConfig()
    const [attackerStats, defenderStats, ticketSnapshot] = await Promise.all([
      loadCombatCharacter(attacker.id),
      loadCombatCharacter(defender.id),
      prisma.pvpBattleTicket.findUnique({
        where: { id: battle_ticket_id },
        select: { attackerStance: true },
      }),
    ])

    // Fight with the stance the ticket was issued under. /prepare hands the
    // attacker the opponent's stance for the local replay; without this, the
    // attacker could switch to the counter-stance between prepare and resolve
    // and the server would honour it (2026-10-14 audit, ~87% win rate at
    // equal gear). The ticket is verified again under lock below.
    if (ticketSnapshot?.attackerStance && typeof ticketSnapshot.attackerStance === 'object') {
      attackerStats.combatStance = ticketSnapshot.attackerStance as Record<string, unknown>
    }

    const combatResult = await runCombat(attackerStats, defenderStats, battle_seed)
    const attackerWon = combatResult.winnerId === attacker.id
    const winnerId = combatResult.winnerId
    const loserId = combatResult.loserId

    // Verify client result matches server (anti-cheat)
    const clientMatchesServer = client_winner_id === winnerId
    if (!clientMatchesServer) {
      console.warn(`PvP resolve mismatch: client said ${client_winner_id}, server says ${winnerId}. Using server result.`)
    }

    // ELO calculation
    const winnerRatingBefore = attackerWon ? attacker.pvpRating : defender.pvpRating
    const loserRatingBefore = attackerWon ? defender.pvpRating : attacker.pvpRating
    const kWinner = await getKFactor(attackerWon ? attacker.pvpCalibrationGames : defender.pvpCalibrationGames)
    const kLoser = await getKFactor(attackerWon ? defender.pvpCalibrationGames : attacker.pvpCalibrationGames)
    const expectedWinner = 1 / (1 + Math.pow(10, (loserRatingBefore - winnerRatingBefore) / 400))
    const expectedLoser = 1 - expectedWinner
    const newWinnerRating = Math.max(0, Math.round(winnerRatingBefore + kWinner * (1 - expectedWinner)))
    const newLoserRating = Math.max(0, Math.round(loserRatingBefore + kLoser * (0 - expectedLoser)))

    // Calculate rewards with level scaling and revenge multiplier
    let goldReward: number = attackerWon
      ? Math.floor(levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, attacker.level) * (isRevenge ? GOLD_REWARDS.REVENGE_MULTIPLIER : 1))
      : levelScaledReward(GOLD_REWARDS.PVP_LOSS_BASE, attacker.level)
    let xpReward = attackerWon
      ? levelScaledReward(XP_REWARDS.PVP_WIN_XP, attacker.level)
      : levelScaledReward(XP_REWARDS.PVP_LOSS_XP, attacker.level)
    goldReward = chaGoldBonus(goldReward, attacker.cha)

    // Win streak gold bonus (use current win count: pre-fight streak + 1)
    if (attackerWon) {
      const streakBonus = streakGoldMultiplier(attacker.pvpWinStreak + 1)
      if (streakBonus > 0) {
        goldReward = Math.floor(goldReward * (1 + streakBonus))
      }
      // Loss streak recovery bonus — reward players who break a losing streak
      const lossStreakBonus = lossStreakGoldMultiplier(attacker.pvpLossStreak)
      if (lossStreakBonus > 0) {
        goldReward = Math.floor(goldReward * (1 + lossStreakBonus))
      }
    }

    const firstWin = attackerWon && isFirstWinOfDay(attacker.firstWinToday, attacker.firstWinDate)
    if (firstWin) {
      goldReward = goldReward * FIRST_WIN_BONUS.GOLD_MULT
      xpReward = xpReward * FIRST_WIN_BONUS.XP_MULT
    }

    // W3.D5 — Premium Forever +10% gold (applied LAST so it doesn't compound
    // with the CHA cap established in W3.D3 — protects sink ratio).
    goldReward = Math.floor(goldReward * goldBonusMultiplier(attacker.user))
    xpReward = Math.floor(xpReward * xpBonusMultiplier(attacker.user))

    const now = new Date()
    const attackerNewRating = attackerWon ? newWinnerRating : newLoserRating

    // Build base attacker update (stamina fields added inside transaction after row lock)
    const attackerFinalHp = Math.max(combatResult.finalHp[attacker.id] ?? 0, 0)
    const defenderFinalHp = Math.max(combatResult.finalHp[defender.id] ?? 0, 0)
    const attackerRestHp = restHpAfterFight(attackerFinalHp, attacker.maxHp)
    const baseAttackerUpdate: Record<string, unknown> = {
      currentHp: attackerRestHp,
      lastHpUpdate: now,
      pvpRating: attackerNewRating,
      pvpCalibrationGames: { increment: 1 },
      currentXp: { increment: xpReward },
      lastPlayed: now,
    }

    if (attackerWon) {
      baseAttackerUpdate.pvpWins = { increment: 1 }
      baseAttackerUpdate.pvpWinStreak = { increment: 1 }
      baseAttackerUpdate.pvpLossStreak = 0
      if (attacker.highestPvpRank === null || attackerNewRating > attacker.highestPvpRank) {
        baseAttackerUpdate.highestPvpRank = attackerNewRating
      }
      if (firstWin) {
        baseAttackerUpdate.firstWinToday = true
        baseAttackerUpdate.firstWinDate = now
      }
    } else {
      baseAttackerUpdate.pvpLosses = { increment: 1 }
      baseAttackerUpdate.pvpLossStreak = { increment: 1 }
      baseAttackerUpdate.pvpWinStreak = 0
    }

    // Build defender update
    const defenderNewRating = attackerWon ? newLoserRating : newWinnerRating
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
      pvpCalibrationGames: { increment: 1 },
      currentXp: { increment: defenderXpReward },
    }

    if (!attackerWon) {
      defenderUpdate.pvpWins = { increment: 1 }
      defenderUpdate.pvpWinStreak = { increment: 1 }
      defenderUpdate.pvpLossStreak = 0
      if (defender.highestPvpRank === null || defenderNewRating > defender.highestPvpRank) {
        defenderUpdate.highestPvpRank = defenderNewRating
      }
    } else {
      defenderUpdate.pvpLosses = { increment: 1 }
      defenderUpdate.pvpLossStreak = { increment: 1 }
      defenderUpdate.pvpWinStreak = 0
    }

    // Execute all DB writes in a transaction and atomically consume the battle ticket.
    // Also locks the character row to prevent TOCTOU on stamina.
    const { updatedAttacker, pvpMatch, newStamina } = await prisma.$transaction(async (tx) => {
      // Lock battle ticket first (existing anti-double-resolve logic)
      const [ticketRow] = await tx.$queryRawUnsafe<Array<{
        id: string
        character_id: string
        opponent_id: string
        revenge_id: string | null
        battle_seed: number
        expires_at: Date
        consumed_at: Date | null
      }>>(
        `SELECT id, character_id, opponent_id, revenge_id, battle_seed, expires_at, consumed_at
         FROM pvp_battle_tickets
         WHERE id = $1
         FOR UPDATE`,
        battle_ticket_id
      )

      if (!ticketRow) throw new Error('BATTLE_TICKET_NOT_FOUND')
      if (ticketRow.consumed_at) throw new Error('BATTLE_TICKET_CONSUMED')
      if (new Date() > ticketRow.expires_at) throw new Error('BATTLE_TICKET_EXPIRED')
      if (
        ticketRow.character_id !== attacker.id ||
        ticketRow.opponent_id !== defender.id ||
        ticketRow.battle_seed !== battle_seed ||
        (ticketRow.revenge_id ?? null) !== (revenge_id ?? null)
      ) {
        throw new Error('BATTLE_TICKET_MISMATCH')
      }

      // Lock the character row and re-validate stamina atomically (prevents TOCTOU)
      const [lockedRow] = await tx.$queryRawUnsafe<Array<{
        id: string
        current_stamina: number
        max_stamina: number
        last_stamina_update: Date
        free_pvp_today: number
        free_pvp_date: Date | null
      }>>(
        `SELECT id, current_stamina, max_stamina, last_stamina_update, free_pvp_today, free_pvp_date
         FROM characters WHERE id = $1 FOR UPDATE`,
        attacker.id
      )

      if (!lockedRow) throw new Error('ATTACKER_NOT_FOUND')

      // Re-calculate stamina from authoritative locked values
      const lockedStaminaResult = await calculateCurrentStamina(
        lockedRow.current_stamina,
        lockedRow.max_stamina,
        lockedRow.last_stamina_update ?? new Date()
      )
      const lockedCurrentStamina = lockedStaminaResult.stamina
      const lockedFreePvpUsed = isNewUtcDay(lockedRow.free_pvp_date) ? 0 : lockedRow.free_pvp_today
      // Revenge costs stamina like any other fight and never uses a free slot.
      // It used to charge 0 here while `pvp/prepare` demanded 10 to issue the
      // ticket and `pvp/revenge/[id]` charged 10 — three answers to one
      // question. At 0 cost with the ×1.5 payout and a revenge entry minted on
      // every loss, being attacked was the best gold-per-stamina in the game
      // (2026-10-14 balance audit).
      const lockedHasFreePvp = isRevenge ? false : lockedFreePvpUsed < freePvpAllowance
      const lockedStaminaCost = lockedHasFreePvp ? 0 : STAMINA.PVP_COST

      if (!lockedHasFreePvp && lockedCurrentStamina < STAMINA.PVP_COST) {
        throw new Error('NOT_ENOUGH_STAMINA')
      }

      const newStamina = lockedCurrentStamina - lockedStaminaCost

      // Merge stamina fields into the attacker update
      const attackerUpdate: Record<string, unknown> = {
        ...baseAttackerUpdate,
        currentStamina: newStamina,
        lastStaminaUpdate: lockedStaminaResult.since,
      }
      if (lockedHasFreePvp && !isRevenge) {
        attackerUpdate.freePvpToday = lockedFreePvpUsed + 1
        attackerUpdate.freePvpDate = now
      }

      const updatedAttacker = await tx.character.update({
        where: { id: attacker.id },
        data: attackerUpdate,
      })

      await tx.character.update({
        where: { id: defender.id },
        data: defenderUpdate,
      })
      // Rating as a delta under the row: several attackers can hit the same
      // defender at once, and writing the absolute value read before the
      // transaction lost all but the last change.
      await tx.$executeRaw`UPDATE characters SET pvp_rating = GREATEST(0, pvp_rating + ${defenderNewRating - defender.pvpRating}) WHERE id = ${defender.id}`

      // Gold rewards on user level (shared wallet)
      await tx.user.update({
        where: { id: attacker.userId },
        data: { gold: { increment: goldReward }, ...walletNote(isRevenge ? 'fight_revenge' : 'fight_arena', attacker.id) },
      })
      await tx.user.update({
        where: { id: defender.userId },
        data: { gold: { increment: defenderGoldReward }, ...walletNote('fight_defense', defender.id) },
      })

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
          matchType: isRevenge ? 'revenge' : 'ranked',
          isRevenge,
        },
      })

      if (revenge_id) {
        await claimRevenge(tx, revenge_id, character_id, now)
      }

      await tx.pvpBattleTicket.update({
        where: { id: battle_ticket_id },
        data: { consumedAt: now },
      })

      return { updatedAttacker, pvpMatch, newStamina }
    })

    // Invalidate leaderboard cache since ratings changed
    await cacheDeletePrefix('leaderboard:')

    // Post-transaction side effects — run in parallel for speed
    const expiresAt = new Date(now.getTime() + 72 * 60 * 60 * 1000)

    const [levelUpResult, , , , lootItem, durabilityResult] = await Promise.all([
      // 1. Level-up check (attacker)
      applyLevelUp(prisma, attacker.id),
      // 2. Level-up check (defender)
      applyLevelUp(prisma, defender.id),
      // 3. Create revenge entry for loser (non-revenge matches only)
      !isRevenge
        ? prisma.revengeQueue.create({
            data: {
              victimId: loserId,
              attackerId: winnerId,
              matchId: pvpMatch.id,
              expiresAt,
            },
          })
        : Promise.resolve(null),
      // 4. Quest + Battle Pass progress
      (async () => {
        return await Promise.all([
          attackerWon ? updateDailyQuestProgress(prisma, attacker.id, 'pvp_wins') : Promise.resolve(),
          // W3.D5 — Weekly BP challenges (pvp_wins is one of the goal types)
          attackerWon ? updateWeeklyChallengeProgress(prisma, attacker.id, 'pvp_wins') : Promise.resolve(),
          attackerWon ? updateTutorialQuestProgress(prisma, attacker.id, 'win_3_pvp') : Promise.resolve(),
          awardBattlePassXp(prisma, attacker.id, BATTLE_PASS.BP_XP_PER_PVP),
        ])
      })(),
      // 5. Loot roll
      attackerWon
        ? rollAndPersistLoot(prisma, attacker.id, attacker.level, 'pvp', attacker.luk)
        : Promise.resolve(null),
      // 6. Equipment degradation
      degradeEquipment(prisma, attacker.id),
      // 7. Track PvP + revenge + ranking achievements
      (async () => {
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
            )
            // Revenge-specific achievements
            if (isRevenge) {
              achievementUpdates.push(
                { key: 'revenge_first', increment: 1 },
                { key: 'revenge_wins_10', increment: 1 },
              )
            }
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
          console.error('Achievement tracking error (pvp/resolve):', e)
        }
      })(),
    ])

    const loot: LootResponseItem[] = []
    if (lootItem) loot.push(lootItem)

    const ratingChange = attackerNewRating - attacker.pvpRating

    // Did this fight cross a ladder boundary? Resolved against the live
    // ladder, so a floor edited in the admin balance panel is the one the
    // promotion is measured against. `null` whenever the player stayed put,
    // which is nearly always.
    const tierChange = describeTierChange(
      attacker.pvpRating,
      attackerNewRating,
      await getPvpLadderRanges(),
    )

    // After the response: create battle result mail for both players
    afterResponse('battle mail', () => createBattleResultMail(prisma, {
      winnerId,
      loserId,
      winnerName: attackerWon ? attacker.characterName : defender.characterName,
      loserName: attackerWon ? defender.characterName : attacker.characterName,
      winnerAvatar: attackerWon ? attacker.avatar : defender.avatar,
      loserAvatar: attackerWon ? defender.avatar : attacker.avatar,
      winnerClass: attackerWon ? attacker.class : defender.class,
      loserClass: attackerWon ? defender.class : attacker.class,
      fightType: isRevenge ? 'revenge' : 'arena',
      matchId: pvpMatch.id,
      totalTurns: combatResult.totalTurns,
      winnerRatingBefore: attackerWon ? attacker.pvpRating : defender.pvpRating,
      winnerRatingAfter: attackerWon ? attackerNewRating : defenderNewRating,
      winnerGold: goldReward,
      winnerXp: xpReward,
      loserRatingBefore: attackerWon ? defender.pvpRating : attacker.pvpRating,
      loserRatingAfter: attackerWon ? defenderNewRating : attackerNewRating,
      loserGold: defenderGoldReward,
      loserXp: defenderXpReward,
    }))

    return NextResponse.json({
      verified: true,
      server_winner_id: winnerId,
      client_matches: clientMatchesServer,
      post_combat_hp: {
        player: attackerRestHp,
        enemy: defenderFinalHp,
        max: attacker.maxHp,
      },
      result: {
        is_win: attackerWon,
        winner_id: winnerId,
        gold_reward: goldReward,
        xp_reward: xpReward,
        turns_taken: combatResult.totalTurns,
        rating_change: ratingChange,
        // Combat V2 D-1 (2026-04-29): expose absolute rating bounds so the
        // RewardsBlock can render delta + new total ("+24 / 1248") instead
        // of delta-only. Always-present pair — bots also surface them so
        // the iOS view doesn't need to branch on opponent type.
        rating_before: attacker.pvpRating,
        rating_after: attackerNewRating,
        // Absent unless the fight moved the player across a division or tier
        // boundary. Until now a promotion into Gold was indistinguishable
        // from any other +24, which is why RankUpCeremonyView was never
        // instantiated anywhere.
        tier_change: tierChange,
        first_win_bonus: firstWin,
        leveled_up: levelUpResult?.leveledUp ?? false,
        new_level: levelUpResult?.newLevel,
        stat_points_awarded: levelUpResult?.statPointsAwarded,
        passive_points_awarded: levelUpResult?.passivePointsAwarded,
      },
      loot,
      stamina: {
        current: newStamina,
        max: updatedAttacker.maxStamina,
      },
      durability_changes: durabilityResult.degraded,
      matchId: pvpMatch.id,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'BATTLE_TICKET_NOT_FOUND') {
        return NextResponse.json({ error: 'Battle ticket not found. Prepare the fight again.' }, { status: 404 })
      }
      if (error.message === 'BATTLE_TICKET_CONSUMED') {
        return NextResponse.json({ error: 'This battle was already resolved.' }, { status: 409 })
      }
      if (error.message === 'BATTLE_TICKET_EXPIRED') {
        return NextResponse.json({ error: 'Battle preparation expired. Start a new fight.' }, { status: 400 })
      }
      if (error.message === 'BATTLE_TICKET_MISMATCH') {
        return NextResponse.json({ error: 'Battle preparation does not match this resolve request.' }, { status: 400 })
      }
      if (error.message === 'NOT_ENOUGH_STAMINA') {
        return NextResponse.json({ error: 'Not enough stamina', required: 0 }, { status: 400 })
      }
      if (error.message === REVENGE_USED) {
        return NextResponse.json({ error: 'Revenge has already been used' }, { status: 409 })
      }
      if (error.message === 'BOT_TICKET_USED') {
        return NextResponse.json({ error: 'Invalid or already used bot battle ticket.' }, { status: 400 })
      }
      if (error.message === BOT_TICKET_SECRET_MISSING) {
        console.error('pvp resolve bot ticket secret is not configured')
        return NextResponse.json({ error: 'Bot fights are temporarily unavailable.' }, { status: 503 })
      }
    }
    console.error('pvp resolve error:', error)
    return NextResponse.json(
      { error: 'Failed to resolve PvP fight' },
      { status: 500 }
    )
  }
}

// =============================================================================
// NPC Bot Fight Resolution
// Simplified flow: no defender DB record, no ELO for defender, no revenge queue.
// Player gets standard rewards (gold, XP, loot, achievements, quests, battle pass).
// =============================================================================
async function resolveBotFight(
  req: NextRequest,
  character_id: string,
  opponent_id: string,
  battle_seed: number,
  battle_ticket_id: string,
  client_winner_id: string,
  STAMINA: Awaited<ReturnType<typeof getStaminaConfig>>,
  GOLD_REWARDS: Awaited<ReturnType<typeof getGoldRewardsConfig>>,
  XP_REWARDS: Awaited<ReturnType<typeof getXpRewardsConfig>>,
  FIRST_WIN_BONUS: Awaited<ReturnType<typeof getFirstWinBonusConfig>>,
  BATTLE_PASS: Awaited<ReturnType<typeof getBattlePassConfig>>,
) {
  // Load attacker
  const attacker = await prisma.character.findUnique({
    where: { id: character_id },
    select: {
      id: true, userId: true, currentStamina: true, maxStamina: true,
      lastStaminaUpdate: true, pvpRating: true, pvpCalibrationGames: true,
      freePvpToday: true, freePvpDate: true, firstWinToday: true, firstWinDate: true,
      highestPvpRank: true, cha: true, level: true, luk: true, characterName: true,
      class: true, origin: true, maxHp: true,
      pvpWins: true, pvpLosses: true, pvpWinStreak: true, pvpLossStreak: true,
      // Premium entitlement (Forever or active subscription) for gold bonus
      user: { select: PREMIUM_ENTITLEMENT_USER_SELECT },
    },
  })

  if (!attacker) return NextResponse.json({ error: 'Character not found' }, { status: 404 })

  const user = await getAuthUser(req)
  if (!user || attacker.userId !== user.id) {
    return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
  }

  // The ticket is bound to the fight counter at /prepare time: after any
  // recorded fight it no longer matches, so a winning seed resolves once.
  const totalFights = attacker.pvpWins + attacker.pvpLosses
  const expectedTicketId = createBotBattleTicketId(character_id, opponent_id, battle_seed, totalFights)
  if (battle_ticket_id !== expectedTicketId) {
    return NextResponse.json({ error: 'Invalid or already used bot battle ticket.' }, { status: 400 })
  }

  // Run combat against bot
  await initCombatConfig()
  const attackerStats = await loadCombatCharacter(character_id)
  const botStats = generateBotCombatStats(opponent_id, attackerStats, totalFights)

  const combatResult = await runCombat(attackerStats, botStats, battle_seed)
  const attackerWon = combatResult.winnerId === attacker.id
  const winnerId = combatResult.winnerId

  const clientMatchesServer = client_winner_id === winnerId
  if (!clientMatchesServer) {
    console.warn(`Bot PvP resolve mismatch: client=${client_winner_id}, server=${winnerId}`)
  }

  // Rewards for attacker (standard PvP rewards — bot fights count as real for the player)
  let goldReward = attackerWon
    ? levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, attacker.level)
    : levelScaledReward(GOLD_REWARDS.PVP_LOSS_BASE, attacker.level)
  let xpReward = attackerWon
    ? levelScaledReward(XP_REWARDS.PVP_WIN_XP, attacker.level)
    : levelScaledReward(XP_REWARDS.PVP_LOSS_XP, attacker.level)
  goldReward = chaGoldBonus(goldReward, attacker.cha)

  if (attackerWon) {
    const streakBonus = streakGoldMultiplier(attacker.pvpWinStreak + 1)
    if (streakBonus > 0) goldReward = Math.floor(goldReward * (1 + streakBonus))
    const lossStreakBonus = lossStreakGoldMultiplier(attacker.pvpLossStreak)
    if (lossStreakBonus > 0) goldReward = Math.floor(goldReward * (1 + lossStreakBonus))
  }

  const firstWin = attackerWon && isFirstWinOfDay(attacker.firstWinToday, attacker.firstWinDate)
  if (firstWin) {
    goldReward = goldReward * FIRST_WIN_BONUS.GOLD_MULT
    xpReward = xpReward * FIRST_WIN_BONUS.XP_MULT
  }

  // W3.D5 — Premium Forever +10% gold (applied LAST — see main resolve path)
  goldReward = Math.floor(goldReward * goldBonusMultiplier(attacker.user))
  xpReward = Math.floor(xpReward * xpBonusMultiplier(attacker.user))

  const now = new Date()
  // Bot fights give minimal ELO change to the player (calibration still counts)
  const kFactor = await getKFactor(attacker.pvpCalibrationGames)
  const ratingChange = attackerWon ? Math.round(kFactor * 0.3) : -Math.round(kFactor * 0.1)
  const attackerNewRating = Math.max(0, attacker.pvpRating + ratingChange)

  const attackerFinalHp = Math.max(combatResult.finalHp[attacker.id] ?? 0, 0)
  const attackerRestHp = restHpAfterFight(attackerFinalHp, attacker.maxHp)

  // Build attacker update
  const baseAttackerUpdate: Record<string, unknown> = {
    currentHp: attackerRestHp,
    lastHpUpdate: now,
    pvpRating: attackerNewRating,
    pvpCalibrationGames: { increment: 1 },
    currentXp: { increment: xpReward },
    lastPlayed: now,
  }

  if (attackerWon) {
    baseAttackerUpdate.pvpWins = { increment: 1 }
    baseAttackerUpdate.pvpWinStreak = { increment: 1 }
    baseAttackerUpdate.pvpLossStreak = 0
    if (attacker.highestPvpRank === null || attackerNewRating > attacker.highestPvpRank) {
      baseAttackerUpdate.highestPvpRank = attackerNewRating
    }
    if (firstWin) {
      baseAttackerUpdate.firstWinToday = true
      baseAttackerUpdate.firstWinDate = now
    }
  } else {
    baseAttackerUpdate.pvpLosses = { increment: 1 }
    baseAttackerUpdate.pvpLossStreak = { increment: 1 }
    baseAttackerUpdate.pvpWinStreak = 0
  }

  // Transaction: stamina + attacker update + PvpMatch record
  const { updatedAttacker, pvpMatch, newStamina } = await prisma.$transaction(async (tx) => {
    const [lockedRow] = await tx.$queryRawUnsafe<Array<{
      id: string; current_stamina: number; max_stamina: number;
      last_stamina_update: Date; free_pvp_today: number; free_pvp_date: Date | null;
      pvp_wins: number; pvp_losses: number;
    }>>(
      `SELECT id, current_stamina, max_stamina, last_stamina_update, free_pvp_today, free_pvp_date,
              pvp_wins, pvp_losses
       FROM characters WHERE id = $1 FOR UPDATE`,
      attacker.id
    )

    if (!lockedRow) throw new Error('ATTACKER_NOT_FOUND')
    // Two parallel resolves of one bot ticket: the second sees the counter
    // the first one moved.
    if (lockedRow.pvp_wins + lockedRow.pvp_losses !== totalFights) {
      throw new Error('BOT_TICKET_USED')
    }

    const lockedStaminaResult = await calculateCurrentStamina(
      lockedRow.current_stamina, lockedRow.max_stamina,
      lockedRow.last_stamina_update ?? new Date()
    )
    const lockedCurrentStamina = lockedStaminaResult.stamina
    const lockedFreePvpUsed = isNewUtcDay(lockedRow.free_pvp_date) ? 0 : lockedRow.free_pvp_today
    const lockedHasFreePvp = lockedFreePvpUsed < freePvpPerDay(attacker.user, STAMINA.FREE_PVP_PER_DAY)
    const lockedStaminaCost = lockedHasFreePvp ? 0 : STAMINA.PVP_COST

    if (!lockedHasFreePvp && lockedCurrentStamina < STAMINA.PVP_COST) {
      throw new Error('NOT_ENOUGH_STAMINA')
    }

    const newStamina = lockedCurrentStamina - lockedStaminaCost

    const attackerUpdate: Record<string, unknown> = {
      ...baseAttackerUpdate,
      currentStamina: newStamina,
      lastStaminaUpdate: lockedStaminaResult.since,
    }
    if (lockedHasFreePvp) {
      attackerUpdate.freePvpToday = lockedFreePvpUsed + 1
      attackerUpdate.freePvpDate = now
    }

    const updatedAttacker = await tx.character.update({
      where: { id: attacker.id },
      data: attackerUpdate,
    })

    // Gold reward on user level (shared wallet)
    await tx.user.update({
      where: { id: attacker.userId },
      data: { gold: { increment: goldReward }, ...walletNote('fight_bot', attacker.id) },
    })

    // Bot fight PvpMatch: player2Id is null because the bot has no DB record
    // (matchType='bot' + goldReward/xpReward carry the opponent semantics).
    // winnerId/loserId are conditioned on the outcome — previously both
    // pointed at attacker.id, which polluted downstream stats by making a
    // bot loss look like a win. Keep bot rows FK-safe and outcome-truthful.
    //
    // Downstream consumers (admin/matches UI, player-client, pvp/history,
    // session-summary, achievements) all handle null winner/loser correctly.
    const pvpMatch = await tx.pvpMatch.create({
      data: {
        player1Id: attacker.id,
        player2Id: null,
        player1RatingBefore: attacker.pvpRating,
        player1RatingAfter: attackerNewRating,
        player2RatingBefore: 1000,
        player2RatingAfter: 1000,
        winnerId: attackerWon ? attacker.id : null,
        loserId:  attackerWon ? null          : attacker.id,
        combatLog: JSON.parse(JSON.stringify(combatResult.turns)),
        turnsTaken: combatResult.totalTurns,
        goldReward,
        xpReward,
        matchType: 'bot',
      },
    })

    return { updatedAttacker, pvpMatch, newStamina }
  })

  // Post-transaction side effects
  const [levelUpResult, , , , lootItem, durabilityResult] = await Promise.all([
    applyLevelUp(prisma, attacker.id),
    attackerWon ? updateDailyQuestProgress(prisma, attacker.id, 'pvp_wins') : Promise.resolve(),
    // W3.D5 — Weekly BP challenges
    attackerWon ? updateWeeklyChallengeProgress(prisma, attacker.id, 'pvp_wins') : Promise.resolve(),
    awardBattlePassXp(prisma, attacker.id, BATTLE_PASS.BP_XP_PER_PVP),
    attackerWon
      ? rollAndPersistLoot(prisma, attacker.id, attacker.level, 'pvp', attacker.luk)
      : Promise.resolve(null),
    degradeEquipment(prisma, attacker.id),
    // Achievement tracking for bot fights
    (async () => {
      try {
        const updates: { key: string; increment: number; absolute?: boolean }[] = []
        if (attackerWon) {
          updates.push(
            { key: 'pvp_first_blood', increment: 1 },
            { key: 'pvp_wins_10', increment: 1 },
            { key: 'pvp_wins_50', increment: 1 },
            { key: 'pvp_wins_100', increment: 1 },
            { key: 'pvp_wins_500', increment: 1 },
            { key: 'pvp_streak_5', increment: attacker.pvpWinStreak + 1, absolute: true },
            { key: 'pvp_streak_10', increment: attacker.pvpWinStreak + 1, absolute: true },
          )
        }
        updates.push(
          { key: 'rank_silver', increment: attackerNewRating, absolute: true },
          { key: 'rank_gold', increment: attackerNewRating, absolute: true },
          { key: 'rank_diamond', increment: attackerNewRating, absolute: true },
          { key: 'rank_grandmaster', increment: attackerNewRating, absolute: true },
        )
        await updateMultipleAchievements(prisma, attacker.id, updates)
      } catch (e) {
        console.error('Achievement tracking error (bot fight):', e)
      }
    })(),
  ])

  const loot: LootResponseItem[] = []
  if (lootItem) loot.push(lootItem)

  // Bots move the rating too (0.3k on a win), so they can promote a player —
  // rarely, but the ceremony has to fire when they do.
  const tierChange = describeTierChange(
    attacker.pvpRating,
    attackerNewRating,
    await getPvpLadderRanges(),
  )

  console.log(`[BOT-FIGHT] ${attacker.characterName} vs ${opponent_id}: ${attackerWon ? 'WIN' : 'LOSS'}, gold=${goldReward}, xp=${xpReward}, rating=${attacker.pvpRating}→${attackerNewRating}`)

  return NextResponse.json({
    verified: true,
    server_winner_id: winnerId,
    client_matches: clientMatchesServer,
    is_bot_fight: true,
    post_combat_hp: {
      player: attackerRestHp,
      enemy: Math.max(combatResult.finalHp[opponent_id] ?? 0, 0),
      max: attacker.maxHp,
    },
    result: {
      is_win: attackerWon,
      winner_id: winnerId,
      gold_reward: goldReward,
      xp_reward: xpReward,
      turns_taken: combatResult.totalTurns,
      rating_change: ratingChange,
      // Combat V2 D-1 (2026-04-29): bots surface rating_before/rating_after
      // too so the iOS RewardsBlock doesn't need to branch on opponent type.
      rating_before: attacker.pvpRating,
      rating_after: attackerNewRating,
      tier_change: tierChange,
      first_win_bonus: firstWin,
      leveled_up: levelUpResult?.leveledUp ?? false,
      new_level: levelUpResult?.newLevel,
      stat_points_awarded: levelUpResult?.statPointsAwarded,
      passive_points_awarded: levelUpResult?.passivePointsAwarded,
    },
    loot,
    stamina: {
      current: newStamina,
      max: updatedAttacker.maxStamina,
    },
    durability_changes: durabilityResult.degraded,
    matchId: pvpMatch.id,
  })
}
