import { NextRequest, NextResponse } from 'next/server'
import { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { isKillSwitchOn } from '@/lib/game/feature-flags'
import { IAP_PRODUCTS } from '@/lib/game/balance'
import { verifyAppleTransaction, internalProductIdFromApple } from '@/lib/apple-iap'
import { sandboxPurchaseCounts } from '@/lib/iap-sandbox'
import { track as trackAnalytics } from '@/lib/analytics'
import { startOrExtendGemCard } from '@/lib/game/gem-card'
import { hasPurchased } from '@/lib/game/iap-offers'
import { walletNote } from '@/lib/wallet-ledger'

function isDuplicateTransactionError(error: unknown): boolean {
  if (!(error instanceof Prisma.PrismaClientKnownRequestError) || error.code !== 'P2002') {
    return false
  }

  const target = error.meta?.target
  if (typeof target === 'string') {
    return target.includes('transaction_id') || target.includes('transactionId')
  }

  if (Array.isArray(target)) {
    return target.some(
      (entry) =>
        typeof entry === 'string' &&
        (entry.includes('transaction_id') || entry.includes('transactionId'))
    )
  }

  return false
}

/** This purchase has been credited before. */
async function isPaid(userId: string, transactionId: string): Promise<boolean> {
  const row = await prisma.iapTransaction.findUnique({ where: { transactionId } })
  if (row) return true
  // A Premium Pass renewal the Apple webhook paid before it started writing
  // iap_transactions rows: the subscription row remembers it.
  const paidByWebhook = await prisma.premiumSubscription.findFirst({
    where: { userId, renewalGemsTxId: transactionId },
    select: { id: true },
  })
  return paidByWebhook !== null
}

const alreadyProcessed = () => NextResponse.json({ error: 'Transaction already processed' }, { status: 409 })

/**
 * Error contract for the client.
 *
 * `code: 'RECEIPT_REJECTED'` means this receipt will NEVER be granted — the
 * client should finish the StoreKit transaction and stop replaying it.
 * `code: 'VERIFICATION_UNAVAILABLE'` and any 5xx are transient: the client must
 * leave the transaction unfinished so it is retried.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const body = await req.json()
    const { product_id, transaction_id, receipt_data } = body

    if (!product_id || !transaction_id || !receipt_data) {
      return NextResponse.json(
        { error: 'product_id, transaction_id, and receipt_data are required', code: 'RECEIPT_REJECTED' },
        { status: 400 }
      )
    }

    // Fast client-side sanity check only. The reward-bearing lookup happens
    // AFTER Apple verification, against Apple's own product id — see below.
    if (!Object.prototype.hasOwnProperty.call(IAP_PRODUCTS, product_id)) {
      return NextResponse.json(
        { error: 'Invalid product_id', code: 'RECEIPT_REJECTED' },
        { status: 400 }
      )
    }

    // Kill switch (admin → Feature Flags → iap_enabled). Lets us stop
    // granting purchases if Apple verification misbehaves, without a deploy.
    if (!(await isKillSwitchOn('iap_enabled', user.id))) {
      return NextResponse.json(
        { error: 'Purchases are temporarily unavailable. Please try again later.', code: 'IAP_DISABLED' },
        { status: 503 },
      )
    }

    if (await isPaid(user.id, transaction_id)) return alreadyProcessed()

    // Verify the transaction with Apple's App Store Server API v2
    const appleResult = await verifyAppleTransaction(transaction_id)
    if (!appleResult.valid) {
      // `final`: Apple said this transaction will never verify (unknown in both
      // environments, wrong bundle). Tell the client to finish it instead of
      // replaying it on every launch.
      return NextResponse.json(
        {
          error: appleResult.error || 'Apple verification failed',
          code: appleResult.final ? 'RECEIPT_REJECTED' : 'VERIFICATION_UNAVAILABLE',
        },
        { status: 403 }
      )
    }

    // One purchase, one row: from here on it goes by the id Apple gives it, not
    // by the way the request spelled it.
    const transactionId = appleResult.transactionInfo?.transactionId ?? transaction_id
    if (transactionId !== transaction_id && (await isPaid(user.id, transactionId))) return alreadyProcessed()

    // Bind the receipt to the buying account. Without this, anyone who learns
    // a transaction id first could redeem a purchase made on another Apple ID
    // (AUDIT-2026-10-13 H8). Older builds send no token — allowed, logged.
    const boundToken = appleResult.transactionInfo?.appAccountToken
    if (boundToken && boundToken.toLowerCase() !== user.id.toLowerCase()) {
      console.warn('[iap] appAccountToken mismatch', { user: user.id, transactionId })
      return NextResponse.json(
        { error: 'This purchase belongs to a different account', code: 'ACCOUNT_MISMATCH' },
        { status: 403 }
      )
    }

    // A test purchase: Apple's word is good, but nobody paid. RECEIPT_REJECTED,
    // so the app closes it instead of sending it again on every launch.
    if (appleResult.transactionInfo?.environment === 'Sandbox' && !(await sandboxPurchaseCounts(user.id))) {
      console.warn(`[IAP] Sandbox purchase refused, the switch is closed: ${transactionId} (user ${user.id})`)
      return NextResponse.json(
        { error: 'Test purchases are closed.', code: 'RECEIPT_REJECTED' },
        { status: 403 }
      )
    }

    // ──────────────────────────────────────────────
    // Resolve WHAT WAS ACTUALLY BOUGHT from Apple, not from the client.
    //
    // Apple's signed transaction is the only trustworthy statement of which
    // SKU was paid for. Trusting the request body here let a real $0.99
    // receipt be replayed against any SKU in the catalogue.
    // ──────────────────────────────────────────────
    let resolvedProductId = product_id

    if (appleResult.transactionInfo) {
      const info = appleResult.transactionInfo

      // A refunded or Apple-revoked transaction must not grant anything, and a
      // family-shared copy is not a purchase by this account.
      if (info.revocationDate) {
        console.warn(`[IAP] Revoked transaction rejected: ${transactionId} (user ${user.id})`)
        return NextResponse.json(
          { error: 'This purchase was refunded and cannot be redeemed.', code: 'RECEIPT_REJECTED' },
          { status: 403 }
        )
      }
      if (info.inAppOwnershipType && info.inAppOwnershipType !== 'PURCHASED') {
        console.warn(`[IAP] Non-purchased ownership rejected: ${info.inAppOwnershipType} (user ${user.id})`)
        return NextResponse.json(
          { error: 'This purchase cannot be redeemed on this account.', code: 'RECEIPT_REJECTED' },
          { status: 403 }
        )
      }

      const appleProductId = info.productId
      const mapped = internalProductIdFromApple(appleProductId)

      if (!mapped) {
        console.error(`[IAP] Unknown Apple product id: ${appleProductId} (client claimed ${product_id}, user ${user.id})`)
        return NextResponse.json(
          { error: 'This purchase could not be matched to a product. Contact support with your receipt.', code: 'RECEIPT_REJECTED' },
          { status: 403 }
        )
      }

      if (mapped !== product_id) {
        console.error(`[IAP] Product substitution blocked: client=${product_id}, apple=${appleProductId} (${mapped}), user=${user.id}`)
        return NextResponse.json(
          { error: 'Purchase does not match the requested product.', code: 'RECEIPT_REJECTED' },
          { status: 403 }
        )
      }

      resolvedProductId = mapped
    } else if (process.env.NODE_ENV === 'production' || process.env.VERCEL_ENV) {
      // verifyAppleTransaction already fails closed in production, so this is
      // belt-and-braces: never grant on an unverifiable transaction in prod.
      console.error(`[IAP] Missing Apple transaction info in production (user ${user.id})`)
      return NextResponse.json(
        { error: 'Purchase verification is temporarily unavailable. Contact support with your receipt.', code: 'VERIFICATION_UNAVAILABLE' },
        { status: 403 }
      )
    }

    const product = IAP_PRODUCTS[resolvedProductId]
    if (!product) {
      return NextResponse.json({ error: 'Invalid product_id' }, { status: 400 })
    }

    // Economy v3: reject disabled SKUs (e.g., premium_forever, flat gold packs).
    // Existing owners' entitlements are unaffected — this only blocks NEW receipts.
    // See docs/06_game_systems/ECONOMY_RULES.md R10, R11.
    if (product.enabled === false) {
      return NextResponse.json(
        { error: 'This product is no longer available for purchase.', code: 'RECEIPT_REJECTED' },
        { status: 410 } // Gone
      )
    }

    // One-time SKUs (Starter Bundle): the client stops offering them after the
    // first purchase (GET /api/iap/offers). A repeat receipt can still arrive
    // from an old build or a race — Apple has already charged by now, so it is
    // granted rather than refused, and logged.
    if (product.oneTime && (await hasPurchased(user.id, resolvedProductId))) {
      console.warn(`[IAP] one-time product ${resolvedProductId} bought again by user ${user.id} (tx ${transactionId})`)
    }

    const now = new Date()

    // Build dynamic update payload based on product type
    const userUpdate: Record<string, unknown> = {}

    if (product.gems > 0) {
      userUpdate.gems = { increment: product.gems }
    }

    if (product.gold > 0) {
      userUpdate.gold = { increment: product.gold }
    }

    if (product.premium) {
      // Set premium_until far in the future (permanent = year 2099)
      userUpdate.premiumUntil = new Date('2099-12-31T23:59:59Z')
      // W3.D5 — grant "Chosen" cosmetic title on ALL of user's characters
      // Done as a separate UPDATE in the transaction below; enum-based so
      // the API can't accept arbitrary title strings.
    }

    // Premium Pass Phase 2 (2026-04-14) — Auto-renewable subscription.
    // Compute the subscription window. Prefer Apple's authoritative
    // `expiresDate` from the signed transaction; fall back to purchase +
    // duration for environments where it's missing (dev / StoreKit-only).
    // Apple Server Notifications v2 will keep this row current on renewals.
    let subscriptionExpiresAt: Date | null = null
    let subscriptionStartedAt: Date | null = null
    let subscriptionOriginalTxId: string | null = null
    if (product.subscription) {
      const appleTx = appleResult.transactionInfo
      const startMs = appleTx?.purchaseDate ?? now.getTime()
      const expiresMs = appleTx?.expiresDate
        ?? startMs + product.subscription.durationDays * 24 * 60 * 60 * 1000
      subscriptionStartedAt = new Date(startMs)
      subscriptionExpiresAt = new Date(expiresMs)
      subscriptionOriginalTxId = appleTx?.originalTransactionId ?? transactionId
      // Grant the monthly gem allotment on purchase (renewals handled by webhook).
      if (product.subscription.monthlyGems > 0) {
        userUpdate.gems = userUpdate.gems
          ? { increment: (userUpdate.gems as { increment: number }).increment + product.subscription.monthlyGems }
          : { increment: product.subscription.monthlyGems }
      }
    }

    // Execute all operations in a single transaction
    const createIapTransaction = prisma.iapTransaction.create({
      data: {
        userId: user.id,
        productId: resolvedProductId,
        transactionId,
        receiptData: receipt_data,
        // Everything this receipt credited, so a refund can claw back exactly
        // that (subscription allotment included).
        gemsAwarded: product.gems + (product.subscription?.monthlyGems ?? 0),
        status: 'verified',
        verifiedAt: now,
      },
    })

    const operations: [typeof createIapTransaction, ...Prisma.PrismaPromise<unknown>[]] = [
      // 1. Record the IAP transaction
      createIapTransaction,
    ]

    // 2. Update user (gems, premium)
    if (Object.keys(userUpdate).length > 0) {
      operations.push(
        prisma.user.update({
          where: { id: user.id },
          data: { ...userUpdate, ...walletNote('iap') },
        })
      )
    }

    // 2b. W3.D5 — grant "Chosen" title on all user's characters for Premium Forever
    if (product.premium) {
      operations.push(
        prisma.character.updateMany({
          where: { userId: user.id },
          data: { activeTitle: 'chosen' },
        })
      )
    }


    // 3. Bundle extras — grant consumables to the user's active (most-recent) character.
    //    We resolve the target character ONCE and upsert each line item so the
    //    unique (characterId, consumableType) index isn't violated.
    //    If the user has no character (signup edge case), items are skipped
    //    silently — currencies still credit to the user.
    //    See ECONOMY_RULES.md R10.3 + balance.ts IAP_PRODUCTS comments.
    if (product.items && product.items.length > 0) {
      const activeChar = await prisma.character.findFirst({
        where: { userId: user.id },
        orderBy: { updatedAt: 'desc' },
        select: { id: true },
      })
      if (activeChar) {
        for (const grant of product.items) {
          operations.push(
            prisma.consumableInventory.upsert({
              where: {
                characterId_consumableType: {
                  characterId: activeChar.id,
                  consumableType: grant.type,
                },
              },
              create: {
                characterId: activeChar.id,
                consumableType: grant.type,
                quantity: grant.quantity,
              },
              update: {
                quantity: { increment: grant.quantity },
              },
            })
          )
        }
      } else {
        console.warn(`[IAP] bundle ${resolvedProductId} bought by user ${user.id} with no character — items skipped`)
      }
    }

    // 3a. A hero hall: the account's for good. Bought again (another device, a
    //     race) it is already there; the receipt is recorded either way.
    if (product.hall) {
      const has = await prisma.cosmetic.findFirst({
        where: { userId: user.id, type: 'hall', refId: product.hall },
        select: { id: true },
      })
      if (!has) {
        operations.push(prisma.cosmetic.create({ data: { userId: user.id, type: 'hall', refId: product.hall } }))
      }
    }

    // 3b. Premium Pass subscription row — upsert so repeat purchases (new
    //     original_transaction_id) replace the previous record. The webhook
    //     is the authority for renewals; initial purchase seeds the row.
    if (product.subscription && subscriptionExpiresAt && subscriptionStartedAt && subscriptionOriginalTxId) {
      operations.push(
        prisma.premiumSubscription.upsert({
          where: { userId: user.id },
          create: {
            userId: user.id,
            productId: resolvedProductId,
            originalTransactionId: subscriptionOriginalTxId,
            latestTransactionId: transactionId,
            startedAt: subscriptionStartedAt,
            expiresAt: subscriptionExpiresAt,
            autoRenew: true,
            status: 'active',
            latestReceipt: receipt_data,
          },
          update: {
            productId: resolvedProductId,
            originalTransactionId: subscriptionOriginalTxId,
            latestTransactionId: transactionId,
            startedAt: subscriptionStartedAt,
            expiresAt: subscriptionExpiresAt,
            autoRenew: true,
            status: 'active',
            latestReceipt: receipt_data,
          },
        })
      )
    }

    // 4. Monthly Gem Card — start a card, or add 30 days to the active one.
    //    (Until 2026-10-15 this reset the card and threw away the days left.)
    if (product.monthlyGemCard) {
      operations.push(startOrExtendGemCard(user.id))
    }

    const [transaction] = await prisma.$transaction(operations)

    trackAnalytics({
      name: 'iap_purchase',
      userId: user.id,
      productId: resolvedProductId,
      transactionId,
      gemsAwarded: product.gems ?? 0,
      goldAwarded: product.gold ?? 0,
    })

    // Build response
    const response: Record<string, unknown> = {
      success: true,
      transactionId: transaction.id,
    }

    if (product.gems > 0) response.gemsAwarded = product.gems
    if (product.gold > 0) response.goldAwarded = product.gold
    if (product.hall) response.hallAwarded = product.hall
    if (product.premium) response.premiumUntil = '2099-12-31T23:59:59Z'
    if (product.monthlyGemCard) response.gemCardActivated = true
    if (product.items && product.items.length > 0) response.itemsAwarded = product.items
    if (product.subscription && subscriptionExpiresAt) {
      response.subscriptionExpiresAt = subscriptionExpiresAt.toISOString()
      response.monthlyGemsAwarded = product.subscription.monthlyGems
    }

    return NextResponse.json(response)
  } catch (error) {
    if (isDuplicateTransactionError(error)) return alreadyProcessed()

    console.error('iap verify-receipt error:', error)
    return NextResponse.json(
      { error: 'Failed to verify receipt' },
      { status: 500 }
    )
  }
}
