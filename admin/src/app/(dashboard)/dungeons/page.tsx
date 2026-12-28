import { prisma } from '@/lib/prisma'
import { DungeonsClient } from './dungeons-client'
import { requireAdmin } from '@/lib/auth'

async function getDungeons() {
  return prisma.dungeon.findMany({
    include: {
      bosses: { orderBy: { floorNumber: 'asc' }, select: { id: true, name: true, floorNumber: true } },
      _count: { select: { waves: true, drops: true } },
    },
    orderBy: [{ sortOrder: 'asc' }, { createdAt: 'asc' }],
  })
}

export default async function DungeonsPage() {
  await requireAdmin()
  const dungeons = await getDungeons()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Подземелья</h1>
        <p className="text-muted-foreground">
          Боссы, добыча и вход.
        </p>
      </div>
      <DungeonsClient dungeons={JSON.parse(JSON.stringify(dungeons))} />
    </div>
  )
}
