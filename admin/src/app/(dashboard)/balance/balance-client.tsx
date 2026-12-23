'use client'

import { useEffect, useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { publishBalance, revertBalance, type BalanceVersion } from '@/actions/balance'
import { BALANCE_GROUPS, BALANCE_PARAMS, crossCheck, type BalanceParam, type GroupId } from '@/lib/balance-schema'
import { EFFECTS } from '@/lib/balance-effects'
import { count, dateTime, fmt } from '@/lib/ru'
import { useToast } from '@/components/ui/toast'
import { Dialog, DialogContent, DialogDescription, DialogTitle } from '@/components/ui/dialog'
import { Block, PageHead } from '@/components/hx/page'
import { Sprite } from '@/components/hx/sprite'

const parse = (text: string) => (text.trim() === '' ? NaN : Number(text.replace(',', '.')))

export function BalanceClient({ values, versions, canEdit, initialGroup }: { values: Record<string, number>; versions: BalanceVersion[]; canEdit: boolean; initialGroup: GroupId }) {
  const router = useRouter()
  const { toast } = useToast()
  const [groupId, setGroupId] = useState<GroupId>(initialGroup)
  const [draft, setDraft] = useState<Record<string, string>>({})
  const [sheet, setSheet] = useState<'' | 'publish' | 'revert'>('')
  const [reason, setReason] = useState('')
  const [error, setError] = useState('')
  const [target, setTarget] = useState<BalanceVersion | null>(null)
  const [pending, start] = useTransition()

  const group = BALANCE_GROUPS.find((g) => g.id === groupId)!
  const changed = BALANCE_PARAMS.filter((p) => draft[p.id] !== undefined && parse(draft[p.id]) !== values[p.id])
  const problem = (p: BalanceParam) => {
    if (draft[p.id] === undefined) return ''
    const n = parse(draft[p.id])
    if (!Number.isFinite(n)) return 'Нужно число'
    return n < p.min || n > p.max ? `Можно от ${fmt(p.min)} до ${fmt(p.max)}` : ''
  }
  const broken = changed.find((p) => problem(p))
  /** An invalid field keeps the effects panel on the live number. */
  const next = (id: string) => {
    const n = draft[id] === undefined ? NaN : parse(draft[id])
    return Number.isFinite(n) ? n : values[id]
  }
  const conflict = changed.length > 0 && !broken ? crossCheck(next) : null

  const before = EFFECTS[groupId]((id) => values[id])
  const after = EFFECTS[groupId](next)
  const top = Math.max(1, ...before.bars.map((b) => b.value), ...after.bars.map((b) => b.value).filter(Number.isFinite))

  const put = (id: string, text: string) => setDraft((d) => {
    const copy = { ...d }
    if (parse(text) === values[id]) delete copy[id]
    else copy[id] = text
    return copy
  })
  const nudge = (p: BalanceParam, dir: number) => {
    const from = draft[p.id] !== undefined && Number.isFinite(parse(draft[p.id])) ? parse(draft[p.id]) : values[p.id]
    put(p.id, String(Math.round(Math.min(p.max, Math.max(p.min, from + dir * p.step)) * 10000) / 10000))
  }

  useEffect(() => {
    if (changed.length === 0) return
    const warn = (e: BeforeUnloadEvent) => e.preventDefault()
    window.addEventListener('beforeunload', warn)
    return () => window.removeEventListener('beforeunload', warn)
  }, [changed.length])

  function publish() {
    if (!reason.trim()) return setError('Напиши, зачем меняем. Через месяц это спасёт.')
    start(async () => {
      const res = await publishBalance(changed.map((p) => ({ id: p.id, from: values[p.id], to: parse(draft[p.id]) })), reason)
      if (!res.ok) return setError(res.error)
      setDraft({}); setSheet('')
      toast('Опубликовано. Игра подхватит новые числа за пять минут.', 'success')
      router.refresh()
    })
  }
  function revert() {
    if (!target) return
    start(async () => {
      const res = await revertBalance(target.id)
      if (!res.ok) return setError(res.error)
      setSheet('')
      toast('Прежние числа вернулись. Игра подхватит их за пять минут.', 'success')
      router.refresh()
    })
  }

  return (
    <>
      <PageHead title="Баланс: то, что в игре прямо сейчас" note="Меняй число и сразу смотри, что почувствует игрок. В игру ничего не уйдёт, пока не опубликуешь." />
      <div className="grid items-start gap-6 lg:grid-cols-[200px_minmax(0,1fr)] xl:grid-cols-[200px_minmax(0,1fr)_310px]">
        <div className="-mx-4 flex gap-0.5 overflow-x-auto px-4 lg:mx-0 lg:flex-col lg:px-0" role="group" aria-label="Группы чисел">
          {BALANCE_GROUPS.map((g) => {
            const n = changed.filter((p) => p.group === g.id).length
            return (
              <button key={g.id} type="button" aria-pressed={g.id === groupId} onClick={() => setGroupId(g.id)} className={`flex min-h-11 shrink-0 items-center gap-2.5 whitespace-nowrap rounded-md px-2.5 text-left lg:whitespace-normal ${g.id === groupId ? 'bg-accent text-accent-foreground' : 'hover:bg-muted'}`}>
                <Sprite name={g.icon} size={28} /><span className="flex-1">{g.title}</span>{n > 0 && <span className="hx-n text-changed" aria-label={`изменено: ${n}`}>{n}</span>}
              </button>
            )
          })}
        </div>

        <div className="min-w-0">
          <h2 className="hx-h2 mb-1.5">{group.title}</h2>
          {BALANCE_PARAMS.filter((p) => p.group === groupId).map((p) => {
            const isChanged = changed.includes(p)
            const bad = problem(p)
            const inputId = `p-${p.id.replace(/\W/g, '-')}`
            return (
              <div key={p.id} className="flex flex-wrap items-center gap-x-3.5 gap-y-1.5 border-b border-border py-2.5">
                <label htmlFor={inputId} className="min-w-[130px] flex-1" title={p.key}>
                  <span className="block font-medium">{p.title}</span>
                  {(p.hint || p.unit) && <span className={`block text-sm text-muted-foreground ${p.hint ? '' : 'sm:hidden'}`}>{p.hint}<span className="sm:hidden">{p.hint && p.unit && ', '}{p.unit}</span></span>}
                </label>
                {isChanged && <button type="button" className="min-h-11 px-1 text-changed" onClick={() => put(p.id, String(values[p.id]))}>было {fmt(values[p.id])}, вернуть</button>}
                <div className="flex items-center rounded-md border bg-well" style={{ borderColor: bad ? '#c4553f' : isChanged ? '#ff9a5c' : '#6b5840' }}>
                  <button type="button" disabled={!canEdit} aria-label={`${p.title}: меньше`} onClick={() => nudge(p, -1)} className="h-11 w-10 text-xl text-muted-foreground hover:text-foreground">−</button>
                  <input id={inputId} inputMode="decimal" readOnly={!canEdit} aria-invalid={!!bad} aria-describedby={bad ? `${inputId}-e` : undefined} value={draft[p.id] ?? String(values[p.id])} onChange={(e) => put(p.id, e.target.value)} className="hx-n h-11 w-20 bg-transparent text-center text-[1.1875rem]" />
                  <button type="button" disabled={!canEdit} aria-label={`${p.title}: больше`} onClick={() => nudge(p, 1)} className="h-11 w-10 text-xl text-muted-foreground hover:text-foreground">+</button>
                </div>
                <span className="hidden w-[62px] text-sm text-muted-foreground sm:block">{p.unit}</span>
                {bad && <span id={`${inputId}-e`} className="basis-full text-sm text-danger">{bad}</span>}
              </div>
            )
          })}
          {group.locked && <p className="mt-3.5 text-sm text-muted-foreground">Зашито в код, меняется только с релизом сервера: {group.locked}</p>}
        </div>

        <aside className="rounded-[10px] border border-edge bg-card p-[18px] lg:col-start-2 xl:sticky xl:top-20 xl:col-start-3">
          <h2 className="hx-n mb-2.5 text-xl font-medium">Что почувствует игрок</h2>
          <dl>
            {before.rows.map(([label, value], i) => (
              <div key={label} className="border-b border-border py-[7px]">
                <dt className="text-sm text-muted-foreground">{label}</dt>
                <dd className="hx-n text-[1.3125rem] leading-snug">{value}{after.rows[i][1] !== value && <span className="text-changed"> → {after.rows[i][1]}</span>}</dd>
              </div>
            ))}
          </dl>
          {after.bars.length > 0 && (
            <>
              <p className="mt-3.5 text-sm text-muted-foreground">{after.caption}</p>
              <div className="mt-2 flex h-[150px] items-end gap-1.5">
                {after.bars.map((b, i) => {
                  const diff = !before.bars[i] || Math.abs(before.bars[i].value - b.value) > 0.001
                  return (
                    <div key={b.label} className="min-w-0 flex-1 text-center text-[0.8125rem]">
                      <span className={`hx-n block text-sm ${diff ? 'text-changed' : ''}`}>{fmt(Math.round(b.value * 10) / 10)}</span>
                      <span className="block rounded-t-[3px]" style={{ height: `${Math.min(100, Math.max(2, (b.value / top) * 100))}px`, background: diff ? '#ff9a5c' : b.color ?? '#e0ac45' }} />
                      <span className="block border-t border-iron pt-[3px] text-muted-foreground">{b.label}</span>
                    </div>
                  )
                })}
              </div>
            </>
          )}
        </aside>
      </div>

      <Block title="Версии" note="Возврат трогает только те числа, что менялись в этой версии. Остальные настройки остаются как есть.">
        {versions.length === 0 ? <p className="text-muted-foreground">Из панели баланс ещё не меняли. Игра идёт на числах из кода и базы.</p> : (
          <ul>
            {versions.map((v) => (
              <li key={v.id} className="flex flex-wrap items-center gap-x-4 gap-y-1 border-b border-border py-2.5">
                <span className="w-36 text-sm text-muted-foreground">{dateTime(v.at)}<span className="block">{v.who}</span></span>
                <span className="min-w-[220px] flex-1">
                  {v.changes.length > 0 ? v.changes.slice(0, 4).map((c) => `${c.title} ${fmt(c.from)} → ${fmt(c.to)}`).join(', ') : 'Список чисел не записан'}{v.changes.length > 4 && ` и ещё ${v.changes.length - 4}`}
                  {v.reason && <span className="block text-sm text-muted-foreground">{v.reason}</span>}
                </span>
                {v.canRevert && canEdit && <button type="button" className="hx-btn" onClick={() => { setTarget(v); setError(''); setSheet('revert') }}>Вернуть как было до</button>}
              </li>
            ))}
          </ul>
        )}
      </Block>

      {changed.length > 0 && !sheet && (
        <div className="fixed inset-x-3 bottom-3 z-40 flex flex-wrap items-center gap-3 rounded-[10px] border border-[#a67c2e] bg-[#2e2414] px-4 py-3 shadow-2xl sm:left-auto sm:right-7 sm:w-auto" role="status">
          <span className="min-w-0 flex-1">{count(changed.length, 'правка', 'правки', 'правок')} в черновике{(broken || conflict) && <span className="block text-sm text-danger">{broken ? `${broken.title}: ${problem(broken).toLowerCase()}` : conflict}</span>}</span>
          <button type="button" className="hx-btn" onClick={() => setDraft({})}>Сбросить</button>
          <button type="button" className="hx-btn hx-btn-gold" disabled={!!broken || !!conflict} onClick={() => { setReason(''); setError(''); setSheet('publish') }}>Сравнить и опубликовать</button>
        </div>
      )}

      <Dialog open={!!sheet} onOpenChange={(v) => { if (!v) setSheet('') }}>
        <DialogContent>
          <DialogTitle className="hx-h2">{sheet === 'revert' ? 'Вернуть прежние числа?' : `Опубликовать ${count(changed.length, 'правку', 'правки', 'правок')}?`}</DialogTitle>
          <DialogDescription>Увидят все игроки, за пять минут.</DialogDescription>
          <ul className="max-h-[40vh] overflow-y-auto">
            {(sheet === 'revert' ? (target?.changes ?? []).map((c) => ({ title: c.title, from: c.to, to: c.from })) : changed.map((p) => ({ title: p.title, from: values[p.id], to: parse(draft[p.id]) }))).map((c) => (
              <li key={c.title} className="flex justify-between gap-3 border-b border-border py-2"><span>{c.title}</span><span className="hx-n whitespace-nowrap text-lg">{fmt(c.from)} <span className="text-changed">→ {fmt(c.to)}</span></span></li>
            ))}
          </ul>
          {sheet === 'publish' && <label>Зачем меняем<input value={reason} onChange={(e) => { setReason(e.target.value); setError('') }} className="hx-input mt-1" placeholder="Например: игроки упираются в стамину на второй день" /></label>}
          {error && <p role="alert" className="text-danger">{error}</p>}
          <button type="button" className="hx-btn hx-btn-gold" disabled={pending} onClick={sheet === 'revert' ? revert : publish}>{pending ? 'Записываю…' : sheet === 'revert' ? 'Вернуть' : 'Опубликовать'}</button>
        </DialogContent>
      </Dialog>
    </>
  )
}
