import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getUpgradeStatBonus } from '@/lib/game/item-balance'
import { buildEffectiveItemStats } from '@/lib/game/item-stats'
import { chestOffers, chestSlots } from '@/lib/game/stash-chest'

/**
 * GET /api/stash — list all items in the user's account-level stash.
 * Shared across all characters of the same user. The chest is bought
 * (`/api/stash/buy`): `chestTier` 0 and `maxSlots` 0 = none yet, `chests` = the
 * four sizes with what each costs this account now.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const [chest, stashItems] = await Promise.all([
      prisma.stashChest.findUnique({ where: { userId: user.id }, select: { tier: true } }),
      prisma.stashItem.findMany({
        where: { userId: user.id },
        include: {
          item: {
            select: {
              id: true, itemName: true, itemType: true, rarity: true, itemLevel: true,
              baseStats: true, setName: true, specialEffect: true, uniquePassive: true,
              imageUrl: true, imageKey: true, classRestriction: true, description: true,
              catalogId: true, buyPrice: true, sellPrice: true,
            },
          },
        },
        orderBy: { storedAt: 'desc' },
      }),
    ])
    const tier = chest?.tier ?? 0

    const upgradeStatBonus = await getUpgradeStatBonus()
    const enriched = stashItems.map((si) => {
      const effectiveStats = buildEffectiveItemStats(
        si.item.baseStats,
        si.rolledStats,
        si.upgradeLevel,
        upgradeStatBonus,
      )
      return { ...si, effectiveStats }
    })

    return NextResponse.json({
      items: enriched,
      maxSlots: chestSlots(tier),
      usedSlots: stashItems.length,
      chestTier: tier,
      chests: chestOffers(tier),
    })
  } catch (error) {
    console.error('[stash/GET]', error)
    return NextResponse.json({ error: 'Failed to load stash' }, { status: 500 })
  }
}
