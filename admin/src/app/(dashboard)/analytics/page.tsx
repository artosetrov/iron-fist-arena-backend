import { requireAdmin } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getRealPlayerIds } from '@/lib/stats'
import { Card, CardContent, CardDescription, CardHeader, CardTitle } from '@/components/ui/card'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'

export const dynamic = 'force-dynamic'

type CountRow = { name: string; count: bigint }
type DayRow = { day: Date; users: bigint }
type RetentionRow = { cohort_users: bigint; d1: bigint; d7: bigint }

const FUNNEL: { name: string; label: string }[] = [
  { name: 'signup', label: 'Завели аккаунт' },
  { name: 'tutorial_complete', label: 'Прошли обучение' },
  { name: 'first_pvp', label: 'Первый бой на арене' },
  { name: 'daily_login', label: 'Забрали награду за вход' },
  { name: 'level_up', label: 'Подняли уровень' },
  { name: 'iap_started', label: 'Открыли оплату' },
  { name: 'iap_purchase', label: 'Заплатили' },
]

async function loadData() {
  const real = await getRealPlayerIds()
  const since7 = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000)
  const since30 = new Date(Date.now() - 30 * 24 * 60 * 60 * 1000)

  const [counts7, counts30, dau, funnelRows, retention, total] = await Promise.all([
    prisma.$queryRaw<CountRow[]>`
      SELECT name, COUNT(*)::bigint AS count FROM analytics_events
      WHERE created_at >= ${since7} AND user_id = ANY(${real}) GROUP BY name ORDER BY count DESC`,
    prisma.$queryRaw<CountRow[]>`
      SELECT name, COUNT(*)::bigint AS count FROM analytics_events
      WHERE created_at >= ${since30} AND user_id = ANY(${real}) GROUP BY name ORDER BY count DESC`,
    prisma.$queryRaw<DayRow[]>`
      SELECT date_trunc('day', created_at) AS day, COUNT(DISTINCT user_id)::bigint AS users
      FROM analytics_events
      WHERE created_at >= ${new Date(Date.now() - 14 * 24 * 60 * 60 * 1000)} AND user_id = ANY(${real})
      GROUP BY 1 ORDER BY 1 DESC`,
    // Funnel over the last-30-day signup cohort: how many of those users
    // ever emitted each downstream event.
    prisma.$queryRaw<CountRow[]>`
      WITH cohort AS (
        SELECT DISTINCT user_id FROM analytics_events
        WHERE name = 'signup' AND created_at >= ${since30} AND user_id = ANY(${real})
      )
      SELECT e.name, COUNT(DISTINCT e.user_id)::bigint AS count
      FROM analytics_events e JOIN cohort c ON c.user_id = e.user_id
      WHERE e.name IN ('signup','tutorial_complete','first_pvp','daily_login','level_up','iap_started','iap_purchase')
      GROUP BY e.name`,
    // D1 / Через неделю: users who signed up 8–30 days ago and had ANY event on day +1 / +7.
    prisma.$queryRaw<RetentionRow[]>`
      WITH cohort AS (
        SELECT user_id, MIN(date_trunc('day', created_at)) AS d0
        FROM analytics_events
        WHERE name = 'signup' AND user_id = ANY(${real})
          AND created_at >= ${since30} AND created_at < ${new Date(Date.now() - 8 * 24 * 60 * 60 * 1000)}
        GROUP BY user_id
      )
      SELECT
        COUNT(*)::bigint AS cohort_users,
        COUNT(*) FILTER (WHERE EXISTS (
          SELECT 1 FROM analytics_events e WHERE e.user_id = c.user_id
            AND date_trunc('day', e.created_at) = c.d0 + INTERVAL '1 day'))::bigint AS d1,
        COUNT(*) FILTER (WHERE EXISTS (
          SELECT 1 FROM analytics_events e WHERE e.user_id = c.user_id
            AND date_trunc('day', e.created_at) = c.d0 + INTERVAL '7 day'))::bigint AS d7
      FROM cohort c`,
    prisma.analyticsEvent.count({ where: { userId: { in: real } } }),
  ])

  const to = (rows: CountRow[]) => Object.fromEntries(rows.map((r) => [r.name, Number(r.count)]))
  return {
    total,
    counts7: to(counts7),
    counts30: to(counts30),
    dau: dau.map((d) => ({ day: d.day.toISOString().slice(0, 10), users: Number(d.users) })),
    funnel: to(funnelRows),
    retention: retention[0]
      ? { cohort: Number(retention[0].cohort_users), d1: Number(retention[0].d1), d7: Number(retention[0].d7) }
      : { cohort: 0, d1: 0, d7: 0 },
  }
}

