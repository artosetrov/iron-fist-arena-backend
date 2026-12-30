import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { createAdminClient } from '@/lib/supabase/server'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { giftForBinding, payBindGift, type BindGift } from '@/lib/game/guest-bind'
import { ACCOUNT_DAY, claimAccountDay } from '@/lib/game/account-day'
import { moveAccountBelongings, purseToJoin } from '@/lib/game/account-transfer'
import { walletNote } from '@/lib/wallet-ledger'

interface LockedWallet {
  id: string
  gold: number
  gems: number
  premiumUntil: Date | null
  premiumGemClaimDate: Date | null
}

/** What the transaction may find that the look before it did not. */
const REFUSALS: Record<string, string> = {
  HAS_HERO: 'This account has a hero already. Sign in with it instead.',
  JOINED_TODAY: 'This account has taken in a hero today. Try again tomorrow.',
}

function maxDate(a: Date | null, b: Date | null): Date | null {
  if (!a) return b
  if (!b) return a
  return a.getTime() >= b.getTime() ? a : b
}

function sumInt(a: number | null | undefined, b: number | null | undefined): number {
  return (a ?? 0) + (b ?? 0)
}

/**
 * POST /api/auth/upgrade-guest-oauth
 *
 * Links a Google or Apple identity to an existing guest account.
 * Since Supabase signInWithIdToken creates a new user (different UUID),
 * we transfer all data from the guest user to the OAuth user, then
 * delete the guest. This preserves all character progress.
 *
 * Body: { id_token: string, access_token?: string, provider: 'google' | 'apple' }
 *
 * Flow:
 * 1. Verify caller is an authenticated guest (authProvider = 'anonymous')
 * 2. signInWithIdToken to create/find the OAuth user in Supabase
 * 3. If OAuth user already has a character → error (account conflict)
 * 4. Transfer all user-owned data from guest to OAuth user
 * 5. Delete guest user from Prisma + Supabase
 * 6. Return new OAuth session tokens
 */
