import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { auth, open, prismaMock } = vi.hoisted(() => ({
  auth: vi.fn(),
  open: vi.fn(),
  prismaMock: {} as Record<string, unknown>,
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: auth }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isFeatureOpen: open }))

import { GET as lair } from '@/app/api/world/skargath/route'
import { POST as hand } from '@/app/api/world/skargath/hand/route'
import { POST as start } from '@/app/api/world/skargath/start/route'
import { POST as act } from '@/app/api/world/skargath/act/route'
import { HAND_WINS, hideFor, parseRaid, pickPiece, type RaidRow } from '@/lib/game/skargath/raid'
import { ORDER } from '@/lib/game/skargath/rules'

type Row = Record<string, unknown>
type Hand = Record<'pinky' | 'ring' | 'middle' | 'forefinger' | 'thumb' | 'winsLeft', number>

/** The few tables the raid touches, in memory. */
function world(over: { level?: number; cls?: string; hand?: Partial<Hand> | null; slots?: number; owner?: string } = {}) {
  const db = {
    hand: over.hand ? { pinky: 0, ring: 0, middle: 0, forefinger: 0, thumb: 0, winsLeft: 0, ...over.hand } as Hand : null,
    bag: [] as Row[],
    raids: [] as Row[],
  }
  const change = (row: Row, data: Row) => {
    for (const [k, v] of Object.entries(data)) {
      const d = v as { decrement?: number } | null
      row[k] = d && typeof d === 'object' && 'decrement' in d ? (row[k] as number) - (d.decrement as number) : v
    }
  }
  const owned = () => db.bag.map((i) => ({ item: { catalogId: i.itemId as string } }))
  const tx = {
    dungeon: { findUnique: vi.fn(async () => ({ isActive: false })) },
    $queryRaw: vi.fn(async () => [{
      user_id: over.owner ?? 'me', level: over.level ?? 50, class: over.cls ?? 'warrior', inventory_slots: over.slots ?? 28,
    }]),
    character: { findUnique: vi.fn(async () => ({ userId: over.owner ?? 'me', level: over.level ?? 50, skargathHand: db.hand })) },
    skargathHand: {
      findUnique: vi.fn(async () => (db.hand ? { ...db.hand } : null)),
      findUniqueOrThrow: vi.fn(async () => ({ ...db.hand })),
      upsert: vi.fn(async ({ create, update }: { create: Row; update: Row }) => {
        if (db.hand) change(db.hand, update)
        else db.hand = { pinky: 0, ring: 0, middle: 0, forefinger: 0, thumb: 0, ...create } as unknown as Hand
        return { ...db.hand }
      }),
      updateMany: vi.fn(async ({ data }: { data: Row }) => {
        if (!db.hand || db.hand.winsLeft < 1) return { count: 0 }
        change(db.hand, data)
        return { count: 1 }
      }),
    },
    equipmentInventory: {
      count: vi.fn(async () => db.bag.length),
      findMany: vi.fn(async () => owned()),
      create: vi.fn(async ({ data }: { data: Row }) => {
        db.bag.push(data)
        return { id: `item-${db.bag.length}` }
      }),
    },
    stashItem: { findMany: vi.fn(async () => []) },
    item: {
      findUnique: vi.fn(async ({ where }: { where: { catalogId: string } }) => ({
        id: where.catalogId, itemName: where.catalogId, itemType: 'helmet', rarity: 'legendary', itemLevel: 50,
        baseStats: { vit: 40 }, imageKey: null, imageUrl: null, sellPrice: 3500,
      })),
    },
    minigameSession: {
      updateMany: vi.fn(async () => db.raids.forEach((r) => { if (r.status === 'pending') r.status = 'expired' })),
      create: vi.fn(async ({ data }: { data: Row }) => {
        const row = { id: `raid-${db.raids.length + 1}`, result: null, ...structuredClone(data) }
        db.raids.push(row)
        return row
      }),
      findUnique: vi.fn(async ({ where }: { where: { id: string } }) => structuredClone(db.raids.find((r) => r.id === where.id) ?? null)),
      update: vi.fn(async ({ where, data }: { where: { id: string }; data: Row }) => {
        change(db.raids.find((r) => r.id === where.id)!, structuredClone(data))
      }),
    },
  }
  Object.assign(prismaMock, tx, { $transaction: async (run: (t: unknown) => unknown) => run(tx) })
  return db
}

