// =============================================================================
// thread-fights.ts — the fights two heroes had, told in their letters
// =============================================================================
//
// A conversation showed the letters and, in its header, the head-to-head count
// ("3 – 0"), but not one of the fights the count was made of (Art, 2026-12-31:
// "in the chat I do not see that we fought, nor how it ended"). The thread of
// /api/social/messages now carries them beside the letters, each told from the
// reader's side; the app lays them between the letters by their time.
//
// The same fights the header counts (/api/social/relationship), minus the ones
// still being fought: the Crossroads has no witnesses, so its fights are in
// nobody's thread either.

import type { PrismaClient } from '@prisma/client'
import { DEED_MATCH_TYPE } from './deed-duel'
import { pvpMatchKind } from './pvp-match-kind'

/** Fights shown in one thread, the newest ones. */
export const THREAD_FIGHTS_SHOWN = 20

export type ThreadFightKind = 'ranked' | 'revenge' | 'challenge' | 'friendly'

export interface ThreadFight {
  id: string
  /** From the reader's side. */
  outcome: 'won' | 'lost' | 'draw'
  kind: ThreadFightKind
  /** The reader opened the fight: attacked, took the revenge, opened the friend's link. */
  mine: boolean
  /** The reader's own rating, after minus before. */
  ratingChange: number
  /** What the reader was paid. Null where the row does not say (the other side's pay). */
  gold: number | null
  playedAt: Date
}

export interface ThreadFightRow {
  id: string
  player1Id: string
  winnerId: string | null
  loserId: string | null
  player1RatingBefore: number
  player1RatingAfter: number
  player2RatingBefore: number
  player2RatingAfter: number
  goldReward: number
  matchType: string
  isRevenge: boolean
  playedAt: Date
}

/**
 * One fight as its reader sees it.
 *
 * Whose gold the row holds depends on the fight: an arena fight or a revenge
 * keeps what the attacker (player 1) was paid, win or loss; a challenge keeps
 * the winner's pay (/pvp/match/complete, "a challenge row carries the winner's
 * pay"); a friendly duel pays nobody. Anyone else's pay is not the reader's to
 * be shown as his own.
 */
export function tellFight(row: ThreadFightRow, readerId: string): ThreadFight {
  const mine = row.player1Id === readerId
  const outcome: ThreadFight['outcome'] =
    row.winnerId === readerId ? 'won'
    : row.loserId === readerId || row.winnerId !== null ? 'lost'
    : 'draw'

  const found = pvpMatchKind(row.matchType, row.isRevenge)
  const kind: ThreadFightKind = found === 'deed' ? 'ranked' : found

  const ratingChange = mine
    ? row.player1RatingAfter - row.player1RatingBefore
    : row.player2RatingAfter - row.player2RatingBefore

  let gold: number | null = null
  if (kind === 'friendly') gold = 0
  else if (kind === 'challenge') gold = outcome === 'won' ? row.goldReward : null
  else if (mine) gold = row.goldReward

  return { id: row.id, outcome, kind, mine, ratingChange, gold, playedAt: row.playedAt }
}

/** The pair's finished fights, oldest first, as `readerId` sees them. */
export async function threadFights(
  db: Pick<PrismaClient, 'pvpMatch'>,
  readerId: string,
  otherId: string,
): Promise<ThreadFight[]> {
  const rows = await db.pvpMatch.findMany({
    where: {
      AND: [
        {
          OR: [
            { player1Id: readerId, player2Id: otherId },
            { player1Id: otherId, player2Id: readerId },
          ],
        },
        // A fight still on the table has no winner yet: it would read as a draw.
        // Legacy rows may carry a NULL status; they are finished fights.
        { OR: [{ status: null }, { status: { not: 'in_progress' } }] },
        { matchType: { not: DEED_MATCH_TYPE } },
      ],
    },
    select: {
      id: true,
      player1Id: true,
      winnerId: true,
      loserId: true,
      player1RatingBefore: true,
      player1RatingAfter: true,
      player2RatingBefore: true,
      player2RatingAfter: true,
      goldReward: true,
      matchType: true,
      isRevenge: true,
      playedAt: true,
    },
    orderBy: { playedAt: 'desc' },
    take: THREAD_FIGHTS_SHOWN,
  })
  return rows.reverse().map((row) => tellFight(row, readerId))
}