export async function POST(req: NextRequest) {
  const guestUser = await getAuthUser(req)
  if (!guestUser) {
    return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  }

  const ip = req.headers.get('x-forwarded-for') || req.headers.get('x-real-ip') || 'unknown'
  if (!(await rateLimit('upgrade-guest-oauth:' + ip, 5, 60_000))) {
    return NextResponse.json(
      { error: 'Too many requests. Please try again later.' },
      { status: 429 }
    )
  }

  try {
    const body = await req.json()
    const { id_token, access_token: oauthAccessToken, provider } = body

    if (!id_token) {
      return NextResponse.json({ error: 'id_token is required' }, { status: 400 })
    }

    if (provider !== 'google' && provider !== 'apple') {
      return NextResponse.json(
        { error: 'provider must be "google" or "apple"' },
        { status: 400 }
      )
    }

    // 1. Verify the caller is a guest
    const guestDbUser = await prisma.user.findUnique({
      where: { id: guestUser.id },
      select: {
        id: true,
        authProvider: true,
        createdAt: true,
      },
    })

    if (!guestDbUser) {
      return NextResponse.json({ error: 'User not found' }, { status: 404 })
    }

    if (guestDbUser.authProvider !== 'anonymous') {
      return NextResponse.json(
        { error: 'Account is already registered' },
        { status: 400 }
      )
    }

    const gift = await giftForBinding({ id: guestUser.id, createdAt: guestDbUser.createdAt })
    let bindGift: BindGift | null = null

    // 2. Sign in with the OAuth token → creates/finds OAuth user in Supabase
    const supabase = createAdminClient()

    const signInPayload: { provider: 'google' | 'apple'; token: string; access_token?: string } = {
      provider,
      token: id_token,
    }
    if (provider === 'google' && oauthAccessToken) {
      signInPayload.access_token = oauthAccessToken
    }

    const { data: oauthData, error: oauthError } = await supabase.auth.signInWithIdToken(signInPayload)

    if (oauthError || !oauthData?.session || !oauthData?.user) {
      console.error('upgrade-guest-oauth signInWithIdToken error:', oauthError)
      return NextResponse.json(
        { error: oauthError?.message ?? `${provider} Sign In failed` },
        { status: 401 }
      )
    }

    const oauthUserId = oauthData.user.id
    const oauthEmail = oauthData.user.email ?? ''

    // Edge case: if Supabase matched the same user (unlikely for anonymous → OAuth)
    if (oauthUserId === guestUser.id) {
      // Same user — just update the DB record
      bindGift = await prisma.$transaction(async (tx) => {
        await tx.user.update({
          where: { id: guestUser.id },
          data: {
            email: oauthEmail,
            authProvider: provider,
            username: oauthData.user.user_metadata?.full_name || oauthEmail.split('@')[0] || `${provider}_user`,
            lastLogin: new Date(),
          },
        })
        return payBindGift(tx, guestUser.id, gift)
      })

      return NextResponse.json({
        access_token: oauthData.session.access_token,
        refresh_token: oauthData.session.refresh_token,
        expires_in: oauthData.session.expires_in,
        bind_gift: bindGift,
        user: {
          id: oauthUserId,
          email: oauthEmail,
          is_anonymous: false,
        },
      })
    }

    // 3. Check if the OAuth user already has a character (account conflict)
    const existingOAuthCharacter = await prisma.character.findFirst({
      where: { userId: oauthUserId },
      orderBy: { level: 'desc' },
      select: { id: true, characterName: true, level: true },
    })

    const existingOAuthDbUser = await prisma.user.findUnique({
      where: { id: oauthUserId },
      select: { id: true },
    })

    if (existingOAuthCharacter) {
      return NextResponse.json(
        {
          error: `This ${provider === 'google' ? 'Google' : 'Apple'} account already has a character (${existingOAuthCharacter.characterName}). Please log in with that account instead.`,
          code: 'ACCOUNT_HAS_HERO',
          hero: { name: existingOAuthCharacter.characterName, level: existingOAuthCharacter.level },
        },
        { status: 409 }
      )
    }

    // 4. Transfer all data from guest user to OAuth user inside a transaction
    try {
      await prisma.$transaction(async (tx) => {
        // Both wallets, locked: Apple or Google has taken its time since the
        // guest's was read, and what he has spent meanwhile is spent.
        const wallets = await tx.$queryRaw<LockedWallet[]>`
          SELECT id, gold, gems, premium_until AS "premiumUntil", premium_gem_claim_date AS "premiumGemClaimDate"
            FROM users WHERE id IN (${guestUser.id}, ${oauthUserId}) ORDER BY id FOR UPDATE`
        const guestWallet = wallets.find((w) => w.id === guestUser.id)
        const existingOAuthDbUserWallet = wallets.find((w) => w.id === oauthUserId)
        if (!guestWallet) throw new Error('The guest is gone')
        const purse = await purseToJoin(tx, guestWallet, oauthUserId)

        // Ensure OAuth user record exists in Prisma
        const displayName =
          oauthData.user.user_metadata?.full_name ||
          oauthEmail.split('@')[0] ||
          `${provider}_${oauthUserId.slice(0, 8)}`

        await tx.user.upsert({
          where: { id: oauthUserId },
          update: {
            ...walletNote('account_merge'),
            email: oauthEmail,
            authProvider: provider,
            username: displayName,
            lastLogin: new Date(),
            // Merge wallet state conservatively so guest upgrade never drops
            // already-owned balance from either side.
            gold: sumInt(existingOAuthDbUserWallet?.gold, purse.gold),
            gems: sumInt(existingOAuthDbUserWallet?.gems, purse.gems),
            premiumUntil: maxDate(
              existingOAuthDbUserWallet?.premiumUntil ?? null,
              guestWallet.premiumUntil,
            ),
            premiumGemClaimDate: maxDate(
              existingOAuthDbUserWallet?.premiumGemClaimDate ?? null,
              guestWallet.premiumGemClaimDate,
            ),
          },
          create: {
            id: oauthUserId,
            email: oauthEmail,
            username: displayName,
            authProvider: provider,
            gold: purse.gold,
            gems: purse.gems,
            premiumUntil: guestWallet.premiumUntil,
            premiumGemClaimDate: guestWallet.premiumGemClaimDate,
            lastLogin: new Date(),
          },
        })
        // Another guest may have moved in while Apple or Google was answering.
        // The upsert above has waited for him, so he is seen here.
        if ((await tx.character.count({ where: { userId: oauthUserId } })) > 0) throw new Error('HAS_HERO')
        // A guest brings what he was paid today, and the account has had its own.
        if (!(await claimAccountDay(tx, oauthUserId, ACCOUNT_DAY.guestJoined, new Date()))) throw new Error('JOINED_TODAY')

        // Transfer characters
        await tx.character.updateMany({
          where: { userId: guestUser.id },
          data: { userId: oauthUserId },
        })

        // The shared chest, the finds, what was already paid once
        await moveAccountBelongings(tx, guestUser.id, oauthUserId)

        // The wallet's history moves with the wallet
        await tx.walletLedger.updateMany({
          where: { userId: guestUser.id },
          data: { userId: oauthUserId },
        })

        // His letters to support, or they go with the guest's row
        await tx.supportTicket.updateMany({
          where: { userId: guestUser.id },
          data: { userId: oauthUserId },
        })

        // Transfer cosmetics
        await tx.cosmetic.updateMany({
          where: { userId: guestUser.id },
          data: { userId: oauthUserId },
        })

        // Transfer push tokens
        await tx.pushToken.updateMany({
          where: { userId: guestUser.id },
          data: { userId: oauthUserId },
        })

        // Transfer IAP transactions
        await tx.iapTransaction.updateMany({
          where: { userId: guestUser.id },
          data: { userId: oauthUserId },
        })

        // Transfer daily gem card (unique constraint — delete old if OAuth user somehow has one)
        const [guestGemCard, oauthGemCard] = await Promise.all([
          tx.dailyGemCard.findUnique({
            where: { userId: guestUser.id },
          }),
          tx.dailyGemCard.findUnique({
            where: { userId: oauthUserId },
          }),
        ])
        if (guestGemCard && oauthGemCard) {
          const keepGuestCard =
            guestGemCard.expiresAt.getTime() > oauthGemCard.expiresAt.getTime()
            || (
              guestGemCard.expiresAt.getTime() === oauthGemCard.expiresAt.getTime()
              && guestGemCard.daysRemaining > oauthGemCard.daysRemaining
            )

          if (keepGuestCard) {
            await tx.dailyGemCard.deleteMany({ where: { userId: oauthUserId } })
            await tx.dailyGemCard.update({
              where: { userId: guestUser.id },
              data: { userId: oauthUserId },
            })
          } else {
            await tx.dailyGemCard.delete({
              where: { userId: guestUser.id },
            })
          }
        } else if (guestGemCard) {
          await tx.dailyGemCard.deleteMany({ where: { userId: oauthUserId } })
          await tx.dailyGemCard.update({
            where: { userId: guestUser.id },
            data: { userId: oauthUserId },
          })
        }

        // Transfer Premium Pass subscription row without dropping entitlement.
        const [guestPremiumSubscription, oauthPremiumSubscription] = await Promise.all([
          tx.premiumSubscription.findUnique({ where: { userId: guestUser.id } }),
          tx.premiumSubscription.findUnique({ where: { userId: oauthUserId } }),
        ])

        if (guestPremiumSubscription && oauthPremiumSubscription) {
          if (guestPremiumSubscription.expiresAt.getTime() > oauthPremiumSubscription.expiresAt.getTime()) {
            await tx.premiumSubscription.update({
              where: { userId: oauthUserId },
              data: {
                productId: guestPremiumSubscription.productId,
                originalTransactionId: guestPremiumSubscription.originalTransactionId,
                latestTransactionId: guestPremiumSubscription.latestTransactionId,
                startedAt: guestPremiumSubscription.startedAt,
                expiresAt: guestPremiumSubscription.expiresAt,
                autoRenew: guestPremiumSubscription.autoRenew,
                status: guestPremiumSubscription.status,
                latestReceipt: guestPremiumSubscription.latestReceipt,
              },
            })
          }

          await tx.premiumSubscription.delete({
            where: { userId: guestUser.id },
          })
        } else if (guestPremiumSubscription) {
          await tx.premiumSubscription.update({
            where: { userId: guestUser.id },
            data: { userId: oauthUserId },
          })
        }

        // Delete the old guest user (cascades PushLog etc.)
        await tx.user.delete({ where: { id: guestUser.id } })

        bindGift = await payBindGift(tx, oauthUserId, gift)
      })
    } catch (txError) {
      console.error('upgrade-guest-oauth transaction error:', txError)

      // The identity made for this call goes, unless somebody lives behind it by
      // now: of two taps on the button the second fails here, and the first has
      // just moved the heroes to that very account.
      const isAttached = existingOAuthDbUser
        ?? await prisma.user.findUnique({ where: { id: oauthUserId }, select: { id: true } })
      if (!isAttached) {
        const { error: deleteError } = await supabase.auth.admin.deleteUser(oauthUserId)
        if (deleteError) {
          console.warn('upgrade-guest-oauth: failed to delete fresh oauth user after transaction error:', deleteError)
        }
      }

      const refusal = txError instanceof Error ? REFUSALS[txError.message] : undefined
      return NextResponse.json(
        { error: refusal ?? 'Failed to link account. Please try again.' },
        { status: refusal ? 409 : 500 }
      )
    }

    // 5. Delete the guest user from Supabase auth
    const { error: deleteError } = await supabase.auth.admin.deleteUser(guestUser.id)
    if (deleteError) {
      console.warn('upgrade-guest-oauth: failed to delete guest from Supabase auth:', deleteError)
      // Non-fatal — data is already transferred
    }

    // 6. Return new OAuth session tokens
    return NextResponse.json({
      access_token: oauthData.session.access_token,
      refresh_token: oauthData.session.refresh_token,
      expires_in: oauthData.session.expires_in,
      bind_gift: bindGift,
      user: {
        id: oauthUserId,
        email: oauthEmail,
        is_anonymous: false,
      },
    })
  } catch (error) {
    console.error('upgrade-guest-oauth error:', error)
    return NextResponse.json(
      { error: 'Internal server error' },
      { status: 500 }
    )
  }
}
