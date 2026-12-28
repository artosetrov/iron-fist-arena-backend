/**
 * The first fights of a day with one rival move the rating, the rest are fought
 * for the pay. A fight's place in the day is the moment it was opened.
 */
import { describe, expect, it } from 'vitest'
import { ELO } from '@/lib/game/balance'
import { ratingMoves, restingRivals } from '@/lib/game/rated-fights'

const OWNER: Record<string, string> = { ann1: 'ann', ann2: 'ann', bob1: 'bob', bob2: 'bob', cid: 'cid' }
interface Row { id: string; playedAt: Date; player1Id: string; player2Id: string | null; opponentType: string; matchType: string }
type Where = Record<string, unknown>

/** The handful of filters the module asks with, answered over plain rows. */
const fits = (where: Where, row: Row): boolean => Object.entries(where).every(([key, want]) => {
  if (key === 'OR') return (want as Where[]).some((one) => fits(one, row))
  if (key === 'player1' || key === 'player2') return OWNER[row[`${key}Id`] ?? ''] === (want as { userId: string }).userId
  const have = row[key as keyof Row]
  if (want instanceof Date) return (have as Date).getTime() === want.getTime()
  if (typeof want !== 'object' || want === null) return have === want
  const by = want as { notIn?: string[]; gte?: Date; lt?: Date | string }
  if (by.notIn?.includes(have as string)) return false
  if (by.gte && (have as Date) < by.gte) return false
  return by.lt === undefined || (have as Date | string) < by.lt
})
const world = (rows: Row[]) => ({
  pvpMatch: {
    count: async ({ where }: { where: Where }) => rows.filter((row) => fits(where, row)).length,
    findMany: async ({ where }: { where: Where }) => rows.filter((row) => fits(where, row))
      .map((row) => ({ player2: row.player2Id ? { userId: OWNER[row.player2Id] } : null })),
  },
}) as never

let made = 0
const fight = (player1Id: string, player2Id: string | null, at: string, over: Partial<Row> = {}): Row => ({
  id: `f${String(++made).padStart(4, '0')}`, playedAt: new Date(`2026-12-28T${at}Z`), player1Id, player2Id,
  opponentType: player2Id ? 'pvp' : 'bot', matchType: player2Id ? 'ranked' : 'bot', ...over,
})
const DAY_LIMIT = ELO.RATED_PER_RIVAL_PER_DAY
/** Which of these fights move the rating, asked in the order given. */
const rated = async (rows: Row[], asked = rows): Promise<string[]> => {
  const out: string[] = []
  for (const row of asked) {
    const opened = {
      id: row.id, playedAt: row.playedAt, player1Id: row.player1Id,
      attackerUserId: OWNER[row.player1Id], rivalUserId: row.player2Id ? OWNER[row.player2Id] : null,
    }
    if (await ratingMoves(world(rows), opened, DAY_LIMIT)) out.push(row.id)
  }
  return out
}
const ids = (rows: Row[]) => rows.map((row) => row.id)

