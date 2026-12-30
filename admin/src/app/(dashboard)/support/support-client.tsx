'use client'

import { useState, useTransition } from 'react'
import Link from 'next/link'
import { answerTicket, closeTicket, type SupportResult } from '@/actions/support'
import { Block } from '@/components/hx/page'
import { Badge } from '@/components/ui/badge'
import { Button } from '@/components/ui/button'
import { Card, CardContent } from '@/components/ui/card'
import { Textarea } from '@/components/ui/textarea'

export type TicketRow = {
  id: string
  message: string
  replyVia: string
  email: string | null
  language: string
  status: string
  reply: string | null
  phone: string
  createdAt: string
  resolvedAt: string | null
  userId: string | null
  hero: { name: string; level: number } | null
}

const when = (iso: string) => new Date(iso).toLocaleString('ru-RU')

function mailto(t: TicketRow, reply: string) {
  const quote = t.message.slice(0, 600).split('\n').map((line) => `> ${line}`).join('\n')
  const subject = t.language === 'ru' ? 'Skargath: ответ поддержки' : 'Skargath support'
  return `mailto:${encodeURIComponent(t.email ?? '')}?subject=${encodeURIComponent(subject)}&body=${encodeURIComponent(`${reply}\n\n${quote}`)}`
}

function Who({ t }: { t: TicketRow }) {
  const name = t.hero ? `${t.hero.name}, ур. ${t.hero.level}` : t.userId ? 'Аккаунт без героя' : 'Без входа'
  return (
    <div className="flex flex-wrap items-center gap-x-3 gap-y-1">
      {t.userId ? <Link className="font-semibold underline" href={`/players/${t.userId}`}>{name}</Link> : <strong>{name}</strong>}
      <Badge variant="secondary">{t.replyVia === 'game' ? 'Ответить в игре' : t.email}</Badge>
      <span className="text-sm text-muted-foreground">{[when(t.createdAt), t.language.toUpperCase(), t.phone].filter(Boolean).join(' · ')}</span>
    </div>
  )
}

function Ticket({ t }: { t: TicketRow }) {
  const [reply, setReply] = useState('')
  const [pending, start] = useTransition()
  const [error, setError] = useState<string | null>(null)
  const inGame = t.replyVia === 'game'

  const run = (action: () => Promise<SupportResult>) => {
    setError(null)
    start(async () => {
      try {
        const res = await action()
        if (!res.ok) setError(res.error)
      } catch {
        setError('Не получилось. Обнови страницу и попробуй ещё раз.')
      }
    })
  }

  return (
    <Card>
      <CardContent className="space-y-3 pt-5">
        <Who t={t} />
        <p className="whitespace-pre-wrap break-words">{t.message}</p>
        <Textarea aria-label="Ответ" placeholder="Ответ" value={reply} maxLength={2000} rows={3} onChange={(e) => setReply(e.target.value)} />
        <div className="flex flex-wrap gap-2">
          {inGame ? (
            <Button size="sm" disabled={pending || !reply.trim()} onClick={() => run(() => answerTicket(t.id, reply))}>Отправить в игру</Button>
          ) : (
            <>
              <Button size="sm" asChild><a href={mailto(t, reply)}>Открыть в почте</a></Button>
              <Button size="sm" variant="secondary" disabled={pending} onClick={() => run(() => answerTicket(t.id, reply))}>Я ответил</Button>
            </>
          )}
          <Button size="sm" variant="outline" disabled={pending} onClick={() => run(() => closeTicket(t.id))}>Закрыть без ответа</Button>
        </div>
        {error && <p role="alert" className="text-sm text-destructive">{error}</p>}
      </CardContent>
    </Card>
  )
}

export function SupportClient({ open, done }: { open: TicketRow[]; done: TicketRow[] }) {
  return (
    <>
      <Block title="Ждут ответа">
        <div className="space-y-3">
          {open.length === 0 && <p className="text-muted-foreground">Писем нет.</p>}
          {open.map((t) => <Ticket key={t.id} t={t} />)}
        </div>
      </Block>
      <Block title="Разобранные" note="Последние 50.">
        <div className="space-y-3">
          {done.length === 0 && <p className="text-muted-foreground">Пока пусто.</p>}
          {done.map((t) => (
            <Card key={t.id}>
              <CardContent className="space-y-2 pt-5">
                <Who t={t} />
                <p className="whitespace-pre-wrap break-words">{t.message}</p>
                <p className="whitespace-pre-wrap break-words text-muted-foreground">
                  {t.status === 'closed' ? 'Закрыто без ответа' : t.reply ?? 'Ответили по почте'}{t.resolvedAt && ` · ${when(t.resolvedAt)}`}
                </p>
              </CardContent>
            </Card>
          ))}
        </div>
      </Block>
    </>
  )
}
