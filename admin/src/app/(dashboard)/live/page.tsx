import Link from 'next/link'
import { prisma } from '@/lib/prisma'
import { requireAdmin, canModifyConfig } from '@/lib/auth'
import { getKillSwitches } from '@/actions/kill-switch'
import { getDailyRewards } from '@/actions/daily-login'
import { dailyRewardRu } from '@/lib/daily-login'
import { getRealPlayerIds } from '@/lib/stats'
import { count, dayLabel, fmt } from '@/lib/ru'
import { Block } from '@/components/hx/page'
import { Banner } from '@/components/hx/banner'
import { Sprite } from '@/components/hx/sprite'
import { Switches } from './switches'

export const metadata = { title: 'Сезон и задания' }

const ART: Record<string, [string, string]> = { gold: ['icon-gold', ''], gems: ['icon-gems', ''], xp: ['icon-xp', ''], stamina: ['icon-stamina', ''], item: ['icon-chest', 'вещь'], chest: ['icon-chest', 'вещь'] }

export default async function LivePage() {
  const admin = await requireAdmin()
  const now = new Date()
  const real = { character: { userId: { in: await getRealPlayerIds() } } }
  const [switches, week, season, quests] = await Promise.all([
    getKillSwitches(), getDailyRewards(),
    prisma.season.findFirst({ where: { startAt: { lte: now }, endAt: { gte: now } }, orderBy: { startAt: 'desc' }, include: { battlePassRewards: { orderBy: [{ bpLevel: 'asc' }] }, _count: { select: { battlePasses: { where: real } } } } }),
    prisma.questDefinition.findMany({ orderBy: { questType: 'asc' } }),
  ])
  const [next, premium] = await Promise.all([
    prisma.season.findFirst({ where: { startAt: { gt: now } }, orderBy: { startAt: 'asc' } }),
    season ? prisma.battlePass.count({ where: { seasonId: season.id, premium: true, ...real } }) : 0,
  ])
  const days = season ? Math.ceil((season.endAt.getTime() - now.getTime()) / 86_400_000) : 0
  const levels = [...new Set(season?.battlePassRewards.map((r) => r.bpLevel) ?? [])]
  const cell = (level: number, isPremium: boolean) => {
    const r = season?.battlePassRewards.find((x) => x.bpLevel === level && x.isPremium === isPremium)
    if (!r) return <div className="min-h-[74px]" />
    const [icon, word] = ART[r.rewardType] ?? ['icon-chest', r.rewardType]
    return <div className={`flex min-h-[74px] flex-col items-center justify-center rounded-md text-sm ${isPremium ? 'bg-secondary' : 'bg-card'}`}><Sprite name={icon} size={32} />{word || fmt(r.rewardAmount)}</div>
  }

  return (
    <>
      <Banner
        scene="bg-shop"
        title={season ? `Сезон ${season.number}: осталось ${count(days, 'день', 'дня', 'дней')}` : 'Сейчас сезона нет'}
        note={season ? `Идёт с ${dayLabel(season.startAt)} по ${dayLabel(season.endAt)}. Battle Pass качают ${count(season._count.battlePasses, 'герой', 'героя', 'героев')}, премиум купили ${fmt(premium)}.` : 'Battle Pass не работает, пока сезон не создан.'}
      >
        <p className={next ? 'text-success' : 'text-warning'}>{next ? `Следующий готов: сезон ${next.number} с ${dayLabel(next.startAt)}` : 'Следующий сезон ещё не создан.'}</p>
        <Link href="/seasons" className="hx-btn self-start">{next ? 'Открыть сезоны' : 'Создать сезон'}</Link>
      </Banner>

      <Block title="Рубильники" className="scroll-mt-20" note="Здесь только то, что игра действительно слушает. У всех сработает за пять минут."><div id="switches"><Switches items={switches.map((s) => ({ key: s.key, title: s.title, building: s.building, closes: s.closes, open: s.open }))} canEdit={canModifyConfig(admin.role)} /></div></Block>

      {levels.length > 0 && (
        <Block title={`Battle Pass, ${count(levels.length, 'уровень', 'уровня', 'уровней')}`} action={<Link href="/battle-pass" className="hx-btn">Менять награды</Link>}>
          <div className="overflow-x-auto pb-2" tabIndex={0} role="region" aria-label="Награды Battle Pass">
            <div className="grid gap-1.5" style={{ gridTemplateColumns: `92px repeat(${levels.length}, 76px)` }}>
              <span className="self-center text-sm text-muted-foreground">Уровень</span>{levels.map((l) => <span key={l} className="hx-n text-center text-lg">{l}</span>)}
              <span className="self-center">Бесплатно</span>{levels.map((l) => <div key={l}>{cell(l, false)}</div>)}
              <span className="self-center text-gold">Премиум</span>{levels.map((l) => <div key={l}>{cell(l, true)}</div>)}
            </div>
          </div>
        </Block>
      )}

      <div className="grid gap-8 xl:grid-cols-2">
        <Block title="Награды за вход" action={<Link href="/daily-login" className="hx-btn">Менять</Link>}>
          <ol className="grid grid-cols-[repeat(auto-fill,minmax(120px,1fr))] gap-2.5">
            {week.map((d, i) => { const v = dailyRewardRu(d); return <li key={i} className="rounded-lg bg-card p-3 text-center"><div className="text-sm text-muted-foreground">День {i + 1}</div><Sprite name={v.art} size={44} className="mx-auto my-1.5" /><div className="text-sm leading-snug">{v.text}</div></li> })}
          </ol>
        </Block>
        <Block title="Задания дня" action={<Link href="/quests" className="hx-btn">Менять</Link>}>
          {quests.length === 0 ? <p className="text-muted-foreground">В базе заданий нет, игра берёт набор из кода.</p> : (
            <ul>{quests.map((q) => (
              <li key={q.id} className={`flex flex-wrap items-baseline justify-between gap-x-4 border-b border-border py-2.5 ${q.active ? '' : 'opacity-50'}`}><span>{q.title}{!q.active && ', выключено'}</span><span className="hx-n text-gold">{[q.rewardGold && `${fmt(q.rewardGold)} зол.`, q.rewardXp && `${fmt(q.rewardXp)} оп.`, q.rewardGems && `${fmt(q.rewardGems)} гем.`].filter(Boolean).join(', ')}</span></li>
            ))}</ul>
          )}
        </Block>
      </div>
    </>
  )
}
