// =============================================================================
// milestones.ts — Level milestone rewards (one-time per ACCOUNT)
//
// Major milestones (10, 15, 20, 25, 30, 35, 40, 50) carry a title and the big
// payout. The 2026-10-14 balance batch tripled the XP curve, which turned the
// gaps between them (16–19, 22–24, 26–29, 31–34, 36–39, 41–44, 46–49) into
// multi-day stretches where a level-up gave 3 stat points and nothing else.
// Minor milestones (12, 18, 22, 27, 32, 37, 42, 45, 47) fill those gaps with a
// small, gem-leaning drip, so the ladder pays out every 2–3 levels. They carry
// no title. Totals over 1→50: majors 34 500 gold / 520 gems, minors
// 13 000 gold / 185 gems — the minor drip is ~38% of the majors' gold,
// deliberately small so the ladder does not become a gold faucet
// (gold surplus was the audit's finding; gems were the scarce currency).
// =============================================================================

import { Prisma, PrismaClient } from '@prisma/client'
import { walletNote } from '@/lib/wallet-ledger'

export interface MilestoneReward {
  gold: number
  gems: number
  title?: string  // flavor title unlocked at this milestone
  description: string
}

export interface MilestoneDefinition {
  level: number
  reward: MilestoneReward
}

// --- Milestone Definitions ---

export const MILESTONES: MilestoneDefinition[] = [
  {
    level: 10,
    reward: {
      gold: 1000,
      gems: 20,
      title: 'Adventurer',
      description: 'You have proven yourself worthy. The realm takes notice.',
    },
  },
  {
    level: 12,
    reward: {
      gold: 400,
      gems: 10,
      description: 'The road ahead is long. A small purse for the journey.',
    },
  },
  {
    level: 15,
    reward: {
      gold: 1500,
      gems: 25,
      title: 'Veteran',
      description: 'Battle-hardened and ready for greater challenges.',
    },
  },
  {
    level: 18,
    reward: {
      gold: 600,
      gems: 10,
      description: 'Scars are starting to tell a story.',
    },
  },
  {
    level: 20,
    reward: {
      gold: 2500,
      gems: 40,
      title: 'Champion',
      description: 'A true champion emerges from the ranks.',
    },
  },
  {
    level: 22,
    reward: {
      gold: 800,
      gems: 15,
      description: 'The arena remembers your name now.',
    },
  },
  {
    level: 25,
    reward: {
      gold: 3000,
      gems: 50,
      title: 'Warlord',
      description: 'Your legend spreads across the battlefield.',
    },
  },
  {
    level: 27,
    reward: {
      gold: 1000,
      gems: 15,
      description: 'Steel sharpened, resolve sharper.',
    },
  },
  {
    level: 30,
    reward: {
      gold: 4000,
      gems: 60,
      title: 'Overlord',
      description: 'Few dare challenge your authority.',
    },
  },
  {
    level: 32,
    reward: {
      gold: 1200,
      gems: 20,
      description: 'Halfway to the summit, and still climbing.',
    },
  },
  {
    level: 35,
    reward: {
      gold: 5000,
      gems: 75,
      title: 'Grandmaster',
      description: 'Mastery of combat achieved. The final trials await.',
    },
  },
  {
    level: 37,
    reward: {
      gold: 1500,
      gems: 20,
      description: 'Lesser fighters step aside when you pass.',
    },
  },
  {
    level: 40,
    reward: {
      gold: 7500,
      gems: 100,
      title: 'Mythic',
      description: 'Your name is whispered in legends.',
    },
  },
  {
    level: 42,
    reward: {
      gold: 2000,
      gems: 25,
      description: 'Beyond mythic, the air grows thin.',
    },
  },
  {
    level: 45,
    reward: {
      gold: 2500,
      gems: 30,
      description: 'The last stretch. Nothing is given here.',
    },
  },
  {
    level: 47,
    reward: {
      gold: 3000,
      gems: 40,
      description: 'Ascension is within reach.',
    },
  },
  {
    level: 50,
    reward: {
      gold: 10000,
      gems: 150,
      title: 'Ascended',
      description: 'You have transcended mortal limits.',
    },
  },
]

type MilestoneDb = PrismaClient | Prisma.TransactionClient

/** The root client can open its own transaction; a caller's transaction cannot. */
function isRootClient(db: MilestoneDb): db is PrismaClient {
  return typeof (db as Partial<PrismaClient>).$transaction === 'function'
}

/**
 * Check and award pending milestone rewards after a level-up.
 * Returns the list of milestones claimed (usually 0 or 1).
 *
 * `db` is the root client (the award runs in its own transaction) or the
 * caller's transaction (the award joins it). A caller inside a transaction
 * must pass that transaction: its reward has already locked the user's
 * wallet row, so an award on a transaction of its own waits on that lock
 * while the caller waits on the award — a deadlock until both time out
 * (P2028 on /api/dungeon-rush/v2/act, 2026-11-03).
 */
