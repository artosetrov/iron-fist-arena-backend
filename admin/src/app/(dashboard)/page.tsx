import Link from 'next/link'
import { getBuildings, getFightDays, getHealth, getPulse, getJourney } from '@/lib/stats'
import { count, fmt, plural } from '@/lib/ru'
import { Block, Figures } from '@/components/hx/page'
import { Sprite } from '@/components/hx/sprite'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Город' }

/** Building centre and width as fractions of the hub picture (hub_layout, cropped to public/art/hub.webp). */
const CITY: { id: string; title: string; x: number; y: number; w: number; href: string; screens: string[] }[] = [
  { id: 'arena', title: 'Арена', x: 0.5011, y: 0.4162, w: 0.1272, href: '/fights', screens: ['arena'] },
  { id: 'shop', title: 'Магазин', x: 0.7522, y: 0.2766, w: 0.1018, href: '/economy', screens: ['shop'] },
  { id: 'ranks', title: 'Ранги', x: 0.3825, y: 0.2494, w: 0.1018, href: '/fights', screens: ['leaderboard'] },
  { id: 'tavern', title: 'Таверна', x: 0.6469, y: 0.2593, w: 0.1102, href: '/live', screens: ['tavern'] },
  { id: 'dungeon', title: 'Подземелья', x: 0.1687, y: 0.6255, w: 0.0806, href: '/dungeons', screens: ['dungeonTrail', 'dungeonRoom', 'dungeonRush', 'dungeonMap', 'dungeonSelect'] },
  { id: 'gold-mine', title: 'Шахта', x: 0.128, y: 0.1901, w: 0.0933, href: '/balance?group=mine', screens: ['goldMine'] },
  { id: 'battlepass', title: 'Battle Pass', x: 0.887, y: 0.544, w: 0.106, href: '/battle-pass', screens: ['battlePass'] },
  { id: 'guild-hall', title: 'Гильдия', x: 0.9049, y: 0.2083, w: 0.1018, href: '/social', screens: ['guildHall', 'guildHallMessage'] },
  { id: 'achievements', title: 'Достижения', x: 0.6966, y: 0.5972, w: 0.106, href: '/achievements', screens: ['achievements'] },
  { id: 'black-market', title: 'Чёрный рынок', x: 0.2767, y: 0.2994, w: 0.1018, href: '/offers', screens: ['blackMarket'] },
]

const DAY = 86_400_000

