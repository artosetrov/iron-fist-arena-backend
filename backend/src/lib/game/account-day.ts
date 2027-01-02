// =============================================================================
// account-day.ts — what an ACCOUNT gets again every day, not each of its heroes
// =============================================================================
//
// Gold and gems live on the account (User); heroes come and go. So the account
// itself has to remember that a daily reward was taken: a row of the hero who
// took it is gone the day he is.
//
// The memory is one milestone_claims row per reward, as for the rewards paid
// once (account-once.ts), and `claimed_at` says when it was taken last. Taking
// it again moves the date, so the table does not grow, and the unique key
// (user_id, milestone_level) is the guard, so it ships without a migration.
//
// Every mark is a negative number of its own, below all of account-once.ts.
// Never renumber one and never give one away twice (tests/lib/account-day.test.ts).

import type { Prisma, PrismaClient } from '@prisma/client'

type Reader = PrismaClient | Prisma.TransactionClient

export const ACCOUNT_DAY = {
  /** The tavern's two gifts (tavern.ts). */
  tavernVial: -10_001,
  tavernFind: -10_002,
  /** The daily tribute (daily-login.ts). */
  tribute: -10_003,
  /** The gem of the week beyond the wall (world-finds.ts): taken again from Monday. */
  weekGem: -10_004,
  /** A guest joined to this account (account-transfer.ts). */
  guestJoined: -10_005,
  /** Grotmund's clean water and the blood of the Remembering (tavern-drinks.ts). */
  tavernWater: -10_006,
  tavernBlood: -10_007,
} as const

/** What an account does a few times a day: the first mark of each; the day's next ones lie below it. */
export const ACCOUNT_USES = {
  /** Rides of the Runaway Cart (runaway-cart-store.ts). */
  mineRide: -10_100,
  /** Heroes made (hero-slots.ts). */
  heroMade: -10_200,
} as const

/** No use may be allowed more often a day than there are marks for it. */
export const MOST_USES_A_DAY = 50

// The places beyond the wall, by `WorldDeed.mark`: when each paid last, and
// the notches the account has opened there (one mark a notch, kept for good).
const DEED_PAID = -11_000
const DEED_NOTCH = -12_000
const NOTCH_ROOM = 20
export const deedPaidMark = (place: number): number => DEED_PAID - place
export const deedNotchMark = (place: number, notch: number): number => DEED_NOTCH - place * NOTCH_ROOM - notch
/** Every notch mark there can be, as a where clause. */
export const ANY_NOTCH_MARK = { lt: DEED_NOTCH, gt: DEED_NOTCH - 100 * NOTCH_ROOM } as const
export function readNotchMark(mark: number): { place: number; notch: number } {
  const n = DEED_NOTCH - mark
  return { place: Math.floor(n / NOTCH_ROOM), notch: n % NOTCH_ROOM }
}

// What lies about beyond the wall (world-finds.ts): one mark for every place of every kind.
const ROAD_FIND = -14_000
const PLACES_ROOM = 10
export const roadFindMark = (kind: number, place: number): number => ROAD_FIND - kind * PLACES_ROOM - place

export function utcDayStart(now: Date): Date {
  return new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()))
}

/**
 * Takes what the account may have if it last had it before `before`. False when
 * it was taken since. Two claims at once give one: the unique key stops the
 * first pair ever, the row's own lock every pair after it.
 */
export async function claimAccountAgain(
  tx: Prisma.TransactionClient, userId: string, mark: number, now: Date, before: Date,
): Promise<boolean> {
  const first = await tx.milestoneClaim.createMany({
    data: [{ userId, milestoneLevel: mark, claimedAt: now }],
    skipDuplicates: true,
  })
  if (first.count === 1) return true
  const again = await tx.milestoneClaim.updateMany({
    where: { userId, milestoneLevel: mark, claimedAt: { lt: before } },
    data: { claimedAt: now },
  })
  return again.count === 1
}

/** Takes what the account may have once a UTC day. False when today's is gone. */
export function claimAccountDay(tx: Prisma.TransactionClient, userId: string, mark: number, now: Date): Promise<boolean> {
  return claimAccountAgain(tx, userId, mark, now, utcDayStart(now))
}

/** Which of these the account has taken today. */
export async function takenToday(db: Reader, userId: string, marks: readonly number[], now: Date): Promise<Set<number>> {
  const rows = await db.milestoneClaim.findMany({
    where: { userId, milestoneLevel: { in: [...marks] }, claimedAt: { gte: utcDayStart(now) } },
    select: { milestoneLevel: true },
  })
  return new Set(rows.map((r) => r.milestoneLevel))
}

/** How many of the day's uses are gone. `first`: one of ACCOUNT_USES. */
export function usesToday(db: Reader, userId: string, first: number, now: Date): Promise<number> {
  return db.milestoneClaim.count({
    where: { userId, milestoneLevel: { lte: first, gt: first - MOST_USES_A_DAY }, claimedAt: { gte: utcDayStart(now) } },
  })
}

/** Takes one of the day's uses. The caller holds the wallet's row: two at once would count the same. */
export async function claimAccountUse(
  tx: Prisma.TransactionClient, userId: string, first: number, perDay: number, now: Date,
): Promise<boolean> {
  const used = await usesToday(tx, userId, first, now)
  return used < Math.min(perDay, MOST_USES_A_DAY) && claimAccountDay(tx, userId, first - used, now)
}
