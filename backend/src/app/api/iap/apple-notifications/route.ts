/**
 * Apple Server Notifications v2 webhook — Premium Pass renewal authority.
 *
 * Phase 2 (2026-04-14). See docs/06_game_systems/PREMIUM_PASS_MIGRATION.md.
 *
 * Endpoint registered in App Store Connect → App → General → App Information
 *   Prod URL:    https://api.hexboundapp.com/api/iap/apple-notifications
 *   Sandbox URL: same (Apple routes based on environment)
 *
 * Apple POSTs a signedPayload (JWS) on lifecycle events:
 *   DID_RENEW             — periodic renewal → extend expiresAt
 *   EXPIRED               — subscription ended without renewal → status=expired
 *   DID_CHANGE_RENEWAL_STATUS — user toggled auto-renew → update autoRenew
 *   GRACE_PERIOD_EXPIRED  — billing retry window ended → status=expired
 *   REFUND / REVOKE       — Apple revoked entitlement → status=refunded
 *   OFFER_REDEEMED        — promo offer applied → update expiresAt
 *
 * Auth model: this endpoint is unauthenticated by design — Apple cannot send
 * a bearer token. Authenticity comes entirely from the JWS signature, which
 * is verified against Apple's certificate chain via `@/lib/apple-jws`
 * (Apple's own `SignedDataVerifier`). An unverifiable payload is rejected,
 * never decoded-and-trusted: this row grants paid entitlements, so a forged
 * DID_RENEW would be free premium forever.
 *
 * Idempotency: Apple retries on non-2xx. Gems are credited at most once per
 * Apple transactionId: the credit and an `iap_transactions` row keyed by that
 * id commit together, and /verify-receipt checks the same table, so a renewal
 * delivered both here and by the app on next launch pays once. Database
 * failures answer 500 so Apple redelivers; payloads that will never succeed
 * answer 200.
 */

import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { IAP_PRODUCTS } from '@/lib/game/balance'
import {
  describeVerificationError,
  isSignedDataVerificationConfigured,
  signedDataVerifierError,
  verifyWithAnyEnvironment,
} from '@/lib/apple-jws'
import { sandboxPurchaseCounts } from '@/lib/iap-sandbox'
import { walletNote } from '@/lib/wallet-ledger'

// ──────────────────────────────────────────────
// Apple payload types (minimal — see Apple docs for full schema)
// ──────────────────────────────────────────────

interface ResponseBodyV2DecodedPayload {
  notificationType: string
  subtype?: string
  notificationUUID: string
  data?: {
    bundleId: string
    environment: 'Sandbox' | 'Production'
    signedTransactionInfo?: string  // JWS
    signedRenewalInfo?: string      // JWS
  }
  version: string
  signedDate: number
}

interface JWSTransactionDecodedPayload {
  transactionId: string
  originalTransactionId: string
  productId: string
  purchaseDate: number
  expiresDate?: number
  revocationDate?: number
  revocationReason?: 0 | 1
  type: string
}

interface JWSRenewalInfoDecodedPayload {
  originalTransactionId: string
  autoRenewStatus: 0 | 1 // 0=off, 1=on
  autoRenewProductId?: string
  expirationIntent?: 1 | 2 | 3 | 4 | 5
  productId: string
}


// ──────────────────────────────────────────────
// Refunds of one-time purchases
// ──────────────────────────────────────────────

/**
 * Claw back what a refunded one-time receipt credited. Returns false when the
 * transaction is not a one-time purchase we recorded (e.g. a subscription),
 * so the caller falls through to subscription handling.
 *
 * Balances never go below zero: whatever was already spent stays spent, and
 * the shortfall is logged for support. A Monthly Gem Card loses the 30 days
 * the purchase added. Bundle consumables are not taken back. Idempotent: the row flips from
 * 'verified' to 'refunded' exactly once.
 */
