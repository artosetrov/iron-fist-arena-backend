import { AssetsClient } from './assets-client'

export default function AssetsPage() {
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