export async function checkAndAwardMilestones(
  db: MilestoneDb,
  characterId: string,
  currentLevel: number,
): Promise<{ level: number; reward: MilestoneReward }[]> {
  // Get character's userId for gem awards
  const char = await db.character.findUnique({
    where: { id: characterId },
    select: { userId: true },
  })
  if (!char) return []

  // Claimed milestones for this ACCOUNT. Rewards are account currency, so a
  // second character crossing L10 must not pay the wallet again.
  const claimed = await db.milestoneClaim.findMany({
    where: { userId: char.userId },
    select: { milestoneLevel: true },
  })
  const claimedLevels = new Set(claimed.map(c => c.milestoneLevel))

  // Find all unclaimed milestones at or below current level
  const pendingMilestones = MILESTONES.filter(
    m => m.level <= currentLevel && !claimedLevels.has(m.level),
  )

  if (pendingMilestones.length === 0) return []

  // Award all pending milestones in one transaction
  const award = async (tx: Prisma.TransactionClient) => {
    const awarded: { level: number; reward: MilestoneReward }[] = []
    let totalGold = 0
    let totalGems = 0

    for (const milestone of pendingMilestones) {
      // Claim record. The (user, level) unique is the real guard: two
      // characters of one account levelling at the same moment (two devices)
      // both pass the read above, and the second insert must lose quietly.
      // ON CONFLICT DO NOTHING rather than a caught P2002: a raised error
      // would abort the caller's transaction this may be part of.
      const { count } = await tx.milestoneClaim.createMany({
        data: [{ userId: char.userId, characterId, milestoneLevel: milestone.level }],
        skipDuplicates: true,
      })
      if (count === 0) continue

      totalGold += milestone.reward.gold
      totalGems += milestone.reward.gems
      awarded.push({ level: milestone.level, reward: milestone.reward })
    }

    // Bulk award gold and gems to user (account-level currency)
    const currencyUpdate: Record<string, { increment: number }> = {}
    if (totalGold > 0) currencyUpdate.gold = { increment: totalGold }
    if (totalGems > 0) currencyUpdate.gems = { increment: totalGems }
    if (Object.keys(currencyUpdate).length > 0) {
      await tx.user.update({
        where: { id: char.userId },
        data: { ...currencyUpdate, ...walletNote('milestone', characterId) },
      })
    }
    return awarded
  }

  return isRootClient(db) ? db.$transaction(award) : award(db)
}

/** How long after a level-up its payment is still news. */
const FRESH_MS = 10 * 60_000

/**
 * What this hero's last level-up has just paid the account: the milestones past
 * `fromLevel` claimed by him within the last minutes. Null when it paid nothing,
 * which is most levels, and every level of a second hero.
 *
 * The award itself happens inside whichever reward crossed the level (a fight, a
 * quest, the pass, a letter: twenty routes). The Level Up card asks here, once
 * for all of them: 1,000 gold and 20 gems used to land without a word.
 */
export async function freshMilestoneGift(
  prisma: PrismaClient,
  characterId: string,
  fromLevel: number,
  now: Date,
): Promise<{ gold: number; gems: number } | null> {
  const claims = await prisma.milestoneClaim.findMany({
    where: { characterId, milestoneLevel: { gt: fromLevel }, claimedAt: { gte: new Date(now.getTime() - FRESH_MS) } },
    select: { milestoneLevel: true },
  })
  const paid = MILESTONES.filter((m) => claims.some((c) => c.milestoneLevel === m.level))
  if (paid.length === 0) return null
  return {
    gold: paid.reduce((sum, m) => sum + m.reward.gold, 0),
    gems: paid.reduce((sum, m) => sum + m.reward.gems, 0),
  }
}

/**
 * Get all milestones with claim status for a character.
 */
export async function getMilestoneStatus(
  prisma: PrismaClient,
  characterId: string,
  currentLevel: number,
): Promise<{
  milestones: (MilestoneDefinition & { claimed: boolean; available: boolean })[]
}> {
  const char = await prisma.character.findUnique({
    where: { id: characterId },
    select: { userId: true },
  })
  const claimed = char
    ? await prisma.milestoneClaim.findMany({
        where: { userId: char.userId },
        select: { milestoneLevel: true },
      })
    : []
  const claimedLevels = new Set(claimed.map(c => c.milestoneLevel))

  return {
    milestones: MILESTONES.map(m => ({
      ...m,
      claimed: claimedLevels.has(m.level),
      available: m.level <= currentLevel && !claimedLevels.has(m.level),
    })),
  }
}
