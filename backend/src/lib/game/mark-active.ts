import { afterResponse } from '@/lib/after-response'
import { prisma } from '@/lib/prisma'

/** Often enough for `ONLINE_MS`, and a hero in a hurry does not write on every tap. */
const STAMP_EVERY_MS = 2 * 60_000

/** The player is here: stamps his hero's `lastActiveAt` once the answer has gone out. */
export function markActive(characterId: string): void {
  afterResponse('last active', () => {
    const now = Date.now()
    return prisma.character.updateMany({
      where: { id: characterId, OR: [{ lastActiveAt: null }, { lastActiveAt: { lt: new Date(now - STAMP_EVERY_MS) } }] },
      data: { lastActiveAt: new Date(now) },
    })
  })
}
