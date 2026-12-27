import { beforeEach, describe, expect, it, vi } from 'vitest'

vi.mock('@/lib/game/live-config', () => ({
  getEloConfig: vi.fn(async () => ({ CALIBRATION_GAMES: 10, K_CALIBRATION: 48, K_DEFAULT: 32, MIN_RATING: 0 })),
}))

import { FORFEIT_SINCE, forfeitAbandonedMatches, forfeitMatchNow } from '@/lib/game/pvp-forfeit'

function makeDb(matches: unknown[]) {
  const tx = {
    $queryRaw: vi.fn(async () => [{ pvp_rating: 1000, pvp_calibration_games: 20 }]),
    pvpMatch: { updateMany: vi.fn(async () => ({ count: 1 })) },
    character: { update: vi.fn(async () => ({})) },
    challenge: { updateMany: vi.fn(async () => ({ count: 1 })) },
    minigameSession: {
      findFirst: vi.fn(async () => ({ id: 'go-1', status: 'pending' }) as { id: string; status: string } | null),
      update: vi.fn(async () => ({})),
    },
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

  it('a fight at the Crossroads walked out of loses its go and nothing of the arena', async () => {
    const { db, tx } = makeDb([{
      id: 'm7', opponentType: 'pvp', matchType: 'deed', player2Id: 'def-1', player2RatingBefore: 1400,
      interactiveActives: { dice: { finished: false } },
    }])

    expect(await forfeitAbandonedMatches(db, 'char-1')).toBe(1)
    const closed = tx.pvpMatch.updateMany.mock.calls[0] as unknown as [{ where: unknown; data: Record<string, unknown> }]
    expect(closed[0].where).toEqual({ id: 'm7', status: 'in_progress' })
    expect(closed[0].data).toEqual({ status: 'completed', winnerId: 'def-1', loserId: 'char-1', goldReward: 0, xpReward: 0 })
    // No rating, no record, no streak.
    expect(tx.character.update).not.toHaveBeenCalled()
    expect(tx.minigameSession.findFirst).toHaveBeenCalledWith({
      where: { characterId: 'char-1', gameType: 'world_deed', secretData: { path: ['match'], equals: 'm7' } },
    })
    expect(tx.minigameSession.update).toHaveBeenCalledWith({
      where: { id: 'go-1' },
      data: expect.objectContaining({ status: 'lost', claimedGold: 0 }),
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

describe('forfeitMatchNow', () => {
  function nowDb(match: unknown) {
    const { tx, raw } = makeDb([])
    ;(raw.pvpMatch as Record<string, unknown>).findFirst = vi.fn(async () => match)
    return { db: raw as never, tx }
  }

  it('settles an open arena duel as a loss and reports the rating', async () => {
    const { db, tx } = nowDb({
      id: 'm1', status: 'in_progress', opponentType: 'pvp', player2Id: 'def-1', player2RatingBefore: 1000,
      interactiveActives: { dice: { finished: false } },
    })
    expect(await forfeitMatchNow(db, 'm1', 'char-1')).toEqual({ ok: true, ratingBefore: 1000, ratingAfter: 984 })
    expect(tx.pvpMatch.updateMany).toHaveBeenCalledWith(expect.objectContaining({
      where: { id: 'm1', status: 'in_progress' },
    }))
  })

  it('refuses a duel the player already won', async () => {
    const { db, tx } = nowDb({
      id: 'm1', status: 'in_progress', opponentType: 'bot', player2Id: null, player2RatingBefore: 1000,
      interactiveActives: { dice: { finished: true, winner: 'p' } },
    })
    expect(await forfeitMatchNow(db, 'm1', 'char-1')).toMatchObject({ ok: false, status: 409 })
    expect(tx.pvpMatch.updateMany).not.toHaveBeenCalled()
  })

  it('refuses a settled match, a dungeon fight and an unknown one', async () => {
    expect(await forfeitMatchNow(nowDb({ id: 'm', status: 'completed', opponentType: 'pvp' }).db, 'm', 'c'))
      .toMatchObject({ ok: false, status: 409 })
    expect(await forfeitMatchNow(nowDb({ id: 'm', status: 'in_progress', opponentType: 'descent' }).db, 'm', 'c'))
      .toMatchObject({ ok: false, status: 409 })
    expect(await forfeitMatchNow(nowDb(null).db, 'm', 'c')).toMatchObject({ ok: false, status: 404 })
  })
})
