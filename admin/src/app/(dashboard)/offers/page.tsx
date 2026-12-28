import { listShopOffers, getOfferStats } from '@/actions/shop-offers'
import { OffersClient } from './offers-client'
import { requireAdmin } from '@/lib/auth'

export default async function OffersPage() {
  await requireAdmin()
  const [offers, stats] = await Promise.all([
    listShopOffers(),
    getOfferStats(),
  ])
  return <OffersClient initialOffers={JSON.parse(JSON.stringify(offers))} stats={stats} />
}
