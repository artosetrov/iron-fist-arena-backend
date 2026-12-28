import { listCampaigns, getPushStats } from '@/actions/push'
import { PushClient } from './push-client'
import { requireAdmin } from '@/lib/auth'

export default async function PushPage() {
  await requireAdmin()
  const [campaigns, stats] = await Promise.all([
    listCampaigns(),
    getPushStats(),
  ])
  return <PushClient initialCampaigns={JSON.parse(JSON.stringify(campaigns))} stats={stats} />
}
