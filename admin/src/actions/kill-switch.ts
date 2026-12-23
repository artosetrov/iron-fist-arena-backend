'use server'

import { revalidatePath } from 'next/cache'
import { prisma } from '@/lib/prisma'
import { getAdminUser, canModifyConfig } from '@/lib/auth'
import { callBackendAdminJson } from '@/lib/backend-admin'
import { KILL_SWITCHES } from '@/lib/kill-switches'

export async function getKillSwitches() {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  const rows = await prisma.featureFlag.findMany({ where: { key: { in: KILL_SWITCHES.map((s) => s.key) } } })
  return KILL_SWITCHES.map((s) => {
    const row = rows.find((r) => r.key === s.key)
    // Same rule as the server's isKillSwitchOn: only an ACTIVE flag that says false closes anything.
    const closed = !!row && row.isActive && (row.value === false || row.value === 'false')
    return { ...s, open: !closed }
  })
}

/**
 * Turning the old flag "off" set is_active = false, and the server reads an
 * inactive kill switch as OPEN: the button did the opposite of its label. A
 * switch here is always an active boolean flag for everyone.
 */
export async function setKillSwitch(key: string, open: boolean, reason: string): Promise<{ ok: true } | { ok: false; error: string }> {
  const admin = await getAdminUser()
  if (!admin) return { ok: false, error: 'Сессия закончилась, войди заново.' }
  if (!canModifyConfig(admin.role)) return { ok: false, error: 'Рубильники доступны ролям admin и developer.' }
  const def = KILL_SWITCHES.find((s) => s.key === key)
  if (!def || typeof open !== 'boolean') return { ok: false, error: 'Такого рубильника в игре нет.' }
  const why = String(reason ?? '').trim().slice(0, 500)
  if (!open && !why) return { ok: false, error: 'Напиши, почему закрываем.' }

  const state = { flagType: 'boolean', value: open, isActive: true, environment: 'all' }
  await prisma.$transaction([
    prisma.featureFlag.upsert({
      where: { key },
      update: { ...state, targeting: {} },
      create: { key, title: def.title, description: def.closes, createdBy: admin.id, ...state },
    }),
    prisma.adminLog.create({ data: { adminId: admin.id, action: 'kill_switch', target: def.title, details: { key, open, reason: why } } }),
  ])
  // Clears the cache of one server instance; the others catch up within five minutes.
  await callBackendAdminJson('/api/flags', { method: 'POST' }).catch(() => undefined)
  revalidatePath('/', 'layout')
  return { ok: true }
}
