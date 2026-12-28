import Link from 'next/link'
import { getPlayers, getPeopleCounts, isOwnAccount, type PlayerSegment } from '@/lib/stats'
import { getPlayerDetails } from '@/actions/players'
import { requireAdmin, canModifyConfig } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { CLASS_RU, ORIGIN_RU, count, dayLabel, fmt } from '@/lib/ru'
import { PageHead } from '@/components/hx/page'
import { Sprite } from '@/components/hx/sprite'
import { PlayerCard } from './player-card'

export const metadata = { title: 'Игроки' }

const SEGMENTS: [PlayerSegment, string][] = [
  ['all', 'Все'], ['today', 'Были сегодня'], ['five', 'Дошли до 5-го'], ['nohero', 'Без героя'], ['rich', 'Больше 10 000 золота'], ['banned', 'Заблокированы'], ['own', 'Свои и тестовые'], ['bots', 'Боты'],
]

export default async function PlayersPage({ searchParams }: { searchParams: Promise<Record<string, string | undefined>> }) {
  const admin = await requireAdmin()
  const params = await searchParams
  const segment = SEGMENTS.find(([id]) => id === params.seg)?.[0] ?? 'all'
  const q = (params.q ?? '').slice(0, 80)
  const page = Math.max(1, Math.min(10_000, Number.parseInt(params.page ?? '1', 10) || 1))

  const [counts, list] = await Promise.all([getPeopleCounts(), getPlayers({ q, segment, page })])
  const selectedId = params.id ?? list.rows[0]?.id
  const [player, fights, purchases, own] = selectedId
    ? await Promise.all([
        getPlayerDetails(selectedId),
        prisma.pvpMatch.findMany({
          where: { player1: { userId: selectedId } }, orderBy: { playedAt: 'desc' }, take: 8,
          select: { id: true, winnerId: true, player1Id: true, opponentType: true, status: true, goldReward: true, xpReward: true, turnsTaken: true, playedAt: true, bossKey: true, player2: { select: { characterName: true } } },
        }),
        prisma.iapTransaction.findMany({ where: { userId: selectedId }, orderBy: { createdAt: 'desc' }, take: 10, select: { id: true, productId: true, status: true, createdAt: true } }),
        isOwnAccount(selectedId),
      ])
    : [null, [], [], false]

  const url = (next: Record<string, string | undefined>) => {
    const p = new URLSearchParams()
    for (const [k, v] of Object.entries({ seg: segment === 'all' ? undefined : segment, q: q || undefined, ...next })) if (v) p.set(k, v)
    const s = p.toString()
    return s ? `/players?${s}` : '/players'
  }

  return (
    <>
      <PageHead title={`Игроки: ${count(counts.people, 'человек', 'человека', 'человек')}, ${count(counts.heroes, 'герой', 'героя', 'героев')}`} note={`Ещё ${count(counts.own, 'свой или тестовый аккаунт', 'своих и тестовых аккаунта', 'своих и тестовых аккаунтов')} и ${count(counts.bots, 'бот', 'бота', 'ботов')} для арены. В цифрах панели их нет.`} />
      <div className="flex flex-wrap items-center gap-2">
        <form action="/players" className="flex min-w-[240px] flex-1 gap-2 md:max-w-sm" role="search">
          {segment !== 'all' && <input type="hidden" name="seg" value={segment} />}
          <input name="q" defaultValue={q} placeholder="Имя героя, ник или почта" aria-label="Найти игрока" className="hx-input" />
          <button className="hx-btn">Найти</button>
        </form>
        {SEGMENTS.map(([id, label]) => (
          <Link key={id} href={id === 'all' ? '/players' : `/players?seg=${id}`} aria-current={id === segment ? 'true' : undefined} className={`hx-btn ${id === segment ? 'border-[#a67c2e] bg-accent text-accent-foreground' : 'border-edge'}`}>{label}</Link>
        ))}
      </div>

      <div className="flex flex-col gap-6 xl:flex-row xl:items-start">
        <div className="min-w-0 xl:w-[420px] xl:shrink-0">
          {list.rows.length === 0 && <p className="text-muted-foreground">Под этот фильтр никто не подходит.</p>}
          <ul>
            {list.rows.map((p) => (
              <li key={p.id} className="border-b border-border">
                <Link href={`${url({ id: p.id, page: page > 1 ? String(page) : undefined })}#player`} scroll={false} aria-current={p.id === selectedId ? 'true' : undefined} className={`flex items-center gap-3 p-2 ${p.id === selectedId ? 'bg-accent' : 'hover:bg-muted'}`}>
                  <Sprite name={p.class ? CLASS_RU[p.class].icon : 'rune-socket-empty'} size={38} />
                  <span className="min-w-0 flex-1">
                    <span className="block truncate font-medium">{p.hero ?? p.username ?? p.email ?? 'Без имени'}{p.banned && <span className="text-danger"> · заблокирован</span>}</span>
                    <span className="block truncate text-sm text-muted-foreground">{p.class ? `${CLASS_RU[p.class].name}, ${ORIGIN_RU[p.origin ?? '']}, ${p.level} ур.` : 'без героя'}</span>
                  </span>
                  <span className="text-right">
                    <span className="hx-n block text-[1.0625rem] text-gold">{fmt(p.gold)}</span>
                    <span className="block text-sm text-muted-foreground">{p.seen ? dayLabel(p.seen) : `пришёл ${dayLabel(p.joined)}`}</span>
                  </span>
                </Link>
              </li>
            ))}
          </ul>
          {list.pages > 1 && (
            <nav aria-label="Страницы" className="mt-3 flex items-center justify-between gap-2">
              {page > 1 ? <Link className="hx-btn" href={url({ page: String(page - 1) })}>Назад</Link> : <span />}
              <span className="text-sm text-muted-foreground">{page} из {list.pages}</span>
              {page < list.pages ? <Link className="hx-btn" href={url({ page: String(page + 1) })}>Дальше</Link> : <span />}
            </nav>
          )}
        </div>
        <div id="player" className="min-w-0 flex-1 scroll-mt-20">
          {player
            ? <PlayerCard key={player.id} player={JSON.parse(JSON.stringify(player))} fights={JSON.parse(JSON.stringify(fights))} purchases={JSON.parse(JSON.stringify(purchases))} own={own} canGrant={canModifyConfig(admin.role)} />
            : selectedId && <p className="text-muted-foreground">Такого игрока нет. Возможно, аккаунт удалён.</p>}
        </div>
      </div>
    </>
  )
}
