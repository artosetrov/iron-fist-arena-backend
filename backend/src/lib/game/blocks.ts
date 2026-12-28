// =============================================================================
// blocks.ts: who does not want to hear from whom
// =============================================================================
//
// A block is written between two heroes and meant for a person. The one who is
// blocked gets past it neither with another hero of his nor by blocking back:
// only the one who set it lifts it.

import type { Prisma } from '@prisma/client'

type Player = { userId: string }

/** True when either player has blocked the other, with whichever hero. */
export async function isBlockedPair(
  db: Pick<Prisma.TransactionClient, 'friendship'>,
  a: Player,
  b: Player,
): Promise<boolean> {
  const row = await db.friendship.findFirst({
    where: {
      status: 'blocked',
      OR: [
        { user: { userId: a.userId }, friend: { userId: b.userId } },
        { user: { userId: b.userId }, friend: { userId: a.userId } },
      ],
    },
    select: { id: true },
  })
  return row !== null
}
