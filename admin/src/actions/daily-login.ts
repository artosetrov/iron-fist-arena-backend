'use server'

import { revalidatePath } from 'next/cache'
import { prisma } from '@/lib/prisma'
import { getAdminUser } from '@/lib/auth'
import { callBackendAdminJson } from '@/lib/backend-admin'
import { GAME_DEFAULTS } from '@/lib/balance-schema'
import { DAILY_POTIONS, dailyReward, type DailyReward } from '@/lib/daily-login'

export async function getDailyRewards(): Promise<DailyReward[]> {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  const row = await prisma.gameConfig.findUnique({ where: { key: 'daily_login_rewards' } })
  return (Array.isArray(row?.value) && row.value.length === 7 ? row.value : GAME_DEFAULTS.daily_login_rewards) as unknown as DailyReward[]
}

export async function saveDailyRewards(days: { type: DailyReward['type']; amount: number; itemId?: string }[]): Promise<{ ok: true } | { ok: false; error: string }> {
  const admin = await getAdminUser()
  if (!admin) return { ok: false, error: 'Сессия закончилась, войди заново.' }
  if (admin.role !== 'admin') return { ok: false, error: 'Менять награды может только роль admin.' }
  if (!Array.isArray(days) || days.length !== 7) return { ok: false, error: 'В неделе должно быть семь наград.' }
  const limit = { gold: 100_000, gems: 1_000, consumable: 20 }
  for (const [i, d] of days.entries()) {
    if (!(d.type in limit) || !Number.isInteger(d.amount) || d.amount < 1 || d.amount > limit[d.type]) return { ok: false, error: `День ${i + 1}: можно от 1 до ${limit[d.type] ?? 1}.` }
    if (d.type === 'consumable' && !DAILY_POTIONS[d.itemId ?? '']) return { ok: false, error: `День ${i + 1}: выбери зелье.` }
  }
  try {
    await callBackendAdminJson('/api/admin/config', { method: 'PUT', body: JSON.stringify({ key: 'daily_login_rewards', value: days.map((d) => dailyReward(d.type, d.amount, d.itemId)), category: 'daily_login' }) })
  } catch (error) {
    return { ok: false, error: `Сервер игры не принял награды: ${error instanceof Error ? error.message : 'ошибка'}` }
  }
  revalidatePath('/daily-login')
  return { ok: true }
}
