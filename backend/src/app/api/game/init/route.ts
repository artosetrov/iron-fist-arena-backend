import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import { calculateCurrentHp } from '@/lib/game/hp-regen'
import { canClaimDailyLogin, loadTribute } from '@/lib/game/daily-login'
import { giftAhead } from '@/lib/game/day-two-gift'
import {
  getStaminaConfig,
  getHpRegenConfig,
  getUpgradeChancesConfig,
  getCombatConfig,
  getPrestigeConfig,
  getGoldRewardsConfig,
  getXpRewardsConfig,
  getDailyLoginRewardsConfig,
  getEloConfig,
  getPvpRanksConfig,
  getPvpLadderContract,
  getPvpLadderRanges,
  getBattlePassConfig,
  getGemCostsConfig,
  getStaminaPotionDRConfig,
  getFirstWinBonusConfig,
} from '@/lib/game/live-config'
import { freePvpPerDay, getPremiumExpiresAt, PREMIUM_ENTITLEMENT_USER_SELECT } from '@/lib/game/premium'
import { resolveAllFlags } from '@/lib/game/feature-flags'
import { grantDailyGemCard } from '@/lib/game/gem-card'
import { syncEarnedFrames } from '@/lib/game/portrait-frames'
import { syncEarnedHalls } from '@/lib/game/hero-halls'
import { QuestType } from '@prisma/client'
import {
  getUpgradeStatBonus,
  getUpgradeCost,
  getUpgradeProtectionCost,
  getUpgradeDowngradeThreshold,
  getUpgradeMoveShare,
  REPAIR_GOLD_PER_POINT,
  REPAIR_RARITY_MULTIPLIERS,
} from '@/lib/game/item-balance'
import { WIN_STREAK_BONUSES } from '@/lib/game/balance'
import { buildEffectiveItemStats } from '@/lib/game/item-stats'
import { guestBindFor } from '@/lib/game/guest-bind'
import { withFreshDailyPvp } from '@/lib/game/daily-counter'

// Quest metadata for formatting
const QUEST_META: Record<QuestType, { title: string; description: (target: number) => string; icon: string }> = {
  pvp_wins: { title: 'Warrior', description: (t) => `Win ${t} PvP battles`, icon: '⚔️' },
  dungeons_complete: { title: 'Dungeon Crawler', description: (t) => `Complete ${t} dungeons`, icon: '🏰' },
  gold_spent: { title: 'Big Spender', description: (t) => `Spend ${t} gold`, icon: '💰' },
  item_upgrade: { title: 'Blacksmith', description: (t) => `Upgrade ${t} items`, icon: '🔨' },
  consumable_use: { title: 'Alchemist', description: (t) => `Use ${t} consumables`, icon: '⚗️' },
  shell_game_play: { title: 'Shell Game', description: (t) => `Play shell game ${t} times`, icon: '🎭' },
  gold_mine_collect: { title: 'Gold Miner', description: (t) => `Collect from gold mine ${t} times`, icon: '⛏️' },
}

function getToday(): string {
  return new Date().toISOString().slice(0, 10)
}

