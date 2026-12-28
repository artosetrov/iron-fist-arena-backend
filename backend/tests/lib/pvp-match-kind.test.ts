import { describe, expect, it, vi } from 'vitest'
import {
  CHALLENGE_GOLD_MULTIPLIER,
  CHALLENGES_PAID_PER_DAY,
  challengeIsPaid,
  challengePay,
  checkChallengeEntry,
  checkRevengeEntry,
  pvpMatchKind,
  revengeWinGold,
} from '@/lib/game/pvp-match-kind'

const now = new Date('2026-12-20T20:00:00Z')
const later = new Date('2026-12-21T20:00:00Z')
const earlier = new Date('2026-12-19T20:00:00Z')

describe('pvpMatchKind', () => {
  it('reads challenge and revenge rows, everything else is ranked', () => {
    expect(pvpMatchKind('challenge', false)).toBe('challenge')
    expect(pvpMatchKind('revenge', false)).toBe('revenge')
    expect(pvpMatchKind('ranked', true)).toBe('revenge')
    expect(pvpMatchKind('ranked', false)).toBe('ranked')
    expect(pvpMatchKind(null, null)).toBe('ranked')
  })

  it('reads a friendly duel and the fight of a place beyond the wall', () => {
    expect(pvpMatchKind('friendly', false)).toBe('friendly')
    expect(pvpMatchKind('deed', false)).toBe('deed')
  })
})

describe('challengeIsPaid', () => {
  const ask = (settled: number, alreadyIn?: number) => {
    const count = vi.fn(async () => settled)
    return { count, answer: challengeIsPaid({ pvpMatch: { count } } as never, 'me', now, alreadyIn) }
  }

  it('pays the first ten duels of the day, sent and accepted together', async () => {
    expect(CHALLENGES_PAID_PER_DAY).toBe(10)
    expect(await ask(9).answer).toBe(true)
    expect(await ask(10).answer).toBe(false)
    // Asked once the duel's own row is among them.
    expect(await ask(10, 1).answer).toBe(true)
    expect(await ask(11, 1).answer).toBe(false)
  })

  it('counts by the day a duel was settled on, not opened', async () => {
    const { count, answer } = ask(0)
    await answer
    expect(count).toHaveBeenCalledWith({
      where: {
        matchType: 'challenge', status: 'completed', updatedAt: { gte: new Date('2026-12-20T00:00:00Z') },
        OR: [{ player1Id: 'me' }, { player2Id: 'me' }],
      },
    })
  })
})

describe('checkRevengeEntry', () => {
  const entry = { victimId: 'me', attackerId: 'rival', isUsed: false, expiresAt: later }

  it('accepts an open entry against its attacker', () => {
    expect(checkRevengeEntry(entry, 'me', 'rival', now)).toEqual({ ok: true })
  })

  it('refuses a missing, foreign, used, expired or mismatched entry', () => {
    expect(checkRevengeEntry(null, 'me', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkRevengeEntry(entry, 'someone', 'rival', now)).toMatchObject({ ok: false, status: 403 })
    expect(checkRevengeEntry({ ...entry, isUsed: true }, 'me', 'rival', now)).toMatchObject({ ok: false, status: 400 })
    expect(checkRevengeEntry({ ...entry, expiresAt: earlier }, 'me', 'rival', now)).toMatchObject({ ok: false, status: 400 })
    expect(checkRevengeEntry(entry, 'me', 'other', now)).toMatchObject({ ok: false, status: 400 })
  })
})

describe('checkChallengeEntry', () => {
  const entry = { challengerId: 'rival', defenderId: 'me', status: 'pending', expiresAt: later }

  it('accepts a pending challenge from its challenger', () => {
    expect(checkChallengeEntry(entry, 'me', 'rival', now)).toEqual({ ok: true })
  })

  it('refuses a missing, foreign, closed or mismatched challenge', () => {
    expect(checkChallengeEntry(null, 'me', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkChallengeEntry(entry, 'someone', 'rival', now)).toMatchObject({ ok: false, status: 403 })
    expect(checkChallengeEntry({ ...entry, status: 'accepted' }, 'me', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkChallengeEntry(entry, 'me', 'other', now)).toMatchObject({ ok: false, status: 400 })
  })

  it('flags an expired challenge so the route can close it', () => {
    expect(checkChallengeEntry({ ...entry, expiresAt: earlier }, 'me', 'rival', now))
      .toMatchObject({ ok: false, status: 410, expired: true })
  })
})

describe('revengeWinGold', () => {
  it('multiplies only a revenge win', () => {
    expect(revengeWinGold(101, 'revenge', 1.5)).toBe(151)
    expect(revengeWinGold(101, 'ranked', 1.5)).toBe(101)
    expect(revengeWinGold(101, 'challenge', 1.5)).toBe(101)
  })
})

describe('challengePay', () => {
  const rewards = { PVP_WIN_BASE: 100, PVP_LOSS_BASE: 30, PVP_WIN_XP: 50, PVP_LOSS_XP: 20 }
  const levelScaled = (base: number, level: number) => base + level
  const chaGold = (gold: number, cha: number) => gold + cha

  it('pays the winner the old accept formula: scaled win gold ×1.2, CHA, premium; win XP', () => {
    const pay = challengePay({ level: 10, cha: 5, premiumGold: 1.1 }, true, rewards, levelScaled, chaGold)
    // (round(110 × 1.2) = 132) + 5 CHA = 137, × 1.1 premium = 150.7 → 150
    expect(pay).toEqual({ gold: Math.floor((Math.round(110 * CHALLENGE_GOLD_MULTIPLIER) + 5) * 1.1), xp: 60 })
    expect(pay.gold).toBe(150)
  })

  it('pays the loser the scaled loss gold with CHA and premium, and loss XP', () => {
    expect(challengePay({ level: 10, cha: 5, premiumGold: 1 }, false, rewards, levelScaled, chaGold))
      .toEqual({ gold: 45, xp: 30 })
  })
})
