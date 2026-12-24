import { describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/game/live-config', () => ({
  getEloConfig: vi.fn(async () => ({ CALIBRATION_GAMES: 10, K_CALIBRATION: 48, K_DEFAULT: 32, MIN_RATING: 0 })),
}))

import { befriendFromLink, evenSides, friendlyDuelsToday } from '@/lib/game/friendly-duel'
import { forfeitMatchNow } from '@/lib/game/pvp-forfeit'
import { pvpMatchKind } from '@/lib/game/pvp-match-kind'

function friends(rows: Array<{ id: string; status: string }>, counts = 0) {
  const friendship = {
    findMany: vi.fn(async () => rows),
    count: vi.fn(async () => counts),
    update: vi.fn(async () => ({})),
    upsert: vi.fn(async () => ({})),
  }
  return { db: { friendship } as never, friendship }
}

describe('friendly duel', () => {
  it('is its own match kind', () => {
    expect(pvpMatchKind('friendly', false)).toBe('friendly')
  })

  it("puts both sides on the opener's numbers", () => {
    expect(evenSides({ maxHp: 136, agi: 12 }, 21)).toEqual({ maxHp: 136, hit: 21, agi: 12 })
    expect(evenSides({ maxHp: 136, agi: 12 }, 0).hit).toBe(1)
  })

  it('counts the friendly duels opened since UTC midnight', async () => {
    const count = vi.fn(async () => 3)
    expect(await friendlyDuelsToday({ pvpMatch: { count } } as never, 'me', new Date('2026-12-24T14:30:00Z'))).toBe(3)
    expect(count).toHaveBeenCalledWith({
      where: { player1Id: 'me', matchType: 'friendly', playedAt: { gte: new Date('2026-12-24T00:00:00Z') } },
    })
  })

  it('leaving one costs no rating and no record', async () => {
    const tx = {
      $queryRaw: vi.fn(async () => [{ pvp_rating: 1000, pvp_calibration_games: 20 }]),
      pvpMatch: { updateMany: vi.fn(async () => ({ count: 1 })) },
      character: { update: vi.fn() },
      challenge: { updateMany: vi.fn() },
    }
    const db = {
      pvpMatch: { findFirst: vi.fn(async () => ({
        id: 'm1', status: 'in_progress', opponentType: 'pvp', matchType: 'friendly', player2Id: 'friend',
        player2RatingBefore: 2400, interactiveActives: { dice: { finished: false } },
      })) },
      $transaction: vi.fn(async (fn: (t: typeof tx) => unknown) => fn(tx)),
    }
    expect(await forfeitMatchNow(db as never, 'm1', 'me')).toEqual({ ok: true, ratingBefore: 1000, ratingAfter: 1000 })
    expect(tx.pvpMatch.updateMany).toHaveBeenCalledOnce()
    expect(tx.character.update).not.toHaveBeenCalled()
  })
})

describe('befriendFromLink', () => {
  it('makes strangers allies', async () => {
    const { db, friendship } = friends([])
    expect(await befriendFromLink(db, 'opener', 'owner')).toBe('created')
    expect(friendship.upsert).toHaveBeenCalledOnce()
  })

  it('accepts a pending request', async () => {
    const { db, friendship } = friends([{ id: 'f1', status: 'pending' }])
    expect(await befriendFromLink(db, 'opener', 'owner')).toBe('accepted')
    expect(friendship.update).toHaveBeenCalledWith({ where: { id: 'f1' }, data: { status: 'accepted' } })
  })

  it('leaves allies, blocks and full lists alone', async () => {
    expect(await befriendFromLink(friends([{ id: 'f1', status: 'accepted' }]).db, 'a', 'b')).toBe('already')
    expect(await befriendFromLink(friends([{ id: 'f1', status: 'blocked' }]).db, 'a', 'b')).toBe('skipped')
    expect(await befriendFromLink(friends([], 50).db, 'a', 'b')).toBe('skipped')
  })
})
