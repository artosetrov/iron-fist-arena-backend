'use server'

import { prisma } from '@/lib/prisma'
import { getAdminUser } from '@/lib/auth'
import { BALANCE_GROUPS, BALANCE_PARAMS } from '@/lib/balance-schema'
import { CLASS_RU, ORIGIN_RU, RARITY_RU } from '@/lib/ru'

export interface Found { title: string; note: string; icon: string; href: string }

export async function findAnything(raw: string): Promise<Found[]> {
  const admin = await getAdminUser()
  if (!admin) return []
  const q = String(raw).trim().slice(0, 80)
  if (q.length < 2) return []
  const like = { contains: q, mode: 'insensitive' as const }
  const low = q.toLowerCase()

  const [heroes, users, items] = await Promise.all([
    prisma.character.findMany({
      where: { characterName: like, user: { OR: [{ authProvider: null }, { authProvider: { not: 'bot' } }] } },
      take: 5, orderBy: { level: 'desc' }, select: { characterName: true, userId: true, class: true, origin: true, level: true },
    }),
    prisma.user.findMany({ where: { OR: [{ username: like }, { email: like }], NOT: { authProvider: 'bot' } }, take: 4, select: { id: true, username: true, email: true } }),
    prisma.item.findMany({ where: { itemName: like }, take: 5, orderBy: { itemLevel: 'asc' }, select: { id: true, itemName: true, rarity: true, itemLevel: true } }),
  ])
  const params = BALANCE_PARAMS.filter((p) => `${p.title} ${p.hint} ${BALANCE_GROUPS.find((g) => g.id === p.group)?.title} ${p.key}`.toLowerCase().includes(low)).slice(0, 6)

  return [
    ...heroes.map((h) => ({ title: h.characterName, note: `${CLASS_RU[h.class]?.name}, ${ORIGIN_RU[h.origin]}, ${h.level} ур.`, icon: CLASS_RU[h.class]?.icon ?? 'icon-guild', href: `/players?id=${h.userId}` })),
    ...users.map((u) => ({ title: u.username || u.email || 'Без имени', note: 'аккаунт', icon: 'icon-guild', href: `/players?id=${u.id}` })),
    ...params.map((p) => { const g = BALANCE_GROUPS.find((x) => x.id === p.group)!; return { title: p.title, note: g.title, icon: g.icon, href: `/balance?group=${g.id}` } }),
    ...items.map((i) => ({ title: i.itemName, note: `${RARITY_RU[i.rarity]?.name ?? i.rarity}, ${i.itemLevel} ур.`, icon: 'icon-chest', href: `/items/${i.id}/edit` })),
  ]
}
