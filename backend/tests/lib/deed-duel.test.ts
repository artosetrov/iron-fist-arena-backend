import { describe, expect, it, vi } from 'vitest'
import { isOutlineMatch, OUTLINE_ID, OUTLINE_NAME, outlineOf, checkDuelGo, DEED_MATCH_TYPE, DEED_RIVAL_BANDS, pickDeedRival, rivalView, rivalsOfNotch } from '@/lib/game/deed-duel'
import { WORLD_DEEDS, deedTable, parseDeedGo } from '@/lib/game/world-deeds'

const hero = { id: 'hero', userId: 'me', level: 20 }
const rival = (id: string, level: number) => ({
  id, characterName: id, class: 'warrior', origin: 'human', level, avatar: null, maxHp: 1000, pvpRating: 1000,
})

function world(answers: Array<Array<ReturnType<typeof rival>>>) {
  const findMany = vi.fn()
  for (const answer of answers) findMany.mockResolvedValueOnce(answer)
  return { db: { character: { findMany } } as never, findMany }
}

describe('the places that are fights', () => {
  it('are the Crossroads and Your Outline, and the table tells the app so', () => {
    expect(WORLD_DEEDS.filter((d) => d.duel).map((d) => d.id)).toEqual(['cross', 'shadow'])
    const rows = deedTable(30, new Set())
    expect(rows.filter((r) => r.duel).map((r) => r.id)).toEqual(['cross', 'shadow'])
  })

  it('files its fights under their own match type', () => {
    expect(DEED_MATCH_TYPE).toBe('deed')
  })
})

describe('pickDeedRival', () => {
  it('takes somebody else\'s hero near the level, never one of the account\'s own', async () => {
    const { db, findMany } = world([[rival('a', 19), rival('b', 22)]])
    expect((await pickDeedRival(db, hero, () => 0.99))?.id).toBe('b')
    expect(findMany).toHaveBeenCalledTimes(1)
    const near = DEED_RIVAL_BANDS[0]
    expect(findMany.mock.calls[0][0].where).toEqual({
      id: { not: 'hero' }, userId: { not: 'me' }, level: { gte: 20 - near, lte: 20 + near },
    })
  })

  it('looks wider when nobody stands near', async () => {
    const { db, findMany } = world([[], [rival('far', 27)]])
    expect((await pickDeedRival(db, hero, () => 0))?.id).toBe('far')
    const wide = DEED_RIVAL_BANDS[1]
    expect(findMany.mock.calls[1][0].where.level).toEqual({ gte: 20 - wide, lte: 20 + wide })
  })

  it('in a thin world takes whoever stands nearest in level', async () => {
    const { db, findMany } = world([[], [], [rival('top', 50), rival('low', 1), rival('nearest', 35)]])
    expect((await pickDeedRival(db, hero, () => 0))?.id).toBe('nearest')
    expect(findMany.mock.calls[2][0].where).toEqual({ id: { not: 'hero' }, userId: { not: 'me' } })
  })

  it('finds nobody only when there is nobody else', async () => {
    const { db } = world([[], [], []])
    expect(await pickDeedRival(db, hero)).toBeNull()
  })

  it('keeps the level band above the ground for a green hero', async () => {
    const { db, findMany } = world([[rival('a', 1)]])
    await pickDeedRival(db, { ...hero, level: 2 }, () => 0)
    expect(findMany.mock.calls[0][0].where.level.gte).toBe(1)
  })
})

describe('rivalView', () => {
  it('names him for the app in the keys the duel reads', () => {
    expect(rivalView({ ...rival('a', 19), avatar: 'human-warrior-2' })).toEqual({
      id: 'a', character_name: 'a', class: 'warrior', origin: 'human', level: 19, avatar: 'human-warrior-2', max_hp: 1000,
    })
  })
})

