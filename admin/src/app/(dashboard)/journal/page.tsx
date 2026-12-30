import Link from 'next/link'
import { prisma } from '@/lib/prisma'
import { PARAM_BY_ID } from '@/lib/balance-schema'
import { ACTION_RU, dateTime, fmt } from '@/lib/ru'
import { PageHead } from '@/components/hx/page'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Журнал' }

type Details = { reason?: string; note?: string; changes?: { id: string; from: number; to: number }[]; gold?: number; gems?: number; open?: boolean; recipientCount?: number; subject?: string; userId?: string; own?: boolean; name?: string; keys?: string[] }

const FILTERS: [string, string, string[] | null][] = [
  ['', 'Всё', null],
  ['money', 'Награды и письма', ['grant_reward', 'grant_gold', 'grant_gems', 'grant_item', 'send_mail', 'support_answer', 'support_close', 'delete_mail', 'reset_inventory']],
  ['balance', 'Баланс', ['batch_update_balance', 'revert_balance', 'reset_balance_defaults', 'update_config', 'update_config_batch', 'delete_config', 'restore_config_snapshot', 'seed_config_defaults']],
  ['players', 'Блокировки', ['ban_player', 'unban_player', 'report_ban', 'report_warn', 'report_dismiss']],
]

function describe(action: string, target: string | null, d: Details) {
  if (d.changes?.length) return d.changes.map((c) => `${PARAM_BY_ID.get(c.id)?.title ?? c.id} ${fmt(c.from)} → ${fmt(c.to)}`).join(', ')
  if (action === 'grant_reward') return `${target}: ${[d.gold && `${fmt(d.gold)} золота`, d.gems && `${fmt(d.gems)} гемов`].filter(Boolean).join(', ')}`
  if (action === 'kill_switch') return `${target}: ${d.open ? 'открыто' : 'закрыто'}`
  if (action === 'mark_own') return `${d.name}: ${d.own ? 'не считаем в статистике' : 'снова считаем в статистике'}`
  if (action === 'send_mail') return `«${d.subject}», получателей ${fmt(d.recipientCount)}`
  if (d.keys?.length) return d.keys.slice(0, 5).join(', ') + (d.keys.length > 5 ? ` и ещё ${d.keys.length - 5}` : '')
  return target ?? ''
}

export default async function JournalPage({ searchParams }: { searchParams: Promise<{ f?: string; page?: string }> }) {
  await requireAdmin()
  const params = await searchParams
  const [id, , actions] = FILTERS.find(([k]) => k === (params.f ?? '')) ?? FILTERS[0]
  const page = Math.max(1, Number.parseInt(params.page ?? '1', 10) || 1)
  const size = 50
  const where = actions ? { action: { in: actions } } : {}
  const [logs, total] = await Promise.all([
    prisma.adminLog.findMany({ where, orderBy: { createdAt: 'desc' }, take: size, skip: (page - 1) * size }),
    prisma.adminLog.count({ where }),
  ])
  const people = await prisma.user.findMany({ where: { id: { in: [...new Set(logs.map((l) => l.adminId))] } }, select: { id: true, username: true, email: true } })
  const who = new Map(people.map((p) => [p.id, p.username || p.email || 'Админ']))
  const pages = Math.max(1, Math.ceil(total / size))
  const url = (p: number) => `/journal?${new URLSearchParams({ ...(id ? { f: id } : {}), page: String(p) })}`

  return (
    <>
      <PageHead title="Журнал" note="Кто, что и зачем менял. До 23.12.2026 награды и письма сюда не попадали." />
      <div className="flex flex-wrap gap-2">{FILTERS.map(([k, label]) => <Link key={k} href={k ? `/journal?f=${k}` : '/journal'} aria-current={k === id ? 'true' : undefined} className={`hx-btn ${k === id ? 'border-[#a67c2e] bg-accent text-accent-foreground' : 'border-edge'}`}>{label}</Link>)}</div>
      {logs.length === 0 ? <p className="text-muted-foreground">Таких записей пока нет.</p> : (
        <ul>
          {logs.map((l) => {
            const d = (l.details && typeof l.details === 'object' && !Array.isArray(l.details) ? l.details : {}) as Details
            const text = describe(l.action, l.target, d)
            const why = d.reason || d.note
            return (
              <li key={l.id} className="grid gap-x-5 gap-y-0.5 border-b border-border py-3 md:grid-cols-[150px_200px_1fr]">
                <span className="text-sm text-muted-foreground">{dateTime(l.createdAt)}<span className="md:block"> {who.get(l.adminId) ?? 'Админ'}</span></span>
                <span className="font-medium">{ACTION_RU[l.action] ?? l.action.replace(/[._]/g, ' ')}</span>
                <span className="min-w-0 break-words text-parchment">{d.userId ? <Link href={`/players?id=${d.userId}`} className="underline decoration-iron underline-offset-4 hover:text-primary">{text}</Link> : text}{why && <span className="block text-sm text-muted-foreground">{why}</span>}</span>
              </li>
            )
          })}
        </ul>
      )}
      {pages > 1 && <nav aria-label="Страницы" className="flex items-center gap-3">{page > 1 && <Link className="hx-btn" href={url(page - 1)}>Новее</Link>}<span className="text-muted-foreground">{page} из {pages}</span>{page < pages && <Link className="hx-btn" href={url(page + 1)}>Старше</Link>}</nav>}
    </>
  )
}
