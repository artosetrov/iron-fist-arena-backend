import { beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/game/live-config', () => ({
  getEloConfig: vi.fn(async () => ({ CALIBRATION_GAMES: 10, K_CALIBRATION: 48, K_DEFAULT: 32, MIN_RATING: 0 })),
}))

import { FORFEIT_SINCE, forfeitAbandonedMatches } from '@/lib/game/pvp-forfeit'

function makeDb(matches: unknown[]) {
  const tx = {
    $queryRaw: vi.fn(async () => [{ pvp_rating: 1000, pvp_calibration_games: 20 }]),
    pvpMatch: { updateMany: vi.fn(async () => ({ count: 1 })) },
    character: { update: vi.fn(async () => ({})) },
    challenge: { updateMany: vi.fn(async () => ({ count: 1 })) },
  }
  const db = {
    pvpMatch: { findMany: vi.fn(async () => matches) },
    $transaction: vi.fn(async (fn: (t: typeof tx) => unknown) => fn(tx)),
  }
  return { db: db as never, tx, raw: db }
}

describe('forfeitAbandonedMatches', () => {
  beforeEach(() => vi.spyOn(console, 'warn').mockImplementation(() => {}))

  it('counts an expired, unfinished duel as a loss', async () => {
    const { db, tx } = makeDb([{
      id: 'm1', opponentType: 'pvp', player2Id: 'def-1', player2RatingBefore: 1000,
      interactiveActives: { dice: { finished: false } },
    }])

    expect(await forfeitAbandonedMatches(db, 'char-1')).toBe(1)
    // Equal ratings, K=32: expected 0.5, loss = -16.
    expect(tx.pvpMatch.updateMany).toHaveBeenCalledWith({
      where: { id: 'm1', status: 'in_progress' },
      data: expect.objectContaining({ status: 'completed', winnerId: 'def-1', loserId: 'char-1', player1RatingAfter: 984 }),
    })
    expect(tx.character.update).toHaveBeenCalledWith({
      where: { id: 'char-1' },
      data: expect.objectContaining({ pvpRating: 984, pvpLosses: { increment: 1 }, pvpWinStreak: 0 }),
    })
  })

  it('closes a challenge accepted as a duel and walked out of', async () => {
    const { db, tx } = makeDb([{
      id: 'm5', opponentType: 'pvp', matchType: 'challenge', player2Id: 'def-1', player2RatingBefore: 1000,
      interactiveActives: { dice: { finished: false } },
    }])

    expect(await forfeitAbandonedMatches(db, 'char-1')).toBe(1)
    expect(tx.challenge.updateMany).toHaveBeenCalledWith({
      where: { matchId: 'm5', status: 'accepted' },
      data: expect.objectContaining({ status: 'completed' }),
    })
  })

  it('leaves challenges alone for a ranked forfeit', async () => {
    const { db, tx } = makeDb([{
      id: 'm6', opponentType: 'pvp', matchType: 'ranked', player2Id: 'def-1', player2RatingBefore: 1000,
      interactiveActives: { dice: { finished: false } },
    }])

    await forfeitAbandonedMatches(db, 'char-1')
    expect(tx.challenge.updateMany).not.toHaveBeenCalled()
  })

  it('uses the small bot loss for bot duels', async () => {
    const { db, tx } = makeDb([{
      id: 'm2', opponentType: 'bot', player2Id: null, player2RatingBefore: 1000, interactiveActives: null,
    }])

    await forfeitAbandonedMatches(db, 'char-1')
    expect(tx.character.update).toHaveBeenCalledWith({
      where: { id: 'char-1' },
      data: expect.objectContaining({ pvpRating: 997 }),
    })
  })

  it('leaves a finished duel for /complete to settle with the real winner', async () => {
    const { db, raw } = makeDb([{
      id: 'm3', opponentType: 'pvp', player2Id: 'def-1', player2RatingBefore: 1000,
      interactiveActives: { dice: { finished: true } },
    }])

    expect(await forfeitAbandonedMatches(db, 'char-1')).toBe(0)
    expect(raw.$transaction).not.toHaveBeenCalled()
  })

  it('settles a duel the attacker finished and lost without calling /complete', async () => {
    const { db, tx } = makeDb([{
      id: 'm4', opponentType: 'pvp', player2Id: 'def-1', player2RatingBefore: 1000,
      interactiveActives: { dice: { finished: true, winner: 'o' } },
    }])

    expect(await forfeitAbandonedMatches(db, 'char-1')).toBe(1)
    expect(tx.character.update).toHaveBeenCalled()
  })

  it('only looks at matches opened after the cutoff', async () => {
    const { db, raw } = makeDb([])
    await forfeitAbandonedMatches(db, 'char-1')
    expect(raw.pvpMatch.findMany).toHaveBeenCalledWith(expect.objectContaining({
      where: expect.objectContaining({ playedAt: { gte: FORFEIT_SINCE } }),
    }))
  })
})
