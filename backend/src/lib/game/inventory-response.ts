import { prisma } from '@/lib/prisma'
import { getUpgradeStatBonus } from '@/lib/game/item-balance'
import { TWO_HANDED_CATALOG_IDS } from '@/lib/game/item-constants'
import { buildEffectiveItemStats } from '@/lib/game/item-stats'
import { bagForRead, sizeFields } from '@/lib/game/bag'

/**
 * Builds the canonical inventory payload — the exact same shape that
 * GET /api/inventory returns. Used by equip/unequip (and any other
 * mutation endpoints) so the iOS client can merge a single authoritative
 * snapshot instead of juggling partial responses.
 *
 * Shape: { equipment: [...with effectiveStats+isTwoHanded], consumables, inventorySlots }
 *
 * BUG-62 (2026-04-11): equip/unequip previously returned only
 * `{ equipment }`, which forced the client to locally preserve
 * consumables on every merge. Any divergence between the optimistic
 * prediction and the server's answer silently wiped consumables until
 * the next full load. Returning the full snapshot here is the only
 * robust fix.
 *
 * The bag as a grid (flag `bag_grid`, 2026-12-31): for a hero on the grid the
 * answer also has `bag` (rows, the price of the next one, what lies at his
 * feet) and every gear row says how many cells it takes (`bagW`, `bagH`) next
 * to where it stands (`bagX`, `bagY`). `wantGrid` is what the flag and the app
 * say, and only GET /api/inventory knows it: it moves the hero onto the grid or
 * off it. Left out (equip, unequip), the hero stays where he is. For a hero
 * off the grid the answer and its queries are what they were.
 */
export async function buildInventoryResponse(characterId: string, wantGrid?: boolean) {
  const readThings = () => Promise.all([
    prisma.equipmentInventory.findMany({
      where: { characterId },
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
      orderBy: { acquiredAt: 'desc' },
    }),
    prisma.consumableInventory.findMany({
      where: { characterId },
      orderBy: { consumableType: 'asc' },
    }),
  ])

  const [character, things] = await Promise.all([
    prisma.character.findUnique({
      where: { id: characterId },
      select: { inventorySlots: true, bagGrid: true, bagRows: true },
    }),
    readThings(),
  ])
  let [equipment, consumables] = things

  // Worn things give their cells back and new ones find a place here, so the
  // rows are read again only when a place was written.
  const bag = character && (character.bagGrid || wantGrid)
    ? await bagForRead(prisma, characterId, character, { gear: equipment, stacks: consumables }, wantGrid)
    : null
  if (bag?.changed) [equipment, consumables] = await readThings()

  const upgradeStatBonus = await getUpgradeStatBonus()
  const equipmentWithEffectiveStats = equipment.map((eq) => {
    const effectiveStats = buildEffectiveItemStats(
      eq.item.baseStats,
      eq.rolledStats,
      eq.upgradeLevel,
      upgradeStatBonus,
    )
    const isTwoHanded =
      eq.item.itemType === 'weapon' && TWO_HANDED_CATALOG_IDS.has(eq.item.catalogId)
    return { ...eq, effectiveStats, isTwoHanded, ...(bag ? sizeFields(eq.item) : {}) }
  })

  return {
    equipment: equipmentWithEffectiveStats,
    consumables,
    inventorySlots: character?.inventorySlots ?? 28,
    ...(bag ? { bag: bag.view } : {}),
  }
}
