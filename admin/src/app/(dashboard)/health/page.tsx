import Link from 'next/link'
import { getHealth } from '@/lib/stats'
import { callBackendAdminJson } from '@/lib/backend-admin'
import { count, dateTime, dayLabel, fmt } from '@/lib/ru'
import { PageHead } from '@/components/hx/page'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Здоровье' }

type Tone = 'ok' | 'warn' | 'bad' | 'none'
const TONE: Record<Tone, [string, string, string]> = { ok: ['В порядке', '#8fd6a4', '#17231b'], warn: ['Внимание', '#f0c060', '#2e2414'], bad: ['Критично', '#ff9d8e', '#3b1813'], none: ['Нет данных', '#b5a488', '#1a1715'] }

/** One real request to the game server, timed from here. */
async function ping(): Promise<{ ok: boolean; ms: number }> {
  const t = Date.now()
  try { await callBackendAdminJson('/api/admin/config?key=upgrade_chances', { signal: AbortSignal.timeout(8000) }); return { ok: true, ms: Date.now() - t } } catch { return { ok: false, ms: Date.now() - t } }
}

export default async function HealthPage() {
  await requireAdmin()
  const [h, server] = await Promise.all([getHealth(), ping()])
  const silent = !h.analytics.last || Date.now() - h.analytics.last.getTime() > 86_400_000
  const seasonDays = h.season ? Math.ceil((h.season.endAt.getTime() - Date.now()) / 86_400_000) : 0
  const cards: { title: string; tone: Tone; note: string; href?: string }[] = [
    { title: 'Сервер игры', tone: server.ok ? (server.ms > 3000 ? 'warn' : 'ok') : 'bad', note: server.ok ? `Ответил за ${fmt(server.ms)} мс` : 'Не ответил админке. Может, он лежит, а может, у твоей роли нет доступа' },
    { title: 'База', tone: h.db.connections > 80 ? 'warn' : 'ok', note: `${fmt(Math.round(h.db.size / 1_048_576))} МБ, ${count(h.db.connections, 'соединение', 'соединения', 'соединений')}`, href: '/tables' },
    { title: 'Аналитика', tone: silent ? 'bad' : 'ok', note: h.analytics.last ? `Последнее событие ${dateTime(h.analytics.last)}. Сегодня ${fmt(h.analytics.today)}, вчера ${fmt(h.analytics.yesterday)}` : 'Со вчерашнего дня ни одного события', href: '/analytics' },
    { title: 'Бои', tone: h.stuck > 0 ? 'warn' : 'ok', note: h.stuck > 0 ? `Зависли дольше суток: ${fmt(h.stuck)}` : 'Зависших нет', href: '/matches' },
    { title: 'Сезон', tone: seasonDays <= 0 ? 'bad' : seasonDays <= 14 ? 'warn' : 'ok', note: h.season && seasonDays > 0 ? `Последний созданный, №${h.season.number}, до ${dayLabel(h.season.endAt)}` : 'Сезона нет, Battle Pass не работает', href: '/seasons' },
    { title: 'Покупки', tone: h.iap.waiting > 0 ? 'warn' : 'ok', note: h.iap.waiting > 0 ? `Не подтверждены: ${fmt(h.iap.waiting)}` : `Зависших нет. За 30 дней не дошли до конца: ${fmt(h.iap.cancelled)}`, href: '/store' },
    { title: 'Push', tone: h.push.failed > 0 ? 'warn' : h.push.sent > 0 ? 'ok' : 'none', note: h.push.sent > 0 ? `За 30 дней ${fmt(h.push.sent)}, не дошло ${fmt(h.push.failed)}` : `Ничего не отправляли. Готовы получать: ${count(h.push.devices, 'телефон', 'телефона', 'телефонов')}`, href: '/push' },
    { title: 'Падения игры', tone: 'none', note: 'Смотри в Sentry, сюда они не приходят' },
  ]
  const worst = cards.some((c) => c.tone === 'bad') ? 'Есть поломка' : cards.some((c) => c.tone === 'warn') ? 'Работает, но есть на что посмотреть' : 'Всё работает'
  return (
    <>
      <PageHead title={worst} note="Каждая карточка проверяется в момент, когда ты открыл страницу." />
      <ul className="grid grid-cols-[repeat(auto-fit,minmax(250px,1fr))] gap-3.5">
        {cards.map((c) => {
          const [word, color, bg] = TONE[c.tone]
          const body = <><div className="text-parchment">{c.title}</div><div className="hx-n text-2xl" style={{ color }}>{word}</div><div className="mt-1 text-sm text-parchment">{c.note}</div></>
          return <li key={c.title} className="rounded-lg" style={{ background: bg }}>{c.href ? <Link href={c.href} className="block h-full rounded-lg p-4 hover:brightness-125">{body}</Link> : <div className="p-4">{body}</div>}</li>
        })}
      </ul>
    </>
  )
}
