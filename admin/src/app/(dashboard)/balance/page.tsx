import { getBalanceState } from '@/actions/balance'
import { BALANCE_GROUPS } from '@/lib/balance-schema'
import { BalanceClient } from './balance-client'

export const metadata = { title: 'Баланс' }

export default async function BalancePage({ searchParams }: { searchParams: Promise<{ group?: string }> }) {
  const [{ group }, state] = await Promise.all([searchParams, getBalanceState()])
  return <BalanceClient key={JSON.stringify(state.values)} {...state} initialGroup={BALANCE_GROUPS.find((g) => g.id === group)?.id ?? 'stamina'} />
}
