import { prisma } from '@/lib/prisma'
import { resolveImagesForItems } from '@/lib/item-image-resolver'
import { ItemsClient } from './items-client'
import { requireAdmin } from '@/lib/auth'

async function getItems() {
  const raw = await prisma.item.findMany({
    orderBy: [{ rarity: 'desc' }, { itemLevel: 'desc' }, { itemName: 'asc' }],
  })

  // Borrow art from siblings of the same itemType+rarity for items that have
  // no own imageKey/imageUrl. The flag `imageBorrowed` lets the UI badge them
  // so admins can tell what still needs real art uploaded.
  const resolved = await resolveImagesForItems(prisma, raw)

  return resolved
}

export default async function ItemsPage() {
  await requireAdmin()
  const items = await getItems()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Вещи</h1>
        <p className="text-muted-foreground">
          Всё, что можно надеть, купить и выбить. Вещей: {items.length}.
        </p>
      </div>
      <ItemsClient items={JSON.parse(JSON.stringify(items))} />
    </div>
  )
}
