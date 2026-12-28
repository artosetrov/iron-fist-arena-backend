import Link from 'next/link'
import { getEconomy, getWalletFlow } from '@/lib/stats'
import { getBalanceState } from '@/actions/balance'
import { GAME_FACTS } from '@/lib/balance-schema'
import { RARITY_RU, count, dayLabel, fmt, plural } from '@/lib/ru'
import { WALLET_REASON_RU } from '@/lib/wallet-reasons'
import { Bars, Block, Figures } from '@/components/hx/page'
import { Banner } from '@/components/hx/banner'
import { Sprite } from '@/components/hx/sprite'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Экономика' }

const PERIODS = [7, 30] as const

/** One direction of one currency, biggest first. */
function Flow({ title, rows, empty }: { title: string; rows: { reason: string; value: number }[]; empty: string }) {
  const shown = rows.filter((r) => r.value > 0).sort((a, b) => b.value - a.value)
  const total = shown.reduce((a, r) => a + r.value, 0)
  return (
    <Block title={title}>
      {shown.length === 0 ? <p className="text-muted-foreground">{empty}</p> : <Bars labelWidth="180px" rows={shown.map((r) => ({ label: WALLET_REASON_RU[r.reason] ?? r.reason, value: r.value, text: `${fmt(r.value)} · ${Math.round((r.value / total) * 100)} %` }))} />}
    </Block>
  )
}

const POTIONS: [string, string, string][] = [
  ['stamina_potion_small', 'Малое зелье стамины', 'icon-stamina'], ['stamina_potion_medium', 'Среднее зелье стамины', 'icon-stamina'], ['stamina_potion_large', 'Большое зелье стамины', 'icon-stamina'],
  ['health_potion_small', 'Малое зелье здоровья', 'icon-potion'], ['health_potion_medium', 'Среднее зелье здоровья', 'icon-potion'], ['health_potion_large', 'Большое зелье здоровья', 'icon-potion'],
]

