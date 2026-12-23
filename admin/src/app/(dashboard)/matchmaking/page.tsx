import Link from 'next/link'
import { requireAdmin } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getRealPlayerIds } from '@/lib/stats'
import { getBalanceState } from '@/actions/balance'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'

const BUCKETS = [
  { label: '< 800', min: 0, max: 799 },
  { label: '800–999', min: 800, max: 999 },
  { label: '1000–1199', min: 1000, max: 1199 },
  { label: '1200–1499', min: 1200, max: 1499 },
  { label: '1500–1999', min: 1500, max: 1999 },
  { label: '2000–2499', min: 2000, max: 2499 },
  { label: '2500+', min: 2500, max: 999_999 },
]

async function loadData() {
  const activeSince = new Date(Date.now() - 7 * 24 * 60 * 60 * 1000)
  // Real players only: arena bots are characters too, and every attack on one touches its row.
  const real = { userId: { in: await getRealPlayerIds() } }
  const activeHero = {
    lastPlayed: { gte: activeSince },
    ...real,
  }

  const [
    activeCharacters7d,
    matchesPlayed7d,
    distribution,
    { values },
  ] = await Promise.all([
    prisma.character.count({ where: activeHero }),
    prisma.pvpMatch.count({ where: { playedAt: { gte: activeSince }, player1: real } }),
    Promise.all(
      BUCKETS.map(async (b) => ({
        ...b,
        count: await prisma.character.count({
          where: {
            pvpRating: { gte: b.min, lte: b.max },
            ...activeHero,
          },
        }),
      })),
    ),
    getBalanceState(),
  ])

  return {
    activeCharacters7d,
    matchesPlayed7d,
    distribution,
    config: {
      kCalibration: values['elo.k_calibration'],
      kDefault: values['elo.k_default'],
      calibrationGames: values['elo.calibration_games'],
    },
  }
}

export default async function MatchmakingPage() {
  await requireAdmin()
  const data = await loadData()
  const maxCount = Math.max(...data.distribution.map((d) => d.count), 1)

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Подбор соперников</h1>
        <p className="text-muted-foreground">
          Как распределён рейтинг у тех, кто играл за 7 дней. Числа меняются на странице <Link href="/balance?group=ranks" className="underline underline-offset-4">«Числа игры»</Link>.
        </p>
      </div>

      <div className="grid gap-3 grid-cols-2 md:grid-cols-4">
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-xs text-muted-foreground">Играли за 7 дней</CardTitle></CardHeader>
          <CardContent className="text-2xl font-bold">{data.activeCharacters7d.toLocaleString('ru-RU')}</CardContent>
        </Card>
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-xs text-muted-foreground">Боёв за 7 дней</CardTitle></CardHeader>
          <CardContent className="text-2xl font-bold">{data.matchesPlayed7d.toLocaleString('ru-RU')}</CardContent>
        </Card>
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-xs text-muted-foreground">Шаг рейтинга: новичок и остальные</CardTitle></CardHeader>
          <CardContent className="text-2xl font-bold">{data.config.kCalibration} / {data.config.kDefault}</CardContent>
        </Card>
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-xs text-muted-foreground">Боёв новичка</CardTitle></CardHeader>
          <CardContent className="text-2xl font-bold">{data.config.calibrationGames}</CardContent>
        </Card>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Рейтинг активных героев</CardTitle>
        </CardHeader>
        <CardContent>
          <div className="space-y-2">
            {data.distribution.map((b) => {
              const pct = (b.count / maxCount) * 100
              const share = data.activeCharacters7d > 0
                ? ((b.count / data.activeCharacters7d) * 100).toFixed(1)
                : '0.0'
              return (
                <div key={b.label} className="flex items-center gap-3">
                  <div className="w-20 text-xs font-mono text-muted-foreground">{b.label}</div>
                  <div className="flex-1 h-6 bg-muted rounded relative overflow-hidden">
                    <div
                      className="h-full bg-primary"
                      style={{ width: `${pct}%` }}
                    />
                  </div>
                  <div className="w-24 text-xs text-right text-muted-foreground">
                    {b.count.toLocaleString('ru-RU')} ({share}%)
                  </div>
                </div>
              )
            })}
          </div>
        </CardContent>
      </Card>

      <p className="text-xs text-muted-foreground">
        Стартовый рейтинг 1 000.
      </p>
    </div>
  )
}
