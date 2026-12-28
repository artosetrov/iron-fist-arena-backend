import { getBattlePassRewards, getSeasons } from '@/actions/battle-pass-rewards'
import { BattlePassClient } from './battle-pass-client'
import { requireAdmin } from '@/lib/auth'

export default async function BattlePassPage() {
  await requireAdmin()
  const [rewards, seasons] = await Promise.all([
    getBattlePassRewards(),
    getSeasons(),
  ])

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Награды Battle Pass</h1>
        <p className="text-muted-foreground">
          Что игрок получает на каждом уровне сезона.
        </p>
      </div>
      <BattlePassClient
        rewards={JSON.parse(JSON.stringify(rewards))}
        seasons={JSON.parse(JSON.stringify(seasons))}
      />
    </div>
  )
}
