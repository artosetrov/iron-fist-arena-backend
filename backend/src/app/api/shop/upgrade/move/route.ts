import { NextRequest, NextResponse } from 'next/server'
import { ItemType } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { recalculateDerivedStats } from '@/lib/game/equipment-stats'
import { invalidateSkillCache, invalidatePassiveCache } from '@/lib/game/combat-loader'
import { rateLimit, shopRateLimit } from '@/lib/rate-limit'
import { track as trackAnalytics } from '@/lib/analytics'
import { getUpgradeMoveCost } from '@/lib/game/item-balance'
import { ITEM_TYPE_TO_SLOTS } from '@/lib/game/equip-slots'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { walletNote } from '@/lib/wallet-ledger'

interface HeldRow {
  id: string
  character_id: string
  upgrade_level: number
  is_equipped: boolean
  item_type: ItemType
}

/** Two pieces that can be worn in the same place: a necklace and an amulet, two rings. */
function shareASlot(a: ItemType, b: ItemType): boolean {
  const slotsA = ITEM_TYPE_TO_SLOTS[a] ?? []
  const slotsB = ITEM_TYPE_TO_SLOTS[b] ?? []
  return slotsA.some((slot) => slotsB.includes(slot))
}

/**
 * POST /api/shop/upgrade/move — the blacksmith carries the upgrade over.
 *
 * The two items swap their upgrade levels for gold: the better-upgraded one
 * gives its +N to the other and takes that one's level. Nothing is lost and
 * nothing is doubled (a copy would be sold: a sale pays for upgrade levels).
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await shopRateLimit(user.id)) || !(await rateLimit(`upgrade-move:${user.id}`, 15, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json()
    const { character_id, from_inventory_id, to_inventory_id, expected_cost } = body

    if (!character_id || !from_inventory_id || !to_inventory_id) {
      return NextResponse.json(
        { error: 'character_id, from_inventory_id and to_inventory_id are required' },
        { status: 400 },
      )
    }
    if (from_inventory_id === to_inventory_id) {
      return NextResponse.json({ error: 'Pick two different items' }, { status: 400 })
    }

    const result = await prisma.$transaction(async (tx) => {
      const [userRow] = await tx.$queryRawUnsafe<Array<{ id: string; gold: number }>>(
        `SELECT id, gold FROM users WHERE id = $1 FOR UPDATE`,
        user.id,
      )
      if (!userRow) throw new Error('USER_NOT_FOUND')

      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true },
      })
      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      // Both rows under one lock, in id order, so two moves cannot cross.
      const held = await tx.$queryRawUnsafe<HeldRow[]>(
        `SELECT ei.id, ei.character_id, ei.upgrade_level, ei.is_equipped, i.item_type
           FROM equipment_inventory ei JOIN items i ON i.id = ei.item_id
          WHERE ei.id IN ($1, $2)
          ORDER BY ei.id
            FOR UPDATE OF ei`,
        from_inventory_id,
        to_inventory_id,
      )
      const from = held.find((row) => row.id === from_inventory_id)
      const to = held.find((row) => row.id === to_inventory_id)
      if (!from || !to) throw new Error('ITEM_GONE')
      if (from.character_id !== character_id || to.character_id !== character_id) throw new Error('ITEM_GONE')
      if (!shareASlot(from.item_type, to.item_type)) throw new Error('DIFFERENT_SLOT')
      if (from.upgrade_level <= to.upgrade_level) throw new Error('NOTHING_TO_MOVE')

      // The levels that change hands are priced, not the whole +N: moving +5
      // onto a +2 costs levels 3 to 5.
      const cost = (await getUpgradeMoveCost(from.upgrade_level)) - (await getUpgradeMoveCost(to.upgrade_level))
      if (typeof expected_cost === 'number' && expected_cost !== cost) throw new Error('PRICE_CHANGED')
      if (userRow.gold < cost) throw new Error('NOT_ENOUGH_GOLD')

      const updatedUser = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: cost }, ...walletNote('upgrade_move', character_id) },
      })
      const updatedTo = await tx.equipmentInventory.update({
        where: { id: to.id },
        data: { upgradeLevel: from.upgrade_level },
        include: { item: true },
      })
      const updatedFrom = await tx.equipmentInventory.update({
        where: { id: from.id },
        data: { upgradeLevel: to.upgrade_level },
        include: { item: true },
      })

      return { updatedUser, updatedTo, updatedFrom, cost, worn: from.is_equipped || to.is_equipped, moved: from.upgrade_level - to.upgrade_level }
    })

    if (result.worn) {
      await recalculateDerivedStats(character_id)
      await invalidateSkillCache(character_id)
      await invalidatePassiveCache(character_id)
    }
    if (result.cost > 0) {
      await Promise.all([
        updateDailyQuestProgress(prisma, character_id, 'gold_spent', result.cost),
        updateWeeklyChallengeProgress(prisma, character_id, 'gold_spent', result.cost),
      ])
    }

    trackAnalytics({
      name: 'shop_upgrade_move',
      userId: user.id,
      characterId: character_id,
      itemId: to_inventory_id,
      fromItemId: from_inventory_id,
      levels: result.moved,
      cost: result.cost,
    })

    return NextResponse.json({
      success: true,
      gold: result.updatedUser.gold,
      gems: result.updatedUser.gems,
      cost: result.cost,
      toItem: result.updatedTo,
      fromItem: result.updatedFrom,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'ITEM_GONE') return NextResponse.json({ error: 'Inventory item not found' }, { status: 404 })
      if (error.message === 'DIFFERENT_SLOT') return NextResponse.json({ error: 'These two are not worn in the same place' }, { status: 400 })
      if (error.message === 'NOTHING_TO_MOVE') return NextResponse.json({ error: 'There is no upgrade to move' }, { status: 400 })
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
      if (error.message === 'PRICE_CHANGED') return NextResponse.json({ error: 'The price has changed. Look again.' }, { status: 409 })
    }
    console.error('move upgrade error:', error)
    return NextResponse.json({ error: 'Failed to move the upgrade' }, { status: 500 })
  }
}
