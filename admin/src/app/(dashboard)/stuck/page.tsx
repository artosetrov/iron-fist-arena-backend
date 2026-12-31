import Link from 'next/link'
import { getAfterLoss, getGone, getPaywalls, getWalls, type Who } from '@/lib/stats'
import { SCREEN_RU, count, dateTime, fmt } from '@/lib/ru'
import { Bars, Block, PageHead } from '@/components/hx/page'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Где застревают' }

const PERIODS = [7, 30, 90] as const
const NEXT_RU: Record<string, string> = { fight: 'Пошёл в новый бой', left: 'Ничего не сделал за 10 минут' }
const WALL_RU: Record<string, string> = { stamina_out: 'Не хватило энергии на бой', 'offer:stamina_refill': 'Увидел цену пополнения энергии', 'offer:stamina_refill_first': 'Увидел цену первого пополнения' }
const next = (step: string) => NEXT_RU[step] ?? `Открыл: ${SCREEN_RU[step] ?? step}`

function AfterLoss({ title, rows }: { title: string; rows: { next: string; n: number }[] }) {
  const total = rows.reduce((a, r) => a + r.n, 0)
  return (
    <Block title={title}>
      {total === 0
        ? <p className="text-muted-foreground">Поражений за это время нет.</p>
        : <Bars labelWidth="260px" rows={rows.map((r) => ({ label: next(r.next), value: r.n, text: `${fmt(r.n)} · ${Math.round((r.n / total) * 100)} %` }))} />}
    </Block>
  )
}

export default async function StuckPage({ searchParams }: { searchParams: Promise<{ days?: string; who?: string }> }) {
  await requireAdmin()
  const { days: asked, who: askedWho } = await searchParams
  const days = PERIODS.find((d) => String(d) === asked) ?? 30
  const who: Who = askedWho === 'own' ? 'own' : 'people'
  const [afterLoss, walls, gone, paywalls] = await Promise.all([getAfterLoss(who, days), getWalls(who, days), getGone(who), getPaywalls(who, days)])
  const losses = afterLoss.reduce((a, r) => a + r.n, 0)
  const left = afterLoss.filter((r) => r.next === 'left').reduce((a, r) => a + r.n, 0)
  const link = (d: number, w: Who) => `/stuck?days=${d}${w === 'own' ? '&who=own' : ''}`

  return (
    <>
      <PageHead
        title={losses === 0 ? 'Поражений за это время нет' : `После поражения ${fmt(left)} из ${fmt(losses)} раз игрок ничего не сделал`}
        note={who === 'own' ? 'Сейчас показаны свои и тестовые аккаунты: по ним видно, что страница считает. Выводы про игроков по ним делать нельзя.' : 'Ботов и свои аккаунты не считаем. Пока людей мало, это подсказка, а не закон.'}
      >
        <div className="flex flex-wrap gap-1.5">
          {PERIODS.map((d) => <Link key={d} href={link(d, who)} aria-current={d === days ? 'true' : undefined} className={`hx-btn ${d === days ? 'border-[#a67c2e] bg-accent text-accent-foreground' : 'border-edge'}`}>За {d} дней</Link>)}
          <Link href={link(days, who === 'own' ? 'people' : 'own')} className="hx-btn border-edge">{who === 'own' ? 'Показать игроков' : 'Показать свои аккаунты'}</Link>
        </div>
      </PageHead>

      <div className="grid gap-8 lg:grid-cols-2">
        <AfterLoss title="После поражения на арене" rows={afterLoss.filter((r) => r.kind === 'arena')} />
        <AfterLoss title="После поражения от босса" rows={afterLoss.filter((r) => r.kind === 'boss')} />
      </div>
      <p className="max-w-[75ch] text-sm text-muted-foreground">Берём первое, что игрок сделал за 10 минут после боя. Город, арену и экран итога не считаем: через них идёт любая дорога.</p>

      <Block title="Стены: боссы, о которых бьются" note="«Застряли» значит проиграли этому боссу два раза и больше. Уровень героя в бою пишется с 31.12.2026, раньше его в записи боя не было.">
        {walls.length === 0 ? <p className="text-muted-foreground">Боссам за это время никто не проиграл.</p> : (
          <table className="hx-table">
            <thead><tr><th scope="col">Босс</th><th scope="col">Уровень</th><th scope="col">Боёв</th><th scope="col">Поражений</th><th scope="col">Героев</th><th scope="col">Застряли</th></tr></thead>
            <tbody>
              {walls.map((w) => (
                <tr key={`${w.foe}-${w.level}`}>
                  <th scope="row">{w.foe}</th>
                  <td className="hx-n">{w.level ?? '–'}</td>
                  <td className="hx-n">{fmt(w.fights)}</td>
                  <td className="hx-n">{fmt(w.losses)} · {Math.round((w.losses / w.fights) * 100)} %</td>
                  <td className="hx-n">{fmt(w.heroes)}</td>
                  <td className={`hx-n ${w.stuck > 0 ? 'text-danger' : ''}`}>{fmt(w.stuck)}</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Block>

      <Block title="Энергия и цены" note="Сколько раз игрок упёрся и сколько раз после этого заплатил за энергию в ближайшие 10 минут. Пишется с 31.12.2026.">
        {paywalls.length === 0 ? <p className="text-muted-foreground">Записей пока нет.</p> : (
          <table className="hx-table">
            <thead><tr><th scope="col">Что случилось</th><th scope="col">Раз</th><th scope="col">Игроков</th><th scope="col">Заплатили</th></tr></thead>
            <tbody>
              {paywalls.map((p) => (
                <tr key={p.what}>
                  <th scope="row">{WALL_RU[p.what] ?? p.what}</th>
                  <td className="hx-n">{fmt(p.times)}</td>
                  <td className="hx-n">{fmt(p.people)}</td>
                  <td className="hx-n">{fmt(p.paid)} · {Math.round((p.paid / p.times) * 100)} %</td>
                </tr>
              ))}
            </tbody>
          </table>
        )}
      </Block>

      <div className="grid gap-8 lg:grid-cols-2">
        <Block title="Последний экран тех, кто пропал" note="Пропал: три дня и больше ни одного события.">
          {gone.screens.length === 0 ? <p className="text-muted-foreground">Никто не пропал.</p>
            : <Bars labelWidth="200px" rows={gone.screens.map((s) => ({ label: s.screen ? (SCREEN_RU[s.screen] ?? s.screen) : 'Экранов не открывал', value: s.n, text: count(s.n, 'игрок', 'игрока', 'игроков') }))} />}
        </Block>
        <Block title="Кто пропал последним">
          {gone.players.length === 0 ? <p className="text-muted-foreground">Никто не пропал.</p> : (
            <table className="hx-table">
              <thead><tr><th scope="col">Игрок</th><th scope="col">Уровень</th><th scope="col">Последний бой</th><th scope="col">Был</th></tr></thead>
              <tbody>
                {gone.players.map((p) => (
                  <tr key={p.id}>
                    <th scope="row"><Link href={`/trail?id=${encodeURIComponent(p.id)}`} className="underline">{p.hero ?? p.username ?? 'без имени'}</Link></th>
                    <td className="hx-n">{p.level ?? '–'}</td>
                    <td>{p.wonLast === null ? 'боёв не было' : p.wonLast ? 'победа' : <span className="text-danger">поражение</span>}</td>
                    <td>{dateTime(p.seen)}</td>
                  </tr>
                ))}
              </tbody>
            </table>
          )}
        </Block>
      </div>
    </>
  )
}