async function revokeOneTimePurchase(transactionId: string): Promise<boolean> {
  const row = await prisma.iapTransaction.findUnique({ where: { transactionId } })
  if (!row) return false
  const product = IAP_PRODUCTS[row.productId]
  if (product?.subscription) return false
  if (row.status === 'refunded') return true

  const gems = row.gemsAwarded > 0 ? row.gemsAwarded : (product?.gems ?? 0)
  const gold = product?.gold ?? 0

  const result = await prisma.$transaction(async (dbTx) => {
    const flipped = await dbTx.iapTransaction.updateMany({
      where: { id: row.id, status: { not: 'refunded' } },
      data: { status: 'refunded' },
    })
    if (flipped.count !== 1) return null
    const rows = await dbTx.$queryRawUnsafe<Array<{ gems: number; gold: number }>>(
      `SELECT gems, gold FROM users WHERE id = $1 FOR UPDATE`,
      row.userId,
    )
    const user = rows[0]
    if (!user) return null
    const takeGems = Math.min(gems, Math.max(user.gems, 0))
    const takeGold = Math.min(gold, Math.max(user.gold, 0))
    if (takeGems > 0 || takeGold > 0) {
      await dbTx.user.update({
        where: { id: row.userId },
        data: { gems: { decrement: takeGems }, gold: { decrement: takeGold }, ...walletNote('iap_refund') },
      })
    }
    // A refunded Monthly Gem Card stops paying: take back the 30 days it
    // added (startOrExtendGemCard adds 30 to an active card).
    if (product?.monthlyGemCard) {
      await dbTx.$executeRaw`UPDATE daily_gem_cards
           SET days_remaining = GREATEST(days_remaining - 30, 0),
               expires_at = expires_at - INTERVAL '30 days'
         WHERE user_id = ${row.userId}`
    }
    // A refunded hall goes back; a hero who stood in it returns to his class's room.
    // Kept while another receipt for it still stands.
    if (product?.hall) {
      const paid = await dbTx.iapTransaction.count({
        where: { userId: row.userId, productId: row.productId, status: 'verified' },
      })
      if (paid === 0) {
        await dbTx.cosmetic.deleteMany({ where: { userId: row.userId, type: 'hall', refId: product.hall } })
        await dbTx.character.updateMany({ where: { userId: row.userId, heroHall: product.hall }, data: { heroHall: null } })
        // Its nest came with it.
        await dbTx.character.updateMany({ where: { userId: row.userId, diceNest: product.hall }, data: { diceNest: null } })
      }
    }
    return { takeGems, takeGold }
  })

  if (result) {
    console.warn('[apple-webhook] one-time purchase refunded', {
      userId: row.userId,
      productId: row.productId,
      transactionId,
      gemsClawedBack: result.takeGems,
      gemsShortfall: gems - result.takeGems,
      goldClawedBack: result.takeGold,
      goldShortfall: gold - result.takeGold,
    })
  }
  return true
}

// ──────────────────────────────────────────────
// Handler
// ──────────────────────────────────────────────

