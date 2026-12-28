import { prisma } from '@/lib/prisma'
import { SeasonsClient } from './seasons-client'
import { requireAdmin } from '@/lib/auth'

async function getSeasons() {
  return prisma.season.findMany({
    orderBy: { number: 'desc' },
  })
}

export default async function SeasonsPage() {
  await requireAdmin()
  const seasons = await getSeasons()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Сезоны</h1>
        <p className="text-muted-foreground">
          Сезон даёт Battle Pass. Без активного сезона он не работает.
        </p>
      </div>
      <SeasonsClient seasons={JSON.parse(JSON.stringify(seasons))} />
    </div>
  )
}
