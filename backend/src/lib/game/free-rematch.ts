// =============================================================================
// free-rematch.ts — a duel lost by a hair can be fought again for free
//
// The rival had under FREE_REMATCH.HP_FRACTION of his health left: once a UTC
// day the same duel opens again at no cost (no stamina, no free-fight slot).
// Everything else about it is an ordinary arena fight. ECONOMY_RULES R6.3.
//
// The lost match itself carries the mark that its rematch is spent
// (`interactiveActives.free_rematch`), so no table or column is needed. The
// spending is done under the hero's row lock in /pvp/match/start.
// =============================================================================

import type { Prisma, PrismaClient } from '@prisma/client'
import { FREE_REMATCH } from './balance'

/** The pvp_matches columns a rematch is judged by. */
export const REMATCH_SELECT = {
  id: true, player1Id: true, player2Id: true, botKey: true, opponentType: true,
  matchType: true, status: true, loserId: true, updatedAt: true, interactiveActives: true,
} as const

export interface LostMatch {
  id: string
  player1Id: string
  player2Id: string | null
  botKey: string | null
  opponentType: string | null
  matchType: string
  status: string | null
  loserId: string | null
  updatedAt: Date
  interactiveActives: unknown
}

interface Actives {
  dice?: { finished?: boolean; o?: { hp?: number; maxHp?: number } }
  free_rematch?: boolean
}

/** Fought to the end on dice, and the rival was nearly down. Walking out is not a close loss. */
export function isCloseLoss(actives: unknown): boolean {
  const dice = (actives as Actives | null)?.dice
  const hp = dice?.o?.hp ?? 0
  const maxHp = dice?.o?.maxHp ?? 0
  return dice?.finished === true && hp > 0 && maxHp > 0 && hp / maxHp < FREE_REMATCH.HP_FRACTION
}

/** Only the arena's own fights: no revenge, challenge, friendly duel or deed. */
export function isRematchKind(match: Pick<LostMatch, 'opponentType' | 'matchType'>): boolean {
  return (match.opponentType === 'pvp' && match.matchType === 'ranked') || match.opponentType === 'bot'
}

/** May this lost match be fought again for free, against this rival, now? The daily limit is asked apart. */
export function isFreeRematchOf(match: LostMatch | null, characterId: string, opponentId: string, now: Date): boolean {
  if (!match || match.player1Id !== characterId || match.status !== 'completed' || match.loserId !== characterId) return false
  if (!isRematchKind(match)) return false
  if ((match.opponentType === 'bot' ? match.botKey : match.player2Id) !== opponentId) return false
  if ((match.interactiveActives as Actives | null)?.free_rematch) return false
  if (now.getTime() - match.updatedAt.getTime() > FREE_REMATCH.WINDOW_MS) return false
  return isCloseLoss(match.interactiveActives)
}

/** Has the hero had today's free rematch? Counted by the UTC day the lost duel began. */
export async function freeRematchSpentToday(
  db: PrismaClient | Prisma.TransactionClient,
  characterId: string,
  now: Date,
): Promise<boolean> {
  const day = new Date(now)
  day.setUTCHours(0, 0, 0, 0)
  const spent = await db.pvpMatch.findFirst({
    where: { player1Id: characterId, playedAt: { gte: day }, interactiveActives: { path: ['free_rematch'], equals: true } },
    select: { id: true },
  })
  return spent !== null
}

/**
 * Spends the rematch of `matchId`. False when there is none to spend. Call it
 * with the hero's row locked, or two taps open two free duels.
 */
export async function spendFreeRematch(
  tx: Prisma.TransactionClient,
  matchId: string,
  characterId: string,
  opponentId: string,
  now: Date,
): Promise<boolean> {
  const match = await tx.pvpMatch.findUnique({ where: { id: matchId }, select: REMATCH_SELECT })
  if (!match || !isFreeRematchOf(match, characterId, opponentId, now)) return false
  if (await freeRematchSpentToday(tx, characterId, now)) return false
  await tx.pvpMatch.update({
    where: { id: matchId },
    data: {
      interactiveActives: { ...(match.interactiveActives as object), free_rematch: true } as unknown as Prisma.InputJsonValue,
    },
  })
  return true
}
