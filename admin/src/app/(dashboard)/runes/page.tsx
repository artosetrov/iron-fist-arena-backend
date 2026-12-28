import { GAME_FACTS } from '@/lib/balance-schema'
import { CLASS_RU } from '@/lib/ru'
import { prisma } from '@/lib/prisma'
import { getRealPlayerIds } from '@/lib/stats'
import { PageHead } from '@/components/hx/page'
import { Sprite } from '@/components/hx/sprite'
import { requireAdmin } from '@/lib/auth'

export const metadata = { title: 'Руны' }

const TIER: Record<string, string> = { lesser: 'Малая', path: 'Руна пути', great: 'Великая' }

export default async function RunesPage() {
  await requireAdmin()
  const placed = await prisma.characterDieRune.groupBy({ by: ['runeKey'], _count: { _all: true }, where: { character: { userId: { in: await getRealPlayerIds() } } } })
  const uses = new Map(placed.map((p) => [p.runeKey, p._count._all]))
  const runes = GAME_FACTS.runes
  return (
    <>
      <PageHead title={`${runes.length} рун, по девять на класс`} note="Руна садится на грань кубика и срабатывает, когда грань выпала. Открывается талантом. Описания такие же, как в игре; сила рун лежит в коде." />
      {Object.keys(CLASS_RU).map((cls) => (
        <section key={cls}>
          <h2 className="hx-h2 mb-3 flex items-center gap-2.5"><Sprite name={CLASS_RU[cls].icon} size={34} />{CLASS_RU[cls].name}</h2>
          <ul className="grid grid-cols-[repeat(auto-fill,minmax(270px,1fr))] gap-x-5">
            {runes.filter((r) => r.class === cls).map((r) => (
              <li key={r.key} className="flex items-center gap-3 border-b border-border py-2.5">
                <Sprite name={r.asset} size={52} />
                <div className="min-w-0"><div className="font-medium">{r.name}</div><div className="text-sm text-parchment">{r.desc}</div><div className="text-sm text-muted-foreground">{TIER[r.tier]}, {r.die === 'atk' ? 'атака' : 'защита'}{uses.get(r.key) ? `, стоит на ${uses.get(r.key)}` : ''}</div></div>
              </li>
            ))}
          </ul>
        </section>
      ))}
    </>
  )
}
