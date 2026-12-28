import Link from 'next/link'
import { getJourney, getScreens } from '@/lib/stats'
import { SCREEN_RU, count, fmt } from '@/lib/ru'
import { Bars, Block, PageHead } from '@/components/hx/page'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Путь новичка' }

const PERIODS = [['30', 'За 30 дней'], ['90', 'За 90 дней'], ['all', 'За всё время']] as const
/** Goals from the plan of 2026-12-23, percent. */
const GOALS: Record<number, number> = { 1: 30, 7: 6, 30: 1.6 }
const DAY_RU: Record<number, string> = { 1: 'На следующий день', 7: 'На 7-й день', 30: 'На 30-й день' }

export default async function JourneyPage({ searchParams }: { searchParams: Promise<{ p?: string }> }) {
  await requireAdmin()
  const { p } = await searchParams
  const period = PERIODS.find(([id]) => id === p)?.[0] ?? '90'
  const [{ funnel, retention }, screens] = await Promise.all([getJourney(period === 'all' ? null : Number(period)), getScreens(30)])
  const steps: [string, number][] = [
    ['Завели аккаунт', funnel.joined], ['Создали героя', funnel.hero], ['Забрали награду дня', funnel.login],
    ['Провели бой', funnel.fight], ['Играли в два дня', funnel.days2], ['Дошли до 5-го уровня', funnel.level5],
  ]
  let worst = -1
  let loss = 0
  steps.forEach(([, n], i) => { const lost = i > 0 ? steps[i - 1][1] - n : 0; if (lost > loss) { loss = lost; worst = i } })
  const max = Math.max(1, funnel.joined)

  return (
    <>
      <PageHead
        title={funnel.joined === 0 ? 'За это время никто не пришёл' : `До 5-го уровня ${funnel.level5 === 1 ? 'дошёл' : 'дошли'} ${fmt(funnel.level5)} из ${fmt(funnel.joined)}`}
        note={funnel.joined < 100 ? `Людей пока мало, поэтому это подсказка, а не закон. Чтобы верить процентам, нужно хотя бы 200 новых игроков.` : undefined}
      >
        <div className="flex flex-wrap gap-1.5">
          {PERIODS.map(([id, label]) => <Link key={id} href={`/journey?p=${id}`} aria-current={id === period ? 'true' : undefined} className={`hx-btn ${id === period ? 'border-[#a67c2e] bg-accent text-accent-foreground' : 'border-edge'}`}>{label}</Link>)}
        </div>
      </PageHead>
      <ol className="grid grid-cols-2 items-end gap-x-2.5 gap-y-6 sm:grid-cols-3 lg:grid-cols-6">
        {steps.map(([label, n], i) => (
          <li key={label} className="flex h-full flex-col justify-end">
            <span className="hx-n text-[1.875rem] leading-tight">{fmt(n)}</span>
            {i > 0 && <span className={`text-sm ${i === worst ? 'text-danger' : 'text-muted-foreground'}`}>{steps[i - 1][1] - n > 0 ? `ушли ${steps[i - 1][1] - n}` : 'никто не ушёл'}</span>}
            <span className="mt-1 rounded-t" style={{ height: `${Math.max(2, (n / max) * 180)}px`, background: i === worst ? '#c4553f' : '#e0ac45' }} />
            <span className="min-h-12 border-t border-iron pt-1.5 text-sm">{label}</span>
          </li>
        ))}
      </ol>
      <div className="grid gap-8 lg:grid-cols-2">
        <Block title="Кто вернулся" note="Считаем тех, кто играл ровно в этот день после первого. В счёт идут только те, у кого он уже наступил. Цели из плана от 23.12.">
          <table className="hx-table">
            <thead><tr><th scope="col">День</th><th scope="col">Вернулись</th><th scope="col">Цель</th></tr></thead>
            <tbody>
              {retention.map((r) => {
                const rate = r.eligible ? (r.returned / r.eligible) * 100 : null
                return (
                  <tr key={r.day}>
                    <th scope="row">{DAY_RU[r.day]}</th>
                    <td className={`hx-n ${rate !== null && rate < GOALS[r.day] ? 'text-danger' : ''}`}>{rate === null ? 'рано считать' : `${r.returned} из ${r.eligible}, ${fmt(Math.round(rate * 10) / 10)} %`}</td>
                    <td>от {fmt(GOALS[r.day])} %</td>
                  </tr>
                )
              })}
            </tbody>
          </table>
        </Block>
        <Block title="Где ходят за 30 дней">
          {screens.length === 0 ? <p className="text-muted-foreground">Игра пока не прислала ни одного экрана.</p> : (
            <Bars labelWidth="190px" rows={screens.filter((s) => s.screen !== 'game').slice(0, 14).map((s) => ({ label: SCREEN_RU[s.screen] ?? s.screen, value: s.people, text: count(s.people, 'чел.', 'чел.', 'чел.') }))} />
          )}
        </Block>
      </div>
    </>
  )
}
