import { describe, expect, it, vi } from 'vitest'
import { freeRematchSpentToday, isCloseLoss, isFreeRematchOf, spendFreeRematch, type LostMatch } from '@/lib/game/free-rematch'

const now = new Date('2026-12-28T12:00:00Z')
const dice = (hp: number, maxHp = 200, finished = true) => ({ dice: { finished, o: { hp, maxHp } } })
const lost = (over: Partial<LostMatch> = {}): LostMatch => ({
  id: 'm1', player1Id: 'me', player2Id: 'rival', botKey: null, opponentType: 'pvp', matchType: 'ranked',
  status: 'completed', loserId: 'me', updatedAt: new Date(now.getTime() - 60_000), interactiveActives: dice(4), ...over,
})

describe('a close loss', () => {
  it('is a fight to the end with the rival under 10%', () => {
    expect(isCloseLoss(dice(4))).toBe(true)
    expect(isCloseLoss(dice(19))).toBe(true)
    expect(isCloseLoss(dice(20))).toBe(false)
    expect(isCloseLoss(dice(0))).toBe(false)
    expect(isCloseLoss(dice(4, 200, false))).toBe(false) // walked out
    expect(isCloseLoss(null)).toBe(false)
  })
})

describe('the free rematch', () => {
  it('is for the same rival, player or bot', () => {
    expect(isFreeRematchOf(lost(), 'me', 'rival', now)).toBe(true)
    expect(isFreeRematchOf(lost(), 'me', 'other', now)).toBe(false)
    const bot = lost({ opponentType: 'bot', matchType: 'bot', player2Id: null, botKey: 'npc_1' })
    expect(isFreeRematchOf(bot, 'me', 'npc_1', now)).toBe(true)
  })

  it.each([
    ['somebody else\u2019s match', { player1Id: 'x' }],
    ['a won match', { loserId: 'rival' }],
    ['a match still being fought', { status: 'in_progress' }],
    ['a revenge', { matchType: 'revenge' }],
    ['a boss', { opponentType: 'dungeon_boss', matchType: 'dungeon_boss' }],
    ['one lost too long ago', { updatedAt: new Date(now.getTime() - 11 * 60_000) }],
    ['one already fought again', { interactiveActives: { ...dice(4), free_rematch: true } }],
    ['a clear loss', { interactiveActives: dice(90) }],
  ])('is not for %s', (_name, over) => {
    expect(isFreeRematchOf(lost(over as Partial<LostMatch>), 'me', 'rival', now)).toBe(false)
  })

  const db = (match: LostMatch | null, spent: boolean) => ({
    pvpMatch: { findUnique: vi.fn(async () => match), findFirst: vi.fn(async () => (spent ? { id: 'm0' } : null)), update: vi.fn() },
  })

  it('is counted from midnight UTC', async () => {
    const tx = db(null, true)
    expect(await freeRematchSpentToday(tx as never, 'me', now)).toBe(true)
    expect((tx.pvpMatch.findFirst.mock.calls as unknown[][])[0][0]).toMatchObject({ where: { player1Id: 'me', playedAt: { gte: new Date('2026-12-28T00:00:00Z') } } })
  })

  it('marks the lost match, keeps its dice, and is given once a day', async () => {
    const tx = db(lost(), false)
    expect(await spendFreeRematch(tx as never, 'm1', 'me', 'rival', now)).toBe(true)
    expect(tx.pvpMatch.update).toHaveBeenCalledWith({ where: { id: 'm1' }, data: { interactiveActives: { ...dice(4), free_rematch: true } } })
    const again = db(lost(), true)
    expect(await spendFreeRematch(again as never, 'm1', 'me', 'rival', now)).toBe(false)
    expect(again.pvpMatch.update).not.toHaveBeenCalled()
  })
})