export default async function EconomyPage({ searchParams }: { searchParams: Promise<{ days?: string }> }) {
  await requireAdmin()
  const { days: asked } = await searchParams
  const days = PERIODS.find((d) => String(d) === asked) ?? 7
  const [{ totals, holders, items }, flow, { values }] = await Promise.all([getEconomy(), getWalletFlow(days), getBalanceState()])
  const sum = (key: 'goldIn' | 'goldOut' | 'gemsIn' | 'gemsOut') => flow.reasons.reduce((a, r) => a + r[key], 0)
  const by = (key: 'goldIn' | 'goldOut' | 'gemsIn' | 'gemsOut') => flow.reasons.map((r) => ({ reason: r.reason, value: r[key] }))
  const goldIn = sum('goldIn')
  const goldOut = sum('goldOut')
  const share = totals.gold > 0 ? Math.round((totals.top2 / totals.gold) * 100) : 0
  const miles = GAME_FACTS.milestones
  const order = Object.keys(RARITY_RU)

  return (
    <>
      <Banner scene="bg-gold-mine" title={share >= 50 && totals.people >= 20 ? `Двое держат ${share} % золота всех людей` : `У людей ${fmt(totals.gold)} золота`} note={`Обычный игрок держит ${fmt(totals.median)}. Ещё ${fmt(totals.bots)} лежит у ботов. Ботов и свои аккаунты не считаем.`} />
      <Figures items={[
        { label: 'Золота у людей', value: fmt(totals.gold), hint: count(totals.people, 'человек', 'человека', 'человек') },
        { label: 'Гемов у людей', value: fmt(totals.gems) },
        { label: `Пришло золота за ${days} дней`, value: fmt(goldIn) },
        { label: `Ушло золота за ${days} дней`, value: fmt(goldOut), hint: goldIn > 0 ? `${Math.round((goldOut / goldIn) * 100)} % от прихода` : undefined },
      ]} />
      <div className="flex flex-wrap items-center gap-2">
        {PERIODS.map((d) => <Link key={d} href={`/economy?days=${d}`} aria-current={d === days ? 'page' : undefined} className={`hx-btn ${d === days ? 'text-gold' : ''}`}>{d} дней</Link>)}
        <span className="text-sm text-muted-foreground">{flow.start ? `Первая запись в журнале кошелька: ${dayLabel(flow.start)}. Что было раньше, неизвестно.` : 'Журнал кошелька пока пуст.'}</span>
      </div>
      <div className="grid gap-8 xl:grid-cols-2">
        <Flow title="Откуда пришло золото" rows={by('goldIn')} empty="За это время никто ничего не заработал." />
        <Flow title="Куда ушло золото" rows={by('goldOut')} empty="За это время никто ничего не потратил." />
        <Flow title="Откуда пришли гемы" rows={by('gemsIn')} empty="Гемов за это время не приходило." />
        <Flow title="Куда ушли гемы" rows={by('gemsOut')} empty="Гемы за это время не тратили." />
        <Block className="xl:col-span-2" title="Золото по уровням героя" note="Кошелёк — середина остатков после каждого изменения. Здесь только записи, где известен герой.">
          {flow.levels.length === 0 ? <p className="text-muted-foreground">Пока нет записей.</p> : <div className="overflow-x-auto"><table className="hx-table min-w-[520px]">
            <thead><tr><th scope="col">Уровни</th><th scope="col">Людей</th><th scope="col">Пришло</th><th scope="col">Ушло</th><th scope="col">Тратят от прихода</th><th scope="col">Кошелёк</th></tr></thead>
            <tbody>{flow.levels.map((l) => (
              <tr key={l.from}><th scope="row" className="hx-n">{l.from} – {l.from + 4}</th><td className="hx-n">{l.people}</td><td className="hx-n">{fmt(l.goldIn)}</td><td className="hx-n">{fmt(l.goldOut)}</td><td className="hx-n">{l.goldIn > 0 ? `${Math.round((l.goldOut / l.goldIn) * 100)} %` : '–'}</td><td className="hx-n">{fmt(l.wallet)}</td></tr>
            ))}</tbody>
          </table></div>}
        </Block>
        <Block title="Самые богатые">
          <ul>{holders.map((h) => (
            <li key={h.id}><Link href={`/players?id=${h.id}`} className="flex items-baseline gap-3 border-b border-border px-1.5 py-2.5 hover:bg-muted"><span className="min-w-0 flex-1 truncate">{h.hero ?? h.username ?? 'Без героя'}</span><span className="hx-n text-lg text-gold">{fmt(h.gold)}</span><span className="hx-n w-20 text-right text-gem">{fmt(h.gems)} <span className="sr-only">гемов</span></span></Link></li>
          ))}</ul>
        </Block>
        <Block title="Сколько стоят вещи" note={`Чинить эпик стоит ×${fmt(GAME_FACTS.repair.rarity.epic)} от обычной вещи, легендарку ×${fmt(GAME_FACTS.repair.rarity.legendary)}.`} action={<Link href="/items" className="hx-btn">Все вещи</Link>}>
          <div className="overflow-x-auto"><table className="hx-table min-w-[420px]">
            <thead><tr><th scope="col">Редкость</th><th scope="col">Вещей</th><th scope="col">Уровни</th><th scope="col">Цена в магазине</th></tr></thead>
            <tbody>{[...items].sort((a, b) => order.indexOf(a.rarity) - order.indexOf(b.rarity)).map((i) => (
              <tr key={i.rarity}><th scope="row" style={{ color: RARITY_RU[i.rarity]?.color }}>{RARITY_RU[i.rarity]?.name ?? i.rarity}</th><td className="hx-n">{i.items}</td><td className="hx-n">{i.minLevel === i.maxLevel ? i.minLevel : `${i.minLevel} – ${i.maxLevel}`}</td><td className="hx-n">{fmt(i.minPrice)} – {fmt(i.maxPrice)}</td></tr>
            ))}</tbody>
          </table></div>
        </Block>
        <Block title="Зелья на полке" action={<Link href="/balance?group=price" className="hx-btn">Менять цены</Link>}>
          <ul className="grid grid-cols-2 gap-3 sm:grid-cols-3">{POTIONS.map(([id, name, icon]) => (
            <li key={id} className="rounded-lg border border-border bg-card p-3.5"><Sprite name={icon} size={40} /><div className="mt-1.5 min-h-11 leading-snug">{name}</div><div className="hx-n text-[1.375rem] text-gold">{fmt(values[`consumable.price.${id}`])}</div></li>
          ))}</ul>
        </Block>
      </div>
      <Block title="Награды за уровни, один раз" note="Лежат в коде сервера, из панели не меняются.">
        <p className="mb-3 text-muted-foreground">Всего {fmt(miles.reduce((a, m) => a + m.gold, 0))} золота и {fmt(miles.reduce((a, m) => a + m.gems, 0))} {plural(miles.reduce((a, m) => a + m.gems, 0), 'гем', 'гема', 'гемов')} за путь до 50-го уровня.</p>
        <ul className="grid grid-cols-[repeat(auto-fill,minmax(76px,1fr))] gap-1.5">{miles.map((m) => (
          <li key={m.level} className={`rounded-md px-1 py-2 text-center ${m.level % 5 === 0 ? 'bg-secondary' : 'bg-card'}`}><div className="hx-n text-[1.1875rem]">{m.level}</div><div className="text-sm text-gold">{fmt(m.gold)}</div><div className="text-sm text-gem">{fmt(m.gems)}</div></li>
        ))}</ul>
      </Block>
    </>
  )
}
