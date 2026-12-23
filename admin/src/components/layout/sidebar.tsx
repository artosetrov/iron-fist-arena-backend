'use client'

import { useState } from 'react'
import Link from 'next/link'
import { usePathname } from 'next/navigation'
import { Menu } from 'lucide-react'
import { cn } from '@/lib/utils'
import { SECTIONS, sectionFor, tabMatches } from '@/lib/sections'
import { Sheet, SheetContent, SheetTrigger } from '@/components/ui/sheet'
import { DialogTitle } from '@radix-ui/react-dialog'
import { Sprite } from '@/components/hx/sprite'

export type Badges = Record<string, { text: string; label: string }>

function Nav({ badges, onNavigate }: { badges: Badges; onNavigate?: () => void }) {
  const current = sectionFor(usePathname())
  return (
    <nav aria-label="Разделы" className="flex-1 overflow-y-auto px-3 pb-4">
      <ul className="space-y-0.5">
        {SECTIONS.map((s) => {
          const on = s === current
          const badge = badges[s.label]
          return (
            <li key={s.label}>
              <Link href={s.tabs[0].href} onClick={onNavigate} aria-current={on ? 'page' : undefined} className={cn('flex min-h-11 items-center gap-3 rounded-md px-2.5', on ? 'bg-accent text-accent-foreground' : 'hover:bg-muted')}>
                <Sprite name={s.icon} size={28} />
                <span className="flex-1">{s.label}</span>
                {badge && <span title={badge.label} className="hx-n min-w-[22px] rounded bg-[#7a2a20] px-1.5 py-px text-center text-sm text-[#ffe3dc]">{badge.text}<span className="sr-only"> {badge.label}</span></span>}
              </Link>
            </li>
          )
        })}
      </ul>
    </nav>
  )
}

function Brand() {
  return (
    <Link href="/" className="flex items-center gap-2.5 px-5 py-4">
      <Sprite name="crest-gem" size={38} />
      <span>
        <span className="hx-n block text-[1.375rem] font-semibold leading-tight">Hexbound</span>
        <span className="block text-[0.8125rem] text-muted-foreground">Зал управления</span>
      </span>
    </Link>
  )
}

export function Sidebar({ badges }: { badges: Badges }) {
  return (
    <aside className="fixed left-0 top-0 z-40 hidden h-screen w-60 flex-col border-r border-border bg-well lg:flex">
      <Brand />
      <Nav badges={badges} />
    </aside>
  )
}

export function MobileSidebar({ badges }: { badges: Badges }) {
  const [open, setOpen] = useState(false)
  return (
    <Sheet open={open} onOpenChange={setOpen}>
      <SheetTrigger aria-label="Открыть меню" className="grid h-11 w-11 shrink-0 place-items-center rounded-md border border-edge lg:hidden">
        <Menu className="h-5 w-5" />
      </SheetTrigger>
      <SheetContent className="flex flex-col bg-well" aria-describedby={undefined}>
        <DialogTitle className="sr-only">Меню</DialogTitle>
        <Brand />
        <Nav badges={badges} onNavigate={() => setOpen(false)} />
      </SheetContent>
    </Sheet>
  )
}

/** Second level: the pages of the current section. */
export function SectionTabs() {
  const pathname = usePathname()
  const section = sectionFor(pathname)
  if (!section || section.tabs.length < 2) return null
  return (
    <nav aria-label={section.label} className="-mx-4 overflow-x-auto px-4 md:mx-0 md:px-0">
      <ul className="flex gap-1 border-b border-border">
        {section.tabs.map((t) => {
          const on = tabMatches(t.href, pathname)
          return (
            <li key={t.href}>
              <Link href={t.href} aria-current={on ? 'page' : undefined} className={cn('block whitespace-nowrap border-b-2 px-3 py-2.5', on ? 'border-primary text-accent-foreground' : 'border-transparent text-muted-foreground hover:text-foreground')}>{t.label}</Link>
            </li>
          )
        })}
      </ul>
    </nav>
  )
}
