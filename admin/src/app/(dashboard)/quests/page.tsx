import { getQuestDefinitions } from '@/actions/quest-definitions'
import { QuestsClient } from './quests-client'
import { requireAdmin } from '@/lib/auth'

export default async function QuestsPage() {
  await requireAdmin()
  const quests = await getQuestDefinitions()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Задания дня</h1>
        <p className="text-muted-foreground">
          Что игрок делает за день и что за это получает.
        </p>
      </div>
      <QuestsClient initialQuests={quests} />
    </div>
  )
}