export async function POST(req: NextRequest) {
  try {
    const body = await req.json() as { signedPayload?: string }
    if (!body.signedPayload) {
      return NextResponse.json({ error: 'missing signedPayload' }, { status: 400 })
    }

    // Signature first. Nothing below may read the payload until Apple's chain
    // has vouched for it.
    if (!isSignedDataVerificationConfigured()) {
      // Misconfiguration, not an attack. 503 makes Apple retry, so no
      // notification is lost once the certificates are in place.
      console.error('[apple-webhook] verification unavailable:', signedDataVerifierError())
      return NextResponse.json({ error: 'verification unavailable' }, { status: 503 })
    }

    let payload: ResponseBodyV2DecodedPayload
    let tx: JWSTransactionDecodedPayload
    let renewal: JWSRenewalInfoDecodedPayload | null = null

    try {
      const signedPayload = body.signedPayload
      payload = await verifyWithAnyEnvironment((v) =>
        v.verifyAndDecodeNotification(signedPayload),
      ) as unknown as ResponseBodyV2DecodedPayload

      const signedTransactionInfo = payload.data?.signedTransactionInfo
      if (!signedTransactionInfo) {
        console.warn('[apple-webhook] payload missing signedTransactionInfo', payload.notificationType)
        return NextResponse.json({ ok: true })
      }

      tx = await verifyWithAnyEnvironment((v) =>
        v.verifyAndDecodeTransaction(signedTransactionInfo),
      ) as unknown as JWSTransactionDecodedPayload

      const signedRenewalInfo = payload.data?.signedRenewalInfo
      renewal = signedRenewalInfo
        ? (await verifyWithAnyEnvironment((v) =>
            v.verifyAndDecodeRenewalInfo(signedRenewalInfo),
          )) as unknown as JWSRenewalInfoDecodedPayload
        : null
    } catch (error) {
      // Bad signature, wrong bundle id, expired cert, or a revocation-check
      // outage. Apple retries on any non-2xx regardless, so 401 here is a
      // signal for our own logs rather than a way to stop redelivery.
      console.error('[apple-webhook] signature verification failed:', describeVerificationError(error))
      return NextResponse.json({ error: 'invalid signature' }, { status: 401 })
    }

    const { notificationType, subtype } = payload

    // Every field of Apple's decoded payloads is optional in the library's
    // types. Without this guard a missing originalTransactionId becomes
    // `findFirst({ where: { originalTransactionId: undefined } })`, which in
    // Prisma means "no filter" — i.e. it would return, and then mutate, an
    // unrelated player's subscription.
    if (!tx.originalTransactionId || !tx.transactionId) {
      console.warn('[apple-webhook] transaction has no (original)TransactionId', notificationType)
      return NextResponse.json({ ok: true })
    }

    if (!notificationType) {
      console.warn('[apple-webhook] payload has no notificationType', tx.originalTransactionId)
      return NextResponse.json({ ok: true })
    }

    // Refund of a one-time purchase (gem pack, bundle, gem card). These have
    // no premium_subscriptions row; the receipt lives in iap_transactions.
    // CONSUMPTION_REQUEST is NOT a refund: Apple is only asking for usage data
    // while it decides, so it is acknowledged and nothing changes.
    if (notificationType === 'REFUND' || notificationType === 'REVOKE') {
      const clawedBack = await revokeOneTimePurchase(tx.transactionId)
      if (clawedBack) return NextResponse.json({ ok: true })
    }

    // Look up the existing subscription by original_transaction_id.
    // original_transaction_id is stable across all renewals / resumes.
    const sub = await prisma.premiumSubscription.findFirst({
      where: { originalTransactionId: tx.originalTransactionId },
    })

    if (!sub) {
      // No matching subscription — this can happen if a user subscribes
      // through a flow we haven't seen (e.g. family share, cross-device).
      // Log for monitoring; /verify-receipt seeds the row once the app sends
      // a transaction from the same user.
      console.warn('[apple-webhook] no subscription for original_tx_id', tx.originalTransactionId, notificationType)
      return NextResponse.json({ ok: true })
    }

    // A sandbox subscription renews every few minutes and nobody pays for it.
    // Only what gives is held back: an expiry or a refund goes through below.
    if (
      payload.data?.environment === 'Sandbox' &&
      ['DID_RENEW', 'SUBSCRIBED', 'OFFER_REDEEMED'].includes(notificationType) &&
      !(await sandboxPurchaseCounts(sub.userId))
    ) {
      console.warn('[apple-webhook] sandbox renewal refused, the switch is closed', { userId: sub.userId, transactionId: tx.transactionId })
      return NextResponse.json({ ok: true })
    }

    // Compute next state based on notification type.
    // Apple docs: https://developer.apple.com/documentation/appstoreservernotifications/notificationtype
    const updates: {
      expiresAt?: Date
      latestTransactionId?: string
      status?: 'active' | 'grace_period' | 'expired' | 'refunded'
      autoRenew?: boolean
    } = {}

    switch (notificationType) {
      case 'DID_RENEW':
      case 'SUBSCRIBED':
      case 'OFFER_REDEEMED':
        // Active renewal — extend expiresAt.
        if (tx.expiresDate) updates.expiresAt = new Date(tx.expiresDate)
        updates.latestTransactionId = tx.transactionId
        updates.status = 'active'
        break

      case 'DID_FAIL_TO_RENEW':
        // Billing issue — enter grace period. Apple will retry.
        updates.status = subtype === 'GRACE_PERIOD' ? 'grace_period' : 'expired'
        break

      case 'EXPIRED':
        updates.status = 'expired'
        break

      case 'DID_CHANGE_RENEWAL_STATUS':
        if (renewal) updates.autoRenew = renewal.autoRenewStatus === 1
        break

      case 'REFUND':
      case 'REVOKE':
        // Apple reversed the charge — revoke entitlement immediately.
        updates.status = 'refunded'
        break

      default:
        // Non-actionable (CONSUMPTION_REQUEST, TEST, PRICE_INCREASE, etc.).
        console.log('[apple-webhook] non-actionable notification', notificationType, subtype)
        return NextResponse.json({ ok: true })
    }

    // Renewal gems. The Premium Pass is sold as "+300 gems per renewal"
    // (IAP_PRODUCTS.premium_pass_monthly.subscription.monthlyGems); the first
    // allotment is credited by /verify-receipt, every later one here.
    const monthlyGems = notificationType === 'DID_RENEW'
      ? IAP_PRODUCTS[sub.productId]?.subscription?.monthlyGems ?? 0
      : 0

    try {
      // State change and gem credit commit together: a failure leaves neither,
      // and the 500 below makes Apple redeliver.
      await prisma.$transaction(async (dbTx) => {
        if (Object.keys(updates).length > 0) {
          await dbTx.premiumSubscription.update({ where: { id: sub.id }, data: updates })
        }
        if (monthlyGems <= 0) return

        // One credit per Apple transactionId, shared with /verify-receipt. If
        // the app already sent this renewal, the row exists and nothing is
        // credited; if we credit first, /verify-receipt answers 409.
        // skipDuplicates (ON CONFLICT DO NOTHING) keeps the Postgres
        // transaction usable, unlike catching a P2002.
        const claimed = await dbTx.iapTransaction.createMany({
          data: [{
            userId: sub.userId,
            productId: sub.productId,
            transactionId: tx.transactionId,
            receiptData: 'apple-notification:DID_RENEW',
            gemsAwarded: monthlyGems,
            status: 'verified',
            verifiedAt: new Date(),
          }],
          skipDuplicates: true,
        })
        if (claimed.count !== 1) return

        await dbTx.user.update({
          where: { id: sub.userId },
          data: { gems: { increment: monthlyGems }, ...walletNote('iap') },
        })
        await dbTx.$executeRawUnsafe(
          `UPDATE "premium_subscriptions" SET "renewal_gems_tx_id" = $2 WHERE "id" = $1`,
          sub.id,
          tx.transactionId,
        )
      })
    } catch (error) {
      console.error('[apple-webhook] database error, asking Apple to redeliver', notificationType, error)
      return NextResponse.json({ error: 'temporary failure' }, { status: 500 })
    }

    return NextResponse.json({ ok: true })
  } catch (error) {
    if (error instanceof SyntaxError) {
      // Malformed body: redelivery cannot help.
      console.error('[apple-webhook] malformed body', error)
      return NextResponse.json({ ok: true })
    }
    // Anything else (database, network) is temporary: let Apple redeliver.
    console.error('[apple-webhook] error', error)
    return NextResponse.json({ error: 'temporary failure' }, { status: 500 })
  }
}
