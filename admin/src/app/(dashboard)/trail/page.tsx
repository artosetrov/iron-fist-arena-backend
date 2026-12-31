import Link from 'next/link'
import { getTrail, getTrailOwner, type TrailRow } from '@/lib/stats'
import { SCREEN_RU, dateTime, fmt } from '@/lib/ru'
import { WALLET_REASON_RU } from '@/lib/wallet-reasons'
import { Figures, PageHead } from '@/components/hx/page'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Лента игрока' }

const PAGE = 200
const EVENT_RU: Record<string, string> = {
  signup: 'Завёл аккаунт', session_start: 'Зашёл в игру', screen_view: 'Открыл экран', level_up: 'Новый уровень', first_pvp: 'Первый бой на арене',
  onboarding_step: 'Шаг обучения', tutorial_complete: 'Обучение пройдено', dungeon_run_start: 'Вошёл в подземелье', dungeon_run_end: 'Вышел из подземелья',
  shop_purchase: 'Покупка в лавке', shop_upgrade: 'Заточка', bp_claim: 'Награда Battle Pass', daily_login: 'Награда за вход', push_prompt: 'Вопрос про уведомления',
  iap_started: 'Начал покупку за деньги', iap_failed: 'Покупка за деньги не прошла', iap_purchase: 'Купил за деньги',
  stamina_out: 'Не хватило энергии на бой', offer_seen: 'Увидел цену',
}
const FIGHT_RU: Record<string, string> = {
  pvp: 'Бой на арене', bot: 'Бой с новичком арены', dungeon_boss: 'Босс подземелья', world_beast: 'Зверь мира', quest_boss: 'Сюжетный босс',
  dungeon_rush: 'Rush', descent: 'Спуск',
}
const text = (v: unknown) => (v === null || v === undefined ? null : String(v))

function describe(row: TrailRow): { what: string; detail: string | null; bad?: boolean } {
  const p = row.props ?? {}
  if (row.kind === 'wallet') return { what: WALLET_REASON_RU[row.name] ?? row.name, detail: `в кошельке ${fmt(Number(p.goldAfter ?? 0))} золота, ${fmt(Number(p.gemsAfter ?? 0))} гемов` }
  if (row.kind === 'fight') {
    const done = p.status === 'completed'
    const won = p.won === true
    const parts = [
      text(p.foe) && `${text(p.foe)}${text(p.foeLevel) ? `, ${text(p.foeLevel)} ур.` : ''}`,
      done && text(p.hpMax) && `осталось ${text(p.hp)} из ${text(p.hpMax)}, у врага ${text(p.foeHp)} из ${text(p.foeHpMax)}`,
      text(p.rounds) && `раундов: ${text(p.rounds)}`,
      text(p.seconds) && `${text(p.seconds)} с`,
      text(p.actions) && `менял кость: ${text(p.actions)}`,
    ].filter(Boolean)
    return { what: `${FIGHT_RU[row.name] ?? row.name}: ${done ? (won ? 'победа' : 'поражение') : 'не закончен'}`, detail: parts.join(' · ') || null, bad: done && !won }
  }
  if (row.name === 'screen_view') return { what: `Открыл: ${SCREEN_RU[String(p.screen ?? '').split('(')[0]] ?? text(p.screen) ?? '?'}`, detail: null }
  if (row.name === 'level_up') return { what: `Новый уровень: ${text(p.toLevel) ?? '?'}`, detail: null }
  if (row.name === 'stamina_out') return { what: EVENT_RU.stamina_out, detail: `было ${text(p.stamina)}, нужно ${text(p.required)}`, bad: true }
  if (row.name === 'offer_seen') return { what: `Увидел цену: ${text(p.offer)}`, detail: `${text(p.price)} ${p.currency === 'gold' ? 'золота' : 'гемов'}${p.canPay === false ? ', не хватает' : ''}` }
  const rest = Object.entries(p).filter(([k]) => k !== 'characterId').map(([k, v]) => `${k}: ${typeof v === 'object' ? JSON.stringify(v) : String(v)}`).join(', ')
  return { what: EVENT_RU[row.name] ?? row.name, detail: rest || null }
}

export default async function TrailPage({ searchParams }: { searchParams: Promise<{ id?: string; before?: string; screens?: string }> }) {
  await requireAdmin()
  const { id, before: askedBefore, screens: askedScreens } = await searchParams
  if (!id) return <PageHead title="Лента игрока" note="Откройте игрока в списке «Все игроки» и нажмите «Лента»." />
  const screens = askedScreens !== '0'
  const beforeDate = askedBefore ? new Date(askedBefore) : null
  const before = beforeDate && !Number.isNaN(beforeDate.getTime()) ? beforeDate : null
  const [owner, rows] = await Promise.all([getTrailOwner(id), getTrail(id, { screens, before, limit: PAGE })])
  if (!owner) return <PageHead title="Такого игрока нет" />
  const href = (o: { before?: string; screens: boolean }) => `/trail?id=${encodeURIComponent(id)}${o.screens ? '' : '&screens=0'}${o.before ? `&before=${encodeURIComponent(o.before)}` : ''}`
  const last = rows[rows.length - 1]

  return (
    <>
      <PageHead title={`Лента: ${owner.hero ?? owner.username ?? 'без имени'}`} note="Всё, что записала игра про этот аккаунт: события, каждое движение кошелька и каждый бой. Сверху самое новое, время Флориды.">
        <div className="flex flex-wrap gap-1.5">
          <Link href={href({ screens: !screens })} className="hx-btn border-edge">{screens ? 'Скрыть экраны' : 'Показать экраны'}</Link>
          <Link href={`/players?id=${encodeURIComponent(id)}`} className="hx-btn border-edge">Карточка игрока</Link>
        </div>
      </PageHead>
      <Figures items={[
        { label: 'Старший герой', value: owner.level ?? '–', hint: 'уровень' },
        { label: 'Золото', value: fmt(owner.gold) },
        { label: 'Гемы', value: fmt(owner.gems) },
        { label: 'С нами с', value: dateTime(owner.createdAt).slice(0, 10) },
      ]} />
      {rows.length === 0 ? <p className="text-muted-foreground">Записей нет.</p> : (
        <table className="hx-table">
          <thead><tr><th scope="col">Когда</th><th scope="col">Герой</th><th scope="col">Что</th><th scope="col">Золото</th><th scope="col">Гемы</th></tr></thead>
          <tbody>
            {rows.map((row, i) => {
              const d = describe(row)
              return (
                <tr key={i} className={row.kind === 'event' && row.name === 'screen_view' ? 'text-muted-foreground' : undefined}>
                  <td className="whitespace-nowrap">{dateTime(row.at)}</td>
                  <td>{row.hero ?? '–'}{row.level ? `, ${row.level} ур.` : ''}</td>
                  <td><span className={d.bad ? 'text-danger' : undefined}>{d.what}</span>{d.detail && <span className="block text-sm text-muted-foreground">{d.detail}</span>}</td>
                  <td className={`hx-n ${row.gold < 0 ? 'text-danger' : ''}`}>{row.gold ? `${row.gold > 0 ? '+' : ''}${fmt(row.gold)}` : ''}</td>
                  <td className={`hx-n ${row.gems < 0 ? 'text-danger' : ''}`}>{row.gems ? `${row.gems > 0 ? '+' : ''}${fmt(row.gems)}` : ''}</td>
                </tr>
              )
            })}
          </tbody>
        </table>
      )}
      {rows.length === PAGE && last && <Link href={href({ screens, before: new Date(last.at).toISOString() })} className="hx-btn border-edge self-start">Раньше</Link>}
    </>
  )
}
