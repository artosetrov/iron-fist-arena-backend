import { requireAdmin } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { PageHead } from '@/components/hx/page'
import { SupportClient, type TicketRow } from './support-client'

export const dynamic = 'force-dynamic'

async function loadTickets(): Promise<{ open: TicketRow[]; done: TicketRow[]; openCount: number }> {
  const [open, done, openCount] = await Promise.all([
    prisma.supportTicket.findMany({ where: { status: 'open' }, orderBy: { createdAt: 'asc' }, take: 200 }),
    prisma.supportTicket.findMany({ where: { status: { not: 'open' } }, orderBy: { resolvedAt: 'desc' }, take: 50 }),
    prisma.supportTicket.count({ where: { status: 'open' } }),
  ])
  const heroIds = [...open, ...done].map((t) => t.characterId).filter((id): id is string => !!id)
  const heroes = await prisma.character.findMany({ where: { id: { in: heroIds } }, select: { id: true, characterName: true, level: true } })
  const heroOf = new Map(heroes.map((h) => [h.id, h]))
  const toRow = (t: (typeof open)[number]): TicketRow => {
    const hero = t.characterId ? heroOf.get(t.characterId) : undefined
    return {
      id: t.id, message: t.message, replyVia: t.replyVia, email: t.email, language: t.language, status: t.status, reply: t.reply,
      phone: [t.appVersion && `Skargath ${t.appVersion}`, t.device].filter(Boolean).join(' · '),
      createdAt: t.createdAt.toISOString(), resolvedAt: t.resolvedAt?.toISOString() ?? null,
      userId: t.userId, hero: hero ? { name: hero.characterName, level: hero.level } : null,
    }
  }
  return { open: open.map(toRow), done: done.map(toRow), openCount }
}

export default async function SupportPage() {
  await requireAdmin()
  const data = await loadTickets()
  return (
    <>
      <PageHead title="Поддержка" note={`Письма из игры. Ждут ответа: ${data.openCount}. Ответ «в игре» сразу уходит герою в Messages, на почту отвечаешь из своего ящика.`} />
      <SupportClient open={data.open} done={data.done} />
    </>
  )
}
