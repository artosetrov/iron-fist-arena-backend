import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { ConsumableType } from '@prisma/client'
import { rateLimit, shopRateLimit } from '@/lib/rate-limit'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import {
  dayTotal,
  getConsumablePrice,
  getDayPrice,
  isDirectPurchaseConsumableType,
  potionWalletReason,
} from '@/lib/game/consumable-pricing'
import { walletNote } from '@/lib/wallet-ledger'

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await shopRateLimit(user.id)) || !(await rateLimit(`shop-buy-consumable:${user.id}`, 15, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json()
    const { character_id, consumable_type, quantity = 1, expected_cost } = body

    if (!character_id || !consumable_type) {
      return NextResponse.json(
        { error: 'character_id and consumable_type are required' },
        { status: 400 }
      )
    }

    // Only direct-sale potions belong in this route. Other enum values are
    // reward/offers-only and must not be buyable through direct API calls.
    if (
      typeof consumable_type !== 'string' ||
      !isDirectPurchaseConsumableType(consumable_type)
    ) {
      return NextResponse.json(
        { error: 'Invalid consumable_type. Must be a direct-sale potion type' },
        { status: 400 }
      )
    }

    if (typeof quantity !== 'number' || quantity < 1 || !Number.isInteger(quantity)) {
      return NextResponse.json(
        { error: 'quantity must be a positive integer' },
        { status: 400 }
      )
    }

    // The app says what it showed. One from before the day's second large potion
    // got dearer shows the flat price and says nothing: it pays what it showed.
    const showedCost = typeof expected_cost === 'number' ? expected_cost : null
    const flatCost = (await getConsumablePrice(consumable_type)) * quantity
    const now = new Date()

    // Use interactive transaction with row-level lock to prevent TOCTOU
    const result = await prisma.$transaction(async (tx) => {
      // Lock the user row for update (gold balance)
      const [userRow] = await tx.$queryRawUnsafe<Array<{ id: string; gold: number }>>(
        `SELECT id, gold FROM users WHERE id = $1 FOR UPDATE`,
        user.id
      )

      if (!userRow) throw new Error('USER_NOT_FOUND')

      // Under the lock: two taps at once cannot both be the day's first.
      const totalCost = showedCost === null
        ? flatCost
        : dayTotal(await getDayPrice(tx, consumable_type, { userId: user.id, characterId: character_id }, now), quantity)
      if (showedCost !== null && showedCost !== totalCost) throw new Error('PRICE_CHANGED')
      if (userRow.gold < totalCost) throw new Error('NOT_ENOUGH_GOLD')

      // Verify character ownership
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true },
      })

      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      const updatedUser = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: totalCost }, ...walletNote(potionWalletReason(consumable_type), character_id) },
      })

      const consumable = await tx.consumableInventory.upsert({
        where: {
          characterId_consumableType: {
            characterId: character_id,
            consumableType: consumable_type as ConsumableType,
          },
        },
        create: {
          characterId: character_id,
          consumableType: consumable_type as ConsumableType,
          quantity,
        },
        update: {
          quantity: { increment: quantity },
        },
      })

      return { updatedUser, consumable, totalCost }
    })

    // BUG-58 (QA 2026-04-10): track gold_spent for Big Spender daily quest and
    // weekly BP Spendthrift challenge. Previously only shop/buy and shop/upgrade
    // tracked gold spend, so consumable purchases were "free" from the quest
    // system's POV. Outside the tx — non-critical to the purchase result.
    await Promise.all([
      updateDailyQuestProgress(prisma, character_id, 'gold_spent', result.totalCost),
      updateWeeklyChallengeProgress(prisma, character_id, 'gold_spent', result.totalCost),
    ])

    return NextResponse.json({
      consumable: result.consumable,
      gold: result.updatedUser.gold,
      gems: result.updatedUser.gems,
      // Legacy nested shape preserved for backwards compatibility
      character: {
        gold: result.updatedUser.gold,
        gems: result.updatedUser.gems,
      },
      cost: result.totalCost,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'PRICE_CHANGED') {
        return NextResponse.json({ error: 'The price has changed. Look again.', code: 'PRICE_CHANGED' }, { status: 409 })
      }
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
    }
    console.error('buy consumable error:', error)
    return NextResponse.json(
      { error: 'Failed to buy consumable' },
      { status: 500 }
    )
  }
}
