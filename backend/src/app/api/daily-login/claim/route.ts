import { NextRequest, NextResponse } from 'next/server'
import { ConsumableType } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getDailyReward, takeTribute } from '@/lib/game/daily-login'
import { giftAhead, takeDayTwoGift } from '@/lib/game/day-two-gift'
import { getDailyLoginRewardsConfig } from '@/lib/game/live-config'
import { rateLimit } from '@/lib/rate-limit'
import {
  hasPremium,
  hasPremiumGemsClaimedToday,
  PREMIUM_DAILY_GEMS,
  PREMIUM_ENTITLEMENT_USER_SELECT,
} from '@/lib/game/premium'
import { track as trackAnalytics } from '@/lib/analytics'
import { walletNote } from '@/lib/wallet-ledger'

type LockedUserRow = {
  id: string
  gold: number
  gems: number
}

function isConsumableType(value: string): value is ConsumableType {
  return Object.values(ConsumableType).includes(value as ConsumableType)
}

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`daily-login:${user.id}`, 5, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json()
    const { character_id } = body

    if (!character_id) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    // Verify ownership first (lightweight check)
    const character = await prisma.character.findUnique({
      where: { id: character_id },
      select: { id: true, userId: true },
    })

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }
    if (character.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    // Fills the in-process config memo, so `getDailyReward` below does not go to
    // the database while the row is locked (CLAUDE.md: tx queries only inside).
    await getDailyLoginRewardsConfig()

    // One transaction: the account's tribute is taken and paid, or neither.
    const result = await prisma.$transaction(async (tx) => {
      // The hero's row before the wallet's, the order every payout locks them in:
      // the second day's gift needs his bag.
      await tx.$queryRawUnsafe(`SELECT id FROM characters WHERE id = $1 FOR UPDATE`, character_id)
      const taken = await takeTribute(tx, user.id, new Date())
      if (!taken) throw new Error('ALREADY_CLAIMED')

      const reward = await getDailyReward(taken.day)

      // Apply reward
      if (reward.type === 'gold') {
        await tx.user.update({
          where: { id: user.id },
          data: { gold: { increment: reward.amount }, ...walletNote('daily_login', character_id) },
        })
      } else if (reward.type === 'gems') {
        await tx.user.update({
          where: { id: user.id },
          data: { gems: { increment: reward.amount }, ...walletNote('daily_login', character_id) },
        })
      } else if (reward.type === 'consumable' && reward.itemId) {
        if (!isConsumableType(reward.itemId)) {
          throw new Error('INVALID_CONSUMABLE_REWARD')
        }
        await tx.consumableInventory.upsert({
          where: {
            characterId_consumableType: {
              characterId: character_id,
              consumableType: reward.itemId,
            },
          },
          update: { quantity: { increment: reward.amount } },
          create: {
            characterId: character_id,
            consumableType: reward.itemId,
            quantity: reward.amount,
          },
        })
      }

      const gift = await takeDayTwoGift(tx, user.id, character_id, taken.day, taken.after)
      const dayTwoGift = gift ? null : await giftAhead(tx, user.id, taken.after)

      // W3.D5 — Premium Forever: +25 bonus gems per UTC day, additive to the
      // base daily reward. Applied inside the same transaction so premium
      // claim + daily reward are atomic. `hasPremiumGemsClaimedToday` compares
      // UTC day to prevent double-claim across streak resets.
      const [lockedUser] = await tx.$queryRawUnsafe<LockedUserRow[]>(
        `SELECT id, gold, gems
           FROM users
          WHERE id = $1
          FOR UPDATE`,
        user.id
      )

      if (!lockedUser) {
        throw new Error('USER_NOT_FOUND')
      }

      const gold = lockedUser.gold
      let gems = lockedUser.gems

      const currentUser = await tx.user.findUnique({
        where: { id: user.id },
        select: {
          ...PREMIUM_ENTITLEMENT_USER_SELECT,
          premiumGemClaimDate: true,
        },
      })
      let premiumGemsAwarded = 0
      if (
        currentUser &&
        hasPremium(currentUser) &&
        !hasPremiumGemsClaimedToday(currentUser.premiumGemClaimDate)
      ) {
        await tx.user.update({
          where: { id: user.id },
          data: {
            ...walletNote('premium_daily', character_id),
            gems: { increment: PREMIUM_DAILY_GEMS },
            premiumGemClaimDate: new Date(),
          },
        })
        premiumGemsAwarded = PREMIUM_DAILY_GEMS
        gems += PREMIUM_DAILY_GEMS
      }

      return { reward, gift, dayTwoGift, taken, premiumGemsAwarded, gold, gems }
    })

    trackAnalytics({
      name: 'daily_login',
      userId: user.id,
      characterId: character_id,
      day: result.taken.day,
      streak: result.taken.after.streak,
      resetStreak: result.taken.resetStreak,
    })

    return NextResponse.json({
      reward: {
        type: result.reward.type,
        amount: result.reward.amount,
        itemId: result.reward.itemId ?? null,
        displayName: result.reward.displayName,
        displayIcon: result.reward.displayIcon,
      },
      // On top of the day's own reward; older apps do not read it and find the
      // ring in the bag.
      gift: result.gift,
      dayTwoGift: result.dayTwoGift,
      ...result.taken.after,
      canClaim: false,
      gold: result.gold,
      gems: result.gems,
      // W3.D5 — Premium Forever bonus gems (0 if not premium or already claimed today)
      premiumGemsAwarded: result.premiumGemsAwarded,
    })
  } catch (error) {
    if (error instanceof Error && error.message === 'ALREADY_CLAIMED') {
      return NextResponse.json(
        { error: 'Daily login reward already claimed today' },
        { status: 400 }
      )
    }
    if (error instanceof Error && error.message === 'USER_NOT_FOUND') {
      return NextResponse.json({ error: 'User not found' }, { status: 404 })
    }
    console.error('claim daily login error:', error)
    return NextResponse.json(
      { error: 'Failed to claim daily login reward' },
      { status: 500 }
    )
  }
}