export default async function CityPage() {
  await requireAdmin()
  const [pulse, days, visits, health, journey] = await Promise.all([
    getPulse(), getFightDays(14), getBuildings(Object.fromEntries(CITY.map((b) => [b.id, b.screens]))), getHealth(), getJourney(30),
  ])
  const seasonLeft = health.season ? Math.ceil((health.season.endAt.getTime() - Date.now()) / DAY) : 0
  const d1 = journey.retention.find((r) => r.day === 1)
  const d7 = journey.retention.find((r) => r.day === 7)
  const max = Math.max(1, ...days.map((d) => d.arena + d.pve + d.bot))
  const analyticsSilent = !health.analytics.last || Date.now() - health.analytics.last.getTime() > DAY

  // Each line is a live check: it disappears when the reason does.
  const todo = [
    analyticsSilent && { icon: 'icon-potion', title: 'Проверить аналитику', note: 'Больше суток ни одного события от игры', href: '/health', where: 'Здоровье' },
    seasonLeft <= 30 && { icon: 'building-battlepass', title: 'Создать следующий сезон', note: seasonLeft > 0 ? `До конца текущего ${count(seasonLeft, 'день', 'дня', 'дней')}` : 'Сейчас сезона нет', href: '/seasons', where: 'Сезоны' },
    health.stuck > 0 && { icon: 'icon-fights', title: `Разобраться, почему зависают бои: ${fmt(health.stuck)}`, note: 'Начаты больше суток назад и не закончены', href: '/matches', where: 'Журнал боёв' },
    health.push.failed > 0 && { icon: 'npc-herald-face', title: 'Проверить push', note: `Не дошло ${fmt(health.push.failed)} из ${fmt(health.push.sent)} за 30 дней`, href: '/push', where: 'Push' },
    pulse.gold > 0 && pulse.topGold / pulse.gold > 0.5 && { icon: 'icon-gold', title: 'Посмотреть на самого богатого игрока', note: `У него ${Math.round((pulse.topGold / pulse.gold) * 100)} % золота всех людей`, href: '/economy', where: 'Экономика' },
    d7 && d7.eligible >= 10 && d7.returned === 0 && { icon: 'icon-training', title: 'Понять, почему уходят через неделю', note: `Вернулись 0 из ${d7.eligible}`, href: '/journey', where: 'Путь новичка' },
  ].filter((t) => !!t)

  const headline = pulse.today === 0 ? 'Сегодня пока никто не играл' : `Сегодня ${plural(pulse.today, 'играл', 'играли', 'играли')} ${count(pulse.today, 'человек', 'человека', 'человек')}, боёв ${fmt(pulse.fightsToday)}`

  return (
    <>
      <div className="flex flex-wrap items-end justify-between gap-x-6 gap-y-2">
        <h1 className="text-[2rem] md:text-[2.375rem]">{headline}</h1>
        <p className="text-muted-foreground">Вчера боёв {fmt(pulse.fightsYesterday)}, из них на арене {fmt(pulse.arenaYesterday)}. Сегодня на арене {fmt(pulse.arenaToday)}.</p>
      </div>

      <div>
        <div className="overflow-x-auto rounded-[10px] border border-edge">
          <div className="relative aspect-[20/7] min-w-[860px] bg-cover bg-center" style={{ backgroundImage: 'url(/art/hub.webp)' }}>
            {CITY.map((b) => (
              <Link key={b.id} href={b.href} aria-label={`${b.title}: ${count(visits[b.id] ?? 0, 'человек', 'человека', 'человек')} за 30 дней`} className="group absolute -translate-x-1/2 -translate-y-1/2" style={{ left: `${b.x * 100}%`, top: `${b.y * 100}%`, width: `${b.w * 100}%` }}>
                <Sprite sheet="building" name={b.id} className="aspect-square w-full transition-transform duration-200 group-hover:-translate-y-1" />
                <span className="absolute -bottom-3.5 left-1/2 flex -translate-x-1/2 items-baseline gap-1.5 whitespace-nowrap rounded-[5px] border border-iron bg-well px-2.5 py-1 text-sm group-hover:border-primary">
                  <strong className="hx-n text-lg font-semibold leading-tight text-gold">{fmt(visits[b.id] ?? 0)}</strong>{b.title}
                </span>
              </Link>
            ))}
          </div>
        </div>
        <p className="mt-2.5 text-sm text-muted-foreground">Число у здания: сколько людей заходили туда за 30 дней. Всего за это время {plural(pulse.month, 'играл', 'играли', 'играли')} {count(pulse.month, 'человек', 'человека', 'человек')}.{pulse.month > 0 && Object.values(visits).every((n) => n === 0) && ' Нули не значат, что туда не ходят: версии до 1.0.6 не сообщают, какие экраны открыты внутри игры.'}</p>
      </div>

      <Figures items={[
        { label: 'Играли сегодня', value: fmt(pulse.today), hint: `вчера ${fmt(pulse.yesterday)}` },
        { label: 'За неделю', value: fmt(pulse.week), hint: `за месяц ${fmt(pulse.month)}` },
        { label: 'Новых за неделю', value: fmt(pulse.new7), hint: `за месяц ${fmt(pulse.new30)}` },
        { label: 'Вернулись на 2-й день', value: d1 && d1.eligible ? `${d1.returned} из ${d1.eligible}` : '–', hint: d7 && d7.eligible ? `через неделю ${d7.returned} из ${d7.eligible}` : 'пришли за 30 дней' },
        { label: 'Золота у людей', value: fmt(pulse.gold), hint: 'без ботов и своих' },
        { label: 'Покупок за деньги', value: fmt(pulse.purchases), hint: `оплату открывали ${count(pulse.iapStarted, 'раз', 'раза', 'раз')}` },
      ]} />

      <div className="grid gap-8 xl:grid-cols-2">
        <Block title="Что сделать">
          {todo.length === 0 ? <p className="text-muted-foreground">Всё спокойно: сезон идёт, бои не висят, аналитика пишется.</p> : (
            <ul>
              {todo.map((t) => (
                <li key={t.title} className="border-b border-border">
                  <Link href={t.href} className="flex items-center gap-3 px-2 py-2.5 hover:bg-muted">
                    <Sprite name={t.icon} size={36} />
                    <span className="min-w-0 flex-1"><span className="block font-medium">{t.title}</span><span className="block text-sm text-muted-foreground">{t.note}</span></span>
                    <span className="whitespace-nowrap text-primary">{t.where}</span>
                  </Link>
                </li>
              ))}
            </ul>
          )}
        </Block>
        <Block title="Бои за две недели">
          <div className="flex flex-wrap gap-x-4 gap-y-1 text-sm text-muted-foreground">
            {[['#e0ac45', 'Арена'], ['#9a5a3c', 'Боссы и Спуск'], ['#6f6d80', 'Бои с ботом']].map(([color, label]) => (
              <span key={label} className="flex items-center gap-1.5"><span className="h-3 w-3" style={{ background: color }} />{label}</span>
            ))}
          </div>
          <div className="mt-3 grid h-[230px] items-end gap-1.5" style={{ gridTemplateColumns: 'repeat(14, minmax(0, 1fr))' }}>
            {days.map((d) => {
              const sum = d.arena + d.pve + d.bot
              const h = (n: number) => `${(n / max) * 170}px`
              return (
                <div key={d.day} className="flex flex-col text-center text-sm" title={`${d.day.slice(8)}.${d.day.slice(5, 7)}: арена ${d.arena}, боссы и Спуск ${d.pve}, бот ${d.bot}`}>
                  <span className="hx-n">{sum}</span>
                  <span style={{ height: h(d.bot), background: '#6f6d80' }} />
                  <span style={{ height: h(d.pve), background: '#9a5a3c' }} />
                  <span style={{ height: h(d.arena), background: '#e0ac45' }} />
                  <span className="border-t border-iron pt-1 text-muted-foreground">{Number(d.day.slice(8))}</span>
                </div>
              )
            })}
          </div>
        </Block>
      </div>
    </>
  )
}
