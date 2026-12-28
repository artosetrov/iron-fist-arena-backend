import { GAME_FACTS } from '@/lib/balance-schema'
import { prisma } from '@/lib/prisma'
import { getRealPlayerIds } from '@/lib/stats'
import { count, fmt } from '@/lib/ru'
import { Block, PageHead } from '@/components/hx/page'
import { Sprite } from '@/components/hx/sprite'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Залы и рамки' }

type Source = { kind: string; boss?: string; level?: number; currency?: string; price?: number; dungeonName?: string; dungeonSlug?: string; tierName?: string }

export default async function LooksPage() {
  await requireAdmin()
  const [owned, hidden] = await Promise.all([
    prisma.cosmetic.groupBy({ by: ['type', 'refId'], where: { userId: { in: await getRealPlayerIds() } }, _count: { _all: true } }),
    prisma.dungeon.findMany({ where: { isActive: false }, select: { slug: true } }),
  ])
  const has = (type: string, key: string) => owned.find((o) => o.type === type && o.refId === key)?._count._all ?? 0
  const price = (s: Source) =>
    s.kind === 'level' ? <span className="text-parchment">{s.level}-й уровень</span>
    : s.kind === 'shop' ? <span className={s.currency === 'gems' ? 'text-gem' : 'text-gold'}>{fmt(s.price)} {s.currency === 'gems' ? 'гемов' : 'золота'}</span>
    : s.kind === 'boss' ? <span className="text-parchment">с босса {s.boss}, {s.dungeonName}</span>
    : s.kind === 'dungeon' ? <span className="text-parchment">за {s.dungeonName}{hidden.some((d) => d.slug === s.dungeonSlug) && <span className="text-danger">, подземелье скрыто</span>}</span>
    : <span className="text-parchment">за ранг {s.tierName}</span>
  const owners = (n: number) => <div className="text-sm text-muted-foreground">{n ? `есть у ${count(n, 'игрока', 'игроков', 'игроков')}` : 'пока ни у кого'}</div>

  return (
    <>
      <PageHead title={`${count(GAME_FACTS.halls.length, 'зал', 'зала', 'залов')} и ${count(GAME_FACTS.frames.length, 'рамка', 'рамки', 'рамок')}`} note="Список и цены лежат в коде игры и сюда приходят оттуда. Из панели их не поменять." />
      <Block title="Залы, где стоит герой">
        <ul className="grid grid-cols-[repeat(auto-fill,minmax(150px,1fr))] gap-3.5">
          {GAME_FACTS.halls.map((h) => (
            <li key={h.key}><Sprite sheet="hall" name={h.key} className="aspect-[5/8] w-full rounded-lg border border-border" /><div className="mt-2 font-medium">{h.name}</div><div>{price(h.source as Source)}</div>{h.source.kind === 'shop' && owners(has('hall', h.key))}</li>
          ))}
        </ul>
      </Block>
      <Block title="Гнёзда под кубики">
        <ul className="grid grid-cols-[repeat(auto-fill,minmax(190px,1fr))] gap-3.5">
          {GAME_FACTS.nests.map((n) => (
            <li key={n.key}><div className="font-medium">{n.name}</div><div>{price(n.source as Source)}</div>{owners(has('nest', n.key))}</li>
          ))}
        </ul>
      </Block>
      <Block title="Рамки портрета">
        <ul className="grid grid-cols-[repeat(auto-fill,minmax(150px,1fr))] gap-3.5">
          {GAME_FACTS.frames.map((f) => (
            <li key={f.key} className="text-center"><Sprite name={`portrait-frame-${f.key}`} size={104} className="mx-auto" /><div className="mt-1.5 font-medium">{f.name}</div><div>{price(f.source as Source)}</div>{owners(has('frame', f.key))}</li>
          ))}
        </ul>
      </Block>
    </>
  )
}
