import { KNOT, loadFaceDoor, slayKnot } from '@/lib/game/face-door'
import { isFirstWinOfDay, rollBeastDrop } from '@/lib/game/world-beasts'
import { NextRequest, NextResponse } from 'next/server'
import { grantDungeonClearFrame, grantRankFrames } from '@/lib/game/portrait-frames'
import { HIDES_CHANCE, foughtUnderBloodMoon, grantDungeonClearHall, grantFeatHall, type WonHall } from '@/lib/game/hero-halls'
import { rollBossNest } from '@/lib/game/dice-nests'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { defenseIsPaid } from '@/lib/game/defender-reward'
import { freeRematchSpentToday, isCloseLoss, isRematchKind } from '@/lib/game/free-rematch'
import { restHpAfterFight } from '@/lib/game/fight-hp'
import { rateLimit } from '@/lib/rate-limit'
import { getKFactor } from '@/lib/game/elo'
import { ratingMoves } from '@/lib/game/rated-fights'
import { rollAndPersistLoot, type LootResponseItem } from '@/lib/game/loot'
import { rollBossTrophy } from '@/lib/game/dungeon-loot'
import { rollFinger, type Slain } from '@/lib/game/skargath/fingers'
import { SLAIN_SELECT, bossXpShare, isFreeLap, nextAlive, recordBossWin, withSlain } from '@/lib/game/dungeon-laps'
import { CRYSTAL_FLOORS, chestHasGear, openChest, splitGold } from '@/lib/game/dungeon-room'
import { claimAccountOnce, crystalMark } from '@/lib/game/account-once'
import {
  getGoldRewardsConfig,
  getXpRewardsConfig,
  getFirstWinBonusConfig,
  getBattlePassConfig,
  getTrainingXpDRConfig,
  getDungeonPayConfig,
  getDungeonLapsConfig,
  getEloConfig,
  getPvpLadderRanges,
} from '@/lib/game/live-config'
import {
  chaGoldBonus,
  streakGoldMultiplier,
  levelScaledReward,
} from '@/lib/game/balance'
import { cacheDeletePrefix } from '@/lib/cache'
import { afterResponse } from '@/lib/after-response'
import { applyLevelUp } from '@/lib/game/progression'
import { track as trackAnalytics } from '@/lib/analytics'
import { fightEndFigures } from '@/lib/game/dice-record'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { tutorialQuestForWin, updateTutorialQuestProgress } from '@/lib/game/tutorial'
import { awardBattlePassXp } from '@/lib/game/battle-pass'
import { degradeEquipment } from '@/lib/game/durability'
import { updateMultipleAchievements } from '@/lib/game/achievements'
import { getActiveEventMultipliers, applyEventGoldMultiplier, applyEventXpMultiplier } from '@/lib/game/events'
import { incrementGuildChallenge } from '@/lib/game/guild-challenge'
import { goldBonusMultiplier, xpBonusMultiplier, PREMIUM_ENTITLEMENT_USER_SELECT } from '@/lib/game/premium'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { generateDungeonFloorFromDB, getDungeonBossCount, type Enemy } from '@/lib/game/dungeon'
import { beastPay, bossPay } from '@/lib/game/dungeon-pay'
import { currentDailyValue } from '@/lib/game/daily-counter'
import { lockDungeonRunForUpdate } from '@/lib/game/dungeon-run-lock'
import { Prisma } from '@prisma/client'
import { sameOwner, selfFarmResponse } from '@/lib/game/pvp-opponent'
import { isZone, parseZoneProfile, updateZoneProfile, type ProfileRoundRecord } from '@/lib/game/zone-policy'
import { challengeIsPaid, challengePay, pvpMatchKind, revengeWinGold } from '@/lib/game/pvp-match-kind'
import { isBotAccount } from '@/lib/game/arena-bots'
import { createBattleResultMail } from '@/lib/game/battle-mail'
import { findDuelGo, isOutlineMatch, outlineOf } from '@/lib/game/deed-duel'
import { settleDeedGo, type DeedSettlement } from '@/lib/game/deed-settle'
import { DEED_FLAG, parseDeedGo, worldDeed } from '@/lib/game/world-deeds'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { invalidatePassiveCache, invalidateSkillCache } from '@/lib/game/combat-loader'
import { walletNote, type WalletReason } from '@/lib/wallet-ledger'

interface DungeonRunFightState {
  enemies: Enemy[]
  isBoss: boolean
  floorsCleared: number
  totalGoldEarned: number
  totalXpEarned: number
}

function roomView(
  win: { isFirst: boolean; lap: number },
  gold: number,
  trophy: LootResponseItem | null,
  chest: LootResponseItem[],
  chestGold: number,
  crystals: number,
) {
  const parts = splitGold(gold, win.isFirst)
  return {
    lap: win.lap,
    grave: { gold: parts.grave, items: trophy ? [trophy] : [] },
    chest: { gold: chestGold, items: chest },
    sack: parts.sack > 0 ? { gold: parts.sack } : null,
    gems: crystals,
  }
}

/**
 * POST /api/pvp/match/complete — Interactive Combat v1 (FEATURE-FLAGGED)
 *
 * Finalizes an in_progress pvp_matches row: reads interactive_choices, computes
 * ELO, awards gold/xp/loot/achievements.
 *
 * Idempotent: second call returns 409 (status !== 'in_progress').
 *
 * Body: { match_id }
 * Returns: CombatData for the app's result screen. 404 only while dice combat is off (see /pvp/match/start).
 */

interface StoredRound {
  idx: number
  player_atk: string; player_def: string
  opp_atk: string;    opp_def: string
  player_strike: {
    attackerId: string; defenderId: string; damage: number; isCrit: boolean
    isDodge?: boolean; skillUsed?: string; skillKey?: string
    targetZone?: string; defendZone?: string; healAmount?: number; damageType?: string
    /** Combat v2 */
    outcome?: string; counterDamage?: number
  }
  opp_strike: StoredRound['player_strike'] | null
  attacker_hp_after: number
  defender_hp_after: number
}

/** The rounds as turns, in the shape iOS CombatData reads. */
function buildCombatLog(choices: StoredRound[]): Array<Record<string, unknown>> {
  const combat_log: Array<Record<string, unknown>> = []
  for (const r of choices) {
    const p = r.player_strike
    combat_log.push({
      attacker_id: p.attackerId,
      action: p.isDodge ? 'dodge' : (p.skillUsed ? 'skill' : 'attack'),
      damage: p.damage, is_crit: p.isCrit, is_miss: false,
      is_dodge: !!p.isDodge, target_zone: p.targetZone ?? null,
      defend_zone: p.defendZone ?? null, status_applied: null,
      heal: p.healAmount ?? null, skill_used: p.skillUsed ?? null,
      skill_key: p.skillKey ?? null, damage_type: p.damageType ?? null,
    })
    if (r.opp_strike) {
      const o = r.opp_strike
      combat_log.push({
        attacker_id: o.attackerId,
        action: o.isDodge ? 'dodge' : (o.skillUsed ? 'skill' : 'attack'),
        damage: o.damage, is_crit: o.isCrit, is_miss: false,
        is_dodge: !!o.isDodge, target_zone: o.targetZone ?? null,
        defend_zone: o.defendZone ?? null, status_applied: null,
        heal: o.healAmount ?? null, skill_used: o.skillUsed ?? null,
        skill_key: o.skillKey ?? null, damage_type: o.damageType ?? null,
      })
    }
  }
  return combat_log
}

function isNewUtcDay(date: Date | null): boolean {
  if (!date) return true
  const today = new Date()
  today.setUTCHours(0, 0, 0, 0)
  const d = new Date(date)
  d.setUTCHours(0, 0, 0, 0)
  return d.getTime() < today.getTime()
}

