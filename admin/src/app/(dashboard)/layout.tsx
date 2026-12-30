import { redirect } from 'next/navigation'
import { getAdminUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getKillSwitches } from '@/actions/kill-switch'
import { Sidebar, SectionTabs, type Badges } from '@/components/layout/sidebar'
import { Header } from '@/components/layout/header'

export default async function DashboardLayout({ children }: { children: React.ReactNode }) {
  const admin = await getAdminUser()
  if (!admin) redirect('/login')

  const [reports, letters, switches] = await Promise.all([
    prisma.userReport.count({ where: { status: 'open' } }),
    prisma.supportTicket.count({ where: { status: 'open' } }),
    getKillSwitches(),
  ])
  const badges: Badges = reports + letters > 0 ? { Игроки: { text: String(reports + letters), label: `ждут ответа: писем ${letters}, жалоб ${reports}` } } : {}

  return (
    <div className="min-h-screen text-[0.9375rem] leading-normal">
      <a href="#main-content" className="skip-to-content">К содержанию</a>
      <Sidebar badges={badges} />
      <div className="min-w-0 lg:pl-60">
        <Header name={admin.username || admin.email || 'Админ'} role={admin.role} badges={badges} closed={switches.filter((s) => !s.open && !s.quiet).map((s) => s.title)} />
        <main id="main-content" className="flex flex-col gap-6 px-4 pb-24 pt-1 md:px-7" tabIndex={-1}>
          <SectionTabs />
          {children}
        </main>
      </div>
    </div>
  )
}
