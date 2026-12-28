import { AssetsClient } from './assets-client'
import { requireAdmin } from '@/lib/auth'

export default async function AssetsPage() {
  await requireAdmin()
  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Картинки</h1>
        <p className="text-muted-foreground">
          Файлы игры в хранилище Supabase.
        </p>
      </div>
      <AssetsClient />
    </div>
  )
}
