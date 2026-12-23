'use client'

import { useState, useTransition } from 'react'
import { useRouter } from 'next/navigation'
import { setKillSwitch } from '@/actions/kill-switch'
import { useToast } from '@/components/ui/toast'
import { Dialog, DialogContent, DialogDescription, DialogTitle } from '@/components/ui/dialog'
import { Sprite } from '@/components/hx/sprite'

interface Item { key: string; title: string; building: string; closes: string; open: boolean }

export function Switches({ items, canEdit }: { items: Item[]; canEdit: boolean }) {
  const router = useRouter()
  const { toast } = useToast()
  const [asking, setAsking] = useState<Item | null>(null)
  const [reason, setReason] = useState('')
  const [error, setError] = useState('')
  const [pending, start] = useTransition()

  const flip = (item: Item, open: boolean, why: string) => start(async () => {
    const res = await setKillSwitch(item.key, open, why)
    if (!res.ok) { if (asking) setError(res.error); else toast(res.error, 'error'); return }
    setAsking(null)
    toast(`${item.title}: ${open ? 'снова работает' : 'закрыто'}. Сработает у всех за пять минут.`, 'success')
    router.refresh()
  })

  return (
    <>
      <ul className="grid gap-3.5 md:grid-cols-2">
        {items.map((s) => (
          <li key={s.key} className={`flex items-center gap-4 rounded-lg border bg-card px-4 py-3 ${s.open ? 'border-border' : 'border-destructive'}`}>
            <Sprite sheet="building" name={s.building} size={72} />
            <div className="min-w-0 flex-1"><div className="hx-n text-xl">{s.title}</div><div className={s.open ? 'text-success' : 'text-danger'}>{s.open ? 'Работает' : 'Закрыто для всех'}</div></div>
            {canEdit && (s.open
              ? <button type="button" className="hx-btn text-danger" onClick={() => { setAsking(s); setReason(''); setError('') }}>Закрыть</button>
              : <button type="button" className="hx-btn hx-btn-gold" disabled={pending} onClick={() => flip(s, true, '')}>Открыть</button>)}
          </li>
        ))}
      </ul>
      <Dialog open={!!asking} onOpenChange={(v) => { if (!v) setAsking(null) }}>
        <DialogContent>
          <DialogTitle className="hx-h2">Закрыть: {asking?.title.toLowerCase()}?</DialogTitle>
          <DialogDescription>{asking?.closes}</DialogDescription>
          <label>Почему<input value={reason} onChange={(e) => { setReason(e.target.value); setError('') }} className="hx-input mt-1" /></label>
          {error && <p role="alert" className="text-danger">{error}</p>}
          <button type="button" className="hx-btn hx-btn-red" disabled={pending} onClick={() => asking && flip(asking, false, reason)}>{pending ? 'Закрываю…' : 'Закрыть для всех'}</button>
        </DialogContent>
      </Dialog>
    </>
  )
}
