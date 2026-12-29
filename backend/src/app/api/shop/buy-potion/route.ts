import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { ConsumableType } from '@prisma/client'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { isStaminaPotion, STAMINA_POTION_TYPES } from '@/lib/game/consumable-effects'
import { getConsumablePrice, potionWalletReason } from '@/lib/game/consumable-pricing'
import { walletNote } from '@/lib/wallet-ledger'

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const body = await req.json()
    const { character_id, potion_type } = body

    if (!character_id || !potion_type) {
      return NextResponse.json(
        { error: 'character_id and potion_type are required' },
        { status: 400 }
      )
    }

    if (
      typeof potion_type !== 'string' ||
      !Object.values(ConsumableType).includes(potion_type as ConsumableType) ||
      !isStaminaPotion(potion_type as ConsumableType)
    ) {
      return NextResponse.json(
        { error: `Invalid potion_type. Must be one of: ${Array.from(STAMINA_POTION_TYPES).join(', ')}` },
        { status: 400 }
      )
    }
    const price = await getConsumablePrice(potion_type as ConsumableType)

    // Use interactive transaction with row-level lock to prevent TOCTOU
    const result = await prisma.$transaction(async (tx) => {
      // Lock the user row for update (gold balance)
      const [userRow] = await tx.$queryRawUnsafe<Array<{ id: string; gold: number }>>(
        `SELECT id, gold FROM users WHERE id = $1 FOR UPDATE`,
        user.id
      )

      if (!userRow) throw new Error('USER_NOT_FOUND')
      if (userRow.gold < price) throw new Error('NOT_ENOUGH_GOLD')

      // Verify character ownership
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true },
      })

      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      const updatedUser = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: price }, ...walletNote(potionWalletReason(potion_type), character_id) },
        select: { gold: true, gems: true },
      })

      const consumable = await tx.consumableInventory.upsert({
        where: {
          characterId_consumableType: {
            characterId: character_id,
            consumableType: potion_type as ConsumableType,
          },
        },
        create: {
          characterId: character_id,
          consumableType: potion_type as ConsumableType,
          quantity: 1,
        },
        update: {
          quantity: { increment: 1 },
        },
      })

      return { updatedUser, consumable }
    })

    // BUG-58 (QA 2026-04-10): track gold_spent for Big Spender daily quest and
    // weekly BP Spendthrift challenge on legacy potion purchases too.
    await Promise.all([
      updateDailyQuestProgress(prisma, character_id, 'gold_spent', price),
      updateWeeklyChallengeProgress(prisma, character_id, 'gold_spent', price),
    ])

    return NextResponse.json({
      consumable: result.consumable,
      character: {
        gold: result.updatedUser.gold,
        gems: result.updatedUser.gems,
      },
      cost: price,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
    }
    console.error('buy potion error:', error)
    return NextResponse.json(
      { error: 'Failed to buy potion' },
      { status: 500 }
    )
  }
}
