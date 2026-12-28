import { countRecipients, listMailMessages } from '@/actions/mail'
import { MailClient } from './mail-client'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Почта' }

export default async function MailPage({ searchParams }: { searchParams: Promise<{ to?: string; name?: string }> }) {
  await requireAdmin()
  const [{ to, name }, data, all, newcomers] = await Promise.all([searchParams, listMailMessages(1, 50), countRecipients(), countRecipients({ maxLevel: 4 })])
  return (
    <MailClient
      hero={to ? { id: to, name: name ?? 'герой' } : null}
      counts={{ all, newcomers }}
      messages={JSON.parse(JSON.stringify(data.messages))}
    />
  )
}
