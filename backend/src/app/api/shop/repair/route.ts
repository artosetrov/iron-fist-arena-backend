import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { repairCost as computeRepairCost } from '@/lib/game/item-balance'
import { rateLimit, shopRateLimit } from '@/lib/rate-limit'
import { walletNote } from '@/lib/wallet-ledger'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await shopRateLimit(user.id)) || !(await rateLimit(`shop-repair:${user.id}`, 15, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json()
    const { character_id, inventory_id } = body

    if (!character_id || !inventory_id) {
      return NextResponse.json(
        { error: 'character_id and inventory_id are required' },
        { status: 400 }
      )
    }

    // Use interactive transaction with row-level lock to prevent TOCTOU
    const { updatedUser, updatedItem, repairCost } = await prisma.$transaction(async (tx) => {
      // Lock the user row for update (gold balance)
      const [userRow] = await tx.$queryRawUnsafe<Array<{ id: string; gold: number; gems: number }>>(
        `SELECT id, gold, gems FROM users WHERE id = $1 FOR UPDATE`,
        user.id
      )

      if (!userRow) throw new Error('USER_NOT_FOUND')

      // Verify character ownership
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true },
      })

      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      // Get the inventory item
      const inventoryItem = await tx.equipmentInventory.findUnique({
        where: { id: inventory_id },
        include: { item: { select: { rarity: true } } },
      })

      if (!inventoryItem) throw new Error('ITEM_NOT_FOUND')
      if (inventoryItem.characterId !== character_id) throw new Error('ITEM_FORBIDDEN')
      if (inventoryItem.durability >= inventoryItem.maxDurability) throw new Error('FULL_DURABILITY')

      // (maxDurability - durability) × 5 gold × rarity multiplier — see repairCost.
      const cost = computeRepairCost(
        inventoryItem.maxDurability - inventoryItem.durability,
        inventoryItem.item?.rarity,
      )

      if (userRow.gold < cost) throw new Error('NOT_ENOUGH_GOLD')

      const updatedUser = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: cost }, ...walletNote('repair', character_id) },
      })

      const updatedItem = await tx.equipmentInventory.update({
        where: { id: inventory_id },
        data: { durability: inventoryItem.maxDurability },
        include: { item: true },
      })

      return { updatedUser, updatedItem, repairCost: cost }
    })

    // Gold spent on repairs is gold spent: Big Spender and the weekly
    // Spendthrift stood still while the anvil took hundreds (QA 2026-12-28).
    // The gold is already gone, so a quest hiccup must not read as a failed repair.
    await Promise.all([
      updateDailyQuestProgress(prisma, character_id, 'gold_spent', repairCost),
      updateWeeklyChallengeProgress(prisma, character_id, 'gold_spent', repairCost),
    ]).catch((err) => console.error('repair quest progress error:', err))

    return NextResponse.json({
      inventoryItem: updatedItem,
      gold: updatedUser.gold,
      gems: updatedUser.gems,
      // Legacy nested shape preserved for backwards compatibility
      character: {
        gold: updatedUser.gold,
        gems: updatedUser.gems,
      },
      repairCost,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'ITEM_NOT_FOUND') return NextResponse.json({ error: 'Inventory item not found' }, { status: 404 })
      if (error.message === 'ITEM_FORBIDDEN') return NextResponse.json({ error: 'Item does not belong to this character' }, { status: 403 })
      if (error.message === 'FULL_DURABILITY') return NextResponse.json({ error: 'Item is already at full durability' }, { status: 400 })
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
    }
    console.error('repair item error:', error)
    return NextResponse.json(
      { error: 'Failed to repair item' },
      { status: 500 }
    )
  }
}
