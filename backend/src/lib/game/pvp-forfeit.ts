// =============================================================================
// pvp-forfeit.ts — abandoned interactive duels count as losses
// =============================================================================
//
// /pvp/match/start opens an `in_progress` match and charges stamina; the loss
// (rating, win streak) only lands in /pvp/match/complete. A player who is
// losing could kill the app and never call /complete: no rating loss, streak
// kept. Before opening a new match we settle the attacker's expired,
// unfinished duels as losses.
//
// Settled as a loss: duels not played to the end, and duels the attacker
// finished and LOST without calling /complete (otherwise skipping /complete
// was a free escape). A finished duel the attacker WON stays open: /complete
// can still pay it.
//
// Only matches opened after FORFEIT_SINCE count. Before this shipped nothing
// ever closed abandoned matches, so without the cutoff the first start after
// the deploy would hand long-standing players a pile of old losses.
//
// The defender gains nothing from a forfeit, so this cannot be used to farm
// rating for a second account.

import type { PrismaClient } from '@prisma/client'
import { getEloConfig } from './live-config'
import { FRIENDLY_MATCH_TYPE } from './friendly-duel'
import { DEED_MATCH_TYPE, findDuelGo } from './deed-duel'
import { ratingMoves } from './rated-fights'

type DiceSnapshot = { dice?: { finished?: boolean; winner?: string | null } } | null

/** Matches opened before this are never forfeited (see above). */
export const FORFEIT_SINCE = new Date('2026-12-17T00:00:00Z')

export async function forfeitAbandonedMatches(
  db: PrismaClient,
  characterId: string,
  now: Date = new Date(),
): Promise<number> {
  const stale = await db.pvpMatch.findMany({
    where: {
      player1Id: characterId,
      status: 'in_progress',
      interactiveTimeoutAt: { lt: now },
      playedAt: { gte: FORFEIT_SINCE },
      opponentType: { in: ['pvp', 'bot'] },
    },
    select: {
      id: true, opponentType: true, player2Id: true, matchType: true, playedAt: true,
      player2RatingBefore: true, interactiveActives: true, player2: { select: { userId: true } },
    },
    orderBy: { playedAt: 'asc' },
    take: 20,
  })
  const abandoned = stale.filter((m) => {
    const dice = (m.interactiveActives as unknown as DiceSnapshot)?.dice
    if (dice?.finished !== true) return true   // walked away mid-duel
    return dice.winner === 'o'                 // lost, never called /complete
  })
  if (abandoned.length === 0) return 0

  // Config goes through the global client: read it before any transaction.
  const elo = await getEloConfig()
  let forfeited = 0
  for (const match of abandoned) {
    if ((await settleAsLoss(db, match, characterId, elo, now)) !== null) forfeited++
  }

  if (forfeited > 0) {
    console.warn(`[pvp] forfeited ${forfeited} abandoned match(es) for character ${characterId}`)
  }
  return forfeited
}

type ForfeitMatch = {
  id: string
  opponentType: string | null
  player2Id: string | null
  player2RatingBefore: number
  matchType?: string | null
  playedAt: Date
  player2: { userId: string } | null
}
type EloConfig = Awaited<ReturnType<typeof getEloConfig>>

/**
 * Closes one open duel as the attacker's loss: rating (same Elo as
 * /pvp/match/complete; the bot loss is the asymmetric 10 %; past the day's rated
 * fights with this rival it stays, lib/game/rated-fights.ts), losses and loss
 * streak up, win streak reset, no gold or XP. Returns the attacker's rating
 * before and after, or null when the match was no longer open.
 */
