'use server'

import { prisma } from '@/lib/prisma'
import { getAdminUser } from '@/lib/auth'
import { callBackendAdminJson } from '@/lib/backend-admin'

export async function getAllConfigs() {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  return prisma.gameConfig.findMany({
    orderBy: [{ category: 'asc' }, { key: 'asc' }],
  })
}

export async function getConfig(key: string) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  const config = await prisma.gameConfig.findUnique({ where: { key } })
  return config?.value ?? null
}

export async function updateConfig(key: string, value: unknown) {
  const response = await callBackendAdminJson<{ config: unknown }>('/api/admin/config', {
    method: 'PUT',
    body: JSON.stringify({ key, value }),
  })

  return response.config
}

export async function updateConfigsBatch(
  updates: { key: string; value: unknown; category?: string; description?: string | null }[],
) {
  const response = await callBackendAdminJson<{
    configs: unknown[]
    created: number
    skipped: number
    total: number
  }>('/api/admin/config', {
    method: 'POST',
    body: JSON.stringify({ updates }),
  })

  return response
}

export async function deleteConfig(key: string) {
  await callBackendAdminJson<{ success: true }>(
    `/api/admin/config?key=${encodeURIComponent(key)}`,
    { method: 'DELETE' },
  )
  return { success: true }
}
