'use server'

import { Prisma } from '@prisma/client'
import { prisma } from '@/lib/prisma'
import { getAdminUser, canModifyConfig } from '@/lib/auth'
import {
  sanitizeAchievementDefinitionInput,
  type AchievementDefinitionInput,
} from '@/lib/achievement-definitions'

export async function getAchievementDefinitions() {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  return prisma.achievementDefinition.findMany({
    orderBy: [{ category: 'asc' }, { sortOrder: 'asc' }, { key: 'asc' }],
  })
}

export async function createAchievementDefinition(
  data: AchievementDefinitionInput
) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  if (!canModifyConfig(admin.role)) throw new Error('Insufficient permissions — admin or developer role required')

  const payload = sanitizeAchievementDefinitionInput(data)
  const existing = await prisma.achievementDefinition.findUnique({
    where: { key: payload.key },
    select: { id: true },
  })

  if (existing) {
    throw new Error('Achievement key already exists')
  }

  const def = await prisma.achievementDefinition.create({
    data: payload,
  })

  await prisma.adminLog.create({
    data: {
      adminId: admin.id,
      action: 'create_achievement_definition',
      target: def.key,
      details: payload as Prisma.InputJsonValue,
    },
  })

  return def
}

export async function updateAchievementDefinition(
  id: string,
  data: AchievementDefinitionInput
) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  if (!canModifyConfig(admin.role)) throw new Error('Insufficient permissions — admin or developer role required')

  const existing = await prisma.achievementDefinition.findUnique({
    where: { id },
  })

  if (!existing) {
    throw new Error('Achievement definition not found')
  }

  const payload = sanitizeAchievementDefinitionInput(data, existing)
  const def = await prisma.achievementDefinition.update({
    where: { id },
    data: {
      title: payload.title,
      description: payload.description,
      category: payload.category,
      target: payload.target,
      rewardType: payload.rewardType,
      rewardAmount: payload.rewardAmount,
      rewardId: payload.rewardId,
      icon: payload.icon,
      active: payload.active,
      sortOrder: payload.sortOrder,
    },
  })

  await prisma.adminLog.create({
    data: {
      adminId: admin.id,
      action: 'update_achievement_definition',
      target: def.key,
      details: {
        id,
        ...payload,
      } as Prisma.InputJsonValue,
    },
  })

  return def
}

export async function deleteAchievementDefinition(id: string) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  if (!canModifyConfig(admin.role)) throw new Error('Insufficient permissions — admin or developer role required')

  const def = await prisma.achievementDefinition.delete({ where: { id } })

  await prisma.adminLog.create({
    data: {
      adminId: admin.id,
      action: 'delete_achievement_definition',
      target: def.key,
    },
  })

  return { success: true }
}
