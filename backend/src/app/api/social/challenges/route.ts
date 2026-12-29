import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { refuseOldFight } from '@/lib/game/old-fights'
import { BOT_TAKES_NO_CHALLENGES, isBotAccount, OWNER_KIND } from '@/lib/game/arena-bots'
import { prisma } from '@/lib/prisma'
import { restHpAfterFight } from '@/lib/game/fight-hp'
import { runCombat, initCombatConfig } from '@/lib/game/combat'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import { getKFactor } from '@/lib/game/elo'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import {
  getStaminaConfig,
  getGoldRewardsConfig,
  getXpRewardsConfig,
} from '@/lib/game/live-config'
import {
  chaGoldBonus,
  levelScaledReward,
} from '@/lib/game/balance'
import { cacheDeletePrefix } from '@/lib/cache'
import { applyLevelUp } from '@/lib/game/progression'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { degradeEquipment } from '@/lib/game/durability'
import { createBattleResultMail, createBattleInviteMail, updateBattleInviteStatus } from '@/lib/game/battle-mail'
import { goldBonusMultiplier, PREMIUM_ENTITLEMENT_USER_SELECT } from '@/lib/game/premium'
// The same ×1.2 the dice-duel path pays (lib/game/pvp-match-kind.ts).
import { CHALLENGE_GOLD_MULTIPLIER } from '@/lib/game/pvp-match-kind'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { sameOwner, selfFarmResponse } from '@/lib/game/pvp-opponent'
import { isBlockedPair } from '@/lib/game/blocks'
import { containsBlockedWords } from '@/lib/moderation'
import { afterResponse } from '@/lib/after-response'
import { walletNote } from '@/lib/wallet-ledger'
import { isOnline } from '@/lib/game/live-presence'
import { liveDuelsOpenForBoth } from '@/lib/game/live-flag'

const MAX_PENDING_CHALLENGES = 5
const CHALLENGE_EXPIRY_HOURS = 24
const MAX_CHALLENGES_PER_DAY = 10

type ChallengeAction = 'send' | 'accept' | 'decline'

type ChallengesBody = {
  character_id?: string
  action?: ChallengeAction
  target_id?: string
  message?: string
  challenge_id?: string
}

type ChallengeActor = {
  id: string
  userId: string
  currentStamina: number
  maxStamina: number
  lastStaminaUpdate: Date | null
  pvpRating: number
  pvpCalibrationGames: number
  freePvpToday: number
  freePvpDate: Date | null
  firstWinToday: boolean
  firstWinDate: Date | null
  highestPvpRank: number
  cha: number
  luk: number
  level: number
  characterName: string
  class: string
  pvpWins: number
  pvpLosses: number
  pvpWinStreak: number
  pvpLossStreak: number
  currentHp: number
  avatar: string | null
}

type ChallengeSendBody = Pick<ChallengesBody, 'target_id' | 'message'>
type ChallengeDecisionBody = Pick<ChallengesBody, 'challenge_id'>

interface LockedChallengeRow {
  id: string
  defenderId: string
  status: string
  expiresAt: Date
}

function isChallengeError(
  error: unknown,
  code: 'CHALLENGE_NOT_FOUND' | 'CHALLENGE_FORBIDDEN' | 'CHALLENGE_NOT_PENDING' | 'CHALLENGE_EXPIRED',
): error is Error {
  return error instanceof Error && error.message === code
}

