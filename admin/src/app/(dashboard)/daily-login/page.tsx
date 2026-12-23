import { getDailyRewards } from '@/actions/daily-login'
import { getAdminUser } from '@/lib/auth'
import { DailyLoginClient } from './daily-login-client'

export const metadata = { title: 'Награды за вход' }

export default async function DailyLoginPage() {
  const [rewards, admin] = await Promise.all([getDailyRewards(), getAdminUser()])
  return <DailyLoginClient key={JSON.stringify(rewards)} rewards={rewards} canEdit={admin?.role === 'admin'} />
}
