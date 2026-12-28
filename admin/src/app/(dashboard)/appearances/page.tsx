import { getAppearances } from '@/actions/appearances'
import { AppearancesClient } from './appearances-client'
import { requireAdmin } from '@/lib/auth'

export default async function AppearancesPage() {
  await requireAdmin()
  const skins = await getAppearances()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Скины</h1>
        <p className="text-muted-foreground">
          Внешность героев для экрана «Внешность». Скинов: {skins.length}.
        </p>
      </div>
      <AppearancesClient skins={JSON.parse(JSON.stringify(skins))} />
    </div>
  )
}