/**
 * GET /api/social/challenges?character_id=xxx
 * Returns pending + recent challenges for the character.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    const character = await prisma.character.findUnique({
      where: { id: characterId },
      select: { id: true, userId: true },
    })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    const now = new Date()

    // Expire old challenges
    await prisma.challenge.updateMany({
      where: {
        status: 'pending',
        expiresAt: { lt: now },
      },
      data: { status: 'expired' },
    })

    // Get incoming (defender) challenges
    const incoming = await prisma.challenge.findMany({
      where: {
        defenderId: characterId,
        status: 'pending',
      },
      include: {
        challenger: {
          select: {
            id: true,
            characterName: true,
            class: true,
            level: true,
            pvpRating: true,
            avatar: true,
          },
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 20,
    })

    // Get outgoing (challenger) challenges
    const outgoing = await prisma.challenge.findMany({
      where: {
        challengerId: characterId,
        status: { in: ['pending', 'accepted', 'declined'] },
        createdAt: { gte: new Date(now.getTime() - 48 * 60 * 60 * 1000) },
      },
      include: {
        defender: {
          select: {
            id: true,
            characterName: true,
            class: true,
            level: true,
            pvpRating: true,
            avatar: true,
          },
        },
      },
      orderBy: { createdAt: 'desc' },
      take: 20,
    })

    // Get recent completed duels (last 48h)
    const completed = await prisma.challenge.findMany({
      where: {
        OR: [
          { challengerId: characterId },
          { defenderId: characterId },
        ],
        status: 'completed',
        completedAt: { gte: new Date(now.getTime() - 48 * 60 * 60 * 1000) },
      },
      include: {
        challenger: {
          select: {
            id: true,
            characterName: true,
            class: true,
            level: true,
            pvpRating: true,
          },
        },
        defender: {
          select: {
            id: true,
            characterName: true,
            class: true,
            level: true,
            pvpRating: true,
          },
        },
        match: {
          select: {
            winnerId: true,
            goldReward: true,
            xpReward: true,
          },
        },
      },
      orderBy: { completedAt: 'desc' },
      take: 10,
    })

    return NextResponse.json({
      incoming: incoming.map((challenge) => ({
        id: challenge.id,
        challenger: challenge.challenger,
        message: challenge.message,
        goldWager: challenge.goldWager,
        createdAt: challenge.createdAt,
        expiresAt: challenge.expiresAt,
      })),
      outgoing: outgoing.map((challenge) => ({
        id: challenge.id,
        defender: challenge.defender,
        status: challenge.status,
        message: challenge.message,
        goldWager: challenge.goldWager,
        createdAt: challenge.createdAt,
        respondedAt: challenge.respondedAt,
      })),
      completed: completed.map((challenge) => ({
        id: challenge.id,
        challenger: challenge.challenger,
        defender: challenge.defender,
        winnerId: challenge.match?.winnerId,
        goldReward: challenge.match?.goldReward ?? 0,
        xpReward: challenge.match?.xpReward ?? 0,
        completedAt: challenge.completedAt,
      })),
    })
  } catch (error) {
    console.error('get challenges error:', error)
    return NextResponse.json({ error: 'Failed to fetch challenges' }, { status: 500 })
  }
}

/**
 * POST /api/social/challenges
 * Body: { character_id, action, ... }
 * Actions: send, accept, decline
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const body = await req.json() as ChallengesBody
    const { character_id, action } = body

    if (!character_id || !action) {
      return NextResponse.json({ error: 'character_id and action are required' }, { status: 400 })
    }

    const character = await prisma.character.findUnique({
      where: { id: character_id },
      select: {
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
        luk: true,
        level: true,
        characterName: true,
        class: true,
        pvpWins: true,
        pvpLosses: true,
        pvpWinStreak: true,
        pvpLossStreak: true,
        currentHp: true,
        avatar: true,
      },
    })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    switch (action) {
      case 'send':
        return handleSend(character, body)
      case 'accept':
        return handleAccept(character, body)
      case 'decline':
        return handleDecline(character, body)
      default:
        return NextResponse.json({ error: `Unknown action: ${action}` }, { status: 400 })
    }
  } catch (error) {
    console.error('challenge action error:', error)
    return NextResponse.json({ error: 'Failed to process challenge' }, { status: 500 })
  }
}

async function handleSend(character: ChallengeActor, body: ChallengeSendBody) {
  const { target_id, message } = body
  if (!target_id) {
    return NextResponse.json({ error: 'target_id is required' }, { status: 400 })
  }
  if (character.id === target_id) {
    return NextResponse.json({ error: 'Cannot challenge yourself' }, { status: 400 })
  }

  // Check target exists
  const target = await prisma.character.findUnique({
    where: { id: target_id },
    select: {
      id: true, userId: true, characterName: true, class: true,
      level: true, pvpRating: true, avatar: true, lastActiveAt: true, ...OWNER_KIND,
    },
  })
  if (!target) {
    return NextResponse.json({ error: 'Target not found' }, { status: 404 })
  }
  // Before the stamina is touched.
  if (isBotAccount(target.user)) {
    return NextResponse.json({ error: BOT_TAKES_NO_CHALLENGES }, { status: 403 })
  }
  // Challenges pay BOTH sides and multiply the winner's gold, so a duel
  // between two of your own characters is a strictly better self-farm than
  // plain PvP. See lib/game/pvp-opponent.ts.
  if (sameOwner(character, target)) {
    console.warn(`[challenge] self-farm blocked: user ${character.userId}, ${character.id} vs ${target_id}`)
    return selfFarmResponse()
  }
  if (await isBlockedPair(prisma, character, target)) {
    return NextResponse.json({ error: 'This opponent is not available.' }, { status: 403 })
  }
  // The word sent along is read by the other player: the same filter as in messages.
  if (typeof message === 'string' && containsBlockedWords(message)) {
    return NextResponse.json({ error: 'Your message contains words that are not allowed.' }, { status: 400 })
  }

  const now = new Date()
  const todayStart = new Date()
  todayStart.setUTCHours(0, 0, 0, 0)
  const expiresAt = new Date(now.getTime() + CHALLENGE_EXPIRY_HOURS * 60 * 60 * 1000)
  const STAMINA = await getStaminaConfig()
  const staminaCost = STAMINA.PVP_COST

  // Daily limit, duplicate-pending, target inbox cap and stamina are all
  // checked UNDER a row lock on the challenger. Before this, N parallel sends
  // passed every check once and produced N challenges for one stamina charge
  // (AUDIT-2026-10-13 M2). Mirrors the lock used on the accept path.
  const sendResult = await prisma.$transaction(async (tx) => {
    const [locked] = await tx.$queryRawUnsafe<Array<{
      current_stamina: number
      max_stamina: number
      last_stamina_update: Date | null
    }>>(
      `SELECT current_stamina, max_stamina, last_stamina_update
       FROM characters WHERE id = $1 FOR UPDATE`,
      character.id,
    )
    if (!locked) throw new Error('CHARACTER_NOT_FOUND')

    const todaySent = await tx.challenge.count({
      where: { challengerId: character.id, createdAt: { gte: todayStart } },
    })
    if (todaySent >= MAX_CHALLENGES_PER_DAY) throw new Error('DAILY_LIMIT')

    const existingPending = await tx.challenge.findFirst({
      where: { challengerId: character.id, defenderId: target_id, status: 'pending' },
      select: { id: true },
    })
    if (existingPending) throw new Error('DUPLICATE_PENDING')

    const targetPending = await tx.challenge.count({
      where: { defenderId: target_id, status: 'pending' },
    })
    if (targetPending >= MAX_PENDING_CHALLENGES * 4) throw new Error('TARGET_BUSY')

    const staminaResult = await calculateCurrentStamina(
      locked.current_stamina,
      locked.max_stamina,
      locked.last_stamina_update ?? now,
    )
    if (staminaResult.stamina < staminaCost) throw new Error('NO_STAMINA')

    const challenge = await tx.challenge.create({
      data: {
        challengerId: character.id,
        defenderId: target_id,
        message: message?.slice(0, 100) || null,
        expiresAt,
      },
    })
    await tx.character.update({
      where: { id: character.id },
      data: {
        currentStamina: staminaResult.stamina - staminaCost,
        lastStaminaUpdate: staminaResult.since,
      },
    })
    return challenge
  }).catch((err: unknown) => {
    const code = err instanceof Error ? err.message : ''
    switch (code) {
      case 'DAILY_LIMIT':
        return NextResponse.json({ error: 'Daily challenge limit reached (10)' }, { status: 429 })
      case 'DUPLICATE_PENDING':
        return NextResponse.json({ error: 'Challenge already pending to this player' }, { status: 409 })
      case 'TARGET_BUSY':
        return NextResponse.json({ error: 'Target has too many pending challenges' }, { status: 429 })
      case 'NO_STAMINA':
        return NextResponse.json({ error: 'Not enough stamina' }, { status: 400 })
      case 'CHARACTER_NOT_FOUND':
        return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      default:
        throw err
    }
  })
  if (sendResult instanceof NextResponse) return sendResult
  const challenge = sendResult

  // After the response: create battle invite mail in defender's inbox
  afterResponse('battle invite mail', () => createBattleInviteMail(prisma, {
    challengeId: challenge.id,
    challengerId: character.id,
    challengerName: character.characterName,
    challengerClass: character.class,
    challengerLevel: character.level,
    challengerRating: character.pvpRating,
    challengerAvatar: character.avatar ?? null,
    defenderId: target_id,
    message: challenge.message,
    goldWager: 0,
    expiresAt,
  }))

  return NextResponse.json({
    challenge: {
      id: challenge.id,
      defenderId: target_id,
      defenderName: target.characterName,
      status: 'pending',
      message: challenge.message,
      expiresAt: challenge.expiresAt,
      // In the game right now: the challenge rings on their screen, and the duel
      // can be fought live if they take it up at once (lib/game/live-duel.ts).
      // False while live duels are shut for either of them (live-flag.ts): the
      // app then does not wait for an answer.
      defenderOnline: isOnline(target.lastActiveAt, now.getTime())
        && (await liveDuelsOpenForBoth(character.userId, target.userId)),
    },
  })
}

async function handleAccept(character: ChallengeActor, body: ChallengeDecisionBody) {
  // A challenge is accepted by opening its duel: /pvp/match/start { challenge_id }.
  const old = refuseOldFight()
  if (old) return old

  const { challenge_id } = body
  if (!challenge_id) {
    return NextResponse.json({ error: 'challenge_id is required' }, { status: 400 })
  }

  const challenge = await prisma.challenge.findUnique({
    where: { id: challenge_id },
    include: {
      challenger: {
        select: { characterName: true, avatar: true, class: true },
      },
    },
  })
  if (!challenge) return NextResponse.json({ error: 'Challenge not found' }, { status: 404 })
  if (challenge.defenderId !== character.id) {
    return NextResponse.json({ error: 'This challenge is not for you' }, { status: 403 })
  }
  if (challenge.status !== 'pending') {
    return NextResponse.json({ error: `Challenge is ${challenge.status}, not pending` }, { status: 400 })
  }
  if (challenge.expiresAt < new Date()) {
    await prisma.challenge.update({ where: { id: challenge_id }, data: { status: 'expired' } })
    return NextResponse.json({ error: 'Challenge has expired' }, { status: 410 })
  }

  // Also guard on accept: challenges created before the send-side guard shipped
  // are still sitting in the table as `pending` and would still pay out twice.
  const challengerOwner = await prisma.character.findUnique({
    where: { id: challenge.challengerId },
    select: { userId: true },
  })
  if (challengerOwner && sameOwner(character, challengerOwner)) {
    await prisma.challenge.update({ where: { id: challenge_id }, data: { status: 'declined' } })
    console.warn(`[challenge] self-farm blocked on accept: user ${character.userId}, challenge ${challenge_id}`)
    return selfFarmResponse()
  }

  // --- Run the fight (reuse combat engine) ---
  const [GOLD_REWARDS, XP_REWARDS] = await Promise.all([
    getGoldRewardsConfig(),
    getXpRewardsConfig(),
  ])

  await initCombatConfig()

  // Load full combat data for both + origin for display
  const [attackerData, defenderData, challengerDisplay, defenderDisplay] = await Promise.all([
    loadCombatCharacter(challenge.challengerId),
    loadCombatCharacter(character.id),
    prisma.character.findUnique({
      where: { id: challenge.challengerId },
      select: { origin: true },
    }),
    prisma.character.findUnique({
      where: { id: character.id },
      select: { origin: true },
    }),
  ])

  if (!attackerData || !defenderData) {
    return NextResponse.json({ error: 'Failed to load combat data' }, { status: 500 })
  }

  // Run combat — challenger is player1, defender is player2
  const combatResult = await runCombat(attackerData, defenderData)

  // Determine winner/loser
  const challengerWon = combatResult.winnerId === challenge.challengerId
  const winnerId = combatResult.winnerId
  const loserId = challengerWon ? character.id : challenge.challengerId

  // Load winner/loser for rewards
  const [winner, loser] = await Promise.all([
    prisma.character.findUnique({
      where: { id: winnerId },
      select: {
        id: true, userId: true, level: true, cha: true, luk: true,
        pvpWins: true, pvpLosses: true, pvpWinStreak: true, pvpLossStreak: true,
        pvpRating: true, pvpCalibrationGames: true, highestPvpRank: true,
        firstWinToday: true, firstWinDate: true,
        currentHp: true, maxHp: true,
        // Premium entitlement (Forever or active subscription) for gold bonus
        user: { select: PREMIUM_ENTITLEMENT_USER_SELECT },
      },
    }),
    prisma.character.findUnique({
      where: { id: loserId },
      select: {
        id: true, userId: true, level: true, cha: true,
        pvpWins: true, pvpLosses: true, pvpWinStreak: true, pvpLossStreak: true,
        pvpRating: true, pvpCalibrationGames: true, highestPvpRank: true,
        currentHp: true, maxHp: true,
        // Premium entitlement (Forever or active subscription) for gold bonus
        user: { select: PREMIUM_ENTITLEMENT_USER_SELECT },
      },
    }),
  ])

  if (!winner || !loser) {
    return NextResponse.json({ error: 'Winner/loser not found' }, { status: 500 })
  }

  // ELO calculation
  const winnerK = await getKFactor(winner.pvpCalibrationGames)
  const loserK = await getKFactor(loser.pvpCalibrationGames)
  const expectedWin = 1 / (1 + Math.pow(10, (loser.pvpRating - winner.pvpRating) / 400))
  const expectedLose = 1 - expectedWin
  const newWinnerRating = Math.max(0, Math.round(winner.pvpRating + winnerK * (1 - expectedWin)))
  const newLoserRating = Math.max(0, Math.round(loser.pvpRating + loserK * (0 - expectedLose)))

  // Gold/XP rewards (with duel multiplier)
  const winnerGoldBase = levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, winner.level)
  const loserGoldBase = levelScaledReward(GOLD_REWARDS.PVP_LOSS_BASE, loser.level)
  // W3.D5 — Premium Forever +10% gold applied LAST (after CHA + challenge mult)
  const winnerGold = Math.floor(
    chaGoldBonus(Math.round(winnerGoldBase * CHALLENGE_GOLD_MULTIPLIER), winner.cha)
      * goldBonusMultiplier(winner.user),
  )
  const loserGold = Math.floor(
    chaGoldBonus(loserGoldBase, loser.cha) * goldBonusMultiplier(loser.user),
  )
  const winnerXp = levelScaledReward(XP_REWARDS.PVP_WIN_XP, winner.level)
  const loserXp = levelScaledReward(XP_REWARDS.PVP_LOSS_XP, loser.level)

  // Persist HP
  const winnerFinalHp = Math.max(combatResult.finalHp[winnerId] ?? 0, 0)
  const loserFinalHp = Math.max(combatResult.finalHp[loserId] ?? 0, 0)
  const resolvedAt = new Date()

  // Create PvpMatch + update characters + complete challenge — all in one locked transaction.
  let pvpMatch
  try {
    pvpMatch = await prisma.$transaction(async (tx) => {
      const [lockedChallenge] = await tx.$queryRawUnsafe<LockedChallengeRow[]>(
        `SELECT id, defender_id AS "defenderId", status, expires_at AS "expiresAt"
         FROM challenges
         WHERE id = $1
         FOR UPDATE`,
        challenge_id,
      )

      if (!lockedChallenge) throw new Error('CHALLENGE_NOT_FOUND')
      if (lockedChallenge.defenderId !== character.id) throw new Error('CHALLENGE_FORBIDDEN')
      if (lockedChallenge.status !== 'pending') throw new Error('CHALLENGE_NOT_PENDING')
      if (lockedChallenge.expiresAt < resolvedAt) throw new Error('CHALLENGE_EXPIRED')

      const pvpMatch = await tx.pvpMatch.create({
        data: {
          player1Id: challenge.challengerId,
          player2Id: character.id,
          player1RatingBefore: challengerWon ? winner.pvpRating : loser.pvpRating,
          player1RatingAfter: challengerWon ? newWinnerRating : newLoserRating,
          player2RatingBefore: challengerWon ? loser.pvpRating : winner.pvpRating,
          player2RatingAfter: challengerWon ? newLoserRating : newWinnerRating,
          winnerId,
          loserId,
          combatLog: JSON.parse(JSON.stringify(combatResult.turns)),
          matchDuration: 0,
          turnsTaken: combatResult.totalTurns,
          goldReward: winnerGold,
          xpReward: winnerXp,
          matchType: 'challenge',
          isRevenge: false,
        },
      })

      await tx.character.update({
        where: { id: winnerId },
        data: {
          pvpRating: newWinnerRating,
          pvpWins: { increment: 1 },
          pvpWinStreak: { increment: 1 },
          pvpLossStreak: 0,
          pvpCalibrationGames: { increment: 1 },
          highestPvpRank: Math.max(winner.highestPvpRank, newWinnerRating),
          currentHp: restHpAfterFight(winnerFinalHp, winner.maxHp),
          currentXp: { increment: winnerXp },
          lastHpUpdate: resolvedAt,
        },
      })

      await tx.character.update({
        where: { id: loserId },
        data: {
          pvpRating: newLoserRating,
          pvpLosses: { increment: 1 },
          pvpLossStreak: { increment: 1 },
          pvpWinStreak: 0,
          pvpCalibrationGames: { increment: 1 },
          currentHp: restHpAfterFight(loserFinalHp, loser.maxHp),
          currentXp: { increment: loserXp },
          lastHpUpdate: resolvedAt,
        },
      })

      await tx.user.update({
        where: { id: winner.userId },
        data: { gold: { increment: winnerGold }, ...walletNote('fight_challenge', winner.id) },
      })
      await tx.user.update({
        where: { id: loser.userId },
        data: { gold: { increment: loserGold }, ...walletNote('fight_challenge', loser.id) },
      })

      await tx.challenge.update({
        where: { id: challenge_id },
        data: {
          status: 'completed',
          respondedAt: resolvedAt,
          completedAt: resolvedAt,
          matchId: pvpMatch.id,
        },
      })

      return pvpMatch
    })
  } catch (error) {
    if (isChallengeError(error, 'CHALLENGE_NOT_FOUND')) {
      return NextResponse.json({ error: 'Challenge not found' }, { status: 404 })
    }
    if (isChallengeError(error, 'CHALLENGE_FORBIDDEN')) {
      return NextResponse.json({ error: 'This challenge is not for you' }, { status: 403 })
    }
    if (isChallengeError(error, 'CHALLENGE_NOT_PENDING')) {
      return NextResponse.json({ error: 'Challenge is no longer pending' }, { status: 409 })
    }
    if (isChallengeError(error, 'CHALLENGE_EXPIRED')) {
      return NextResponse.json({ error: 'Challenge has expired' }, { status: 410 })
    }
    throw error
  }

  // Post-combat side effects, after the response. A floating promise here was
  // frozen with the function, so a duel could lose its level-ups, quest
  // progress, durability and result mail. allSettled: one failure is logged
  // and doesn't stop the others.
  afterResponse('duel side effects', async () => {
    const settled = await Promise.allSettled([
      applyLevelUp(prisma, winnerId),
      applyLevelUp(prisma, loserId),
      updateDailyQuestProgress(prisma, winnerId, 'pvp_wins'),
      // W3.D5 — Weekly BP challenges (challenge/duel wins count as pvp_wins)
      updateWeeklyChallengeProgress(prisma, winnerId, 'pvp_wins'),
      degradeEquipment(prisma, winnerId),
      degradeEquipment(prisma, loserId),
      cacheDeletePrefix(`leaderboard:`),
      updateBattleInviteStatus(prisma, challenge_id, 'accepted'),
      createBattleResultMail(prisma, {
        winnerId,
        loserId,
        winnerName: challengerWon ? challenge.challenger.characterName : character.characterName,
        loserName: challengerWon ? character.characterName : challenge.challenger.characterName,
        winnerAvatar: challengerWon ? (challenge.challenger.avatar ?? null) : (character.avatar ?? null),
        loserAvatar: challengerWon ? (character.avatar ?? null) : (challenge.challenger.avatar ?? null),
        winnerClass: challengerWon ? challenge.challenger.class : character.class,
        loserClass: challengerWon ? character.class : challenge.challenger.class,
        fightType: 'challenge',
        matchId: pvpMatch.id,
        totalTurns: combatResult.totalTurns,
        winnerRatingBefore: winner.pvpRating,
        winnerRatingAfter: newWinnerRating,
        winnerGold,
        winnerXp,
        loserRatingBefore: loser.pvpRating,
        loserRatingAfter: newLoserRating,
        loserGold,
        loserXp,
      }),
    ])
    for (const r of settled) {
      if (r.status === 'rejected') console.error(`duel side effect (match ${pvpMatch.id}):`, r.reason)
    }
  })

  // Build response with combat data for the accepter (defender)
  const defenderWon = !challengerWon
  return NextResponse.json({
    result: {
      matchId: pvpMatch.id,
      challengeId: challenge_id,
      won: defenderWon,
      winnerId,
      loserId,
      combatLog: combatResult.turns,
      totalTurns: combatResult.totalTurns,
      ratingBefore: defenderWon ? winner.pvpRating : loser.pvpRating,
      ratingAfter: defenderWon ? newWinnerRating : newLoserRating,
      ratingChange: defenderWon
        ? newWinnerRating - winner.pvpRating
        : newLoserRating - loser.pvpRating,
      goldReward: defenderWon ? winnerGold : loserGold,
      xpReward: defenderWon ? winnerXp : loserXp,
      challengerName: challenge.challenger.characterName,
      defenderName: character.characterName,
      // Fighter display data for combat playback on client
      challenger: {
        id: attackerData.id,
        characterName: attackerData.name,
        class: attackerData.class,
        origin: challengerDisplay?.origin ?? 'human',
        level: attackerData.level,
        maxHp: attackerData.maxHp,
        avatar: attackerData.avatar ?? null,
      },
      defender: {
        id: defenderData.id,
        characterName: defenderData.name,
        class: defenderData.class,
        origin: defenderDisplay?.origin ?? 'human',
        level: defenderData.level,
        maxHp: defenderData.maxHp,
        avatar: defenderData.avatar ?? null,
      },
    },
  })
}

async function handleDecline(character: ChallengeActor, body: ChallengeDecisionBody) {
  const { challenge_id } = body
  if (!challenge_id) {
    return NextResponse.json({ error: 'challenge_id is required' }, { status: 400 })
  }

  const challenge = await prisma.challenge.findUnique({
    where: { id: challenge_id },
  })
  if (!challenge) return NextResponse.json({ error: 'Challenge not found' }, { status: 404 })
  if (challenge.defenderId !== character.id) {
    return NextResponse.json({ error: 'This challenge is not for you' }, { status: 403 })
  }
  if (challenge.status !== 'pending') {
    return NextResponse.json({ error: `Challenge is ${challenge.status}, not pending` }, { status: 400 })
  }

  await prisma.challenge.update({
    where: { id: challenge_id },
    data: {
      status: 'declined',
      respondedAt: new Date(),
    },
  })

  // After the response: update invite mail status
  afterResponse('invite status', () => updateBattleInviteStatus(prisma, challenge_id, 'declined'))

  return NextResponse.json({ success: true })
}
