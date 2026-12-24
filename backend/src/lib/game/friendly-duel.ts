// =============================================================================
// friendly-duel.ts — a duel opened from a friend's link
// =============================================================================
//
// A hero shares https://www.hexboundapp.com/duel/<code>, where <code> is the
// hero's referral code. Whoever opens it in the app fights that hero on the
// dice board: /pvp/match/start with `friend_code`, match type `friendly`.
//
// The rules, all of them here and in the friendly branch of /match/complete:
//   - even sides: both fight with the opener's HP, hit and speed, no runes and
//     no lifesteal, so a new hero has a real chance against a level 50 one;
//   - nothing at stake: no rating, record, gold, XP, loot, wear, stamina or HP.
//     A link can be opened by anyone, so it must never pay anyone.

import type { PrismaClient } from '@prisma/client'

export const FRIENDLY_MATCH_TYPE = 'friendly'

/** Friendly duels one hero may open per UTC day (each one mails its owner). */
export const FRIENDLY_DUELS_PER_DAY = 20

/** The same cap the friends list enforces (api/social/friends). */
const MAX_FRIENDS = 50

export interface EvenSide {
  maxHp: number
  hit: number
  agi: number
}

/**
 * Both sides of a friendly duel. `mirrorHit` is what the opener deals to a copy
 * of themselves, so the fight lasts as long as an even one at their level.
 */
export function evenSides(opener: { maxHp: number; agi: number }, mirrorHit: number): EvenSide {
  return { maxHp: opener.maxHp, hit: Math.max(1, mirrorHit), agi: opener.agi }
}

export function utcDayStart(now: Date): Date {
  return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()))
}

export async function friendlyDuelsToday(
  db: Pick<PrismaClient, 'pvpMatch'>,
  characterId: string,
  now: Date,
): Promise<number> {
  return db.pvpMatch.count({
    where: { player1Id: characterId, matchType: FRIENDLY_MATCH_TYPE, playedAt: { gte: utcDayStart(now) } },
  })
}

/** True when either hero has blocked the other. */
export async function isBlockedPair(
  db: Pick<PrismaClient, 'friendship'>,
  a: string,
  b: string,
): Promise<boolean> {
  const row = await db.friendship.findFirst({
    where: { status: 'blocked', OR: [{ userId: a, friendId: b }, { userId: b, friendId: a }] },
    select: { id: true },
  })
  return row !== null
}

/**
 * One hero shared the link and the other opened it: that is both sides saying
 * yes, so they become allies. A pending request between them is accepted. A
 * block or a full list on either side leaves things as they are.
 */
export async function befriendFromLink(
  db: Pick<PrismaClient, 'friendship'>,
  openerId: string,
  ownerId: string,
): Promise<'already' | 'accepted' | 'created' | 'skipped'> {
  const rows = await db.friendship.findMany({
    where: { OR: [{ userId: openerId, friendId: ownerId }, { userId: ownerId, friendId: openerId }] },
    select: { id: true, status: true },
  })
  if (rows.some((r) => r.status === 'blocked')) return 'skipped'
  if (rows.some((r) => r.status === 'accepted')) return 'already'

  const accepted = (id: string) =>
    db.friendship.count({ where: { OR: [{ userId: id }, { friendId: id }], status: 'accepted' } })
  const [mine, theirs] = await Promise.all([accepted(openerId), accepted(ownerId)])
  if (mine >= MAX_FRIENDS || theirs >= MAX_FRIENDS) return 'skipped'

  const pending = rows.find((r) => r.status === 'pending')
  if (pending) {
    await db.friendship.update({ where: { id: pending.id }, data: { status: 'accepted' } })
    return 'accepted'
  }
  await db.friendship.upsert({
    where: { userId_friendId: { userId: ownerId, friendId: openerId } },
    create: { userId: ownerId, friendId: openerId, status: 'accepted' },
    update: { status: 'accepted' },
  })
  return 'created'
}
