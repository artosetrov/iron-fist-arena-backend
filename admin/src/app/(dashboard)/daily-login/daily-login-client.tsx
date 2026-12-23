'use client'

import { useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { saveDailyRewards } from '@/actions/daily-login'
import { DAILY_POTIONS, dailyRewardRu, type DailyReward } from '@/lib/daily-login'
import { useToast } from '@/components/ui/toast'
import { PageHead } from '@/components/hx/page'
import { Sprite } from '@/components/hx/sprite'

type Day = { type: DailyReward['type']; amount: number; itemId?: string }

export function DailyLoginClient({ rewards, canEdit }: { rewards: DailyReward[]; canEdit: boolean }) {
  const router = useRouter()
  const { toast } = useToast()
  const initial: Day[] = rewards.map(({ type, amount, itemId }) => ({ type, amount, itemId }))
  const [days, setDays] = useState(initial)
  const [error, setError] = useState('')
  const [pending, start] = useTransition()
  const dirty = JSON.stringify(days) !== JSON.stringify(initial)
  const set = (i: number, patch: Partial<Day>) => { setError(''); setDays(days.map((d, k) => (k === i ? { ...d, ...patch } : d))) }

  return (
    <>
      <PageHead title="Награды за вход" note="Семь дней по кругу. Пропустил день, счёт начинается заново." />
      <ol className="grid grid-cols-[repeat(auto-fill,minmax(210px,1fr))] gap-3">
        {days.map((d, i) => {
          const view = dailyRewardRu(d)
          return (
            <li key={i} className="flex flex-col gap-2.5 rounded-lg border border-border bg-card p-4">
              <div className="flex items-center gap-3"><Sprite name={view.art} size={48} /><div><div className="text-sm text-muted-foreground">День {i + 1}</div><div className="font-medium leading-snug">{view.text}</div></div></div>
              {canEdit && (
                <>
                  <select aria-label={`День ${i + 1}: что`} className="hx-input" value={d.type === 'consumable' ? d.itemId : d.type} onChange={(e) => { const v = e.target.value; set(i, v === 'gold' || v === 'gems' ? { type: v, itemId: undefined } : { type: 'consumable', itemId: v }) }}>
                    <option value="gold">Золото</option><option value="gems">Гемы</option>
                    {Object.entries(DAILY_POTIONS).map(([id, p]) => <option key={id} value={id}>{p.ru}</option>)}
                  </select>
                  <input aria-label={`День ${i + 1}: сколько`} type="number" min={1} className="hx-input hx-n text-lg" value={d.amount || ''} onChange={(e) => set(i, { amount: Math.floor(Number(e.target.value)) })} />
                </>
              )}
            </li>
          )
        })}
      </ol>
      {error && <p role="alert" className="text-danger">{error}</p>}
      {dirty && (
        <div className="flex flex-wrap gap-2">
          <button type="button" className="hx-btn hx-btn-gold" disabled={pending} onClick={() => start(async () => { const res = await saveDailyRewards(days); if (!res.ok) return setError(res.error); toast('Награды сохранены. Игра подхватит их за пять минут.', 'success'); router.refresh() })}>{pending ? 'Записываю…' : 'Сохранить'}</button>
          <button type="button" className="hx-btn" onClick={() => { setDays(initial); setError('') }}>Сбросить</button>
        </div>
      )}
    </>
  )
}