export async function POST(req: NextRequest) {
  if (process.env.INTERACTIVE_COMBAT_V1 === 'false') {
    return NextResponse.json({ error: 'Not Found' }, { status: 404 })
  }

  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`pvp-match-complete:${user.id}`, 10, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  const body = await req.json().catch(() => null)
  const match_id = body?.match_id
  if (typeof match_id !== 'string') {
    return NextResponse.json({ error: 'match_id required' }, { status: 400 })
  }

  for (let tries = 0; tries < 3; tries++) {
    const settled = await settleMatch(user, match_id)
    if (!settled) continue
    // Not his match: unless it is a live duel and he sat in its far seat.
    if (settled.status === 403) {
      const owner = await liveDuelOwner(user.id, match_id)
      if (owner) return settleForGuest(owner, match_id)
    }
    return settled
  }
  return NextResponse.json({ error: 'Another fight is being settled. Try again.' }, { status: 409 })
}

/** The owner of a live duel (lib/game/live-duel.ts) whose far seat is this user's; null otherwise. */
async function liveDuelOwner(userId: string, matchId: string): Promise<{ id: string } | null> {
  const match = await prisma.pvpMatch.findUnique({
    where: { id: matchId },
    select: {
      interactiveActives: true,
      player1: { select: { userId: true } },
      player2: { select: { userId: true } },
    },
  })
  const live = (match?.interactiveActives as unknown as { dice?: { live?: unknown } } | null)?.dice?.live
  return match && live && match.player2?.userId === userId ? { id: match.player1.userId } : null
}

/**
 * A live duel is over for both fighters at once, and either may be the one whose
 * app is still there. The far seat settles it in the owner's name, by the same
 * rules and for the same pay, and reads his own side at /pvp/live/result.
 */
async function settleForGuest(owner: { id: string }, matchId: string): Promise<NextResponse> {
  for (let tries = 0; tries < 3; tries++) {
    const settled = await settleMatch(owner, matchId)
    if (!settled) continue
    // The owner's own result is not the guest's to read.
    if (settled.ok) return NextResponse.json({ settled: true })
    return settled
  }
  return NextResponse.json({ error: 'Another fight is being settled. Try again.' }, { status: 409 })
}

/**
 * Settles a finished match. The pay is counted before the heroes are locked, so
 * the day's limits it leans on (the first win, the paid defenses and challenges)
 * are looked at again under the lock. Null: another fight took one of them in
 * between, nothing has been written, and the pay has to be counted anew.
 */
