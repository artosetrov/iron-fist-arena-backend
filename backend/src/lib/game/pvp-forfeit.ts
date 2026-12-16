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
// Only duels that were NOT played to the end are forfeited. A finished dice
// duel whose /complete never arrived (network died on the result screen) stays
// open: /complete can still settle it with the real winner.
//
// The defender gains nothing from a forfeit, so this cannot be used to farm
// rating for a second account.

import type { PrismaClient } from '@prisma/client'
import { getEloConfig } from './live-config'

type DiceSnapshot = { dice?: { finished?: boolean } } | null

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
      opponentType: { in: ['pvp', 'bot'] },
    },
    select: {
      id: true, opponentType: true, player2Id: true,
      player2RatingBefore: true, interactiveActives: true,
    },
    orderBy: { playedAt: 'asc' },
    take: 20,
  })
  const abandoned = stale.filter(
    (m) => (m.interactiveActives as unknown as DiceSnapshot)?.dice?.finished !== true,
  )
  if (abandoned.length === 0) return 0

  // Config goes through the global client: read it before any transaction.
  const elo = await getEloConfig()
  const kFor = (calibrationGames: number) =>
    calibrationGames < elo.CALIBRATION_GAMES ? elo.K_CALIBRATION : elo.K_DEFAULT

  let forfeited = 0
  for (const match of abandoned) {
    const settled = await db.$transaction(async (tx) => {
      const rows = await tx.$queryRaw<Array<{
        pvp_rating: number; pvp_calibration_games: number
      }>>`SELECT pvp_rating, pvp_calibration_games FROM characters WHERE id = ${characterId} FOR UPDATE`
      const attacker = rows[0]
      if (!attacker) return false

      const k = kFor(attacker.pvp_calibration_games)
      let ratingAfter: number
      if (match.opponentType === 'bot') {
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
          player1RatingAfter: ratingAfter,
          goldReward: 0,
          xpReward: 0,
        },
      })
      if (closed.count !== 1) return false

      await tx.character.update({
        where: { id: characterId },
        data: {
          pvpRating: ratingAfter,
          pvpLosses: { increment: 1 },
          pvpLossStreak: { increment: 1 },
          pvpWinStreak: 0,
          pvpCalibrationGames: { increment: 1 },
        },
      })
      return true
    })
    if (settled) forfeited++
  }

  if (forfeited > 0) {
    console.warn(`[pvp] forfeited ${forfeited} abandoned match(es) for character ${characterId}`)
  }
  return forfeited
}
