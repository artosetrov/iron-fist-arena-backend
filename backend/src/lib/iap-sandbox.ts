// =============================================================================
// iap-sandbox.ts — whose test purchases are credited
// =============================================================================
//
// App Review and TestFlight buy in Apple's sandbox: the receipt is genuine and
// nobody is charged. A build under review has to get what it buys, so the
// switch `iap_sandbox_enabled` (admin → Сезон и задания → Рубильники) stands
// open unless somebody closes it, and is opened again before every review
// (docs/10_operations/RELEASE_IOS.md). While it is closed a test purchase is
// credited only to our own accounts.

import { prisma } from '@/lib/prisma'
import { isKillSwitchOn } from '@/lib/game/feature-flags'

export const SANDBOX_SWITCH = 'iap_sandbox_enabled'

/** Whether a sandbox purchase of this account is credited now. */
export async function sandboxPurchaseCounts(userId: string): Promise<boolean> {
  return (await isKillSwitchOn(SANDBOX_SWITCH, userId)) || isOwnAccount(userId)
}

/**
 * Our own account: a staff role, or the mark on its card in the admin. The mark
 * is the newest `mark_own` entry of the journal and beats the role. The same
 * rule as OWN_IDS in admin/src/lib/stats.ts: change both.
 */
async function isOwnAccount(userId: string): Promise<boolean> {
  const [user, mark] = await Promise.all([
    prisma.user.findUnique({ where: { id: userId }, select: { role: true } }),
    prisma.adminLog.findFirst({
      where: { action: 'mark_own', target: userId }, orderBy: { createdAt: 'desc' }, select: { details: true },
    }),
  ])
  if (mark) return (mark.details as { own?: unknown } | null)?.own === true
  return !!user && user.role !== 'player'
}