describe('checkDuelGo', () => {
  const now = new Date('2026-12-27T03:00:00Z')
  const later = new Date('2026-12-27T03:20:00Z')
  const earlier = new Date('2026-12-27T02:50:00Z')
  const row = (over: Record<string, unknown> = {}, go: Record<string, unknown> = {}) => ({
    characterId: 'hero', gameType: 'world_deed', status: 'pending', expiresAt: later,
    secretData: { deed: 'cross', pays: true, level: 20, stamina: 10, rival: 'rival', ...go }, ...over,
  })

  it('accepts the hero\'s own open go against the one who waits', () => {
    const check = checkDuelGo(row(), 'hero', 'rival', now)
    expect(check).toMatchObject({ ok: true, go: { deed: 'cross', rival: 'rival', pays: true }, deed: { id: 'cross' } })
  })

  it('refuses a missing go, another hero\'s, another game\'s, and a place that is no fight', () => {
    expect(checkDuelGo(null, 'hero', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkDuelGo(row({ characterId: 'someone' }), 'hero', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkDuelGo(row({ gameType: 'gold_mine_cart' }), 'hero', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkDuelGo(row({}, { deed: 'camp' }), 'hero', 'rival', now)).toMatchObject({ ok: false, status: 409 })
  })

  it('refuses a go that is over, ran out, or was fought already', () => {
    expect(checkDuelGo(row({ status: 'claimed' }), 'hero', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkDuelGo(row({ status: 'expired' }), 'hero', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkDuelGo(row({ expiresAt: earlier }), 'hero', 'rival', now)).toMatchObject({ ok: false, status: 409 })
    expect(checkDuelGo(row({}, { match: 'm1' }), 'hero', 'rival', now)).toMatchObject({ ok: false, status: 409 })
  })

  it('refuses a fight against anybody but the hero the go named', () => {
    expect(checkDuelGo(row(), 'hero', 'my-weak-friend', now)).toMatchObject({ ok: false, status: 400 })
    expect(checkDuelGo(row({}, { rival: undefined }), 'hero', 'rival', now)).toMatchObject({ ok: false, status: 400 })
  })
})

describe('a go remembers its fight', () => {
  it('keeps who waits and which fight it was spent on', () => {
    expect(parseDeedGo({ deed: 'cross', pays: true, level: 20, stamina: 10, rival: 'r', match: 'm' }))
      .toEqual({ deed: 'cross', pays: true, level: 20, stamina: 10, rival: 'r', match: 'm' })
    expect(parseDeedGo({ deed: 'cross', pays: true, level: 20, stamina: 10, rival: 7 }))
      .toEqual({ deed: 'cross', pays: true, level: 20, stamina: 10 })
  })
})

describe('the notches of the Crossroads', () => {
  const near = Array.from({ length: 30 }, (_, i) => ({ ...rival(`r${i}`, 17 + (i % 7)), pvpRating: 900 + i * 10 }))

  it('goes from the weakest near the hero on the first to the best on the tenth', () => {
    expect(rivalsOfNotch(near, 1)[0].level).toBe(17)
    const top = rivalsOfNotch(near, 10)
    expect(top[top.length - 1]).toBe(near.filter((r) => r.level === 23).at(-1))
    const levels = Array.from({ length: 10 }, (_, i) => rivalsOfNotch(near, i + 1)[0].level)
    expect([...levels].sort((a, b) => a - b)).toEqual(levels)
  })

  it('always finds somebody, however few there are', () => {
    for (let n = 1; n <= 10; n++) {
      expect(rivalsOfNotch(near.slice(0, 1), n)).toEqual(near.slice(0, 1))
      expect(rivalsOfNotch(near.slice(0, 2), n).length).toBeGreaterThan(0)
    }
    expect(rivalsOfNotch([], 5)).toEqual([])
  })

  it('without a notch anybody near may wait, as before', async () => {
    const { db } = world([[rival('a', 19), rival('b', 22)]])
    expect((await pickDeedRival(db, hero, () => 0.99))?.id).toBe('b')
    const again = world([[rival('b', 22), rival('a', 19)]])
    expect((await pickDeedRival(again.db, hero, () => 0.99, 1))?.id).toBe('a')
  })
})

describe('Your Outline', () => {
  it('is the hero himself under another id, name and owner', () => {
    const self = { ...rival('hero', 20), userId: 'me', avatar: 'orc-tank-1' }
    expect(outlineOf(self)).toEqual({ ...self, id: OUTLINE_ID, userId: OUTLINE_ID, characterName: OUTLINE_NAME })
  })

  it('is known by the match\'s snapshot', () => {
    expect(isOutlineMatch({ kind: 'outline' })).toBe(true)
    expect(isOutlineMatch({ kind: 'bot' })).toBe(false)
    expect(isOutlineMatch(null)).toBe(false)
  })
})
