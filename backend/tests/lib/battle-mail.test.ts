/**
 * Both fighters get a letter after a fight between heroes. The one who has just
 * fought gets it read: a record, not news on the Letters badge.
 */
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it, vi } from 'vitest'

vi.mock('@prisma/client', () => ({ Prisma: { JsonNull: null }, PrismaClient: class {} }))
import { createBattleResultMail } from '@/lib/game/battle-mail'

type Mail = { data: { subject: string; recipients: { create: { characterId: string; isRead: boolean } } } }

async function send(readBy?: string) {
  const sent: Mail[] = []
  const prisma = {
    mailMessage: { create: (mail: Mail) => { sent.push(mail); return Promise.resolve(mail) } },
    $transaction: (all: Promise<unknown>[]) => Promise.all(all),
  }
  await createBattleResultMail(prisma as never, {
    winnerId: 'orc', loserId: 'dog', winnerName: 'Bloodtooth', loserName: 'Bully',
    winnerAvatar: null, loserAvatar: null, winnerClass: 'warrior', loserClass: 'rogue',
    fightType: 'arena', matchId: 'm1', totalTurns: 6,
    winnerRatingBefore: 1208, winnerRatingAfter: 1221, winnerGold: 642, winnerXp: 396,
    loserRatingBefore: 1147, loserRatingAfter: 1134, loserGold: 40, loserXp: 20,
    readBy,
  })
  return Object.fromEntries(sent.map(({ data }) => [data.recipients.create.characterId, { subject: data.subject, isRead: data.recipients.create.isRead }]))
}

describe('the letters of a fight', () => {
  it('reach both, and only the one who was away has news', async () => {
    expect(await send('orc')).toEqual({
      orc: { subject: 'Victory vs Bully', isRead: true },
      dog: { subject: 'Defeat vs Bloodtooth', isRead: false },
    })
  })

  it('are news to both when neither is named', async () => {
    const letters = await send()
    expect(letters.orc.isRead).toBe(false)
    expect(letters.dog.isRead).toBe(false)
  })

  it('are written by the dice table for the arena too, not only for challenges', () => {
    const route = readFileSync(join(__dirname, '../../src/app/api/pvp/match/complete/route.ts'), 'utf8')
    expect(route).toMatch(/isPvp && !isDeedMatch && defender\s+\? afterCommit\('battle mail'/)
    expect(route).toContain('readBy: isChallengeMatch ? undefined : attacker.id')
  })
})
