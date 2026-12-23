import { getAdminUser } from '@/lib/auth'
import { redirect } from 'next/navigation'
import { listConfigSnapshots } from '@/actions/snapshots'
import { SnapshotsClient } from './snapshots-client'

export default async function SnapshotsPage() {
  const admin = await getAdminUser()
  if (!admin) redirect('/login')

  const snapshots = await listConfigSnapshots()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Снимки настроек</h1>
        <p className="text-muted-foreground">
          Копия всех настроек целиком: числа, раскладка города, карта подземелий. Чтобы вернуть одну правку баланса, хватит кнопки на странице «Числа игры».
        </p>
      </div>
      <SnapshotsClient
        snapshots={snapshots.map((s) => ({
          id: s.id,
          name: s.name,
          description: s.description,
          createdBy: s.createdBy,
          createdAt: s.createdAt.toISOString(),
          configCount: Array.isArray(s.configs) ? s.configs.length : 0,
        }))}
      />
    </div>
  )
}
