import type { Prisma } from '@prisma/client'

export const REVENGE_USED = 'REVENGE_USED'

/**
 * Takes a revenge entry inside the transaction that pays for it. The check a
 * route makes on read is only a fast exit: parallel requests all pass it, and
 * each one used to pay the revenge gold and rating. Only the request that
 * flips `isUsed` goes on; the others throw and roll back.
 */
export async function claimRevenge(
  tx: Prisma.TransactionClient,
  revengeId: string,
  victimId: string,
  now: Date,
): Promise<void> {
  const claimed = await tx.revengeQueue.updateMany({
    where: { id: revengeId, victimId, isUsed: false, expiresAt: { gt: now } },
    data: { isUsed: true },
  })
  if (claimed.count !== 1) throw new Error(REVENGE_USED)
}
