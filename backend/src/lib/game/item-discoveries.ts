// =============================================================================
// item-discoveries.ts — what an account has ever held
//
// An item leaves an account by being sold, drunk, or deleted with its hero, and
// those places call `rememberItems` first. Everything else is still held, so
// "found" is what is remembered plus what is held now; looking at the collection
// writes the second into the first. Remembering is never allowed to stop a sale.
// =============================================================================

import type { Prisma, PrismaClient } from '@prisma/client'

type Db = Pick<PrismaClient, 'item' | 'itemDiscovery' | 'consumableInventory'>

/** The items of these heroes and of the account's stash, as an Item filter. */
export function heldBy(userId: string): Prisma.ItemWhereInput {
  return {
    OR: [
      { equipment: { some: { character: { userId } } } },
      { stashItems: { some: { userId } } },
    ],
  }
}

export async function rememberItems(db: Db, userId: string, catalogIds: string[]): Promise<void> {
  if (!catalogIds.length) return
  try {
    await db.itemDiscovery.createMany({
      data: [...new Set(catalogIds)].map((catalogId) => ({ userId, catalogId })),
      skipDuplicates: true,
    })
  } catch (error) {
    console.error('item discoveries: not remembered', error)
  }
}

/** Every catalog id the account has found. */
export async function foundItems(db: Db, userId: string): Promise<Set<string>> {
  const [held, potions, remembered] = await Promise.all([
    db.item.findMany({ where: heldBy(userId), select: { catalogId: true } }),
    db.consumableInventory.findMany({ where: { character: { userId } }, select: { consumableType: true } }),
    db.itemDiscovery.findMany({ where: { userId }, select: { catalogId: true } }).catch((error: unknown) => {
      console.error('item discoveries: not read', error)
      return []
    }),
  ])
  const known = new Set(remembered.map((r) => r.catalogId))
  const now = [...held.map((i) => i.catalogId), ...potions.map((p) => p.consumableType)]
  const fresh = now.filter((id) => !known.has(id))
  await rememberItems(db, userId, fresh)
  return new Set([...known, ...now])
}
