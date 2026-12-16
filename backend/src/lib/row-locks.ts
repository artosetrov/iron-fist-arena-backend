import type { Prisma } from '@prisma/client'

/**
 * Row locks for read-modify-write transactions.
 *
 * Prisma's default isolation (READ COMMITTED) lets two concurrent requests read
 * the same row, both pass a balance or limit check, and both write. Taking the
 * row with SELECT ... FOR UPDATE as the first statement serialises them: the
 * second request waits, then reads what the first one committed.
 *
 * Lock order when a transaction needs both: character first, then user.
 */

/** Locks the character row. Returns its owner, or null if it does not exist. */
export async function lockCharacterRow(
  tx: Prisma.TransactionClient,
  characterId: string,
): Promise<{ userId: string } | null> {
  const rows = await tx.$queryRaw<Array<{ user_id: string }>>`
    SELECT user_id FROM characters WHERE id = ${characterId} FOR UPDATE`
  return rows[0] ? { userId: rows[0].user_id } : null
}

/** Locks the user (wallet) row. Returns current balances, or null. */
export async function lockUserRow(
  tx: Prisma.TransactionClient,
  userId: string,
): Promise<{ gems: number; gold: number } | null> {
  const rows = await tx.$queryRaw<Array<{ gems: number; gold: number }>>`
    SELECT gems, gold FROM users WHERE id = ${userId} FOR UPDATE`
  return rows[0] ?? null
}