export async function settleAsLoss(
  db: PrismaClient,
  match: ForfeitMatch,
  characterId: string,
  elo: EloConfig,
  now: Date = new Date(),
): Promise<{ before: number; after: number } | null> {
  const kFor = (calibrationGames: number) =>
    calibrationGames < elo.CALIBRATION_GAMES ? elo.K_CALIBRATION : elo.K_DEFAULT

  return db.$transaction(async (tx) => {
    const rows = await tx.$queryRaw<Array<{
      pvp_rating: number; pvp_calibration_games: number; user_id: string
    }>>`SELECT pvp_rating, pvp_calibration_games, user_id FROM characters WHERE id = ${characterId} FOR UPDATE`
    const attacker = rows[0]
    if (!attacker) return null

    // A friendly duel has nothing at stake: walking out just closes it.
    if (match.matchType === FRIENDLY_MATCH_TYPE) {
      const closed = await tx.pvpMatch.updateMany({
        where: { id: match.id, status: 'in_progress' },
        data: { status: 'completed', winnerId: match.player2Id, loserId: characterId, goldReward: 0, xpReward: 0 },
      })
      return closed.count === 1 ? { before: attacker.pvp_rating, after: attacker.pvp_rating } : null
    }

    // The fight of a place beyond the wall: walking out loses its go and
    // nothing of the arena (lib/game/deed-duel.ts).
    if (match.matchType === DEED_MATCH_TYPE) {
      const closed = await tx.pvpMatch.updateMany({
        where: { id: match.id, status: 'in_progress' },
        data: { status: 'completed', winnerId: match.player2Id, loserId: characterId, goldReward: 0, xpReward: 0 },
      })
      if (closed.count !== 1) return null
      const go = await findDuelGo(tx, characterId, match.id)
      if (go && go.status === 'pending') {
        await tx.minigameSession.update({
          where: { id: go.id },
          data: { status: 'lost', claimedGold: 0, claimedAt: now, result: { win: false, share: 0, xp: 0 } },
        })
      }
      return { before: attacker.pvp_rating, after: attacker.pvp_rating }
    }

    const rated = await ratingMoves(tx, {
      id: match.id, playedAt: match.playedAt, player1Id: characterId,
      attackerUserId: attacker.user_id, rivalUserId: match.player2?.userId ?? null,
    }, elo.RATED_PER_RIVAL_PER_DAY)

    const k = kFor(attacker.pvp_calibration_games)
    let ratingAfter: number
    if (!rated) {
      ratingAfter = attacker.pvp_rating
    } else if (match.opponentType === 'bot') {
      // Same asymmetric bot loss as /pvp/match/complete.
      ratingAfter = Math.max(0, attacker.pvp_rating - Math.round(k * 0.1))
    } else {
      const expected = 1 / (1 + Math.pow(10, (match.player2RatingBefore - attacker.pvp_rating) / 400))
      ratingAfter = Math.max(0, Math.round(attacker.pvp_rating + k * (0 - expected)))
    }

    const closed = await tx.pvpMatch.updateMany({
      where: { id: match.id, status: 'in_progress' },
      data: {
        status: 'completed',
        winnerId: match.opponentType === 'pvp' ? match.player2Id : null,
        loserId: characterId,
        ...(rated ? { player1RatingAfter: ratingAfter } : {}),
        goldReward: 0,
        xpReward: 0,
      },
    })
    if (closed.count !== 1) return null

    // A challenge accepted as a dice duel closes with it: the challenger
    // sees it lost by the one who walked out (lib/game/pvp-match-kind.ts).
    if (match.matchType === 'challenge') {
      await tx.challenge.updateMany({
        where: { matchId: match.id, status: 'accepted' },
        data: { status: 'completed', completedAt: now },
      })
    }

    await tx.character.update({
      where: { id: characterId },
      data: {
        pvpLosses: { increment: 1 },
        pvpLossStreak: { increment: 1 },
        pvpWinStreak: 0,
        ...(rated ? { pvpRating: ratingAfter, pvpCalibrationGames: { increment: 1 } } : {}),
      },
    })
    return { before: attacker.pvp_rating, after: ratingAfter }
  })
}

export type ForfeitNowResult =
  | { ok: true; ratingBefore: number; ratingAfter: number }
  | { ok: false; status: 404 | 409; error: string }

/**
 * The player left an arena duel (2026-12-19, Art: "leaving the fight loses it"):
 * settle it as a loss right now instead of at the next start. A duel the
 * player already won is refused — /pvp/match/complete pays it.
 */
export async function forfeitMatchNow(
  db: PrismaClient,
  matchId: string,
  characterId: string,
): Promise<ForfeitNowResult> {
  const match = await db.pvpMatch.findFirst({
    where: { id: matchId, player1Id: characterId },
    select: {
      id: true, status: true, opponentType: true, player2Id: true, matchType: true, playedAt: true,
      player2RatingBefore: true, interactiveActives: true, player2: { select: { userId: true } },
    },
  })
  if (!match) return { ok: false, status: 404, error: 'Match not found' }
  if (match.status !== 'in_progress') return { ok: false, status: 409, error: 'Match is not in progress' }
  if (match.opponentType !== 'pvp' && match.opponentType !== 'bot') {
    return { ok: false, status: 409, error: 'Only arena duels can be forfeited' }
  }
  const dice = (match.interactiveActives as unknown as DiceSnapshot)?.dice
  if (dice?.finished === true && dice.winner === 'p') {
    return { ok: false, status: 409, error: 'Match already won' }
  }
  const elo = await getEloConfig()
  const settled = await settleAsLoss(db, match, characterId, elo)
  if (!settled) return { ok: false, status: 409, error: 'Match is not in progress' }
  return { ok: true, ratingBefore: settled.before, ratingAfter: settled.after }
}
