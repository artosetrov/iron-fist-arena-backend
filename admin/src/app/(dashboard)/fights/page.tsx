import Link from 'next/link'
import { getFights } from '@/lib/stats'
import { getBalanceState } from '@/actions/balance'
import { CLASS_RU, count, fmt } from '@/lib/ru'
import { Block } from '@/components/hx/page'
import { Banner } from '@/components/hx/banner'
import { hasSprite, Sprite } from '@/components/hx/sprite'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Бои' }

/** The first three dungeons live in the game's code; the rest are rows of `dungeons`. */
const IN_CODE = [
  { slug: 'training_camp', name: 'Training Camp', levels: '1–10', boss: 'Bragg Bonebreaker' },
  { slug: 'desecrated_catacombs', name: 'Desecrated Catacombs', levels: '10–20', boss: 'Lich King Verath' },
  { slug: 'volcanic_forge', name: 'Volcanic Forge', levels: '20–30', boss: 'Pyrox the Eternal' },
]
const TIERS = ['bronze', 'silver', 'gold', 'platinum', 'diamond', 'master', 'grandmaster']

export default async function FightsPage() {
  await requireAdmin()
  const [{ arena, classes, ranks, stuck, dungeons }, { values }] = await Promise.all([getFights(), getBalanceState()])
  const bots = arena.total - arena.people
  const floor = (t: string) => (t === 'bronze' ? 0 : values[`pvp_ranks.${t}`])
  const tierOf = (rating: number) => [...TIERS].reverse().find((t) => rating >= floor(t)) ?? 'bronze'
  const inTier = (t: string, bot: boolean) => ranks.filter((r) => r.bot === bot && tierOf(r.rating) === t).reduce((a, r) => a + r.n, 0)

  return (
    <>
      <Banner
        scene="bg-arena"
        title={arena.total === 0 ? 'За 30 дней на арене никто не дрался' : bots > arena.people ? `На арене чаще дерутся с ботами: ${fmt(bots)} из ${fmt(arena.total)}` : `На арене ${count(arena.total, 'бой', 'боя', 'боёв')} за 30 дней`}
        note={arena.total > 0 ? `Живых соперников было ${fmt(arena.people)}. Бой длится в среднем ${fmt(Math.round(arena.turns * 10) / 10)} хода.${stuck > 0 ? ` Зависло и не закончено: ${stuck}.` : ''}` : undefined}
      />
      <Block title="Классы на арене, 30 дней" note="Считаем победы того, кто напал. Пока у класса меньше 100 боёв, процент ещё ничего не доказывает.">
        <ul className="grid grid-cols-[repeat(auto-fit,minmax(220px,1fr))] gap-3.5">
          {[...classes].sort((a, b) => b.fights - a.fights).map((c) => (
            <li key={c.class} className="flex items-center gap-3.5 rounded-lg border border-border bg-card p-4">
              <Sprite name={CLASS_RU[c.class].icon} size={60} />
              <div><div>{CLASS_RU[c.class].name}, {count(c.heroes, 'герой', 'героя', 'героев')}</div><div className="hx-n text-[1.75rem] leading-tight">{c.fights === 0 ? '0 боёв' : c.fights >= 100 ? `${Math.round((c.wins / c.fights) * 100)} %` : `${c.wins} из ${c.fights}`}</div><div className="text-sm text-muted-foreground">{c.fights === 0 ? 'никто не дрался' : c.fights >= 100 ? `побед, всего боёв ${fmt(c.fights)}` : 'побед'}</div></div>
            </li>
          ))}
        </ul>
      </Block>
      <Block title="Ранги" action={<Link href="/balance?group=ranks" className="hx-btn">Менять пороги</Link>}>
        <ul className="grid grid-cols-[repeat(auto-fit,minmax(130px,1fr))] gap-2.5">
          {TIERS.map((t) => {
            const people = inTier(t, false)
            const b = inTier(t, true)
            return (
              <li key={t} className={`rounded-lg px-2 py-3.5 text-center ${people ? 'bg-secondary' : 'bg-card'}`}>
                <Sprite name={`arena-crest-${t}`} size={64} className="mx-auto" />
                <div className="mt-1.5 font-medium capitalize">{t}</div>
                <div className="hx-n text-lg">от {fmt(floor(t))}</div>
                <div className="text-sm text-muted-foreground">{people ? count(people, 'герой', 'героя', 'героев') : b ? 'только боты' : 'пусто'}</div>
              </li>
            )
          })}
        </ul>
      </Block>
      <Block title="Подземелья" note="Первые три и Спуск лежат в коде игры. Остальные можно открыть и настроить здесь." action={<Link href="/dungeons" className="hx-btn">Редактор подземелий</Link>}>
        <ul className="grid grid-cols-[repeat(auto-fill,minmax(250px,1fr))] gap-3.5">
          {[
            ...IN_CODE.map((d) => ({ key: d.slug, href: null as string | null, name: d.name, line: `Уровни ${d.levels}`, sub: `Последний: ${d.boss}`, open: true, state: 'Открыто, в коде' })),
            ...dungeons.filter((d) => !IN_CODE.some((c) => c.slug === d.slug)).map((d) => ({ key: d.slug, href: `/dungeons/${d.id}` as string | null, name: d.name, line: `С ${d.levelReq}-го уровня, ${count(d._count.bosses, 'босс', 'босса', 'боссов')}`, sub: d.bosses[0] ? `Последний: ${d.bosses[0].name}` : 'Боссов нет', open: d.isActive, state: d.isActive ? 'Открыто' : 'Скрыто от игроков' })),
            { key: 'descent', href: null, name: 'Спуск', line: 'Бездонная шахта за 30 стамины', sub: '3 зелья и 2 факела на старте', open: true, state: 'Открыто, в коде' },
          ].map((d) => {
            const art = d.key === 'descent' ? 'rush2-bg-entrance' : `bg-pit-${d.key.replace(/_/g, '-')}`
            const body = (
              <>
                {hasSprite('scene', art) ? <Sprite sheet="scene" name={art} className={`aspect-[8/3] w-full ${d.open ? '' : 'opacity-40'}`} /> : <div className="aspect-[8/3] bg-muted" />}
                <div className="p-3.5"><div className="hx-n text-xl">{d.name}</div><div>{d.line}</div><div className="text-sm text-muted-foreground">{d.sub}</div><div className={`mt-1.5 text-sm ${d.open ? 'text-success' : 'text-muted-foreground'}`}>{d.state}</div></div>
              </>
            )
            return <li key={d.key} className="overflow-hidden rounded-lg border border-border bg-card">{d.href ? <Link href={d.href} className="block hover:bg-muted">{body}</Link> : body}</li>
          })}
        </ul>
      </Block>
    </>
  )
}
