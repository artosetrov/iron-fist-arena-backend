// =============================================================================
// rated-fights.ts — how many fights with one rival move the rating in a day
// =============================================================================
//
// The rating is for beating different people. Of the arena fights one person
// opens against another in a UTC day the first few move it
// (ELO.RATED_PER_RIVAL_PER_DAY, live key `elo.rated_per_rival_per_day`). The
// rest are fights like any other: they pay, count as wins and losses, carry
// streaks and quests. Only the ratings of both stay where they are, and the
// calibration with them.
//
// People, not heroes: all the heroes of an account are one rival, and a
// person's own heroes share the count. Each side has a count of its own, so
// three attacks on you leave you three answers. The arena's bots have no
// account behind them: they are one rival between them, for each hero.
//
// A fight takes its place in the day when it is opened. The row is there from
// that moment, so it does not matter which fight is settled first.

import type { Prisma, PrismaClient } from '@prisma/client'
import { utcDayStart } from './account-day'
import { DEED_MATCH_TYPE } from './deed-duel'
import { FRIENDLY_MATCH_TYPE } from './friendly-duel'

type Reader = Pick<PrismaClient, 'pvpMatch'> | Pick<Prisma.TransactionClient, 'pvpMatch'>

/** Everything fought against a hero for the rating: the arena, a revenge, a challenge. */
const AGAINST_HEROES = {
  opponentType: 'pvp',
  matchType: { notIn: [FRIENDLY_MATCH_TYPE, DEED_MATCH_TYPE] },
} satisfies Prisma.PvpMatchWhereInput

export interface OpenedFight {
  id: string
  playedAt: Date
  /** The hero who opened it. */
  player1Id: string
  /** His account. */
  attackerUserId: string
  /** The rival's account; null for one of the arena's bots. */
  rivalUserId: string | null
}

/** Whether this fight is among the day's first with this rival, and so moves the rating. */
export async function ratingMoves(db: Reader, fight: OpenedFight, perDay: number): Promise<boolean> {
  // No usable limit: every fight moves the rating, as before there was one.
  if (!Number.isFinite(perDay)) return true
  const earlier = await db.pvpMatch.count({
    where: {
      ...(fight.rivalUserId
        ? { ...AGAINST_HEROES, player1: { userId: fight.attackerUserId }, player2: { userId: fight.rivalUserId } }
        : { opponentType: 'bot', player1Id: fight.player1Id }),
      playedAt: { gte: utcDayStart(fight.playedAt) },
      // Two opened in the same millisecond still have an order.
      OR: [
        { playedAt: { lt: fight.playedAt } },
        { playedAt: fight.playedAt, id: { lt: fight.id } },
      ],
    },
  })
  return earlier < perDay
}

/**
 * The accounts this person has had all of today's rated fights with. The arena
 * offers their heroes last (/pvp/opponents).
 */
export async function restingRivals(db: Reader, userId: string, now: Date, perDay: number): Promise<Set<string>> {
  if (!Number.isFinite(perDay)) return new Set()
  const opened = await db.pvpMatch.findMany({
    where: { ...AGAINST_HEROES, player1: { userId }, playedAt: { gte: utcDayStart(now) } },
    select: { player2: { select: { userId: true } } },
  })
  const fights = new Map<string, number>()
  for (const { player2 } of opened) {
    if (player2) fights.set(player2.userId, (fights.get(player2.userId) ?? 0) + 1)
  }
  return new Set([...fights].filter(([, n]) => n >= perDay).map(([rival]) => rival))
}
