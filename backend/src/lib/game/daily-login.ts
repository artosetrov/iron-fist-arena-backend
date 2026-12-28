// =============================================================================
// daily-login.ts — Daily login reward logic
// =============================================================================
//
// The tribute is the ACCOUNT's (2026-12-28, ECONOMY_RULES R6.7): one a day,
// whichever hero opens the chest, and one ladder of seven days for them all.
// Every claim writes the ladder into the rows of all the account's heroes, so
// it stays when one of them goes; when the last one has gone, the account's
// mark still says when the tribute was taken (account-day.ts).

import type { Prisma, PrismaClient } from '@prisma/client';
import { ACCOUNT_DAY, claimAccountAgain } from './account-day';
import { getDailyLoginRewardsConfig } from './live-config';
import { type DailyLoginRewardDef } from './balance';

/**
 * Minimum cooldown between daily login claims (20 hours).
 * Using 20h instead of 24h gives players a 4-hour flexibility window
 * so they can claim slightly earlier each day without losing their streak.
 * This prevents the old calendar-day exploit (claim at 23:59 + 00:01 UTC).
 */
const CLAIM_COOLDOWN_MS = 20 * 60 * 60 * 1000; // 20 hours

/**
 * Check whether the player is eligible to claim their daily login reward.
 * Returns true if 20+ hours have passed since the last claim, or if they
 * have never claimed before.
 *
 * Uses a fixed time cooldown (not calendar days) to prevent the midnight
 * UTC double-claim exploit.
 *
 * @param lastClaimDate  The date/time of the last claim, or null if never claimed
 * @returns              Whether the player can claim today
 */
export function canClaimDailyLogin(lastClaimDate: Date | null): boolean {
  if (!lastClaimDate) {
    return true;
  }

  const now = new Date();
  const elapsed = now.getTime() - lastClaimDate.getTime();

  return elapsed >= CLAIM_COOLDOWN_MS;
}

/**
 * Check whether the player's streak should be reset.
 * The streak resets if more than 48 hours have passed since the last claim,
 * meaning the player missed at least one full day.
 *
 * Uses fixed time comparison (not calendar days) for consistency with
 * the claim cooldown logic.
 *
 * @param lastClaimDate  The date/time of the last claim
 * @returns              Whether the streak should be reset to day 1
 */
export function shouldResetStreak(lastClaimDate: Date | null): boolean {
  if (!lastClaimDate) {
    return true;
  }

  const now = new Date();
  const elapsed = now.getTime() - lastClaimDate.getTime();
  const STREAK_RESET_MS = 48 * 60 * 60 * 1000; // 48 hours

  return elapsed >= STREAK_RESET_MS;
}

/**
 * Get the daily login reward for a given day in the cycle.
 *
 * Days cycle through the rewards from live config.
 *
 * @param day  The current streak day (1-based)
 * @returns    The reward definition for that day
 */
export async function getDailyReward(day: number): Promise<DailyLoginRewardDef> {
  const rewards = await getDailyLoginRewardsConfig();
  // Cycle through the reward table. `day` is 1-based; anything below that
  // (a fresh row before the first claim, a reset) reads as day 1 instead of
  // `rewards[-1]` → undefined.
  const safeDay = Number.isFinite(day) && day >= 1 ? Math.floor(day) : 1;
  const index = ((safeDay - 1) % rewards.length);
  return rewards[index];
}

type Reader = PrismaClient | Prisma.TransactionClient;

/** Where the account stands on the ladder. `currentDay` is the next day to claim. */
export interface Tribute {
  currentDay: number;
  streak: number;
  totalClaims: number;
  lastClaimDate: Date | null;
}

/**
 * One ladder out of the heroes' rows and the account's mark. The rows only
 * differ from before the tribute was the account's, or after two accounts were
 * joined: then the longest streak still running is kept, and the latest claim
 * counts whoever made it.
 */
export function joinTribute(rows: readonly Tribute[], markedAt: Date | null): Tribute {
  const claimed = rows.filter((r) => r.lastClaimDate !== null);
  const running = claimed.filter((r) => !shouldResetStreak(r.lastClaimDate));
  const best = running.length > 0
    ? running.reduce((a, b) => (b.streak > a.streak ? b : a))
    : claimed.reduce<Tribute | null>((a, b) => (a === null || b.lastClaimDate! > a.lastClaimDate! ? b : a), null);
  const dates = [...claimed.map((r) => r.lastClaimDate!), ...(markedAt ? [markedAt] : [])];
  return {
    currentDay: best?.currentDay ?? 1,
    streak: best?.streak ?? 0,
    totalClaims: Math.max(0, ...rows.map((r) => r.totalClaims)),
    lastClaimDate: dates.length > 0 ? new Date(Math.max(...dates.map((d) => d.getTime()))) : null,
  };
}

/** The account's tribute as it stands, for whichever hero asks. */
export async function loadTribute(db: Reader, userId: string): Promise<Tribute> {
  const [rows, mark] = await Promise.all([
    db.dailyLoginReward.findMany({
      where: { character: { userId } },
      select: { currentDay: true, streak: true, totalClaims: true, lastClaimDate: true },
    }),
    db.milestoneClaim.findUnique({
      where: { userId_milestoneLevel: { userId, milestoneLevel: ACCOUNT_DAY.tribute } },
      select: { claimedAt: true },
    }),
  ]);
  return joinTribute(rows, mark?.claimedAt ?? null);
}

/**
 * Takes today's tribute for the account and moves every hero's ladder on. Null
 * when it was taken less than a claim's cooldown ago. The reward itself is paid
 * by the caller, in the same transaction.
 */
export async function takeTribute(
  tx: Prisma.TransactionClient, userId: string, now: Date,
): Promise<{ day: number; resetStreak: boolean; after: Tribute } | null> {
  // The heroes' rows, then the wallet's: the order every payout locks them in.
  const heroes = await tx.character.findMany({ where: { userId }, select: { id: true }, orderBy: { id: 'asc' } });
  await tx.dailyLoginReward.createMany({ data: heroes.map((h) => ({ characterId: h.id })), skipDuplicates: true });
  await tx.$queryRawUnsafe(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, userId);

  const before = await loadTribute(tx, userId);
  if (!canClaimDailyLogin(before.lastClaimDate)) return null;
  if (!(await claimAccountAgain(tx, userId, ACCOUNT_DAY.tribute, now, new Date(now.getTime() - CLAIM_COOLDOWN_MS)))) return null;

  const resetStreak = shouldResetStreak(before.lastClaimDate);
  const day = resetStreak ? 1 : before.currentDay;
  const after: Tribute = {
    // Seven days, then the first again.
    currentDay: (day % 7) + 1,
    streak: resetStreak ? 1 : before.streak + 1,
    totalClaims: before.totalClaims + 1,
    lastClaimDate: now,
  };
  await tx.dailyLoginReward.updateMany({ where: { characterId: { in: heroes.map((h) => h.id) } }, data: after });
  return { day, resetStreak, after };
}
