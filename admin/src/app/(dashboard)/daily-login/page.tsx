import { getDailyRewards } from '@/actions/daily-login'
import { requireAdmin } from '@/lib/auth'
import { DailyLoginClient } from './daily-login-client'

export const metadata = { title: 'Награды за вход' }

export default async function DailyLoginPage() {
  const admin = await requireAdmin()
  const rewards = await getDailyRewards()
  return <DailyLoginClient key={JSON.stringify(rewards)} rewards={rewards} canEdit={admin.role === 'admin'} />
}
