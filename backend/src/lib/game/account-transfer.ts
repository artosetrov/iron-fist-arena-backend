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