/**
 * GET /api/game/init?character_id=xxx
 *
 * Returns all data needed to populate the game hub in a single request.
 * Replaces 5+ individual API calls the client would otherwise make.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    const now = new Date()
    const today = getToday()

    // Monthly Gem Card: pay out today's 10 gems (no-op for everyone else).
    // Runs before the user read below so `gems` in the response is current.
    const gemCardGemsAwarded = await grantDailyGemCard(user.id).catch((err: unknown) => {
      console.error('gem card daily grant error:', err)
      return 0
    })

    // Run all queries in parallel for maximum speed
    const [
      character,
      equipment,
      consumables,
      quests,
      dailyLogin,
      achievementsTotal,
      achievementsCompleted,
      achievementsClaimable,
      activeEvents,
      userRecord,
      hubLayoutConfig,
      dungeonMapLayoutConfig,
    ] = await Promise.all([
      prisma.character.findUnique({
        where: { id: characterId },
        select: {
          id: true, userId: true, characterName: true, class: true, origin: true,
          gender: true, avatar: true, portraitFrame: true, heroHall: true, diceNest: true, level: true,
          str: true, agi: true, vit: true, end: true, int: true, wis: true, luk: true, cha: true,
          statPointsAvailable: true, passivePointsAvailable: true, currentXp: true,
          currentStamina: true, maxStamina: true, lastStaminaUpdate: true,
          currentHp: true, maxHp: true, lastHpUpdate: true,
          armor: true, magicResist: true,
          pvpRating: true, pvpWins: true, pvpLosses: true, pvpWinStreak: true, pvpLossStreak: true,
          pvpCalibrationGames: true, highestPvpRank: true,
          freePvpToday: true, freePvpDate: true, firstWinToday: true, firstWinDate: true,
          staminaPotionsToday: true, staminaPotionsDate: true,
          combatStance: true, inventorySlots: true, goldMineSlots: true,
          createdAt: true, lastPlayed: true,
        },
      }),
      prisma.equipmentInventory.findMany({
        where: { characterId },
        include: {
          item: {
            select: {
              id: true, itemName: true, itemType: true, rarity: true, itemLevel: true,
              baseStats: true, setName: true, specialEffect: true, uniquePassive: true,
              imageUrl: true, imageKey: true, classRestriction: true, description: true,
            },
          },
        },
      }),
      prisma.consumableInventory.findMany({
        where: { characterId },
        select: {
          id: true,
          consumableType: true,
          quantity: true,
          acquiredAt: true,
        },
      }),
      prisma.dailyQuest.findMany({
        where: { characterId, day: today },
        orderBy: { createdAt: 'asc' },
        select: {
          id: true,
          questType: true,
          progress: true,
          target: true,
          completed: true,
          rewardGold: true,
          rewardXp: true,
          rewardGems: true,
        },
      }),
      loadTribute(prisma, user.id).then(async (tribute) => ({
        ...tribute, dayTwoGift: await giftAhead(prisma, user.id, tribute),
      })),
      prisma.achievement.count({
        where: { characterId },
      }),
      prisma.achievement.count({
        where: { characterId, completed: true },
      }),
      prisma.achievement.count({
        where: { characterId, completed: true, rewardClaimed: false },
      }),
      prisma.event.findMany({
        where: {
          isActive: true,
          startAt: { lte: now },
          endAt: { gte: now },
        },
        orderBy: { startAt: 'asc' },
        select: {
          id: true,
          eventKey: true,
          title: true,
          description: true,
          eventType: true,
          config: true,
          startAt: true,
          endAt: true,
          isActive: true,
        },
      }),
      prisma.user.findUnique({
        where: { id: user.id },
        select: {
          id: true,
          email: true,
          username: true,
          gold: true,
          gems: true,
          ...PREMIUM_ENTITLEMENT_USER_SELECT,
          role: true,
          authProvider: true,
          createdAt: true,
          lastLogin: true,
        },
      }),
      prisma.gameConfig.findUnique({
        where: { key: 'hub_layout' },
        select: { value: true },
      }),
      prisma.gameConfig.findUnique({
        where: { key: 'dungeon_map_layout' },
        select: { value: true },
      }),
    ])

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }
    if (character.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    // Compute current stamina without writing to DB
    const staminaResult = await calculateCurrentStamina(
      character.currentStamina,
      character.maxStamina,
      character.lastStaminaUpdate ?? new Date()
    )

    // Compute current HP with regen
    const hpResult = await calculateCurrentHp(
      character.currentHp,
      character.maxHp,
      character.lastHpUpdate ?? new Date()
    )

    // Persist regen updates to DB if changed
    const regenUpdates: Record<string, unknown> = {}
    if (staminaResult.updated) {
      regenUpdates.currentStamina = staminaResult.stamina
      regenUpdates.lastStaminaUpdate = staminaResult.since
    }
    if (hpResult.updated) {
      regenUpdates.currentHp = hpResult.hp
      regenUpdates.lastHpUpdate = new Date()
    }
    if (Object.keys(regenUpdates).length > 0) {
      await prisma.character.update({
        where: { id: characterId },
        data: regenUpdates,
      })
    }

    // Format quests with metadata
    const formattedQuests = quests.map((q) => {
      const meta = QUEST_META[q.questType]
      return {
        id: q.id,
        type: q.questType,
        title: meta.title,
        description: meta.description(q.target),
        icon: meta.icon,
        target: q.target,
        progress: q.progress,
        completed: q.progress >= q.target,
        reward_claimed: q.completed,
        reward_gold: q.rewardGold,
        reward_xp: q.rewardXp,
        reward_gems: q.rewardGems,
      }
    })

    // Daily login status: the account's, not the hero's
    const dailyLoginStatus = { ...dailyLogin, canClaim: canClaimDailyLogin(dailyLogin.lastClaimDate) }

    // Achievement summary (counts only — full list fetched on demand)
    const achievementsSummary = {
      total: achievementsTotal,
      completed: achievementsCompleted,
      claimable: achievementsClaimable,
    }

    // Game balance constants the client needs for local calculations
    const [
      staminaConfig,
      hpRegenConfig,
      prestigeConfig,
      goldRewardsConfig,
      xpRewardsConfig,
      combatConfig,
      upgradeChancesConfig,
      dailyLoginRewardsConfig,
      eloConfig,
      pvpRanksConfig,
      pvpLadderContract,
      battlePassConfig,
      gemCostsConfig,
      firstWinBonusConfig,
      featureFlags,
      ,
    ] = await Promise.all([
      getStaminaConfig(),
      getHpRegenConfig(),
      getPrestigeConfig(),
      getGoldRewardsConfig(),
      getXpRewardsConfig(),
      getCombatConfig(),
      getUpgradeChancesConfig(),
      getDailyLoginRewardsConfig(),
      getEloConfig(),
      getPvpRanksConfig(),
      getPvpLadderContract(),
      getBattlePassConfig(),
      getGemCostsConfig(),
      getFirstWinBonusConfig(),
      resolveAllFlags(user.id, { id: character.id, level: character.level, class: character.class }),
      // Portrait frames earned before they shipped (or on a path without a
      // grant hook) are recorded here. Best-effort: never fails the hub load.
      getPvpLadderRanges()
        .then((ranges) => syncEarnedFrames(prisma, user.id, ranges))
        .catch((err: unknown) => console.error('portrait frame sync error:', err)),
      // And the halls, the same way.
      syncEarnedHalls(prisma, user.id).catch((err: unknown) => console.error('hero hall sync error:', err)),
    ])

    // The gift for binding, or the wall. Best-effort: never fails the hub load.
    const guestBind = await guestBindFor(userRecord, now).catch((err: unknown) => {
      console.error('guest bind offer error:', err)
      return null
    })

    const upgradeStatBonus = await getUpgradeStatBonus()
    // Prices the client shows on the upgrade / repair buttons. It used to
    // compute its own (lower) numbers; these are the ones the routes charge.
    const [upgradeCosts, upgradeProtectionGems, upgradeDowngradeFrom, staminaPotions, upgradeMoveShare] = await Promise.all([
      Promise.all(upgradeChancesConfig.map((_: number, level: number) => getUpgradeCost(level))),
      getUpgradeProtectionCost(),
      getUpgradeDowngradeThreshold(),
      getStaminaPotionDRConfig(),
      getUpgradeMoveShare(),
    ])

    const config = {
      staminaMax: staminaConfig.MAX,
      staminaRegenMinutes: staminaConfig.REGEN_INTERVAL_MINUTES,
      hpRegenPercent: hpRegenConfig.REGEN_RATE,
      hpRegenMinutes: hpRegenConfig.REGEN_INTERVAL_MINUTES,
      pvpStaminaCost: staminaConfig.PVP_COST,
      // Premium accounts get PREMIUM_FREE_PVP_PER_DAY; the client reads this
      // for the "x of y free" counter and its stamina gate, so it has to be
      // the account's real allowance, not the base constant.
      freePvpPerDay: freePvpPerDay(userRecord, staminaConfig.FREE_PVP_PER_DAY),
      upgradeChances: upgradeChancesConfig,
      upgradeStatBonusPerLevel: upgradeStatBonus,
      // upgradeCosts[n] = gold to attempt +n → +n+1 (/shop/upgrade).
      upgradeCosts,
      // Protection only matters from this level up (failure there loses a level).
      upgradeProtectionGems,
      upgradeDowngradeFrom,
      // Moving levels to another item costs this share of their upgradeCosts
      // (/shop/upgrade/move).
      upgradeMoveShare,
      repairGoldPerPoint: REPAIR_GOLD_PER_POINT,
      repairRarityMultipliers: REPAIR_RARITY_MULTIPLIERS,
      maxLevel: prestigeConfig.MAX_LEVEL,
      statPointsPerLevel: prestigeConfig.STAT_POINTS_PER_LEVEL,
      staminaPotionsPerDay: staminaPotions.DAILY_CAP,
      pvpWinGold: goldRewardsConfig.PVP_WIN_BASE,
      pvpLossGold: goldRewardsConfig.PVP_LOSS_BASE,
      pvpWinXp: xpRewardsConfig.PVP_WIN_XP,
      pvpLossXp: xpRewardsConfig.PVP_LOSS_XP,
      // What the first win of the day multiplies gold and XP by. The arena's
      // victory card shows it on a seal and strikes out what an ordinary win
      // would have paid, so it has to be the live figure, not a client constant.
      firstWinGoldMult: firstWinBonusConfig.GOLD_MULT,
      firstWinXpMult: firstWinBonusConfig.XP_MULT,
      // What a run of wins adds to a win's gold, by its length: the numbers
      // `streakGoldMultiplier` pays by. The app says what the next win brings.
      winStreakBonuses: WIN_STREAK_BONUSES,
      critMultiplier: combatConfig.CRIT_MULTIPLIER,
      maxCritChance: combatConfig.MAX_CRIT_CHANCE,
      maxDodgeChance: combatConfig.MAX_DODGE_CHANCE,
      dailyLoginRewards: dailyLoginRewardsConfig,
      eloCalibrationGames: eloConfig.CALIBRATION_GAMES,
      // Bare tier floors. Kept for the admin panel's own round-trip; the client
      // reads `pvpLadder` below, which carries the divisions and labels too.
      pvpRanks: pvpRanksConfig,
      // The full ladder contract — iOS decodes this into `PvPLadder` and stops
      // classifying ratings itself. See backend/src/lib/game/tier.ts.
      pvpLadder: pvpLadderContract,
      battlePass: battlePassConfig,
      gemCosts: {
        goldMineSlotCost: gemCostsConfig.GOLD_MINE_BUY_SLOT,
        goldMineBoost: gemCostsConfig.GOLD_MINE_BOOST,
        staminaRefill: gemCostsConfig.STAMINA_REFILL,
        extraPvpCombat: gemCostsConfig.EXTRA_PVP_COMBAT,
      },
      // Interactive Combat v1 — client reads this to route Fight button to
      // /pvp/match/start instead of classic /pvp/prepare → /pvp/resolve.
      // Flag flip in Vercel env → clients pick up on next /game/init refresh.
      interactiveCombatEnabled: process.env.INTERACTIVE_COMBAT_V1 !== 'false',
    }

    const equipmentWithEffectiveStats = equipment.map((entry) => ({
      ...entry,
      effectiveStats: buildEffectiveItemStats(
        entry.item.baseStats,
        entry.rolledStats,
        entry.upgradeLevel,
        upgradeStatBonus,
      ),
    }))

    return NextResponse.json({
      user: userRecord
        ? {
            ...userRecord,
            premiumUntil: getPremiumExpiresAt(userRecord),
          }
        : null,
      character: {
        ...withFreshDailyPvp(character, now),
        currentStamina: staminaResult.stamina,
        lastStaminaUpdate: staminaResult.since,
        currentHp: hpResult.hp,
        gold: userRecord?.gold ?? 0,
        gems: userRecord?.gems ?? 0,
      },
      // >0 only on the first launch of a UTC day for Monthly Gem Card holders.
      gemCardGemsAwarded,
      equipment: equipmentWithEffectiveStats,
      consumables,
      quests: formattedQuests,
      dailyLogin: dailyLoginStatus,
      achievementsSummary,
      activeEvents,
      config,
      featureFlags,
      guestBind,
      hubLayout: hubLayoutConfig?.value ?? {},
      dungeonMapLayout: dungeonMapLayoutConfig?.value ?? {},
      serverTime: now.toISOString(),
    })
  } catch (error) {
    console.error('game init error:', error)
    // Return a descriptive error so the client can show meaningful feedback
    // while keeping internal details out of the response
    const message = error instanceof Error ? error.message : 'Unknown error'
    const safeMessage = message.includes('prisma') || message.includes('SQL')
      ? 'Database temporarily unavailable'
      : message.length > 120
        ? 'Failed to initialize game data'
        : message
    return NextResponse.json(
      { error: safeMessage },
      { status: 500 }
    )
  }
}
