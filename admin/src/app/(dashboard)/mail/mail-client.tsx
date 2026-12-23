'use client'

import { useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { countRecipients, deleteMailMessage, sendLetter } from '@/actions/mail'
import { useToast } from '@/components/ui/toast'
import { Dialog, DialogContent, DialogDescription, DialogTitle } from '@/components/ui/dialog'
import { Block, PageHead } from '@/components/hx/page'
import { Sprite } from '@/components/hx/sprite'
import { CLASS_RU, count, dateTime, fmt } from '@/lib/ru'

interface Message { id: string; subject: string; body: string; targetType: string; attachments: { type: string; amount: number }[] | null; createdAt: string; _count: { recipients: number }; readCount: number; claimedCount: number }
type Audience = 'hero' | 'newcomers' | 'filter' | 'all'
const GIFTS = [['gold', 'золота', 'icon-gold'], ['gems', 'гемов', 'icon-gems'], ['xp', 'опыта', 'icon-xp']] as const

export function MailClient({ hero, counts, messages }: { hero: { id: string; name: string } | null; counts: { all: number; newcomers: number }; messages: Message[] }) {
  const router = useRouter()
  const { toast } = useToast()
  const [audience, setAudience] = useState<Audience | ''>(hero ? 'hero' : '')
  const [minLevel, setMinLevel] = useState('')
  const [maxLevel, setMaxLevel] = useState('')
  const [cls, setCls] = useState('')
  const [subject, setSubject] = useState('')
  const [body, setBody] = useState('')
  const [gifts, setGifts] = useState<Record<string, string>>({})
  const [error, setError] = useState('')
  const [confirm, setConfirm] = useState<number | null>(null)
  const [removing, setRemoving] = useState<Message | null>(null)
  const [pending, start] = useTransition()

  const filter = audience === 'newcomers' ? { maxLevel: 4 } : audience === 'filter' ? { minLevel: minLevel ? Number(minLevel) : undefined, maxLevel: maxLevel ? Number(maxLevel) : undefined, class: cls || undefined } : {}
  const attachments = GIFTS.filter(([type]) => Number(gifts[type]) > 0).map(([type]) => ({ type, amount: Number(gifts[type]) }))

  function check() {
    setError('')
    if (!audience) return setError('Выбери, кому уйдёт письмо.')
    if (!subject.trim()) return setError('Письму нужна тема.')
    if (!body.trim()) return setError('Письму нужен текст.')
    start(async () => {
      const n = audience === 'hero' ? 1 : await countRecipients(filter)
      if (n === 0) return setError('Под такой фильтр никто не попал.')
      setConfirm(n)
    })
  }
  function send() {
    start(async () => {
      const res = await sendLetter({
        subject: subject.trim(), body: body.trim(), attachments,
        targetType: audience === 'hero' ? 'character' : audience === 'all' ? 'broadcast' : 'segment',
        targetCharacterId: audience === 'hero' ? hero?.id : undefined,
        targetFilter: audience === 'all' || audience === 'hero' ? undefined : filter,
      })
      setConfirm(null)
      if (!res.ok) return setError(res.error)
      setSubject(''); setBody(''); setGifts({})
      toast(`Письмо ушло: ${count(res.recipients, 'герой', 'героя', 'героев')}.`, 'success')
      router.refresh()
    })
  }

  const options: [Audience, string, string][] = [
    ...(hero ? [['hero', hero.name, 'один герой'] as [Audience, string, string]] : []),
    ['newcomers', 'Не дошли до 5-го', count(counts.newcomers, 'герой', 'героя', 'героев')],
    ['filter', 'По уровню и классу', 'настроить'],
    ['all', 'Все', count(counts.all, 'герой', 'героя', 'героев')],
  ]

  return (
    <>
      <PageHead title="Почта" note="Письмо придёт в ящик внутри игры. Пиши по-английски: игра пока на нём. Боты писем не получают." />
      <div className="grid gap-8 lg:grid-cols-[1.4fr_1fr]">
        <div className="flex min-w-0 flex-col gap-4">
          <fieldset>
            <legend className="mb-1.5">Кому</legend>
            <div className="flex flex-wrap gap-2">
              {options.map(([id, label, note]) => (
                <button key={id} type="button" aria-pressed={audience === id} onClick={() => { setAudience(id); setError('') }} className={`rounded-md border px-3.5 py-2 text-left ${audience === id ? 'border-[#a67c2e] bg-accent text-accent-foreground' : 'border-edge hover:border-[#8a7350]'}`}>
                  <span className="block">{label}</span><span className="block text-sm text-muted-foreground">{note}</span>
                </button>
              ))}
            </div>
          </fieldset>
          {audience === 'filter' && (
            <div className="grid grid-cols-3 gap-3">
              <label>Уровень от<input type="number" min={1} max={50} value={minLevel} onChange={(e) => setMinLevel(e.target.value)} className="hx-input mt-1" /></label>
              <label>до<input type="number" min={1} max={50} value={maxLevel} onChange={(e) => setMaxLevel(e.target.value)} className="hx-input mt-1" /></label>
              <label>Класс<select value={cls} onChange={(e) => setCls(e.target.value)} className="hx-input mt-1"><option value="">Любой</option>{Object.entries(CLASS_RU).map(([k, c]) => <option key={k} value={k}>{c.name}</option>)}</select></label>
            </div>
          )}
          <label>Тема<input value={subject} maxLength={120} onChange={(e) => setSubject(e.target.value)} className="hx-input mt-1" /></label>
          <label>Текст<textarea value={body} maxLength={2000} rows={5} onChange={(e) => setBody(e.target.value)} className="hx-input mt-1" /></label>
          <div className="grid grid-cols-3 gap-3">
            {GIFTS.map(([type, label]) => <label key={type} className="first-letter:uppercase">{label}<input type="number" min={0} value={gifts[type] ?? ''} placeholder="0" onChange={(e) => setGifts({ ...gifts, [type]: e.target.value })} className="hx-input mt-1" /></label>)}
          </div>
          {error && <p role="alert" className="text-danger">{error}</p>}
          <button type="button" className="hx-btn hx-btn-gold self-start" disabled={pending} onClick={check}>Проверить и отправить</button>
        </div>
        <div>
          <p className="mb-1.5 text-muted-foreground">Так письмо увидит игрок</p>
          <div className="rounded-[10px] border border-edge bg-card p-5">
            <div className="flex items-center gap-3"><Sprite name="npc-herald-face" size={52} /><div><div className="hx-n text-xl">{subject || 'Тема письма'}</div><div className="text-sm text-muted-foreground">Game Master</div></div></div>
            <p className="mt-4 whitespace-pre-wrap break-words text-parchment">{body || 'Текст, который увидит игрок'}</p>
            {attachments.length > 0 && <div className="mt-4 flex flex-wrap gap-4 border-t border-border pt-4">{GIFTS.filter(([t]) => Number(gifts[t]) > 0).map(([t, label, icon]) => <span key={t} className="flex items-center gap-2"><Sprite name={icon} size={32} /><span className="hx-n text-lg">{fmt(Number(gifts[t]))}</span> {label}</span>)}</div>}
          </div>
        </div>
      </div>

      <Block title="Отправленные" note="Письма, которые игра сама шлёт после боёв, сюда не попадают.">
        {messages.length === 0 ? <p className="text-muted-foreground">Ты ещё не отправил ни одного письма.</p> : (
          <div className="overflow-x-auto">
            <table className="hx-table min-w-[640px]">
              <thead><tr><th scope="col">Когда</th><th scope="col">Письмо</th><th scope="col">Получили</th><th scope="col">Прочли</th><th scope="col">Забрали</th><th scope="col"><span className="sr-only">Действия</span></th></tr></thead>
              <tbody>
                {messages.map((m) => (
                  <tr key={m.id}>
                    <td className="whitespace-nowrap text-muted-foreground">{dateTime(m.createdAt)}</td>
                    <th scope="row">{m.subject}{Array.isArray(m.attachments) && m.attachments.length > 0 && <span className="block text-sm font-normal text-gold">{m.attachments.map((a) => `${fmt(a.amount)} ${GIFTS.find(([t]) => t === a.type)?.[1] ?? a.type}`).join(', ')}</span>}</th>
                    <td className="hx-n">{fmt(m._count.recipients)}</td><td className="hx-n">{fmt(m.readCount)}</td>
                    <td className="hx-n">{Array.isArray(m.attachments) && m.attachments.length > 0 ? fmt(m.claimedCount) : '–'}</td>
                    <td className="text-right"><button type="button" className="min-h-11 px-2 text-danger" onClick={() => setRemoving(m)}>Удалить</button></td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        )}
      </Block>

      <Dialog open={confirm !== null} onOpenChange={(v) => { if (!v) setConfirm(null) }}>
        <DialogContent>
          <DialogTitle className="hx-h2">Отправить письмо?</DialogTitle>
          <DialogDescription>«{subject}» получат {count(confirm ?? 0, 'герой', 'героя', 'героев')}.{attachments.length > 0 && ` Каждому: ${attachments.map((a) => `${fmt(a.amount)} ${GIFTS.find(([t]) => t === a.type)?.[1]}`).join(', ')}.`} Отозвать полученную награду нельзя.</DialogDescription>
          <button type="button" className="hx-btn hx-btn-gold" disabled={pending} onClick={send}>{pending ? 'Отправляю…' : 'Отправить'}</button>
        </DialogContent>
      </Dialog>
      <Dialog open={!!removing} onOpenChange={(v) => { if (!v) setRemoving(null) }}>
        <DialogContent>
          <DialogTitle className="hx-h2">Удалить письмо «{removing?.subject}»?</DialogTitle>
          <DialogDescription>Оно исчезнет из ящика у всех. Кто не успел забрать награду, уже не заберёт.</DialogDescription>
          <button type="button" className="hx-btn hx-btn-red" disabled={pending} onClick={() => start(async () => { try { await deleteMailMessage(removing!.id); toast('Письмо удалено.', 'success') } catch { toast('Не получилось удалить письмо.', 'error') } setRemoving(null); router.refresh() })}>Удалить у всех</button>
        </DialogContent>
      </Dialog>
    </>
  )
}
