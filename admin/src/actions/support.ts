'use server'

import { revalidatePath } from 'next/cache'
import { prisma } from '@/lib/prisma'
import { getAdminUser } from '@/lib/auth'

export type SupportResult = { ok: true } | { ok: false; error: string }

const TAKEN = 'На это письмо уже ответили.'

/**
 * Answers a letter to support. "In the game" sends the answer to the hero's
 * Messages at once. By email the panel sends nothing: the answer goes out of
 * the admin's own mailbox, here it is only noted down.
 */
export async function answerTicket(id: string, answer: string): Promise<SupportResult> {
  const admin = await getAdminUser()
  if (!admin) return { ok: false, error: 'Сессия закончилась, войди заново.' }
  const reply = String(answer ?? '').trim().slice(0, 2000)
  const ticket = await prisma.supportTicket.findUnique({ where: { id: String(id) } })
  if (!ticket) return { ok: false, error: 'Письмо не найдено.' }
  const inGame = ticket.replyVia === 'game'
  if (inGame && !reply) return { ok: false, error: 'Напиши ответ.' }

  const hero = inGame && ticket.characterId
    ? await prisma.character.findUnique({ where: { id: ticket.characterId }, select: { id: true } })
    : null
  if (inGame && !hero) return { ok: false, error: 'Этого героя больше нет, ответ отправить некуда.' }

  const done = await prisma.$transaction(async (tx) => {
    // Two tabs, one letter: only the first answer goes out.
    const { count } = await tx.supportTicket.updateMany({
      where: { id: ticket.id, status: 'open' },
      data: { status: 'answered', reply: reply || null, resolvedBy: admin.id, resolvedAt: new Date() },
    })
    if (count === 0) return false
    if (hero) {
      const letter = await tx.mailMessage.create({
        data: {
          subject: ticket.language === 'ru' ? 'Ответ поддержки' : 'Answer from support',
          body: reply, senderType: 'admin', senderName: 'Skargath Support', targetType: 'character', createdBy: admin.id,
        },
      })
      await tx.mailRecipient.create({ data: { messageId: letter.id, characterId: hero.id } })
    }
    await tx.adminLog.create({
      data: { adminId: admin.id, action: 'support_answer', target: `support/${ticket.id}`, details: { via: ticket.replyVia } },
    })
    return true
  })
  if (!done) return { ok: false, error: TAKEN }
  revalidatePath('/', 'layout')
  return { ok: true }
}

/** Spam, or nothing to answer. The player is not told. */
export async function closeTicket(id: string): Promise<SupportResult> {
  const admin = await getAdminUser()
  if (!admin) return { ok: false, error: 'Сессия закончилась, войди заново.' }
  const done = await prisma.$transaction(async (tx) => {
    const { count } = await tx.supportTicket.updateMany({
      where: { id: String(id), status: 'open' },
      data: { status: 'closed', resolvedBy: admin.id, resolvedAt: new Date() },
    })
    if (count === 0) return false
    await tx.adminLog.create({ data: { adminId: admin.id, action: 'support_close', target: `support/${id}`, details: {} } })
    return true
  })
  if (!done) return { ok: false, error: TAKEN }
  revalidatePath('/', 'layout')
  return { ok: true }
}
