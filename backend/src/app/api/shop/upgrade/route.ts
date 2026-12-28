import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getUpgradeChancesConfig } from '@/lib/game/live-config'
import { updateDailyQuestProgress } from '@/lib/game/daily-quests'
import { updateWeeklyChallengeProgress } from '@/lib/game/weekly-challenges'
import { recalculateDerivedStats } from '@/lib/game/equipment-stats'
import { invalidateSkillCache, invalidatePassiveCache } from '@/lib/game/combat-loader'
import { rateLimit, shopRateLimit } from '@/lib/rate-limit'
import { incrementGuildChallenge } from '@/lib/game/guild-challenge'
import { track as trackAnalytics } from '@/lib/analytics'
import {
  getUpgradeCost,
  getUpgradeSuccessChance,
  getUpgradeProtectionCost,
  getUpgradeDowngradeThreshold,
  getUpgradeStatBonus,
} from '@/lib/game/item-balance'
import { buildEffectiveItemStats } from '@/lib/game/item-stats'
import { afterResponse } from '@/lib/after-response'
import { walletNote } from '@/lib/wallet-ledger'

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await shopRateLimit(user.id)) || !(await rateLimit(`upgrade:${user.id}`, 15, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const UPGRADE_CHANCES = await getUpgradeChancesConfig()
    const body = await req.json()
    const { character_id, inventory_id, use_protection } = body

    if (!character_id || !inventory_id) {
      return NextResponse.json(
        { error: 'character_id and inventory_id are required' },
        { status: 400 }
      )
    }

    // Price, chance and cap are counted from this read; the transaction checks
    // under the item's lock that the level is still the same.
    const inventoryItem = await prisma.equipmentInventory.findUnique({
      where: { id: inventory_id },
      include: { item: true },
    })

    if (!inventoryItem) {
      return NextResponse.json({ error: 'Inventory item not found' }, { status: 404 })
    }
    if (inventoryItem.characterId !== character_id) {
      return NextResponse.json({ error: 'Item does not belong to this character' }, { status: 403 })
    }

    const currentLevel = inventoryItem.upgradeLevel
    if (currentLevel >= UPGRADE_CHANCES.length) {
      return NextResponse.json({ error: 'Item is already at maximum upgrade level' }, { status: 400 })
    }

    // Read upgrade parameters from config (DB-driven)
    const upgradeCost = await getUpgradeCost(currentLevel)
    const successChance = await getUpgradeSuccessChance(currentLevel)
    const protectionCost = await getUpgradeProtectionCost()
    const downgradeThreshold = await getUpgradeDowngradeThreshold()

    const roll = Math.random() * 100
    const success = roll < successChance

    // Use interactive transaction with row-level lock to prevent TOCTOU
    const result = await prisma.$transaction(async (tx) => {
      // Lock user row for update (gold and gems balance)
      const [userRow] = await tx.$queryRawUnsafe<Array<{ id: string; gold: number; gems: number }>>(
        `SELECT id, gold, gems FROM users WHERE id = $1 FOR UPDATE`,
        user.id
      )

      if (!userRow) throw new Error('USER_NOT_FOUND')
      if (userRow.gold < upgradeCost) throw new Error('NOT_ENOUGH_GOLD')

      // Verify character ownership
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true },
      })

      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      const [held] = await tx.$queryRawUnsafe<Array<{ character_id: string; upgrade_level: number }>>(
        `SELECT character_id, upgrade_level FROM equipment_inventory WHERE id = $1 FOR UPDATE`,
        inventory_id
      )
      if (!held || held.character_id !== character_id) throw new Error('ITEM_GONE')
      if (held.upgrade_level !== currentLevel) throw new Error('ITEM_CHANGED')

      // Protection source. A Protection Scroll in the character's consumable
      // inventory (Adventurer's Bundles grant them; nothing consumed them
      // before 2026-10-14) is used first; gems are the fallback. The scroll
      // row is locked so two concurrent attempts cannot both spend the last
      // scroll. Like the gem path, nothing is charged on a successful roll.
      // A failure below the downgrade threshold costs nothing but the gold,
      // so protection there has nothing to protect. It used to be charged
      // anyway (gems or a scroll for no effect).
      const protectionApplies = Boolean(use_protection) && currentLevel >= downgradeThreshold
      let scrollsOwned = 0
      if (protectionApplies) {
        const [scrollRow] = await tx.$queryRawUnsafe<Array<{ quantity: number }>>(
          `SELECT quantity FROM consumable_inventory
            WHERE character_id = $1 AND consumable_type = 'protection_scroll'::"ConsumableType"
            FOR UPDATE`,
          character_id
        )
        scrollsOwned = scrollRow?.quantity ?? 0
        if (scrollsOwned <= 0 && userRow.gems < protectionCost) {
          throw new Error('NOT_ENOUGH_GEMS')
        }
      }

      // Deduct gold
      let updatedUser = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: upgradeCost }, ...walletNote('upgrade', character_id) },
      })

      let updatedItem = inventoryItem
      let protectionUsed = false
      let protectionSource: 'scroll' | 'gems' | null = null
      let scrollsRemaining = scrollsOwned
      let levelLost = false

      if (success) {
        // Upgrade succeeded — increment level, no gem cost
        updatedItem = await tx.equipmentInventory.update({
          where: { id: inventory_id },
          data: { upgradeLevel: { increment: 1 } },
          include: { item: true },
        })
      } else {
        // Upgrade failed
        if (protectionApplies) {
          // Protection consumed — level stays the same. Scroll first, gems second.
          if (scrollsOwned > 0) {
            await tx.consumableInventory.update({
              where: { characterId_consumableType: { characterId: character_id, consumableType: 'protection_scroll' } },
              data: { quantity: { decrement: 1 } },
            })
            scrollsRemaining = scrollsOwned - 1
            protectionSource = 'scroll'
          } else {
            updatedUser = await tx.user.update({
              where: { id: user.id },
              data: { gems: { decrement: protectionCost }, ...walletNote('upgrade_protection', character_id) },
            })
            protectionSource = 'gems'
          }
          protectionUsed = true
        } else if (currentLevel >= downgradeThreshold) {
          // No protection and level is at/above threshold — lose one level
          updatedItem = await tx.equipmentInventory.update({
            where: { id: inventory_id },
            data: { upgradeLevel: { decrement: 1 } },
            include: { item: true },
          })
          levelLost = true
        }
        // If currentLevel < threshold and no protection, nothing extra happens (gold already spent)
      }

      return { updatedUser, updatedItem, protectionUsed, protectionSource, scrollsRemaining, levelLost }
    })

    // Non-critical post-transaction work — daily + weekly quest progress
    await Promise.all([
      updateDailyQuestProgress(prisma, character_id, 'item_upgrade'),
      updateDailyQuestProgress(prisma, character_id, 'gold_spent', upgradeCost),
      // W3.D5 — Weekly BP challenges: Master Smith + Spendthrift slots
      updateWeeklyChallengeProgress(prisma, character_id, 'item_upgrade'),
      updateWeeklyChallengeProgress(prisma, character_id, 'gold_spent', upgradeCost),
    ])
    if (success) {
      afterResponse('guild challenge', () => incrementGuildChallenge(prisma, 'items_upgraded', 1))
    }

    if (success && result.updatedItem.isEquipped) {
      await recalculateDerivedStats(character_id)
      await invalidateSkillCache(character_id)
      await invalidatePassiveCache(character_id)
    }
    if (!success && result.levelLost && result.updatedItem.isEquipped) {
      await recalculateDerivedStats(character_id)
      await invalidateSkillCache(character_id)
      await invalidatePassiveCache(character_id)
    }

    let newLevel = currentLevel
    if (success) {
      newLevel = currentLevel + 1
    } else if (result.levelLost) {
      newLevel = currentLevel - 1
    }

    // Calculate effective stats (base + rolled + upgrade bonus) for before and after
    const upgradeStatBonus = await getUpgradeStatBonus()
    const effectiveStats = buildEffectiveItemStats(
      result.updatedItem.item.baseStats,
      result.updatedItem.rolledStats,
      newLevel,
      upgradeStatBonus,
    )
    const previousEffectiveStats = buildEffectiveItemStats(
      result.updatedItem.item.baseStats,
      result.updatedItem.rolledStats,
      currentLevel,
      upgradeStatBonus,
    )
    const statChanges: Record<string, { before: number; after: number; diff: number }> = {}

    for (const stat of new Set([
      ...Object.keys(previousEffectiveStats),
      ...Object.keys(effectiveStats),
    ])) {
      const before = previousEffectiveStats[stat] ?? 0
      const after = effectiveStats[stat] ?? 0
      statChanges[stat] = { before, after, diff: after - before }
    }

    trackAnalytics({
      name: 'shop_upgrade',
      userId: user.id,
      characterId: character_id,
      itemId: inventory_id,
      catalogId: inventoryItem.item.catalogId,
      fromLevel: currentLevel,
      toLevel: newLevel,
      success,
    })

    return NextResponse.json({
      success,
      inventoryItem: result.updatedItem,
      gold: result.updatedUser.gold,
      gems: result.updatedUser.gems,
      // Legacy nested shape preserved for backwards compatibility
      character: {
        gold: result.updatedUser.gold,
        gems: result.updatedUser.gems,
      },
      upgradeCost,
      newLevel,
      protection_used: result.protectionUsed,
      protection_source: result.protectionSource,
      protection_scrolls_remaining: result.scrollsRemaining,
      level_lost: result.levelLost,
      effectiveStats,
      previousEffectiveStats,
      statChanges,
      upgradeStatBonus,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
      if (error.message === 'NOT_ENOUGH_GEMS') return NextResponse.json({ error: 'Not enough gems for protection scroll' }, { status: 400 })
      if (error.message === 'ITEM_GONE') return NextResponse.json({ error: 'Inventory item not found' }, { status: 404 })
      if (error.message === 'ITEM_CHANGED') return NextResponse.json({ error: 'This item has just been worked on. Try again.' }, { status: 409 })
    }
    console.error('upgrade item error:', error)
    return NextResponse.json({ error: 'Failed to upgrade item' }, { status: 500 })
  }
}