describe('the rated fights of a day', () => {
  it('are the first three with a rival', async () => {
    expect(DAY_LIMIT).toBe(3)
    const day = ['09:00:00', '10:00:00', '11:00:00', '12:00:00', '13:00:00'].map((at) => fight('ann1', 'bob1', at))
    expect(await rated(day)).toEqual(ids(day.slice(0, 3)))
  })

  it('are the first opened, whichever is settled first', async () => {
    const day = ['09:00:00', '09:00:01', '09:00:02', '09:00:03', '09:00:04'].map((at) => fight('ann1', 'bob1', at))
    const wonOnes = [day[4], day[3], day[0]]
    expect(await rated(day, wonOnes)).toEqual([day[0].id])
  })

  it('go by people: another hero of either is the same rival', async () => {
    const day = [
      fight('ann1', 'bob1', '09:00:00'), fight('ann1', 'bob2', '09:10:00'), fight('ann2', 'bob1', '09:20:00'),
      fight('ann2', 'bob2', '09:30:00'),
    ]
    expect(await rated(day)).toEqual(ids(day.slice(0, 3)))
  })

  it('are counted for each rival, and for each side, on its own', async () => {
    const mine = ['09:00:00', '09:01:00', '09:02:00', '09:03:00'].map((at) => fight('ann1', 'bob1', at))
    const answers = ['10:00:00', '10:01:00', '10:02:00', '10:03:00'].map((at) => fight('bob1', 'ann1', at, { matchType: 'revenge' }))
    const other = fight('ann1', 'cid', '11:00:00')
    expect(await rated([...mine, ...answers, other])).toEqual([...ids(mine.slice(0, 3)), ...ids(answers.slice(0, 3)), other.id])
  })

  it('begin anew with the UTC day', async () => {
    const yesterday = ['23:00:00', '23:10:00', '23:20:00'].map((at) => fight('ann1', 'bob1', at))
    const next = fight('ann1', 'bob1', '00:00:00', { playedAt: new Date('2026-12-29T00:00:00Z') })
    expect(await rated([...yesterday, next])).toEqual(ids([...yesterday, next]))
  })

  it('are used up by revenges and challenges, not by a friendly duel or the Crossroads', async () => {
    const day = [
      fight('ann1', 'bob1', '09:00:00', { matchType: 'friendly' }), fight('ann1', 'bob1', '09:01:00', { matchType: 'deed' }),
      fight('ann1', 'bob1', '09:02:00', { matchType: 'challenge' }), fight('ann1', 'bob1', '09:03:00', { matchType: 'revenge' }),
      fight('ann1', 'bob1', '09:04:00'), fight('ann1', 'bob1', '09:05:00'),
    ]
    expect(await rated(day, day.slice(2))).toEqual(ids(day.slice(2, 5)))
  })

  it('take all the bots for one rival, for each hero', async () => {
    const bots = ['09:00:00', '09:01:00', '09:02:00', '09:03:00'].map((at) => fight('ann1', null, at))
    const second = fight('ann2', null, '09:04:00')
    expect(await rated([...bots, second])).toEqual([...ids(bots.slice(0, 3)), second.id])
  })

  it('stay three when two fights open in the same millisecond', async () => {
    const day = ['09:00:00', '09:01:00', '09:02:00', '09:02:00'].map((at) => fight('ann1', 'bob1', at))
    expect(await rated(day)).toEqual(ids(day.slice(0, 3)))
  })

  it('are all of them when no limit is set', async () => {
    const one = fight('ann1', 'bob1', '09:00:00')
    const asked = { id: one.id, playedAt: one.playedAt, player1Id: 'ann1', attackerUserId: 'ann', rivalUserId: 'bob' }
    expect(await ratingMoves(world([]), asked, undefined as unknown as number)).toBe(true)
    expect(await ratingMoves(world([]), asked, 0)).toBe(false)
  })
})

describe('restingRivals', () => {
  it('names the people today\u2019s rated fights are over with', async () => {
    const day = [
      fight('ann1', 'bob1', '09:00:00'), fight('ann2', 'bob2', '09:01:00'), fight('ann1', 'bob1', '09:02:00'),
      fight('ann1', 'cid', '09:03:00'), fight('ann1', 'cid', '09:04:00'), fight('ann1', 'cid', '09:05:00', { matchType: 'friendly' }),
      fight('bob1', 'ann1', '09:06:00'), fight('ann1', null, '09:07:00'),
    ]
    const now = new Date('2026-12-28T20:00:00Z')
    expect(await restingRivals(world(day), 'ann', now, DAY_LIMIT)).toEqual(new Set(['bob']))
    expect(await restingRivals(world(day), 'ann', new Date('2026-12-29T08:00:00Z'), DAY_LIMIT)).toEqual(new Set())
    expect(await restingRivals(world(day), 'ann', now, undefined as unknown as number)).toEqual(new Set())
  })
})
