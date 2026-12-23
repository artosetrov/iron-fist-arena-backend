'use client'

import Link from 'next/link'
import { useRouter } from 'next/navigation'
import { LogOut } from 'lucide-react'
import { SearchBox } from '@/components/hx/search'
import { MobileSidebar, type Badges } from './sidebar'

const ROLES: Record<string, string> = { admin: 'админ', developer: 'разработчик', moderator: 'модератор' }

export function Header({ name, role, badges, closed }: { name: string; role: string; badges: Badges; closed: string[] }) {
  const router = useRouter()

  async function handleLogout() {
    await fetch('/api/auth/logout', { method: 'POST' })
    router.push('/login')
    router.refresh()
  }

  return (
    <header className="sticky top-0 z-30 flex items-center gap-2.5 bg-background px-4 py-3 md:px-7">
      <MobileSidebar badges={badges} />
      <SearchBox />
      <div className="ml-auto flex items-center gap-2.5">
        <Link href="/live#switches" className="hx-btn hidden sm:inline-flex">
          {closed.length === 0 ? <span className="text-success">Всё открыто</span> : <span className="text-danger">Закрыто: {closed.join(', ').toLowerCase()}</span>}
        </Link>
        <span className="hidden max-w-[180px] text-right text-sm leading-tight xl:block">
          <span className="block truncate">{name}</span>
          <span className="text-muted-foreground">{ROLES[role] ?? role}</span>
        </span>
        <button type="button" onClick={handleLogout} aria-label="Выйти" title="Выйти" className="grid h-11 w-11 shrink-0 place-items-center rounded-md border border-edge hover:border-[#8a7350]">
          <LogOut className="h-4 w-4" />
        </button>
      </div>
    </header>
  )
}
