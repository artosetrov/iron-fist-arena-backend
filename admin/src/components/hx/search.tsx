'use client'

import { useEffect, useMemo, useRef, useState } from 'react'
import { useRouter } from 'next/navigation'
import { Search } from 'lucide-react'
import { Dialog, DialogContent, DialogTitle } from '@/components/ui/dialog'
import { SECTIONS } from '@/lib/sections'
import { findAnything, type Found } from '@/actions/search'
import { Sprite } from './sprite'

const PAGES: Found[] = SECTIONS.flatMap((s) => s.tabs.map((t) => ({ title: t.label, note: s.label === t.label ? 'раздел' : s.label, icon: s.icon, href: t.href })))

export function SearchBox() {
  const router = useRouter()
  const [open, setOpen] = useState(false)
  const [query, setQuery] = useState('')
  const [remote, setRemote] = useState<{ q: string; items: Found[] }>({ q: '', items: [] })
  const [active, setActive] = useState(0)
  const list = useRef<HTMLUListElement>(null)

  useEffect(() => {
    const onKey = (e: KeyboardEvent) => {
      if ((e.metaKey || e.ctrlKey) && e.key.toLowerCase() === 'k') { e.preventDefault(); setOpen(true) }
    }
    window.addEventListener('keydown', onKey)
    return () => window.removeEventListener('keydown', onKey)
  }, [])

  const q = query.trim().toLowerCase()
  useEffect(() => {
    if (q.length < 2) return
    let stale = false
    const timer = setTimeout(() => {
      findAnything(q).then((items) => { if (!stale) setRemote({ q, items }) }).catch(() => { if (!stale) setRemote({ q, items: [] }) })
    }, 200)
    return () => { stale = true; clearTimeout(timer) }
  }, [q])

  const items = useMemo(() => {
    const pages = q ? PAGES.filter((p) => `${p.title} ${p.note}`.toLowerCase().includes(q)) : PAGES.filter((p) => p.note === 'раздел' || ['/players', '/balance', '/live', '/mail'].includes(p.href))
    return [...pages.slice(0, 6), ...(q.length >= 2 ? remote.items : [])].slice(0, 14)
  }, [q, remote])
  const waiting = q.length >= 2 && remote.q !== q
  const current = Math.min(active, Math.max(0, items.length - 1))

  function go(item?: Found) {
    if (!item) return
    setOpen(false)
    setQuery('')
    router.push(item.href)
  }

  function onKeyDown(e: React.KeyboardEvent) {
    if (e.key === 'Enter') { e.preventDefault(); go(items[current]) }
    if (e.key === 'ArrowDown' || e.key === 'ArrowUp') {
      e.preventDefault()
      const n = (current + (e.key === 'ArrowDown' ? 1 : -1) + items.length) % Math.max(1, items.length)
      setActive(n)
      list.current?.children[n]?.scrollIntoView({ block: 'nearest' })
    }
  }

  return (
    <>
      <button type="button" onClick={() => setOpen(true)} aria-label="Найти игрока, вещь или настройку" className="flex min-h-11 min-w-11 max-w-[520px] flex-1 items-center gap-2.5 rounded-md border border-edge bg-well px-3.5 text-left text-muted-foreground hover:border-[#8a7350]">
        <Search className="h-4 w-4 shrink-0" />
        <span className="hidden truncate sm:inline">Найти игрока, вещь или настройку</span>
        <span className="truncate sm:hidden">Найти</span>
        <kbd className="ml-auto hidden font-sans text-sm lg:inline">⌘K</kbd>
      </button>
      <Dialog open={open} onOpenChange={setOpen}>
        <DialogContent className="top-[12vh] max-w-xl translate-y-0 gap-3 p-4 sm:p-4" aria-describedby={undefined}>
          <DialogTitle className="sr-only">Поиск</DialogTitle>
          <input autoFocus value={query} onChange={(e) => { setQuery(e.target.value); setActive(0) }} onKeyDown={onKeyDown} placeholder="Имя, почта, вещь, «стамина»…" aria-label="Что найти" className="hx-input mr-10 w-[calc(100%-2.5rem)]" />
          <ul ref={list} className="max-h-[55vh] overflow-y-auto">
            {items.map((item, i) => (
              <li key={`${item.href}-${item.title}-${i}`}>
                <button type="button" onClick={() => go(item)} onMouseMove={() => setActive(i)} className={`flex w-full items-center gap-3 rounded-md px-2 py-2 text-left ${i === current ? 'bg-accent' : ''}`}>
                  <Sprite name={item.icon} size={30} />
                  <span className="min-w-0 flex-1 truncate">{item.title}</span>
                  <span className="shrink-0 text-sm text-muted-foreground">{item.note}</span>
                </button>
              </li>
            ))}
          </ul>
          {items.length === 0 && <p className="px-2 py-3 text-muted-foreground" role="status">{waiting ? 'Ищу…' : 'Ничего не нашлось. Попробуй короче.'}</p>}
        </DialogContent>
      </Dialog>
    </>
  )
}