function pct(n: number, d: number) {
  return d > 0 ? `${((100 * n) / d).toFixed(1)}%` : '—'
}

export default async function AnalyticsPage() {
  await requireAdmin()
  const data = await loadData()
  const names = Array.from(new Set([...Object.keys(data.counts30), ...Object.keys(data.counts7)])).sort()
  const signups = data.funnel.signup ?? 0

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">События аналитики</h1>
        <p className="text-muted-foreground">
          Что игра и сервер записали про игроков, без ботов и своих аккаунтов. Всего событий: {data.total.toLocaleString('ru-RU')}.
          {data.total === 0 && ' Пока пусто: таблица заполнится, когда сервер начнёт писать события.'}
        </p>
      </div>

      <div className="grid gap-4 md:grid-cols-3">
        <Card>
          <CardHeader>
            <CardTitle>Возвраты</CardTitle>
            <CardDescription>Пришли 8–30 дней назад ({data.retention.cohort} чел.)</CardDescription>
          </CardHeader>
          <CardContent className="space-y-1 text-sm">
            <div>Через день: <strong>{pct(data.retention.d1, data.retention.cohort)}</strong></div>
            <div>Через неделю: <strong>{pct(data.retention.d7, data.retention.cohort)}</strong></div>
          </CardContent>
        </Card>

        <Card className="md:col-span-2">
          <CardHeader>
            <CardTitle>Играли по дням</CardTitle>
            <CardDescription>Сколько людей сделали хоть что-то, 14 дней</CardDescription>
          </CardHeader>
          <CardContent>
            <div className="flex flex-wrap gap-2 text-sm">
              {data.dau.length === 0 && <span className="text-muted-foreground">Нет данных</span>}
              {data.dau.map((d) => (
                <div key={d.day} className="rounded border px-2 py-1">
                  <div className="text-muted-foreground text-xs">{d.day}</div>
                  <div className="font-semibold">{d.users}</div>
                </div>
              ))}
            </div>
          </CardContent>
        </Card>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Путь новичков за 30 дней</CardTitle>
          <CardDescription>Сколько людей дошли до каждого шага</CardDescription>
        </CardHeader>
        <CardContent>
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Шаг</TableHead>
                <TableHead className="text-right">Людей</TableHead>
                <TableHead className="text-right">% от пришедших</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {FUNNEL.map((f) => (
                <TableRow key={f.name}>
                  <TableCell>{f.label} <code className="text-muted-foreground text-xs">{f.name}</code></TableCell>
                  <TableCell className="text-right">{data.funnel[f.name] ?? 0}</TableCell>
                  <TableCell className="text-right">{pct(data.funnel[f.name] ?? 0, signups)}</TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </CardContent>
      </Card>

      <Card>
        <CardHeader>
          <CardTitle>Сколько событий</CardTitle>
          <CardDescription>Все события за 7 и 30 дней</CardDescription>
        </CardHeader>
        <CardContent>
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Событие</TableHead>
                <TableHead className="text-right">7 дней</TableHead>
                <TableHead className="text-right">30 дней</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {names.length === 0 && (
                <TableRow><TableCell colSpan={3} className="text-muted-foreground">Событий пока нет</TableCell></TableRow>
              )}
              {names.map((n) => (
                <TableRow key={n}>
                  <TableCell><code>{n}</code></TableCell>
                  <TableCell className="text-right">{data.counts7[n] ?? 0}</TableCell>
                  <TableCell className="text-right">{data.counts30[n] ?? 0}</TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </CardContent>
      </Card>
    </div>
  )
}
