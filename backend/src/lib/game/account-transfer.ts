// =============================================================================
// account-transfer.ts: what belongs to the ACCOUNT, not to a hero, and has to
// move when a guest binds to an Apple or Google account
// =============================================================================
//
// That bind makes a new user row and deletes the guest's, and every table here
// cascades from it. Until 2026-12-27 none of the four was moved: the shared
// chest and all it held were deleted with the guest, and so were the marks of
// what the account had already been paid, so milestones could be claimed twice.

import type { Prisma } from '@prisma/client'
import { ACCOUNT_DAY } from './account-day'
import { ACCOUNT_ONCE, questAccountOnceKey } from './account-once'
import { DUNGEON_LAPS } from './balance'
import { MILESTONES } from './milestones'
import { REFERRAL_BONUS, TUTORIAL_FIGHT_REWARDS, TUTORIAL_QUESTS, WELCOME_GIFT } from './tutorial'

interface Purse { gold: number; gems: number }

const QUEST_GOLD = new Map(TUTORIAL_QUESTS.flatMap((q) => {
  const key = questAccountOnceKey(q.id)
  return key ? [[ACCOUNT_ONCE[key] as number, q.rewards.gold ?? 0] as const] : []
}))

/** What a reward paid once per account was worth, told from its mark (account-once.ts). */
export function onceWorth(mark: number): Purse {
  const milestone = MILESTONES.find((m) => m.level === mark)
  if (milestone) return { gold: milestone.reward.gold, gems: milestone.reward.gems }
  if (mark === ACCOUNT_ONCE.welcomeGold) return { gold: WELCOME_GIFT.baseGold, gems: 0 }
  if (mark === ACCOUNT_ONCE.referredBonusGold) return { gold: REFERRAL_BONUS.extraGold, gems: 0 }
  if (mark === ACCOUNT_ONCE.scriptedFightGold) return { gold: TUTORIAL_FIGHT_REWARDS.gold, gems: 0 }
  if (QUEST_GOLD.has(mark)) return { gold: QUEST_GOLD.get(mark)!, gems: 0 }
  // The crystal in a boss's room, and the one hidden on the way.
  if (mark <= -2000 && mark > -4000) return { gold: 0, gems: 1 }
  if (mark <= -4000 && mark > -6000) return { gold: 0, gems: DUNGEON_LAPS.FIND_GEMS }
  return { gold: 0, gems: 0 }
}

/**
 * What a guest's purse adds to the account he joins. The first guest brings all
 * of it. From the second on, what both were paid once stays behind: joined, they
 * are one account, and it has had its welcome gold. One who has bought something
 * keeps every coin. Call it with both wallets locked, before the marks are moved.
 */
export async function purseToJoin(
  tx: Prisma.TransactionClient, guest: { id: string } & Purse, toUserId: string,
): Promise<Purse> {
  const theirs = await tx.milestoneClaim.findMany({ where: { userId: toUserId }, select: { milestoneLevel: true } })
  const had = new Set(theirs.map((m) => m.milestoneLevel))
  if (!had.has(ACCOUNT_DAY.guestJoined)) return { gold: guest.gold, gems: guest.gems }
  if ((await tx.iapTransaction.count({ where: { userId: guest.id } })) > 0) return { gold: guest.gold, gems: guest.gems }

  const his = await tx.milestoneClaim.findMany({ where: { userId: guest.id }, select: { milestoneLevel: true } })
  const twice = his.filter((m) => had.has(m.milestoneLevel)).map((m) => onceWorth(m.milestoneLevel))
  return {
    gold: Math.max(0, guest.gold - twice.reduce((sum, t) => sum + t.gold, 0)),
    gems: Math.max(0, guest.gems - twice.reduce((sum, t) => sum + t.gems, 0)),
  }
}

export async function moveAccountBelongings(tx: Prisma.TransactionClient, fromUserId: string, toUserId: string) {
  // The things in the chest.
  await tx.stashItem.updateMany({ where: { userId: fromUserId }, data: { userId: toUserId } })

  // The chest itself: the bigger of the two.
  const [chest, theirChest] = await Promise.all([
    tx.stashChest.findUnique({ where: { userId: fromUserId } }),
    tx.stashChest.findUnique({ where: { userId: toUserId } }),
  ])
  if (chest && theirChest) {
    if (chest.tier > theirChest.tier) {
      await tx.stashChest.update({ where: { userId: toUserId }, data: { tier: chest.tier } })
    }
  } else if (chest) {
    await tx.stashChest.update({ where: { userId: fromUserId }, data: { userId: toUserId } })
  }

  // Items found. Both sides may know the same one: copy what is new, the rest goes with the guest.
  const found = await tx.itemDiscovery.findMany({ where: { userId: fromUserId } })
  if (found.length > 0) {
    await tx.itemDiscovery.createMany({
      data: found.map((f) => ({ userId: toUserId, catalogId: f.catalogId, foundAt: f.foundAt })),
      skipDuplicates: true,
    })
  }

  // What the account was paid: the rewards of a kind that comes once (milestones,
  // welcome gold, starter quests, crystals) and when it last took each daily one.
  // Of two dates of a daily one the later stands, or joining would give the day back.
  const [paid, theirs] = await Promise.all([
    tx.milestoneClaim.findMany({ where: { userId: fromUserId } }),
    tx.milestoneClaim.findMany({ where: { userId: toUserId }, select: { milestoneLevel: true, claimedAt: true } }),
  ])
  if (paid.length > 0) {
    await tx.milestoneClaim.createMany({
      data: paid.map((p) => ({
        userId: toUserId, characterId: p.characterId, milestoneLevel: p.milestoneLevel, claimedAt: p.claimedAt,
      })),
      skipDuplicates: true,
    })
  }
  const takenAt = new Map(theirs.map((t) => [t.milestoneLevel, t.claimedAt]))
  for (const p of paid) {
    const theirDate = takenAt.get(p.milestoneLevel)
    if (theirDate === undefined || theirDate >= p.claimedAt) continue
    await tx.milestoneClaim.updateMany({
      where: { userId: toUserId, milestoneLevel: p.milestoneLevel }, data: { claimedAt: p.claimedAt },
    })
  }
}