const flags = (on: string[]) => open.mockImplementation(async (key: string) => on.includes(key))
const post = async (route: (req: never) => Promise<Response>, body: Row = {}) => {
  const res = await route(makeNextRequest('http://localhost/api', { method: 'POST', body: JSON.stringify({ character_id: 'hero', ...body }) }) as never)
  return { status: res.status, body: await res.json() }
}
const look = async () => (await lair(makeNextRequest('http://localhost/api?character_id=hero') as never)).json()

/** Plays a raid to its end: throw, strike, throw, strike. */
async function fight() {
  const opened = await post(start)
  expect(opened.status).toBe(200)
  let last = opened.body as Row
  for (let n = 0; n < 80 && !last.over; n++) {
    const type = n % 2 ? 'strike' : 'throw'
    const res = await post(act, { raid_id: opened.body.raid_id, step: last.step, action: { type } })
    expect(res.status).toBe(200)
    last = res.body
  }
  return { raid: opened.body.raid_id as string, last }
}

/** One blow short of the end, held by the Hand, his own dice in the air. */
function lastBlow(db: ReturnType<typeof world>) {
  const row = parseRaid(db.raids.at(-1)!.secretData) as RaidRow
  Object.assign(row.state.d, { hp: 1, held: true, maw: true, broken: true, cover: 'maw' })
  row.state.phase = 3
  row.state.over = null
  row.state.tears = ['boots']
  row.state.turn = ORDER.indexOf(row.seat)
  row.state.heroes[row.seat] = { ...row.state.heroes[row.seat], hp: 100, down: false, roll: { a: 0, g: 0, bone: false } }
  db.raids.at(-1)!.secretData = row
  return row
}

beforeEach(() => {
  vi.clearAllMocks()
  auth.mockResolvedValue({ id: 'me' })
  flags(['skargath_raid'])
})

describe('the lock', () => {
  it('is not there until the flag opens the lair', async () => {
    flags([])
    world({ hand: { winsLeft: 6 } })
    expect(await look()).toEqual({ open: false })
    for (const route of [hand, start, act]) expect((await post(route)).status).toBe(403)
  })

  it('wants all five bones, spends them and gives six wins', async () => {
    const four = world({ hand: { pinky: 2, ring: 1, middle: 1, forefinger: 1 } })
    expect(await post(hand)).toMatchObject({ status: 409, body: { code: 'NO_BONES' } })
    expect(four.hand!.pinky).toBe(2)

    const five = world({ hand: { pinky: 2, ring: 1, middle: 1, forefinger: 1, thumb: 1 } })
    expect((await post(hand)).body).toEqual({ wins_left: HAND_WINS, bones: [1, 0, 0, 0, 0] })
    expect(five.hand).toMatchObject({ pinky: 1, ring: 0, thumb: 0, winsLeft: 6 })
    expect(await post(hand)).toMatchObject({ status: 409, body: { code: 'HAND_WHOLE' } })
  })

  it('gives a tester the bones and takes none', async () => {
    flags(['skargath_raid', 'skargath_test_bones'])
    const db = world()
    expect((await look()).bones).toEqual([1, 1, 1, 1, 1])
    expect((await post(hand)).body).toEqual({ wins_left: 6, bones: [1, 1, 1, 1, 1] })
    expect(db.hand).toMatchObject({ pinky: 0, winsLeft: 6 })
  })

  it('knows the hero: his owner, his level', async () => {
    world({ owner: 'other', hand: { winsLeft: 6 } })
    expect((await post(start)).status).toBe(403)
    world({ level: 49, hand: { winsLeft: 6 } })
    expect(await post(start)).toMatchObject({ status: 403, body: { code: 'LOCKED' } })
  })
})

