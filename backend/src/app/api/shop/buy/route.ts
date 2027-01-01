import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { isTrophyItem } from '@/lib/game/dungeon-loot'
import { isBroodItem } from '@/lib/game/brood-sets'
import { openBag } from '@/lib/game/bag'
import { rateLimit, shopRateLimit } from '@/lib/rate-limit'
import { walletNote } from '@/lib/wallet-ledger'

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await shopRateLimit(user.id)) || !(await rateLimit(`shop-buy:${user.id}`, 15, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json()
    const { character_id, item_catalog_id } = body

    if (!character_id || !item_catalog_id) {
      return NextResponse.json(
        { error: 'character_id and item_catalog_id are required' },
        { status: 400 }
      )
    }

    // Find the item in the catalog (read-only, no race concern)
    const item = await prisma.item.findUnique({
      where: { catalogId: item_catalog_id },
    })

    // Gear with a price. What is won in fights is never sold, a potion is bought
    // with /shop/buy-consumable at the live price, and nothing is had for free.
    if (
      !item || item.itemType === 'consumable' || item.buyPrice <= 0 ||
      isTrophyItem(item.catalogId) || isBroodItem(item.catalogId)
    ) {
      return NextResponse.json({ error: 'Item not found in catalog' }, { status: 404 })
    }

    // Use interactive transaction with row-level lock to prevent TOCTOU
    const result = await prisma.$transaction(async (tx) => {
      // Lock the user row for update (gold balance)
      const [userRow] = await tx.$queryRawUnsafe<Array<{ id: string; gold: number; gems: number }>>(
        `SELECT id, gold, gems FROM users WHERE id = $1 FOR UPDATE`,
        user.id
      )

      if (!userRow) throw new Error('USER_NOT_FOUND')
      if (userRow.gold < item.buyPrice) throw new Error('NOT_ENOUGH_GOLD')

      // Verify character ownership and get inventory slots
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true, inventorySlots: true, bagGrid: true, bagRows: true },
      })

      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      // A free slot off the grid; on it the cells this thing takes, and nothing
      // is sold while gear lies at the hero's feet.
      const bag = await openBag(tx, character_id, character)
      const spot = bag.cluttered ? null : bag.room(item.itemType, item.catalogId)
      if (!spot) throw new Error('INVENTORY_FULL')

      const updatedUser = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: item.buyPrice }, ...walletNote('shop_item', character_id) },
      })

      const inventoryItem = await tx.equipmentInventory.create({
        data: {
          characterId: character_id,
          itemId: item.id,
          upgradeLevel: 0,
          durability: 100,
          maxDurability: 100,
          isEquipped: false,
          ...spot,
        },
        include: { item: true },
      })

      return { updatedUser, inventoryItem }
    })

    // Update daily + weekly + tutorial quest progress (outside transaction, non-critical)
    await Promise.all([
      updateDailyQuestProgress(prisma, character_id, 'gold_spent', item.buyPrice),
      // W3.D5 — Weekly BP challenge: Spendthrift slot
      updateWeeklyChallengeProgress(prisma, character_id, 'gold_spent', item.buyPrice),
    ])
    // "Suit Up" now completes on equipping armor (inventory/equip),
    // not on buying — buying a robe no longer ticks a defense quest.

    return NextResponse.json({
      inventoryItem: result.inventoryItem,
      gold: result.updatedUser.gold,
      gems: result.updatedUser.gems,
      // Legacy nested shape preserved for backwards compatibility
      character: {
        gold: result.updatedUser.gold,
        gems: result.updatedUser.gems,
      },
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
      if (error.message === 'INVENTORY_FULL') return NextResponse.json({ error: 'Inventory is full' }, { status: 409 })
    }
    console.error('buy item error:', error)
    return NextResponse.json({ error: 'Failed to buy item' }, { status: 500 })
  }
}
