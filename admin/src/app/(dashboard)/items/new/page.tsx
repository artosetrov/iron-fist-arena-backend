import { ItemEditorClient } from '../_components/item-editor-client'
import { requireAdmin } from '@/lib/auth'

export default async function NewItemPage() {
  await requireAdmin()
  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Создать вещь</h1>
        <p className="text-muted-foreground">Новая вещь в каталоге.</p>
      </div>
      <ItemEditorClient item={null} />
    </div>
  )
}