async function settleMatch(user: { id: string }, match_id: string): Promise<NextResponse | null> {
  try {
    const [GOLD_REWARDS, XP_REWARDS, FIRST_WIN_BONUS, BATTLE_PASS] = await Promise.all([
      getGoldRewardsConfig(), getXpRewardsConfig(),
      getFirstWinBonusConfig(), getBattlePassConfig(),
    ])

    const match = await prisma.pvpMatch.findUnique({ where: { id: match_id } })
    if (!match) return NextResponse.json({ error: 'Match not found' }, { status: 409 })
    if (match.status !== 'in_progress') {
      return NextResponse.json({ error: 'Match is not in progress' }, { status: 409 })
    }

    // Dice combat: the duel must actually be over — finalizing mid-match
    // would let a losing player cash out on HP share.
    const diceState = (match.interactiveActives as unknown as { dice?: { finished?: boolean } } | null)?.dice
    if (diceState && diceState.finished !== true) {
      return NextResponse.json({ error: 'Match is still being fought' }, { status: 409 })
    }

    const opponentType = match.opponentType ?? 'pvp'
    // Rush rooms are settled by /dungeon-rush/fight (rewards, HP%, next room).
    if (opponentType === 'dungeon_rush') {
      return NextResponse.json({ error: 'Rush fights finish via /api/dungeon-rush/fight', code: 'RUSH_MATCH' }, { status: 409 })
    }
    // Descent fights go back into the run (/dungeon-rush/v2/act settle_fight).
    if (opponentType === 'descent') {
      return NextResponse.json({ error: 'Descent fights finish via /api/dungeon-rush/v2/act', code: 'DESCENT_MATCH' }, { status: 409 })
    }
    const isBot = opponentType === 'bot'
    const isDungeonBoss = opponentType === 'dungeon_boss'
    const isBeast = opponentType === 'world_beast'
    // The Knot, on the quest for the door with a face (lib/game/face-door.ts).
    const isQuestBoss = opponentType === 'quest_boss'
    // Fights against a monster: no rating, no arena record.
    const isPve = isDungeonBoss || isBeast || isQuestBoss
    const isPvp = opponentType === 'pvp'
    // Arena revenge and guild-hall challenges are player duels with their own
    // pay (lib/game/pvp-match-kind.ts); /match/start stored the kind.
    const matchKind = isPvp ? pvpMatchKind(match.matchType, match.isRevenge) : 'ranked'
    const isRevengeMatch = matchKind === 'revenge'
    const isChallengeMatch = matchKind === 'challenge'
    const isFriendlyMatch = matchKind === 'friendly'
    // The fight of a place beyond the wall (lib/game/deed-duel.ts).
    const isDeedMatch = matchKind === 'deed'
    // Against the hero's own copy, who has no row of his own.
    const isOutline = isDeedMatch && isOutlineMatch(match.opponentSnapshot)

    if (isPvp && !match.player2Id && !isOutline) {
      return NextResponse.json(
        { error: 'Player-vs-player opponent missing' },
        { status: 409 },
      )
    }

    // Bot opponents travel via opponentSnapshot (no DB row). PvP opponents
    // are loaded from the characters table and receive side-effects (gold,
    // ELO, loss streak, revenge queue entry).
    interface BotSnapshot {
      kind: 'bot' | 'dungeon_boss' | 'world_beast' | 'quest_boss'
      id: string
      character_name: string
      class: string
      level: number
      avatar: string | null
      max_hp: number
    }
    const botSnapshot = isBot || isPve
      ? (match.opponentSnapshot as unknown as BotSnapshot | null)
      : null
    if ((isBot || isPve) && !botSnapshot) {
      return NextResponse.json(
        { error: 'Opponent snapshot missing on non-PvP match' },
        { status: 500 },
      )
    }

    const select = {
      id: true, userId: true, characterName: true, class: true, origin: true,
      avatar: true, level: true, maxHp: true, currentHp: true, lastHpUpdate: true,
      luk: true, cha: true, pvpRating: true, pvpCalibrationGames: true,
      pvpWins: true, pvpLosses: true, pvpWinStreak: true, pvpLossStreak: true,
      freePvpToday: true, freePvpDate: true, firstWinToday: true, firstWinDate: true,
      highestPvpRank: true,
      dungeonClearsToday: true, dungeonClearsDate: true,
      zoneProfile: true,
      user: { select: { ...PREMIUM_ENTITLEMENT_USER_SELECT, authProvider: true } },
    } as const
    // Both fighters in one round trip; the checks below keep their order.
    const [attacker, found] = await Promise.all([
      prisma.character.findUnique({ where: { id: match.player1Id }, select }),
      isPvp && match.player2Id
        ? prisma.character.findUnique({ where: { id: match.player2Id }, select })
        : Promise.resolve(null),
    ])
    if (!attacker) return NextResponse.json({ error: 'Characters missing' }, { status: 409 })
    if (attacker.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    const defender = isOutline ? outlineOf(attacker) : found
    if (isPvp && !defender) {
      return NextResponse.json({ error: 'Characters missing' }, { status: 409 })
    }
    // match/start refuses same-owner matches now, but rows already sitting at
    // status `in_progress` from before that guard can still be completed here
    // for a double payout.
    if (defender && sameOwner(attacker, defender)) {
      console.warn(`[pvp] self-farm blocked on match complete: user ${user.id}, match ${match.id}`)
      return selfFarmResponse()
    }

    // Proxy object for bot opponents — just enough for shared code below that
    // reads defender.maxHp / defender.id / etc. Never written to the DB.
    type DefenderProxy = {
      id: string
      characterName: string
      class: string
      origin: string | null
      avatar: string | null
      level: number
      maxHp: number
      pvpRating: number
      pvpCalibrationGames: number
      highestPvpRank: number | null
    }
    const defenderProxy: DefenderProxy = defender
      ? {
          id: defender.id,
          characterName: defender.characterName,
          class: defender.class,
          origin: defender.origin,
          avatar: defender.avatar,
          level: defender.level,
          // A friendly duel is fought on the opener's HP on both sides.
          maxHp: isFriendlyMatch ? attacker.maxHp : defender.maxHp,
          pvpRating: defender.pvpRating,
          pvpCalibrationGames: defender.pvpCalibrationGames,
          highestPvpRank: defender.highestPvpRank,
        }
      : {
          id: botSnapshot!.id,
          characterName: botSnapshot!.character_name,
          class: botSnapshot!.class,
          origin: null,
          avatar: botSnapshot!.avatar,
          level: botSnapshot!.level,
          maxHp: botSnapshot!.max_hp,
          pvpRating: attacker.pvpRating, // bots share rating scale with player
          pvpCalibrationGames: attacker.pvpCalibrationGames,
          highestPvpRank: null,
        }

    const choices = Array.isArray(match.interactiveChoices)
      ? (match.interactiveChoices as unknown as StoredRound[])
      : []
    if (choices.length === 0) {
      return NextResponse.json({ error: 'No rounds played' }, { status: 400 })
    }

    const isAttackerFirstMatch = (attacker.pvpWins + attacker.pvpLosses) === 0

    const last = choices[choices.length - 1]
    const attackerFinalHp = Math.max(0, last.attacker_hp_after)
    const defenderFinalHp = Math.max(0, last.defender_hp_after)
    // What the attacker walks away with: never under what the next fight
    // needs (lib/game/fight-hp.ts). Who won is still read from the real end HP.
    const attackerRestHp = restHpAfterFight(attackerFinalHp, attacker.maxHp)

    // Winner already decided during /strike when match_finished went true
    let attackerWon: boolean
    if (defenderFinalHp === 0 && attackerFinalHp > 0) attackerWon = true
    else if (attackerFinalHp === 0 && defenderFinalHp > 0) attackerWon = false
    else {
      // Max rounds: higher HP% wins
      const aPct = attackerFinalHp / attacker.maxHp
      const dPct = defenderFinalHp / defenderProxy.maxHp
      attackerWon = aPct >= dPct
    }
    // `winnerId` / `loserId` are used for two purposes:
    //   1. iOS response (`result.winner_id`) — anything goes, iOS compares by id
    //   2. DB persistence on `pvp_matches` — must be a real `characters.id`
    //      because `winner_id_fkey` / `loser_id_fkey` are FK-constrained.
    //
    // Bot and dungeon_boss opponents are synthetic (id lives in
    // `opponentSnapshot` JSON, no row in `characters`), so we keep the
    // synthetic id for the response but split out *CharacterId vars that
    // NULL-out the non-PvP side for the DB write. See FK violation incident
    // 2026-04-20 ("Failed to complete match" on bot fights).
    const winnerId = attackerWon ? attacker.id : defenderProxy.id
    const loserId  = attackerWon ? defenderProxy.id : attacker.id
    const winnerCharacterId =
      attackerWon ? attacker.id : (isPvp && defender && !isOutline ? defender.id : null)
    const loserCharacterId =
      attackerWon ? (isPvp && defender && !isOutline ? defender.id : null) : attacker.id

    // A friendly duel (a friend's link): nothing is at stake, so only the match
    // row closes and both heroes read the result in their mail.
    if (isFriendlyMatch && defender) {
      const combat_log = buildCombatLog(choices)
      const closed = await prisma.pvpMatch.updateMany({
        where: { id: match.id, status: 'in_progress' },
        data: {
          winnerId, loserId,
          combatLog: JSON.parse(JSON.stringify(combat_log)) as Prisma.InputJsonValue,
          turnsTaken: combat_log.length,
          goldReward: 0,
          xpReward: 0,
          status: 'completed',
        },
      })
      if (closed.count === 0) return NextResponse.json({ error: 'Match already completed' }, { status: 409 })

      const [winner, loser] = attackerWon ? [attacker, defender] : [defender, attacker]
      afterResponse(`pvp match/complete friendly ${match.id}`, () => createBattleResultMail(prisma, {
        winnerId, loserId,
        winnerName: winner.characterName, loserName: loser.characterName,
        winnerAvatar: winner.avatar, loserAvatar: loser.avatar,
        winnerClass: winner.class, loserClass: loser.class,
        fightType: 'challenge',
        matchId: match.id,
        totalTurns: combat_log.length,
        winnerRatingBefore: winner.pvpRating, winnerRatingAfter: winner.pvpRating,
        winnerGold: 0, winnerXp: 0,
        loserRatingBefore: loser.pvpRating, loserRatingAfter: loser.pvpRating,
        loserGold: 0, loserXp: 0,
      }))

      return NextResponse.json({
        player: {
          id: attacker.id, character_name: attacker.characterName,
          class: attacker.class, origin: attacker.origin, level: attacker.level,
          max_hp: attacker.maxHp, current_hp: attacker.currentHp, avatar: attacker.avatar,
        },
        enemy: {
          id: defender.id, character_name: defender.characterName,
          class: defender.class, origin: defender.origin, level: defender.level,
          max_hp: defenderProxy.maxHp, current_hp: defenderFinalHp, avatar: defender.avatar,
        },
        combat_log,
        result: {
          is_win: attackerWon, winner_id: winnerId,
          gold_reward: 0, xp_reward: 0,
          turns_taken: combat_log.length, rating_change: 0,
          rating_before: attacker.pvpRating, rating_after: attacker.pvpRating,
          first_win_bonus: false, leveled_up: false,
        },
        post_combat_hp: { player: attacker.currentHp, enemy: defenderFinalHp },
        rewards: { gold: 0, xp: 0 },
        activeEvents: [],
        loot: [],
        // "challenge" keeps the Guild Hall button on the result screen.
        source: 'challenge',
        match_kind: matchKind,
        opponent_type: opponentType,
        matchId: match.id,
        durability_changes: [],
      })
    }

    // The fight of a place beyond the wall (the Crossroads): the arena is not
    // touched and the one who waited is not told. The fight settles the go it
    // was opened on, and a win pays what the place pays, once a day.
    if (isDeedMatch && defender) {
      const combat_log = buildCombatLog(choices)
      // Shutting the flag stops every payout at once, a fight's too.
      const mayPay = await isFeatureOpen(DEED_FLAG, user.id)
      const now = new Date()
      let settled: DeedSettlement
      try {
        settled = await prisma.$transaction(async (tx) => {
          // One fight of a hero settles at a time.
          await tx.$queryRawUnsafe(`SELECT id FROM characters WHERE id = $1 FOR UPDATE`, attacker.id)
          const go = await findDuelGo(tx, attacker.id, match.id)
          const promised = go ? parseDeedGo(go.secretData) : null
          const deed = promised ? worldDeed(promised.deed) : undefined
          // A go that was closed meanwhile (the hero opened another) pays nothing.
          const result: DeedSettlement = go && promised && deed && go.status === 'pending'
            ? await settleDeedGo(tx, {
                goId: go.id, promised, deed, userId: user.id, characterId: attacker.id,
                won: attackerWon, share: 1, now, mayPay,
              })
            : { paid: { gold: 0, xp: 0 }, levelUp: null, opened: null }
          const closed = await tx.pvpMatch.updateMany({
            where: { id: match.id, status: 'in_progress' },
            data: {
              winnerId: winnerCharacterId, loserId: loserCharacterId,
              combatLog: JSON.parse(JSON.stringify(combat_log)) as Prisma.InputJsonValue,
              turnsTaken: combat_log.length,
              goldReward: result.paid.gold,
              xpReward: result.paid.xp,
              status: 'completed',
            },
          })
          if (closed.count === 0) throw new Error('MATCH_ALREADY_COMPLETED')
          return result
        }, { maxWait: 5_000, timeout: 10_000 })
      } catch (error) {
        if (error instanceof Error && error.message === 'MATCH_ALREADY_COMPLETED') {
          return NextResponse.json({ error: 'Match already completed' }, { status: 409 })
        }
        throw error
      }

      // The reward is committed: a cache that would not clear must not turn it into an error.
      if (settled.levelUp?.leveledUp) {
        try {
          await invalidateSkillCache(attacker.id)
          await invalidatePassiveCache(attacker.id)
        } catch (error) {
          console.error('pvp match/complete deed: cache not cleared after level up:', error)
        }
      }

      return NextResponse.json({
        player: {
          id: attacker.id, character_name: attacker.characterName,
          class: attacker.class, origin: attacker.origin, level: attacker.level,
          max_hp: attacker.maxHp, current_hp: attacker.currentHp, avatar: attacker.avatar,
        },
        enemy: {
          id: defender.id, character_name: defender.characterName,
          class: defender.class, origin: defender.origin, level: defender.level,
          max_hp: defenderProxy.maxHp, current_hp: defenderFinalHp, avatar: defender.avatar,
        },
        combat_log,
        result: {
          is_win: attackerWon, winner_id: winnerId,
          gold_reward: settled.paid.gold, xp_reward: settled.paid.xp,
          turns_taken: combat_log.length, rating_change: 0,
          rating_before: attacker.pvpRating, rating_after: attacker.pvpRating,
          first_win_bonus: false,
          leveled_up: settled.levelUp?.leveledUp ?? false,
          new_level: settled.levelUp?.newLevel,
          stat_points_awarded: settled.levelUp?.statPointsAwarded,
          passive_points_awarded: settled.levelUp?.passivePointsAwarded,
          // The notch of the place this win has opened, null when none.
          notch_opened: settled.opened,
        },
        // The fight costs no HP: the hero walks away as he came.
        post_combat_hp: { player: attacker.currentHp, enemy: defenderFinalHp },
        rewards: { gold: settled.paid.gold, xp: settled.paid.xp },
        activeEvents: [],
        loot: [],
        // "deed": the result screen leads back to the map the fight began on.
        source: 'deed',
        match_kind: matchKind,
        opponent_type: opponentType,
        matchId: match.id,
        durability_changes: [],
      })
    }

    // The day's first fights with one rival move the rating; the rest leave both where they are.
    const rated = !isPve && await ratingMoves(prisma, {
      id: match.id, playedAt: match.playedAt, player1Id: attacker.id,
      attackerUserId: attacker.userId, rivalUserId: defender?.userId ?? null,
    }, (await getEloConfig()).RATED_PER_RIVAL_PER_DAY)

    // ELO: for PvP, full K-factor symmetric calc. For bots, use a scaled-down
    // asymmetric change so grinding bots doesn't pump rating (matches the
    // original /pvp/resolve bot path: +30%k on win, -10%k on loss).
    let newWinnerRating: number
    let newLoserRating: number
    if (isPve) {
      // PvE: a boss fight is not a duel, so the rating stays where it was.
      // It used to fall through to the symmetric ELO below against a proxy
      // sitting at the player's own rating — +16 for every training dummy.
      newWinnerRating = attacker.pvpRating
      newLoserRating = attacker.pvpRating
    } else if (!rated) {
      newWinnerRating = attackerWon ? attacker.pvpRating : defenderProxy.pvpRating
      newLoserRating  = attackerWon ? defenderProxy.pvpRating : attacker.pvpRating
    } else if (isBot) {
      const kFactor = await getKFactor(attacker.pvpCalibrationGames)
      const delta = attackerWon
        ? Math.round(kFactor * 0.3)
        : -Math.round(kFactor * 0.1)
      const attackerAfter = Math.max(0, attacker.pvpRating + delta)
      newWinnerRating = attackerWon ? attackerAfter : defenderProxy.pvpRating
      newLoserRating  = attackerWon ? defenderProxy.pvpRating : attackerAfter
    } else {
      const winnerRatingBefore = attackerWon ? attacker.pvpRating : defenderProxy.pvpRating
      const loserRatingBefore  = attackerWon ? defenderProxy.pvpRating : attacker.pvpRating
      const kWinner = await getKFactor(attackerWon ? attacker.pvpCalibrationGames : defenderProxy.pvpCalibrationGames)
      const kLoser  = await getKFactor(attackerWon ? defenderProxy.pvpCalibrationGames : attacker.pvpCalibrationGames)
      const expectedWinner = 1 / (1 + Math.pow(10, (loserRatingBefore - winnerRatingBefore) / 400))
      const expectedLoser  = 1 - expectedWinner
      newWinnerRating = Math.max(0, Math.round(winnerRatingBefore + kWinner * (1 - expectedWinner)))
      newLoserRating  = Math.max(0, Math.round(loserRatingBefore  + kLoser  * (0 - expectedLoser)))
    }

    // Rewards — formula diverges by mode.
    //   PvP/bot  — PVP_WIN/LOSS_BASE by level.
    //   dungeon_boss — `/dungeons/run/:id/fight`-compatible (floor * difficulty).
    let goldReward: number
    let xpReward: number
    let rawXpReward = 0          // unscaled XP (dungeon only, for DR reporting)
    let dungeonXpMultiplier = 1.0
    let dungeonClearsAfter = 0    // for training DR response
    // A challenge pays the challenger too (computed with the attacker's pay).
    let challengeDefenderPay: { gold: number; xp: number } | null = null

    const dungeonRun =
      isDungeonBoss && match.dungeonRunId
        ? await prisma.dungeonRun.findFirst({ where: { id: match.dungeonRunId } })
        : null
    // A lap that changes under an open run (a repeated one wakes at midnight) is
    // still a repeated one: the pay is the same.
    const [LAPS, lapBefore] = dungeonRun
      ? await Promise.all([
          getDungeonLapsConfig(),
          prisma.dungeonProgress.findUnique({
            where: { characterId_dungeonId: { characterId: attacker.id, dungeonId: dungeonRun.dungeonId } },
            select: SLAIN_SELECT,
          }),
        ])
      : [null, null]
    // An empty chest holds a handful of the boss's gold (paid after the commit).
    let chestGold = 0
    let crystals = 0
    let hallsWon: WonHall[] = []
    let bossWin: Awaited<ReturnType<typeof recordBossWin>> | null = null
    if (isDungeonBoss && !dungeonRun) {
      return NextResponse.json(
        { error: 'Dungeon run disappeared mid-match.' },
        { status: 409 },
      )
    }

    // On a free lap the run can turn to another boss (/dungeons/start) while a
    // match is open: the match pays only for the one it began with.
    const runBossId = (dungeonRun?.state as unknown as DungeonRunFightState | null)?.enemies?.[0]?.id
    if (isDungeonBoss && match.bossKey && runBossId && match.bossKey !== runBossId) {
      return NextResponse.json({ error: 'This fight is over: the run has moved to another boss.' }, { status: 409 })
    }

    if (isDungeonBoss && dungeonRun) {
      const currentFloor = dungeonRun.currentFloor
      // Training-XP DR is per-character-per-UTC-day. Mirrors the logic in
      // /dungeons/run/:id/fight verbatim so rewards stay identical across
      // both code paths until the old endpoint is retired.
      const clearsUsedToday = currentDailyValue(
        attacker.dungeonClearsToday ?? 0,
        attacker.dungeonClearsDate ?? null,
        new Date(),
      )
      dungeonClearsAfter = clearsUsedToday + 1
      dungeonXpMultiplier = bossXpShare(lapBefore, clearsUsedToday, await getTrainingXpDRConfig())

      // A share of an arena win at the boss's own level, the deeper the more
      // (lib/game/dungeon-pay.ts). The level is the one he was met with.
      const pay = bossPay(
        { level: botSnapshot?.level ?? attacker.level, floor: currentFloor, floors: getDungeonBossCount(dungeonRun.dungeonId) },
        dungeonRun.difficulty,
        await getDungeonPayConfig(),
      )
      const floorGold = pay.gold
      const baseGold = floorGold * ((lapBefore?.lap ?? 1) > 1 ? LAPS!.REPEAT_GOLD : 1)
      const paid = (gold: number) => Math.floor(chaGoldBonus(gold, attacker.cha) * goldBonusMultiplier(attacker.user))
      rawXpReward = pay.xp

      if (attackerWon) {
        goldReward = paid(baseGold)
        chestGold = paid(floorGold * LAPS!.CHEST_GOLD)
        xpReward = Math.round(rawXpReward * dungeonXpMultiplier)
      } else {
        // Loss forfeits current-floor rewards — matches dungeon-run semantics
        // where defeat ends the run and the player keeps earlier floors only.
        goldReward = 0
        xpReward = 0
      }
    } else if (isBeast) {
      // A hunt pays like the last floor of a dungeon, once a day per beast
      // (start refuses the second). Its real prize is the drop.
      const pay = beastPay(botSnapshot?.level ?? attacker.level, await getDungeonPayConfig())
      goldReward = attackerWon
        ? Math.floor(chaGoldBonus(pay.gold, attacker.cha) * goldBonusMultiplier(attacker.user))
        : 0
      xpReward = attackerWon ? pay.xp : 0
    } else if (isQuestBoss) {
      // XP, once; its bone is the quest's own, and the gold lies in the nest.
      goldReward = 0
      xpReward = attackerWon && (await loadFaceDoor(prisma, attacker.id))?.step === 'taken' ? KNOT.xp : 0
    } else if (isChallengeMatch && defender) {
      // A challenge pays both sides the way the old accept did: no streak,
      // first-win or event bonuses; the winner's gold ×1.2.
      const pay = (side: { level: number; cha: number; user: Parameters<typeof goldBonusMultiplier>[0] }, won: boolean) =>
        challengePay(
          { level: side.level, cha: side.cha, premiumGold: goldBonusMultiplier(side.user) },
          won,
          { ...GOLD_REWARDS, ...XP_REWARDS },
          levelScaledReward,
          chaGoldBonus,
        )
      // Both have their own day: past its paid challenges a side fights for nothing.
      const [minePaid, theirsPaid] = await Promise.all([
        challengeIsPaid(prisma, attacker.id, new Date()), challengeIsPaid(prisma, defender.id, new Date()),
      ])
      const mine = minePaid ? pay(attacker, attackerWon) : { gold: 0, xp: 0 }
      challengeDefenderPay = theirsPaid ? pay(defender, !attackerWon) : { gold: 0, xp: 0 }
      goldReward = mine.gold
      xpReward = mine.xp
    } else {
      goldReward = attackerWon
        ? revengeWinGold(levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, attacker.level), matchKind, GOLD_REWARDS.REVENGE_MULTIPLIER)
        : levelScaledReward(GOLD_REWARDS.PVP_LOSS_BASE, attacker.level)
      xpReward = attackerWon
        ? levelScaledReward(XP_REWARDS.PVP_WIN_XP, attacker.level)
        : levelScaledReward(XP_REWARDS.PVP_LOSS_XP, attacker.level)

      goldReward = chaGoldBonus(goldReward, attacker.cha)
      if (attackerWon) {
        const streakBonus = streakGoldMultiplier(attacker.pvpWinStreak + 1)
        if (streakBonus > 0) goldReward = Math.floor(goldReward * (1 + streakBonus))
      }
      const firstWin = attackerWon && isNewUtcDay(attacker.firstWinDate)
      if (firstWin) {
        goldReward = goldReward * FIRST_WIN_BONUS.GOLD_MULT
        xpReward   = xpReward   * FIRST_WIN_BONUS.XP_MULT
      }
      const eventMultipliers = await getActiveEventMultipliers()
      goldReward = applyEventGoldMultiplier(goldReward, eventMultipliers)
      xpReward   = applyEventXpMultiplier(xpReward, eventMultipliers)
      goldReward = Math.floor(goldReward * goldBonusMultiplier(attacker.user))
      xpReward   = Math.floor(xpReward * xpBonusMultiplier(attacker.user))
    }

    // firstWin logic applies to the PvP/bot path only; dungeons don't
    // participate in the per-day PvP win bonus. eventMultipliers is loaded
    // here (once) for the response payload and loot/achievement side-effects.
    const firstWin = !isPve && !isChallengeMatch && attackerWon && isNewUtcDay(attacker.firstWinDate)
    const eventMultipliers = await getActiveEventMultipliers()

    const now = new Date()
    const attackerNewRating = attackerWon ? newWinnerRating : newLoserRating
    const defenderNewRating = attackerWon ? newLoserRating : newWinnerRating

    // Combat v2 — fold this match's zone picks into the player's ghost profile
    // (COMBAT_V2_DESIGN §4.1). Only player1 made real choices; the opponent
    // side was a policy, so it learns nothing here.
    const profileRounds: ProfileRoundRecord[] = []
    let hpBefore = attacker.maxHp
    for (const r of choices) {
      if (!isZone(r.player_atk) || !isZone(r.player_def)) continue
      profileRounds.push({
        attack: r.player_atk,
        block: r.player_def,
        hpPctBefore: attacker.maxHp > 0 ? hpBefore / attacker.maxHp : 1,
        strikeBlocked: r.player_strike?.outcome === 'blocked',
        tookCrit: r.opp_strike?.isCrit === true,
      })
      hpBefore = r.attacker_hp_after
    }
    const nextZoneProfile = updateZoneProfile(parseZoneProfile(attacker.zoneProfile), profileRounds)

    const baseAttackerUpdate: Record<string, unknown> = {
      currentHp: attackerRestHp,
      lastHpUpdate: now,
      currentXp: { increment: xpReward },
      lastPlayed: now,
      zoneProfile: nextZoneProfile as unknown as Prisma.InputJsonValue,
    }
    // Dungeon bosses leave the PvP record alone: rating, calibration, wins,
    // losses, streaks and best rank are arena numbers.
    if (rated) {
      baseAttackerUpdate.pvpRating = attackerNewRating
      baseAttackerUpdate.pvpCalibrationGames = { increment: 1 }
    }
    if (isPve) {
      // nothing — see above
    } else if (attackerWon) {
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

    // Defender side-effects only apply for real PvP opponents. Bots have no DB row.
    // The first few defenses of a day pay the defender; after that an attack
    // mints nothing for them (lib/game/defender-reward.ts).
    const defenderShare = isPvp && defender && !isChallengeMatch && (await defenseIsPaid(prisma, defender.id, now, GOLD_REWARDS.DEFENDER_PAID_PER_DAY))
      ? GOLD_REWARDS.DEFENDER_REWARD_SHARE
      : 0
    const defenderGoldReward = Math.floor((attackerWon ? GOLD_REWARDS.PVP_LOSS_BASE : GOLD_REWARDS.PVP_WIN_BASE) * defenderShare)
    const defenderXpReward   = Math.floor((attackerWon ? XP_REWARDS.PVP_LOSS_XP    : XP_REWARDS.PVP_WIN_XP) * defenderShare)
    // A challenger is paid in full (they sent the challenge), not a defense share.
    const defenderPay = challengeDefenderPay ?? { gold: defenderGoldReward, xp: defenderXpReward }
    // The defender's HP is left alone: they did not play this fight, and an
    // attack while they were away used to leave them unable to start one.
    const defenderUpdate: Record<string, unknown> = {
      currentXp: { increment: defenderPay.xp },
    }
    if (rated) defenderUpdate.pvpCalibrationGames = { increment: 1 }
    if (!attackerWon) {
      defenderUpdate.pvpWins = { increment: 1 }
      defenderUpdate.pvpWinStreak = { increment: 1 }
      defenderUpdate.pvpLossStreak = 0
      if (defenderProxy.highestPvpRank === null || defenderNewRating > defenderProxy.highestPvpRank) {
        defenderUpdate.highestPvpRank = defenderNewRating
      }
    } else {
      defenderUpdate.pvpLosses = { increment: 1 }
      defenderUpdate.pvpLossStreak = { increment: 1 }
      defenderUpdate.pvpWinStreak = 0
    }

    const combat_log = buildCombatLog(choices)

    // For dungeon_boss, pre-compute the next floor + advance conditions so we
    // can bundle the DungeonRun update into the same transaction.
    let dungeonNextFloorData: Awaited<ReturnType<typeof generateDungeonFloorFromDB>> | null = null
    let dungeonIsComplete = false
    let dungeonNextFloor = 0
    let isLastFloor = false
    let dungeonFloorJustCleared = 0
    if (isDungeonBoss && dungeonRun && attackerWon) {
      dungeonFloorJustCleared = dungeonRun.currentFloor
      const bossIndex = dungeonRun.currentFloor
      const totalBosses = getDungeonBossCount(dungeonRun.dungeonId)
      isLastFloor = bossIndex >= totalBosses
      // A free lap goes on to whoever still stands, not to the floor below.
      const next = lapBefore && isFreeLap(lapBefore)
        ? nextAlive(withSlain(lapBefore, bossIndex), totalBosses, bossIndex)
        : isLastFloor ? null : bossIndex + 1
      dungeonIsComplete = next === null
      dungeonNextFloor = next ?? 0
      dungeonNextFloorData = dungeonIsComplete
        ? { enemies: [], isBoss: false }
        // DB bosses first — same source the client's trail shows.
        : await generateDungeonFloorFromDB(dungeonNextFloor, dungeonRun.difficulty, dungeonRun.dungeonId)
    }

    const fightReason: WalletReason = isDungeonBoss || isQuestBoss ? 'fight_boss'
      : isBeast ? 'fight_beast'
      : !isPvp ? 'fight_bot'
      : isRevengeMatch ? 'fight_revenge'
      : isChallengeMatch ? 'fight_challenge'
      : 'fight_arena'

    // Transactional finalize: idempotent via updateMany(status='in_progress')
    const finalizeResult = await prisma.$transaction(async (tx) => {
      // Both heroes' rows first, in one order whoever attacked whom. NO KEY: the
      // match row below points at them, and a stronger lock would wait for that.
      const locked = await tx.$queryRaw<Array<{ id: string; first_win_date: Date | null; pvp_rating: number }>>`
        SELECT id, first_win_date, pvp_rating FROM characters
         WHERE id IN (${attacker.id}, ${defender?.id ?? attacker.id}) ORDER BY id FOR NO KEY UPDATE`
      const me = locked.find((row) => row.id === attacker.id)
      const res = await tx.pvpMatch.updateMany({
        where: { id: match_id, status: 'in_progress' },
        data: {
          // A fight that left the ratings alone keeps the ones it was opened with: the history shows no change.
          ...(rated || isPve ? { player1RatingAfter: attackerNewRating, player2RatingAfter: defenderNewRating } : {}),
          winnerId: winnerCharacterId,
          loserId: loserCharacterId,
          combatLog: JSON.parse(JSON.stringify(combat_log)) as Prisma.InputJsonValue,
          turnsTaken: combat_log.length,
          // A challenge row carries the winner's pay, as the old accept wrote it
          // (the guild hall's finished-duels list reads it).
          goldReward: isChallengeMatch && !attackerWon ? defenderPay.gold : goldReward,
          xpReward: isChallengeMatch && !attackerWon ? defenderPay.xp : xpReward,
          status: 'completed',
        },
      })
      if (res.count === 0) return null  // raced to completion

      // The day's limits once more, now that nobody else can use them up: this
      // match is among today's already, hence `alreadyIn`.
      const alreadyIn = 1
      if (
        (firstWin && !isNewUtcDay(me?.first_win_date ?? null)) ||
        // His rating moved while this fight was being counted: another fight of his, or an attack on him.
        (rated && me && me.pvp_rating !== attacker.pvpRating) ||
        (defender && defenderShare > 0 && !(await defenseIsPaid(tx, defender.id, now, GOLD_REWARDS.DEFENDER_PAID_PER_DAY + alreadyIn))) ||
        (defender && isChallengeMatch && goldReward > 0 && !(await challengeIsPaid(tx, attacker.id, now, alreadyIn))) ||
        (defender && isChallengeMatch && defenderPay.gold > 0 && !(await challengeIsPaid(tx, defender.id, now, alreadyIn)))
      ) {
        throw new Error('COUNT_ANEW')
      }
      // Two fights with the Knot side by side: the second one won pays nothing.
      if (isQuestBoss && attackerWon && !(await slayKnot(tx, attacker.id)) && xpReward > 0) throw new Error('COUNT_ANEW')

      await tx.character.update({ where: { id: attacker.id }, data: baseAttackerUpdate })
      if (goldReward > 0) {
        await tx.user.update({ where: { id: attacker.userId }, data: { gold: { increment: goldReward }, ...walletNote(fightReason, attacker.id) } })
      }

      // PvP-only side-effects on the defender + revenge queue. Bots + dungeon bosses have no DB row.
      if (isPvp && defender) {
        await tx.character.update({ where: { id: defender.id }, data: defenderUpdate })
        // Rating as a delta under the row: several attackers can hit the same
        // defender at once, and writing the absolute value read before the
        // transaction lost all but the last change.
        await tx.$executeRaw`UPDATE characters SET pvp_rating = GREATEST(0, pvp_rating + ${defenderNewRating - defender.pvpRating}) WHERE id = ${defender.id}`
        await tx.user.update({ where: { id: defender.userId }, data: { gold: { increment: defenderPay.gold }, ...walletNote(isChallengeMatch ? 'fight_challenge' : 'fight_defense', defender.id) } })
        // A ranked loss earns a revenge. A revenge or a challenge doesn't
        // (no revenge chains; the old paths minted none either).
        if (matchKind === 'ranked') {
          const expiresAt = new Date(now.getTime() + 72 * 60 * 60 * 1000)
          await tx.revengeQueue.create({
            data: { victimId: loserId, attackerId: winnerId, matchId: match.id, expiresAt },
          })
        }
        if (isChallengeMatch) {
          await tx.challenge.updateMany({
            where: { matchId: match.id },
            data: { status: 'completed', completedAt: now },
          })
        }
      }

      // Dungeon-specific: advance the run's floor counter or delete on
      // completion / defeat. Mirrors /api/dungeons/run/[id]/fight semantics.
      if (isDungeonBoss && dungeonRun) {
        const lockedRun = await lockDungeonRunForUpdate(tx, dungeonRun.id)
        if (!lockedRun) throw new Error('DUNGEON_RUN_NOT_ACTIVE')
        if (
          lockedRun.characterId !== attacker.id ||
          lockedRun.dungeonId !== dungeonRun.dungeonId ||
          lockedRun.difficulty !== dungeonRun.difficulty
        ) {
          throw new Error('DUNGEON_RUN_MISMATCH')
        }
        if (lockedRun.currentFloor !== dungeonRun.currentFloor) {
          throw new Error('DUNGEON_RUN_STALE')
        }

        if (!attackerWon) {
          await tx.dungeonRun.delete({ where: { id: dungeonRun.id } })
        } else {
          const state = (dungeonRun.state as unknown as DungeonRunFightState | null) ?? {
            enemies: [], isBoss: false, floorsCleared: 0, totalGoldEarned: 0, totalXpEarned: 0,
          }
          // Track daily-clear counter on character for training XP DR.
          await tx.character.update({
            where: { id: attacker.id },
            data: {
              dungeonClearsToday: dungeonClearsAfter,
              dungeonClearsDate: now,
            },
          })
          bossWin = await recordBossWin(tx, {
            characterId: attacker.id,
            dungeonId: dungeonRun.dungeonId,
            floor: dungeonRun.currentFloor,
            isComplete: dungeonIsComplete,
            now,
          })
          // The crystal in his room: once per account, whichever hero comes first.
          const mark = CRYSTAL_FLOORS.includes(dungeonRun.currentFloor)
            ? crystalMark(dungeonRun.dungeonId, dungeonRun.currentFloor)
            : null
          if (mark !== null && (await claimAccountOnce(tx, attacker.userId, mark, attacker.id))) {
            crystals = 1
            await tx.user.update({ where: { id: attacker.userId }, data: { gems: { increment: 1 }, ...walletNote('boss_crystal', attacker.id) } })
          }
          if (dungeonIsComplete) {
            // A full clear pays the dungeon's portrait frame and its lair as a hall (once per account).
            await grantDungeonClearFrame(tx, attacker.userId, dungeonRun.dungeonId)
            hallsWon = await grantDungeonClearHall(tx, attacker.userId, dungeonRun.dungeonId)
          }
          if (dungeonIsComplete) {
            await tx.dungeonRun.delete({ where: { id: dungeonRun.id } })
          } else if (dungeonNextFloorData) {
            await tx.dungeonRun.update({
              where: { id: dungeonRun.id },
              data: {
                currentFloor: dungeonNextFloor,
                state: JSON.parse(JSON.stringify({
                  enemies: dungeonNextFloorData.enemies,
                  isBoss: dungeonNextFloorData.isBoss,
                  floorsCleared: state.floorsCleared + 1,
                  totalGoldEarned: state.totalGoldEarned + goldReward,
                  totalXpEarned: state.totalXpEarned + xpReward,
                })) as Prisma.InputJsonValue,
              },
            })
          }
        }
      }
      return true
    })

    if (finalizeResult === null) {
      return NextResponse.json({ error: 'Match already completed' }, { status: 409 })
    }

    // Side effects. Fork by opponentType:
    //   - PvP : applyLevelUp(defender), pvp_wins quest, pvp loot, pvp achievements
    //   - bot : same as PvP minus defender level-up (no DB row)
    //   - dungeon_boss : dungeons_complete quest, dungeon_<diff> loot, skip pvp achievements
    const isFinalDungeonBoss = isDungeonBoss && isLastFloor
    const lootKey: string | null = !attackerWon || isChallengeMatch || isBeast || isQuestBoss // a beast drops only its own
      ? null
      : isDungeonBoss
        ? (isFinalDungeonBoss ? 'boss' : `dungeon_${dungeonRun?.difficulty ?? 'normal'}`)
        : 'pvp'
    const questKey = isPve ? 'dungeons_complete' : 'pvp_wins'
    const bpXpGrant = isPve
      ? BATTLE_PASS.BP_XP_PER_DUNGEON_FLOOR
      : BATTLE_PASS.BP_XP_PER_PVP

    // The match row, rating and gold are committed above. From here on a
    // failing side effect is logged and skipped, never a 500: on 2026-11-15
    // a loot transaction timed out (P2028) after a won fight had already been
    // paid, and the client showed "Match failed" with no result screen.
    const afterCommit = <T,>(label: string, work: Promise<T>, fallback: T): Promise<T> =>
      work.catch((error) => {
        console.error(`pvp match/complete ${label} (match ${match.id}):`, error)
        return fallback
      })

    // The response carries the attacker's level-up, the loot and the
    // durability changes, so only those hold it.
    const [levelUpResult, lootItem, chest, trophy, durabilityResult] = await Promise.all([
      afterCommit('level-up', applyLevelUp(prisma, attacker.id), null),
      lootKey && !isDungeonBoss
        ? afterCommit('loot', rollAndPersistLoot(prisma, attacker.id, attacker.level, lootKey, attacker.luk), null)
        : Promise.resolve(null),
      // The chest in the boss's room; null when it could not be opened.
      attackerWon && isDungeonBoss && dungeonRun
        ? afterCommit('chest', openChest(prisma, attacker, { difficulty: dungeonRun.difficulty, isFinal: isFinalDungeonBoss, bossLevel: botSnapshot?.level }, LAPS!), null)
        : Promise.resolve(null),
      // The boss's own trophy, a separate roll at the chance its card shows.
      attackerWon && isDungeonBoss && dungeonRun
        ? afterCommit('trophy', rollBossTrophy(prisma, attacker.id, dungeonRun.dungeonId, dungeonRun.currentFloor), null)
        : attackerWon && isBeast
          ? afterCommit('beast drop', rollBeastDrop(prisma, attacker, match), null)
          : Promise.resolve(null),
      afterCommit('durability', degradeEquipment(prisma, attacker.id), { degraded: [], anyBroken: false }),
    ])

    // The boss's dice nest. After the trophy, never beside it: both write one note.
    const nestWon = attackerWon && isDungeonBoss && dungeonRun
      ? await afterCommit('boss nest', rollBossNest(prisma, attacker, dungeonRun.dungeonId, dungeonRun.currentFloor), null)
      : null

    // A bone of the hand that opens Skargath's lair, if this one holds it.
    const slain: Slain | null = !attackerWon ? null
      : isDungeonBoss && dungeonRun ? { dungeonId: dungeonRun.dungeonId, floor: dungeonRun.currentFloor }
      : isBeast && match.bossKey ? { beastId: match.bossKey }
      : null
    const boneWon = slain ? await afterCommit('finger', rollFinger(prisma, attacker, slain, now), null) : null

    // Halls that hang on luck or on the sky (hero-halls.ts). Best-effort, like the drops.
    if (attackerWon && isBeast && Math.random() * 100 < HIDES_CHANCE) {
      hallsWon.push(...await afterCommit('hall of hides',
        isFirstWinOfDay(prisma, attacker.id, match).then((first) => (first ? grantFeatHall(prisma, attacker.userId, 'beast') : [])), []))
    }
    if (attackerWon && !isPve && !isChallengeMatch && foughtUnderBloodMoon(match.playedAt, now)) {
      hallsWon.push(...await afterCommit('blood moon hall', grantFeatHall(prisma, attacker.userId, 'blood-moon'), []))
    }

    // Nothing in the chest: gold instead. If it cannot be paid, it is not shown.
    if (chest && !chestHasGear(chest) && chestGold > 0) {
      chestGold = await afterCommit(
        'chest gold',
        prisma.user.update({ where: { id: attacker.userId }, data: { gold: { increment: chestGold }, ...walletNote('boss_chest', attacker.id) } }).then(() => chestGold),
        0,
      )
    } else {
      chestGold = 0
    }
    const goldTotal = goldReward + chestGold

    // PvP / bot achievements track pvp_wins + rank tiers. Dungeons have
    // their own achievement set which lives in /api/dungeons/*; skip
    // pvp_* here to avoid mis-attributing floor clears as PvP wins.
    const achievementUpdates: { key: string; increment: number; absolute?: boolean }[] = []
    if (!isPve && !isChallengeMatch) {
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
        if (isRevengeMatch) {
          achievementUpdates.push(
            { key: 'revenge_first', increment: 1 },
            { key: 'revenge_wins_10', increment: 1 },
          )
        }
      }
      achievementUpdates.push(
        { key: 'rank_silver', increment: attackerNewRating, absolute: true },
        { key: 'rank_gold', increment: attackerNewRating, absolute: true },
        { key: 'rank_diamond', increment: attackerNewRating, absolute: true },
        { key: 'rank_grandmaster', increment: attackerNewRating, absolute: true },
      )
    }

    // Nothing on the result screen waits for these, so they run after the
    // response has gone out (latency pass 2026-12-17: they held the result
    // screen for 20+ queries). Each one fails on its own, logged.
    afterResponse(`pvp match/complete ${match.id}`, () => Promise.all([
      afterCommit('leaderboard cache', cacheDeletePrefix('leaderboard:'), undefined),
      isPvp && defender
        ? afterCommit('defender level-up', applyLevelUp(prisma, defender.id), null)
        : Promise.resolve(null),
      attackerWon
        ? afterCommit('daily quest', updateDailyQuestProgress(prisma, attacker.id, questKey), undefined)
        : Promise.resolve(),
      // A challenge credits its winner even when that is the challenger.
      isChallengeMatch && !attackerWon && defender
        ? afterCommit('challenger daily quest', updateDailyQuestProgress(prisma, defender.id, 'pvp_wins'), undefined)
        : Promise.resolve(),
      isChallengeMatch && !attackerWon && defender
        ? afterCommit('challenger weekly challenge', updateWeeklyChallengeProgress(prisma, defender.id, 'pvp_wins'), undefined)
        : Promise.resolve(),
      // Tutorial steps. An arena win counts toward "win 3 arena fights"
      // against a bot as well as a player (a new hero meets bots first); a
      // boss win counts toward "first dungeon". Only the pre-dice routes
      // counted them, so neither step could complete in live combat
      // (funnel 2026-12-18).
      attackerWon
        ? afterCommit('tutorial quest', updateTutorialQuestProgress(prisma, attacker.id, tutorialQuestForWin(opponentType)), undefined)
        : Promise.resolve(),
      attackerWon
        ? afterCommit('weekly challenge', updateWeeklyChallengeProgress(prisma, attacker.id, questKey), undefined)
        : Promise.resolve(),
      isChallengeMatch
        ? Promise.resolve()
        : afterCommit('battle pass', awardBattlePassXp(prisma, attacker.id, bpXpGrant), undefined),
      achievementUpdates.length > 0
        ? afterCommit('achievements', updateMultipleAchievements(prisma, attacker.id, achievementUpdates), undefined)
        : Promise.resolve(),
      // Guild challenges: pvp_wins only credits actual player-vs-player wins.
      // Bot/dungeon fights still count toward gold_earned.
      attackerWon && isPvp && !isChallengeMatch
        ? afterCommit('guild pvp_wins', incrementGuildChallenge(prisma, 'pvp_wins', 1), undefined)
        : Promise.resolve(),
      goldReward > 0 && !isChallengeMatch
        ? afterCommit('guild gold_earned', incrementGuildChallenge(prisma, 'gold_earned', goldTotal), undefined)
        : Promise.resolve(),
      // Every fight between two heroes writes to both (battle-mail.ts), the
      // promise the empty Letters screen makes. The dice table kept it only for
      // challenges, and no arena report had arrived since (QA 2026-12-28). Whoever
      // just fought gets his letter read; the other learns he was attacked.
      isPvp && !isDeedMatch && defender
        ? afterCommit('battle mail', createBattleResultMail(prisma, {
            winnerId: attackerWon ? attacker.id : defender.id,
            loserId: attackerWon ? defender.id : attacker.id,
            winnerName: attackerWon ? attacker.characterName : defender.characterName,
            loserName: attackerWon ? defender.characterName : attacker.characterName,
            winnerAvatar: attackerWon ? attacker.avatar : defender.avatar,
            loserAvatar: attackerWon ? defender.avatar : attacker.avatar,
            winnerClass: attackerWon ? attacker.class : defender.class,
            loserClass: attackerWon ? defender.class : attacker.class,
            fightType: isChallengeMatch ? 'challenge' : isRevengeMatch ? 'revenge' : 'arena',
            botId: defender && isBotAccount(defender.user) ? defender.id : undefined,
            readBy: isChallengeMatch ? undefined : attacker.id,
            matchId: match.id,
            totalTurns: combat_log.length,
            winnerRatingBefore: attackerWon ? attacker.pvpRating : defender.pvpRating,
            winnerRatingAfter: newWinnerRating,
            winnerGold: attackerWon ? goldReward : defenderPay.gold,
            winnerXp: attackerWon ? xpReward : defenderPay.xp,
            loserRatingBefore: attackerWon ? defender.pvpRating : attacker.pvpRating,
            loserRatingAfter: newLoserRating,
            loserGold: attackerWon ? defenderPay.gold : goldReward,
            loserXp: attackerWon ? defenderPay.xp : xpReward,
          }), undefined)
        : Promise.resolve(),
      // Arena rank frames: a climb into Gold / Diamond / Grandmaster pays the
      // tier's portrait frame. Best-effort: /game/init and the frame list
      // catch up on anything missed here.
      attackerNewRating > attacker.pvpRating
        ? afterCommit('rank frames', getPvpLadderRanges()
            .then((ranges) => grantRankFrames(prisma, attacker.userId, attackerNewRating, ranges)), [] as string[])
        : Promise.resolve([] as string[]),
    ]))

    // Lost by a hair in the arena: today's free rematch, if it is still there.
    const freeRematch = !attackerWon && isRematchKind(match) && isCloseLoss(match.interactiveActives)
      ? !(await afterCommit('free rematch', freeRematchSpentToday(prisma, attacker.id, new Date()), true))
      : false

    const loot: LootResponseItem[] = []
    if (trophy) loot.push(trophy)
    if (lootItem) loot.push(lootItem)
    if (chest) loot.push(...chest)

    const ratingChange = attackerNewRating - attacker.pvpRating

    trackAnalytics({
      name: 'fight_end',
      userId: attacker.userId,
      characterId: attacker.id,
      matchId: match.id,
      opponentType,
      won: attackerWon,
      heroLevel: attacker.level,
      foeLevel: typeof defenderProxy.level === 'number' ? defenderProxy.level : null,
      foeName: defenderProxy.characterName ?? null,
      seconds: Math.max(0, Math.round((Date.now() - new Date(match.playedAt).getTime()) / 1000)),
      ...fightEndFigures(match.interactiveActives, match.interactiveChoices),
    })

    if (isAttackerFirstMatch && !isPve) {
      trackAnalytics({
        name: 'first_pvp',
        userId: attacker.userId,
        characterId: attacker.id,
        won: attackerWon,
        totalTurns: combat_log.length,
        ratingAfter: attackerNewRating,
      })
    }

    return NextResponse.json({
      player: {
        id: attacker.id, character_name: attacker.characterName,
        class: attacker.class, origin: attacker.origin, level: attacker.level,
        max_hp: attacker.maxHp, current_hp: attackerRestHp, avatar: attacker.avatar,
      },
      enemy: {
        id: defenderProxy.id, character_name: defenderProxy.characterName,
        class: defenderProxy.class, origin: defenderProxy.origin, level: defenderProxy.level,
        max_hp: defenderProxy.maxHp, current_hp: defenderFinalHp, avatar: defenderProxy.avatar,
        // Nobody to write to behind a bot: the result screen drops the letter.
        is_bot: defender ? isBotAccount(defender.user) : (isBot ? true : null),
      },
      combat_log,
      result: {
        is_win: attackerWon, winner_id: winnerId,
        gold_reward: goldTotal, xp_reward: xpReward,
        turns_taken: combat_log.length, rating_change: ratingChange,
        // Combat V2 D-1 (2026-04-29): expose absolute rating bounds so the
        // RewardsBlock can render delta + new total ("+24 / 1248") instead
        // of delta-only. Always-present pair — bots also surface them so
        // the iOS view doesn't need to branch on opponent type.
        rating_before: attacker.pvpRating,
        rating_after: attackerNewRating,
        // True: today's rated fights with this rival are over, so nobody's rating moved.
        rating_rests: !isPve && !rated,
        first_win_bonus: firstWin,
        leveled_up: levelUpResult?.leveledUp ?? false,
        new_level: levelUpResult?.newLevel,
        stat_points_awarded: levelUpResult?.statPointsAwarded,
        passive_points_awarded: levelUpResult?.passivePointsAwarded,
        // The same rival again at no cost: /pvp/match/start with rematch_of.
        free_rematch: freeRematch,
      },
      // The app copies `player` into the hero and checks the next boss fight
      // against it, so it is the saved value, not the fight's last number.
      post_combat_hp: { player: attackerRestHp, enemy: defenderFinalHp },
      rewards: { gold: goldTotal, xp: xpReward },
      activeEvents: eventMultipliers.activeEvents,
      loot,
      // Halls this win brought: [{ key, name }].
      halls_won: hallsWon,
      // The nest that fell out of the boss, or null.
      nest_won: nestWon,
      // The finger he held: { finger, boss, bones[5] }, or null.
      bone_won: boneWon,
      source: isBot ? 'bot' : isPve ? 'dungeon' : isChallengeMatch ? 'challenge' : 'pvp',
      match_kind: isPvp ? matchKind : null,
      opponent_type: opponentType,
      // Dungeon-only block — mirrors /api/dungeons/run/[id]/fight response
      // shape so the same iOS screen can render both paths.
      dungeon: isDungeonBoss && dungeonRun
        ? {
            run_id: dungeonRun.id,
            dungeon_id: dungeonRun.dungeonId,
            difficulty: dungeonRun.difficulty,
            floor_cleared: dungeonFloorJustCleared,
            is_final_boss: isFinalDungeonBoss,
            next_floor:
              dungeonNextFloorData && !dungeonIsComplete
                ? {
                    number: dungeonNextFloor,
                    enemies: dungeonNextFloorData.enemies,
                    is_boss: dungeonNextFloorData.isBoss,
                  }
                : null,
            dungeon_complete: dungeonIsComplete,
            // Where the rewards above lie in his room. Already paid: the app
            // opens it by hand, older ones show the sum.
            room: attackerWon && bossWin ? roomView(bossWin, goldReward, trophy, chest ?? [], chestGold, crystals) : null,
            training_dr: {
              clears_today: dungeonClearsAfter,
              current_multiplier: dungeonXpMultiplier,
              xp_raw: rawXpReward,
            },
          }
        : undefined,
      matchId: match.id,
      durability_changes: durabilityResult.degraded,
    })
  } catch (error) {
    if (error instanceof Error && error.message === 'COUNT_ANEW') return null
    console.error('pvp match/complete error:', error)
    return NextResponse.json({ error: 'Failed to complete match' }, { status: 500 })
  }
}