describe('the table', () => {
  it('does not open without a hand, or with a full bag', async () => {
    world({ hand: { winsLeft: 0 } })
    expect(await post(start)).toMatchObject({ status: 409, body: { code: 'NO_HAND' } })
    world({ hand: { winsLeft: 1 }, slots: 0 })
    expect(await post(start)).toMatchObject({ status: 409, body: { code: 'BAG_FULL' } })
  })

  it('answers a lost step again and refuses any other', async () => {
    const db = world({ hand: { winsLeft: 6 } })
    const { body: go } = await post(start)
    const first = await post(act, { raid_id: go.raid_id, step: 0, action: { type: 'throw' } })
    expect(await post(act, { raid_id: go.raid_id, step: 0, action: { type: 'throw' } })).toEqual(first)
    expect(await post(act, { raid_id: go.raid_id, step: 5, action: { type: 'strike' } })).toMatchObject({ status: 409, body: { code: 'OUT_OF_STEP' } })
    expect(await post(act, { raid_id: go.raid_id, step: 1, action: { type: 'throw' } })).toMatchObject({ status: 409, body: { code: 'NOT_NOW' } })
    expect(await post(act, { raid_id: 'raid-9', step: 0, action: { type: 'throw' } })).toMatchObject({ status: 404 })
    expect(parseRaid(db.raids[0].secretData)!.step).toBe(1)
  })

  it('closes a raid left open when another starts', async () => {
    world({ hand: { winsLeft: 6 } })
    const { body: old } = await post(start)
    await post(start)
    expect(await post(act, { raid_id: old.raid_id, step: 0, action: { type: 'throw' } })).toMatchObject({ status: 409, body: { code: 'RAID_OVER' } })
  })

  it('burns a win and gives a piece on a win; a defeat burns nothing', async () => {
    let wins = 0, defeats = 0
    for (let n = 0; n < 60 && !(wins && defeats); n++) {
      const db = world({ hand: { winsLeft: 6 } })
      const { last } = await fight()
      if (last.over === 'win') {
        wins++
        expect(db.hand!.winsLeft).toBe(5)
        expect(last).toMatchObject({ wins_left: 5, loot: { rarity: 'legendary' } })
        expect(db.bag).toHaveLength(1)
      } else {
        defeats++
        expect(db.hand!.winsLeft).toBe(6)
        expect(db.bag).toHaveLength(0)
        expect(last.loot).toBeUndefined()
      }
    }
    expect(wins).toBeGreaterThan(0)
  })

  it('dresses a hero whole with one hand, and pays a win once', async () => {
    for (const cls of ['warrior', 'tank', 'mage', 'rogue'] as const) {
      const db = world({ cls, hand: { winsLeft: 6 } })
      for (let n = 1; n <= 6; n++) {
        const { body: go } = await post(start)
        const { step } = lastBlow(db)
        const blow = { raid_id: go.raid_id, step, action: { type: 'strike' } }
        const won = await post(act, blow)
        expect(won.body.over).toBe('win')
        expect(await post(act, blow)).toEqual(won)
        expect(db.bag).toHaveLength(n)
      }
      expect(db.bag[0].itemId).toBe('brood_skargaths_hide_boots') // what was torn off comes first
      expect(db.bag.map((i) => i.itemId).sort()).toEqual(hideFor(cls).map((i) => i.catalogId).sort())
      expect(db.hand!.winsLeft).toBe(0)
      expect((await post(start)).body.code).toBe('NO_HAND')
    }
  })
})

describe('the piece', () => {
  it('is never one he has while he lacks another', () => {
    const all = hideFor('mage')
    expect(all).toHaveLength(6)
    const lacks = all[3]
    const owned = new Set(all.filter((i) => i !== lacks).map((i) => i.catalogId))
    for (const r of [0, 0.5, 0.999]) expect(pickPiece('mage', owned, 'helmet', () => r)).toBe(lacks)
    const whole = new Set(all.map((i) => i.catalogId))
    expect(all).toContain(pickPiece('mage', whole, 'helmet', () => 0.999))
  })
})
