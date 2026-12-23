'use server'

import { Prisma } from '@prisma/client'
import { prisma } from '@/lib/prisma'
import { getAdminUser, canModifyConfig } from '@/lib/auth'
import {
  sanitizeQuestDefinitionInput,
  type QuestDefinitionInput,
} from '@/lib/quest-definitions'

export async function getQuestDefinitions() {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  return prisma.questDefinition.findMany({
    orderBy: [{ questType: 'asc' }],
  })
}

export async function createQuestDefinition(data: QuestDefinitionInput) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  if (!canModifyConfig(admin.role)) throw new Error('Insufficient permissions — admin or developer role required')

  const payload = sanitizeQuestDefinitionInput(data)
  const existing = await prisma.questDefinition.findUnique({
    where: { questType: payload.questType },
    select: { id: true },
  })

  if (existing) {
    throw new Error('Quest type already exists')
  }

  const def = await prisma.questDefinition.create({
    data: payload,
  })

  await prisma.adminLog.create({
    data: {
      adminId: admin.id,
      action: 'create_quest_definition',
      target: def.questType,
      details: payload as Prisma.InputJsonValue,
    },
  })

  return def
}

export async function updateQuestDefinition(
  id: string,
  data: QuestDefinitionInput
) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  if (!canModifyConfig(admin.role)) throw new Error('Insufficient permissions — admin or developer role required')

  const existing = await prisma.questDefinition.findUnique({
    where: { id },
  })

  if (!existing) {
    throw new Error('Quest definition not found')
  }

  const payload = sanitizeQuestDefinitionInput(data, existing)

  const def = await prisma.questDefinition.update({
    where: { id },
    data: {
      title: payload.title,
      description: payload.description,
      icon: payload.icon,
      minTarget: payload.minTarget,
      maxTarget: payload.maxTarget,
      rewardGold: payload.rewardGold,
      rewardXp: payload.rewardXp,
      rewardGems: payload.rewardGems,
      active: payload.active,
    },
  })

  await prisma.adminLog.create({
    data: {
      adminId: admin.id,
      action: 'update_quest_definition',
      target: def.questType,
      details: {
        id,
        ...payload,
      } as Prisma.InputJsonValue,
    },
  })

  return def
}

export async function deleteQuestDefinition(id: string) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  if (!canModifyConfig(admin.role)) throw new Error('Insufficient permissions — admin or developer role required')

  const def = await prisma.questDefinition.delete({ where: { id } })

  await prisma.adminLog.create({
    data: {
      adminId: admin.id,
      action: 'delete_quest_definition',
      target: def.questType,
    },
  })

  return { success: true }
}
