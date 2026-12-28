'use server'

import { revalidatePath } from 'next/cache'
import { prisma } from '@/lib/prisma'
import { getAdminUser, canModifyConfig } from '@/lib/auth'
import { auditLog } from '@/lib/audit-log'

// ---------------------------------------------------------------------------
// Validation constants
// ---------------------------------------------------------------------------

/** UUID v4 format check (loose). */
const UUID_RE = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i

function validateUUID(value: string, label: string): void {
  if (!value || typeof value !== 'string' || !UUID_RE.test(value)) {
    throw new Error(`${label} must be a valid UUID`)
  }
}

export async function getPlayerDetails(userId: string) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  return prisma.user.findUnique({
    where: { id: userId },
    select: {
      id: true, email: true, username: true, authProvider: true, gold: true, gems: true, role: true,
      isBanned: true, banReason: true, createdAt: true, premiumUntil: true,
      characters: {
        orderBy: [{ level: 'desc' }, { lastPlayed: 'desc' }],
        select: {
          id: true, characterName: true, class: true, origin: true, level: true, prestigeLevel: true, currentXp: true,
          pvpRating: true, pvpWins: true, pvpLosses: true, gearScore: true, heroHall: true,
          str: true, agi: true, vit: true, end: true, int: true, wis: true, luk: true, cha: true,
          currentStamina: true, maxStamina: true, maxHp: true, armor: true, magicResist: true,
          _count: { select: { equipment: true } },
          equipment: {
            where: { isEquipped: true },
            select: { id: true, upgradeLevel: true, durability: true, maxDurability: true, item: { select: { itemName: true, rarity: true, itemLevel: true, imageKey: true, catalogId: true } } },
          },
        },
      },
    },
  })
}

const GRANT_LIMIT = { gold: 10_000, gems: 500 }

/**
 * A reward goes out as a letter, so the player sees where it came from and
 * claims it in the game. The letter, its recipient and the journal entry are
 * one transaction: no reward without a trace.
 */
export async function sendReward(input: { characterId: string; gold: number; gems: number; reason: string; note: string }): Promise<{ ok: true } | { ok: false; error: string }> {
  const admin = await getAdminUser()
  if (!admin) return { ok: false, error: 'Сессия закончилась, войди заново.' }
  if (!canModifyConfig(admin.role)) return { ok: false, error: 'Награды выдают роли admin и developer.' }
  const { characterId, gold, gems } = input
  if (![gold, gems].every((n) => Number.isInteger(n) && n >= 0)) return { ok: false, error: 'Нужны целые числа без минуса.' }
  if (gold === 0 && gems === 0) return { ok: false, error: 'Укажи золото или гемы.' }
  if (gold > GRANT_LIMIT.gold || gems > GRANT_LIMIT.gems) return { ok: false, error: 'За раз можно до 10 000 золота и 500 гемов.' }
  const reason = String(input.reason ?? '').trim().slice(0, 500)
  if (!reason) return { ok: false, error: 'Напиши, за что награда. Это останется в журнале.' }
  if (!UUID_RE.test(String(characterId))) return { ok: false, error: 'Герой не найден.' }
  const hero = await prisma.character.findUnique({ where: { id: characterId }, select: { id: true, userId: true, characterName: true } })
  if (!hero) return { ok: false, error: 'Герой не найден.' }

  const attachments = [...(gold ? [{ type: 'gold', amount: gold }] : []), ...(gems ? [{ type: 'gems', amount: gems }] : [])]
  const note = String(input.note ?? '').trim().slice(0, 500) || 'A gift from the Hexbound team. Thank you for playing!'
  await prisma.$transaction(async (tx) => {
    const letter = await tx.mailMessage.create({
      data: { subject: 'A gift for you', body: note, senderType: 'admin', senderName: 'Game Master', attachments, targetType: 'character', createdBy: admin.id },
    })
    await tx.mailRecipient.create({ data: { messageId: letter.id, characterId: hero.id } })
    await tx.adminLog.create({
      data: { adminId: admin.id, action: 'grant_reward', target: hero.characterName, details: { userId: hero.userId, characterId: hero.id, gold, gems, reason, mailId: letter.id } },
    })
  })
  revalidatePath('/players')
  return { ok: true }
}

/** Our own and test accounts stay out of every figure. In the game one thing changes: their sandbox purchases are always credited. */
export async function markOwnAccount(userId: string, own: boolean): Promise<{ ok: true } | { ok: false; error: string }> {
  const admin = await getAdminUser()
  if (!admin) return { ok: false, error: 'Сессия закончилась, войди заново.' }
  if (!canModifyConfig(admin.role)) return { ok: false, error: 'Отмечать аккаунты могут роли admin и developer.' }
  if (typeof own !== 'boolean' || !UUID_RE.test(String(userId))) return { ok: false, error: 'Аккаунт не найден.' }
  const user = await prisma.user.findUnique({ where: { id: userId }, select: { username: true, email: true, authProvider: true, characters: { orderBy: { level: 'desc' }, take: 1, select: { characterName: true } } } })
  if (!user || user.authProvider === 'bot') return { ok: false, error: 'Аккаунт не найден.' }
  // The journal entry IS the mark (lib/stats.ts reads the newest one), so it must not fail silently.
  await prisma.adminLog.create({
    data: { adminId: admin.id, action: 'mark_own', target: userId, details: { own, userId, name: user.characters[0]?.characterName ?? user.username ?? user.email ?? 'Без имени' } },
  })
  revalidatePath('/', 'layout')
  return { ok: true }
}

export async function banPlayer(userId: string, reason: string) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  validateUUID(userId, 'userId')
  if (!reason || typeof reason !== 'string' || reason.trim().length === 0) {
    throw new Error('Ban reason is required')
  }
  await prisma.user.update({
    where: { id: userId },
    data: { isBanned: true, banReason: reason.trim() },
  })
  await auditLog(admin, 'ban_player', `user/${userId}`, { reason: reason.trim() })
  revalidatePath('/players')
  return { success: true }
}

export async function unbanPlayer(userId: string) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  validateUUID(userId, 'userId')
  await prisma.user.update({
    where: { id: userId },
    data: { isBanned: false, banReason: null },
  })
  await auditLog(admin, 'unban_player', `user/${userId}`)
  revalidatePath('/players')
  return { success: true }
}

export async function grantItem(characterId: string, itemId: string) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  if (!canModifyConfig(admin.role)) throw new Error('Insufficient permissions — admin or developer role required')
  validateUUID(characterId, 'characterId')
  validateUUID(itemId, 'itemId')

  // Verify the item actually exists before granting.
  const item = await prisma.item.findUnique({ where: { id: itemId }, select: { id: true, itemName: true } })
  if (!item) throw new Error('Item not found')

  await prisma.equipmentInventory.create({
    data: {
      characterId,
      itemId,
    },
  })
  await auditLog(admin, 'grant_item', `character/${characterId}`, { itemId, itemName: item.itemName })
  revalidatePath('/players')
  return { success: true }
}

export async function resetInventory(characterId: string) {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')
  if (!canModifyConfig(admin.role)) throw new Error('Insufficient permissions — admin or developer role required')
  validateUUID(characterId, 'characterId')
  const { count } = await prisma.equipmentInventory.deleteMany({
    where: { characterId },
  })
  await auditLog(admin, 'reset_inventory', `character/${characterId}`, { deletedCount: count })
  revalidatePath('/players')
  return { success: true }
}
