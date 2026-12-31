import { describe, expect, it, vi } from 'vitest'

import { tellFight, threadFights, THREAD_FIGHTS_SHOWN, type ThreadFightRow } from '@/lib/game/thread-fights'

const ME = 'hero-me'
const HER = 'hero-her'

function row(over: Partial<ThreadFightRow> = {}): ThreadFightRow {
  return {
    id: 'm1',
    player1Id: ME,
    winnerId: ME,
    loserId: HER,
    player1RatingBefore: 1000,
    player1RatingAfter: 1018,
    player2RatingBefore: 1040,
    player2RatingAfter: 1028,
    goldReward: 120,
    matchType: 'ranked',
    isRevenge: false,
    playedAt: new Date('2026-12-29T18:00:00.000Z'),
    ...over,
  }
}

describe('tellFight', () => {
  it('tells an arena fight to the one who attacked: his win, his rating, his gold', () => {
    expect(tellFight(row(), ME)).toEqual({
      id: 'm1', outcome: 'won', kind: 'ranked', mine: true, ratingChange: 18, gold: 120,
      playedAt: new Date('2026-12-29T18:00:00.000Z'),
    })
  })

  it('tells the same fight to the one attacked: a loss, her own rating, and not his gold', () => {
    expect(tellFight(row(), HER)).toMatchObject({
      outcome: 'lost', kind: 'ranked', mine: false, ratingChange: -12, gold: null,
    })
  })

  it('keeps the attacker his loss pay', () => {
    const lost = row({ winnerId: HER, loserId: ME, player1RatingAfter: 985, player2RatingAfter: 1052, goldReward: 30 })
    expect(tellFight(lost, ME)).toMatchObject({ outcome: 'lost', mine: true, ratingChange: -15, gold: 30 })
    expect(tellFight(lost, HER)).toMatchObject({ outcome: 'won', mine: false, ratingChange: 12, gold: null })
  })

  it('knows a revenge by the flag or by the type', () => {
    expect(tellFight(row({ isRevenge: true }), ME).kind).toBe('revenge')
    expect(tellFight(row({ matchType: 'revenge' }), HER).kind).toBe('revenge')
  })

  it('gives the gold of a challenge to its winner, whoever opened the table', () => {
    // The one who accepts opens the match; the row carries the winner's pay.
    const herWin = row({ matchType: 'challenge', winnerId: HER, loserId: ME, goldReward: 144 })
    expect(tellFight(herWin, HER)).toMatchObject({ outcome: 'won', kind: 'challenge', mine: false, gold: 144 })
    expect(tellFight(herWin, ME)).toMatchObject({ outcome: 'lost', kind: 'challenge', mine: true, gold: null })
  })

  it('a friendly duel moves nothing', () => {
    const friendly = row({ matchType: 'friendly', player1RatingAfter: 1000, player2RatingAfter: 1040, goldReward: 0 })
    expect(tellFight(friendly, ME)).toMatchObject({ outcome: 'won', kind: 'friendly', ratingChange: 0, gold: 0 })
    expect(tellFight(friendly, HER)).toMatchObject({ outcome: 'lost', kind: 'friendly', ratingChange: 0, gold: 0 })
  })

  it('a fight nobody won is a draw', () => {
    expect(tellFight(row({ winnerId: null, loserId: null }), ME).outcome).toBe('draw')
  })

  it('a walkout has a winner and no loser on old rows: still a loss for the other', () => {
    expect(tellFight(row({ winnerId: HER, loserId: null }), ME).outcome).toBe('lost')
  })
})

describe('threadFights', () => {
  it('asks for the finished fights of the pair, the newest ones, and returns them oldest first', async () => {
    const findMany = vi.fn(async () => [
      row({ id: 'late', playedAt: new Date('2026-12-30T10:00:00.000Z') }),
      row({ id: 'early', playedAt: new Date('2026-12-29T10:00:00.000Z') }),
    ])
    const fights = await threadFights({ pvpMatch: { findMany } } as never, ME, HER)

    expect(fights.map((f) => f.id)).toEqual(['early', 'late'])
    const asked = (findMany.mock.calls[0] as unknown as [{ where: { AND: unknown[] }; take: number; orderBy: unknown }])[0]
    expect(asked.take).toBe(THREAD_FIGHTS_SHOWN)
    expect(asked.orderBy).toEqual({ playedAt: 'desc' })
    expect(asked.where.AND).toEqual([
      { OR: [{ player1Id: ME, player2Id: HER }, { player1Id: HER, player2Id: ME }] },
      { OR: [{ status: null }, { status: { not: 'in_progress' } }] },
      { matchType: { not: 'deed' } },
    ])
  })
})
