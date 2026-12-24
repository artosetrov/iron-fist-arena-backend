import type { Prisma, PrismaClient } from '@prisma/client'

/**
 * A transaction that outlives a slow moment of the database.
 *
 * Prisma closes an interactive transaction after 5 s by default, the same 5 s
 * the claim waits for a row lock, so one slow query failed the whole claim with
 * P2028 and the player got "Failed to process quest" (QA 2026-12-24).
 *
 * P2028 means nothing was committed, so the work is safe to run once more.
 * A dropped connection (P1017) is not retried: the commit may have landed.
 */
export async function patientTx<T>(
  db: Pick<PrismaClient, '$transaction'>,
  work: (tx: Prisma.TransactionClient) => Promise<T>,
): Promise<T> {
  const run = () => db.$transaction(work, { timeout: 12_000, maxWait: 5_000 })
  try {
    return await run()
  } catch (error) {
    if ((error as { code?: string } | null)?.code !== 'P2028') throw error
    return run()
  }
}
