import { getEvents } from '@/actions/events'
import { EventsClient } from './events-client'

export default async function EventsPage() {
  const events = await getEvents()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">События</h1>
        <p className="text-muted-foreground">
          Временные бонусы на арене. Баннера в приложении пока нет, поэтому расскажи о событии письмом.
        </p>
      </div>
      <EventsClient events={JSON.parse(JSON.stringify(events))} />
    </div>
  )
}
