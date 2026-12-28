import { beforeEach, describe, expect, it, vi } from 'vitest'
import { markTable } from '../helpers/account-marks'
import { makeNextRequest } from '../helpers/next-request'

const { auth, open, grant, prismaMock } = vi.hoisted(() => ({
  auth: vi.fn(),
  open: vi.fn(),
  grant: vi.fn(),
  prismaMock: {
    $transaction: vi.fn(),
    character: { findUnique: vi.fn() },
    minigameSession: { findMany: vi.fn() },
    milestoneClaim: { findMany: vi.fn() },
  },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: auth }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/rate-limit', () => ({ rateLimit: vi.fn(async () => true) }))
vi.mock('@/lib/game/feature-flags', () => ({ isFeatureOpen: open }))
vi.mock('@/lib/game/live-config', () => ({ getStaminaConfig: vi.fn(async () => ({})) }))
vi.mock('@/lib/game/stamina', () => ({
  calculateCurrentStamina: vi.fn(async (current: number) => ({ stamina: current, updated: false })),
}))
vi.mock('@/lib/game/reward-grants', () => ({ grantRewardEntries: grant }))
vi.mock('@/lib/game/combat-loader', () => ({ invalidateSkillCache: vi.fn(), invalidatePassiveCache: vi.fn() }))

import { GET as table } from '@/app/api/world/deeds/route'
import { POST as start } from '@/app/api/world/deeds/start/route'
import { POST as finish } from '@/app/api/world/deeds/finish/route'
import { deedNotchMark, deedPaidMark } from '@/lib/game/account-day'
import { deedPay, worldDeed } from '@/lib/game/world-deeds'

// A game the page reports. The Crossroads is a fight and has its own block below.
const camp = worldDeed('camp')!
const ago = (seconds: number) => new Date(Date.now() - seconds * 1000)

function goRow(over: Record<string, unknown> = {}) {
  return {
    id: 'go', characterId: 'hero', gameType: 'world_deed', status: 'pending',
    secretData: { deed: 'camp', pays: true, level: 30, stamina: 10 }, createdAt: ago(60), expiresAt: ago(-600),
    claimedGold: null, claimedAt: null, result: null, ...over,
  }
}

const waiting = {
  id: 'rival', characterName: 'Mora', class: 'rogue', origin: 'orc', level: 29, avatar: 'orc-rogue-1', maxHp: 1400,
}

function makeTx(options: {
  hero?: Record<string, unknown> | null; go?: Record<string, unknown> | null; paidToday?: string[]
  rivals?: Array<Record<string, unknown>>
  /** Notches the account has opened: the place, the notch, when. */
  climbed?: Array<[string, number, Date]>
  /** The same, from before the account kept them: in the rows of the wins. */
  climbedOnce?: Array<[string, number, Date]>
} = {}) {
  const hero = options.hero === undefined
    ? { user_id: 'me', level: 30, current_stamina: 50, max_stamina: 180, last_stamina_update: new Date() }
    : options.hero
  const marks = markTable([
    ...(options.paidToday ?? []).map((deed) => ({ userId: 'me', milestoneLevel: deedPaidMark(worldDeed(deed)!.mark), claimedAt: new Date() })),
    ...(options.climbed ?? []).map(([deed, notch, claimedAt]) => ({ userId: 'me', milestoneLevel: deedNotchMark(worldDeed(deed)!.mark, notch), claimedAt })),
  ])
  return {
    milestoneClaim: marks,
    $queryRawUnsafe: vi.fn(async (sql: string) => (sql.includes('current_stamina') ? (hero ? [hero] : []) : [{ id: 'row' }])),
    character: {
      findUnique: vi.fn(async () => (hero ? { userId: hero.user_id, level: hero.level } : null)),
      findUniqueOrThrow: vi.fn(async () => ({ currentXp: 900 })),
      findMany: vi.fn(async () => options.rivals ?? [waiting]),
      update: vi.fn(),
    },
    user: { findUniqueOrThrow: vi.fn(async () => ({ gold: 5000 })) },
    minigameSession: {
      findMany: vi.fn(async () => (options.climbedOnce ?? []).map(([deed, opened, claimedAt]) => (
        { secretData: { deed, pays: true, level: 30, stamina: 0 }, result: { win: true, opened }, claimedAt }))),
      findUnique: vi.fn(async () => (options.go === undefined ? goRow() : options.go)),
      updateMany: vi.fn(),
      update: vi.fn(),
      create: vi.fn(async ({ data }) => ({ id: 'new', ...data })),
    },
  }
}

function use(tx: ReturnType<typeof makeTx>) {
  prismaMock.$transaction.mockImplementation(async (run: (t: unknown) => unknown) => run(tx))
  return tx
}
const post = (route: (req: never) => Promise<Response>, body: unknown) =>
  route(makeNextRequest('http://localhost/api', { method: 'POST', body: JSON.stringify(body) }) as never)
const settle = (over = {}) => ({ character_id: 'hero', session_id: 'go', win: true, ...over })

beforeEach(() => {
  vi.clearAllMocks()
  auth.mockResolvedValue({ id: 'me' })
  open.mockResolvedValue(true)
  grant.mockResolvedValue({ gold: 5000, gems: 0, xp: 900, level: 30, levelUpResult: null })
})

describe('GET /api/world/deeds', () => {
  const get = () => table(makeNextRequest('http://localhost/api/world/deeds?character_id=hero') as never)

  it('answers shut and empty until the flag opens the deeds', async () => {
    open.mockResolvedValue(false)
    prismaMock.character.findUnique.mockResolvedValue({ userId: 'me', level: 30 })
    expect(await (await get()).json()).toEqual({ open: false, deeds: [] })
  })

  it('lists what each place costs and pays, and marks the ones that have paid', async () => {
    prismaMock.character.findUnique.mockResolvedValue({ userId: 'me', level: 30 })
    prismaMock.minigameSession.findMany.mockResolvedValue([])
    prismaMock.milestoneClaim.findMany.mockImplementation(markTable([
      { userId: 'me', milestoneLevel: deedPaidMark(worldDeed('cross')!.mark), claimedAt: new Date() },
      { userId: 'me', milestoneLevel: deedPaidMark(camp.mark), claimedAt: ago(86_400) },
    ]).findMany)
    const body = await (await get()).json()
    expect(body.open).toBe(true)
    expect(body.deeds).toHaveLength(24)
    expect(body.deeds.find((d: { id: string }) => d.id === 'cross')).toMatchObject({ paid_today: true, stamina_cost: 0, gold: 0, duel: true })
    expect(body.deeds.find((d: { id: string }) => d.id === 'camp')).toMatchObject({
      spot: 'The Bridge Camp', paid_today: false, stamina_cost: 10, gold: deedPay(worldDeed('camp')!, 30).gold, unlocked: true, duel: false,
    })
    expect(body.deeds.find((d: { id: string }) => d.id === 'bell')).toMatchObject({ unlocked: false, unlock_level: 45 })
  })

  it('refuses somebody else\'s hero', async () => {
    prismaMock.character.findUnique.mockResolvedValue({ userId: 'other', level: 30 })
    expect((await get()).status).toBe(403)
  })
})

describe('POST /api/world/deeds/start', () => {
  it('takes the stamina and opens a go that remembers what it promised', async () => {
    const tx = use(makeTx())
    const response = await post(start, { character_id: 'hero', deed_id: 'camp' })
    const body = await response.json()
    expect(response.status).toBe(200)
    expect(body).toMatchObject({
      session_id: 'new', pays: true, stamina_cost: 10, stamina: { current: 40, max: 180 }, ...deedPay(camp, 30),
    })
    expect(tx.character.update.mock.calls[0][0].data.currentStamina).toBe(40)
    expect(tx.minigameSession.create.mock.calls[0][0].data).toMatchObject({
      gameType: 'world_deed', status: 'pending', secretData: { deed: 'camp', pays: true, level: 30, stamina: 10 },
    })
    // A go the hero left open is over.
    expect(tx.minigameSession.updateMany).toHaveBeenCalledWith({
      where: { characterId: 'hero', gameType: 'world_deed', status: 'pending' }, data: { status: 'expired' },
    })
  })

  it('opens a place that has paid today for nothing: no stamina, no pay', async () => {
    const tx = use(makeTx({ paidToday: ['camp'] }))
    const body = await (await post(start, { character_id: 'hero', deed_id: 'camp' })).json()
    expect(body).toMatchObject({ pays: false, stamina_cost: 0, gold: 0, xp: 0, stamina: { current: 50 } })
    expect(tx.character.update).not.toHaveBeenCalled()
    expect(tx.minigameSession.create.mock.calls[0][0].data.secretData).toMatchObject({ pays: false, stamina: 0 })
  })

  it('refuses a hero without the stamina and opens nothing', async () => {
    const tx = use(makeTx({ hero: { user_id: 'me', level: 30, current_stamina: 4, max_stamina: 180, last_stamina_update: new Date() } }))
    const response = await post(start, { character_id: 'hero', deed_id: 'camp' })
    expect(response.status).toBe(400)
    expect(await response.json()).toMatchObject({ error: 'Not enough stamina', currentStamina: 4, required: 10 })
    expect(tx.minigameSession.create).not.toHaveBeenCalled()
  })

  it('refuses a place the hero is too green for, an unknown place and a stranger', async () => {
    use(makeTx({ hero: { user_id: 'me', level: 9, current_stamina: 50, max_stamina: 180, last_stamina_update: new Date() } }))
    expect((await post(start, { character_id: 'hero', deed_id: 'camp' })).status).toBe(403)
    expect((await post(start, { character_id: 'hero', deed_id: 'nowhere' })).status).toBe(400)
    use(makeTx({ hero: { user_id: 'other', level: 30, current_stamina: 50, max_stamina: 180, last_stamina_update: new Date() } }))
    expect((await post(start, { character_id: 'hero', deed_id: 'camp' })).status).toBe(403)
  })

  it('stays shut while the flag is shut', async () => {
    open.mockResolvedValue(false)
    const response = await post(start, { character_id: 'hero', deed_id: 'camp' })
    expect(response.status).toBe(403)
    expect((await response.json()).code).toBe('DEEDS_CLOSED')
    expect(prismaMock.$transaction).not.toHaveBeenCalled()
  })
})

describe('POST /api/world/deeds/finish', () => {
  it('pays a clean win what the go promised and closes the place for the day', async () => {
    const tx = use(makeTx())
    const pay = deedPay(camp, 30)
    const body = await (await post(finish, settle())).json()
    expect(body).toMatchObject({ paid: true, deed_gold: pay.gold, deed_xp: pay.xp, gold: 5000, xp: 900, leveled_up: false })
    expect(grant).toHaveBeenCalledWith(tx, {
      userId: 'me', characterId: 'hero',
      reason: 'world_deed',
      rewards: [{ type: 'gold', quantity: pay.gold }, { type: 'xp', quantity: pay.xp }],
    })
    expect(tx.minigameSession.update.mock.calls[0][0].data).toMatchObject({ status: 'claimed', claimedGold: pay.gold })
    expect(tx.milestoneClaim.rows).toEqual([{ userId: 'me', milestoneLevel: deedPaidMark(camp.mark), claimedAt: expect.any(Date) }])
  })

  it('pays a banked win its share, and never more than a clean one', async () => {
    use(makeTx())
    expect((await (await post(finish, settle({ share: 0.5 }))).json()).deed_gold).toBe(deedPay(camp, 30, 0.5).gold)
    use(makeTx())
    expect((await (await post(finish, settle({ share: 40 }))).json()).deed_gold).toBe(deedPay(camp, 30).gold)
  })

  it('pays the level the go was opened at, not one gained since', async () => {
    use(makeTx({ hero: { user_id: 'me', level: 50 } }))
    expect((await (await post(finish, settle())).json()).deed_gold).toBe(deedPay(camp, 30).gold)
  })

  it('pays nothing for a loss', async () => {
    const tx = use(makeTx())
    const body = await (await post(finish, settle({ win: false }))).json()
    expect(body).toMatchObject({ paid: false, deed_gold: 0, deed_xp: 0 })
    expect(grant).not.toHaveBeenCalled()
    expect(tx.minigameSession.update.mock.calls[0][0].data.status).toBe('lost')
  })

  it('pays nothing when another go has been paid at the place since', async () => {
    const tx = use(makeTx({ paidToday: ['camp'] }))
    const body = await (await post(finish, settle())).json()
    expect(body).toMatchObject({ paid: false, deed_gold: 0 })
    expect(grant).not.toHaveBeenCalled()
    expect(tx.minigameSession.update.mock.calls[0][0].data.status).toBe('played')
  })

  it('pays nothing for a go that was opened for nothing', async () => {
    use(makeTx({ go: goRow({ secretData: { deed: 'camp', pays: false, level: 30, stamina: 0 } }) }))
    expect((await (await post(finish, settle())).json()).paid).toBe(false)
    expect(grant).not.toHaveBeenCalled()
  })

  it('repeats the payout of a settled go without paying again', async () => {
    const tx = use(makeTx({ go: goRow({ status: 'claimed', claimedGold: 130, result: { win: true, share: 1, xp: 65 } }) }))
    const body = await (await post(finish, settle())).json()
    expect(body).toMatchObject({ paid: true, deed_gold: 130, deed_xp: 65 })
    expect(grant).not.toHaveBeenCalled()
    expect(tx.minigameSession.update).not.toHaveBeenCalled()
  })

  it('refuses a go that ran out, another hero\'s go and a row of another game', async () => {
    use(makeTx({ go: goRow({ expiresAt: ago(5) }) }))
    expect((await post(finish, settle())).status).toBe(409)
    use(makeTx({ go: goRow({ characterId: 'someone' }) }))
    expect((await post(finish, settle())).status).toBe(404)
    use(makeTx({ go: goRow({ gameType: 'gold_mine_cart' }) }))
    expect((await post(finish, settle())).status).toBe(404)
    expect(grant).not.toHaveBeenCalled()
  })

  it('refuses a stranger, nonsense and a shut flag', async () => {
    use(makeTx({ hero: { user_id: 'other', level: 30 } }))
    expect((await post(finish, settle())).status).toBe(403)
    use(makeTx())
    expect((await post(finish, { character_id: 'hero', session_id: 'go' })).status).toBe(400)
    open.mockResolvedValue(false)
    expect((await post(finish, settle())).status).toBe(403)
    expect(grant).not.toHaveBeenCalled()
  })

  it('tells of a level gained', async () => {
    use(makeTx())
    grant.mockResolvedValue({
      gold: 5000, gems: 0, xp: 12, level: 31,
      levelUpResult: { leveledUp: true, newLevel: 31, statPointsAwarded: 3, passivePointsAwarded: 1 },
    })
    expect(await (await post(finish, settle())).json()).toMatchObject({
      leveled_up: true, new_level: 31, stat_points_awarded: 3, passive_points_awarded: 1,
    })
  })
})

describe('the Crossroads, a place that is a fight', () => {
  const crossroads = worldDeed('cross')!

  it('opens the go like any place and names who waits', async () => {
    const tx = use(makeTx())
    const response = await post(start, { character_id: 'hero', deed_id: 'cross' })
    const body = await response.json()
    expect(response.status).toBe(200)
    expect(body).toMatchObject({
      session_id: 'new', pays: true, stamina_cost: 10, stamina: { current: 40 }, ...deedPay(crossroads, 30),
      rival: { id: 'rival', character_name: 'Mora', class: 'rogue', origin: 'orc', level: 29, avatar: 'orc-rogue-1', max_hp: 1400 },
    })
    expect(tx.minigameSession.create.mock.calls[0][0].data.secretData).toEqual({
      deed: 'cross', pays: true, level: 30, stamina: 10, rival: 'rival',
    })
    // Never one of the account's own heroes.
    expect(tx.character.findMany.mock.calls[0][0].where).toMatchObject({ id: { not: 'hero' }, userId: { not: 'me' } })
  })

  it('opens nothing and takes nothing when nobody waits', async () => {
    const tx = use(makeTx({ rivals: [] }))
    const response = await post(start, { character_id: 'hero', deed_id: 'cross' })
    expect(response.status).toBe(409)
    expect(tx.character.update).not.toHaveBeenCalled()
    expect(tx.minigameSession.create).not.toHaveBeenCalled()
  })

  it('is fought for nothing while the flag keeps the deeds shut', async () => {
    open.mockResolvedValue(false)
    const tx = use(makeTx())
    const body = await (await post(start, { character_id: 'hero', deed_id: 'cross' })).json()
    expect(body).toMatchObject({ pays: false, stamina_cost: 0, gold: 0, xp: 0, rival: { id: 'rival' } })
    expect(tx.character.update).not.toHaveBeenCalled()
  })

  it('does not take a word that it was won: the fight settles it', async () => {
    const tx = use(makeTx({ go: goRow({ secretData: { deed: 'cross', pays: true, level: 30, stamina: 10, rival: 'rival' } }) }))
    const response = await post(finish, settle())
    expect(response.status).toBe(409)
    expect((await response.json()).code).toBe('DEED_DUEL')
    expect(grant).not.toHaveBeenCalled()
    expect(tx.minigameSession.update).not.toHaveBeenCalled()
  })
})

describe('the ten notches of a place', () => {
  const yesterday = new Date(Date.now() - 48 * 3600 * 1000)
  const climbed = (notch: number, when = yesterday): [string, number, Date] => ['camp', notch, when]
  const on = (notch: number, over = {}) => goRow({ secretData: { deed: 'camp', pays: true, level: 30, stamina: 10, notch, ...over } })

  it('opens a go on a notch that is open, and pays by it', async () => {
    const tx = use(makeTx({ climbed: [climbed(2), climbed(4), climbed(3)] }))
    const body = await (await post(start, { character_id: 'hero', deed_id: 'camp', notch: 4 })).json()
    expect(body).toMatchObject({ notch: 4, climbs: true, gold: deedPay(camp, 30, 1, 4).gold })
    expect(tx.minigameSession.create.mock.calls[0][0].data.secretData).toMatchObject({ deed: 'camp', notch: 4 })
  })

  it('refuses a notch that is not open yet, takes nothing, and refuses nonsense', async () => {
    const tx = use(makeTx({ climbed: [climbed(2)] }))
    expect((await post(start, { character_id: 'hero', deed_id: 'camp', notch: 3 })).status).toBe(409)
    expect(tx.character.update).not.toHaveBeenCalled()
    expect(tx.minigameSession.create).not.toHaveBeenCalled()
    for (const notch of [0, 11, 2.5, '3']) {
      expect((await post(start, { character_id: 'hero', deed_id: 'camp', notch })).status, String(notch)).toBe(400)
    }
  })

  it('an older app names no notch: paid as the first, and it climbs nowhere', async () => {
    use(makeTx())
    expect(await (await post(start, { character_id: 'hero', deed_id: 'camp' })).json()).toMatchObject({ notch: null, climbs: false })
    use(makeTx())
    expect((await (await post(finish, settle())).json()).notch_opened).toBeNull()
  })

  it('a win on the highest open notch opens the next', async () => {
    const tx = use(makeTx({ go: on(3), climbed: [climbed(3)] }))
    const body = await (await post(finish, settle())).json()
    expect(body).toMatchObject({ notch_opened: 4, deed_gold: deedPay(camp, 30, 1, 3).gold })
    expect(tx.minigameSession.update.mock.calls[0][0].data.result).toMatchObject({ win: true, opened: 4 })
    expect(tx.milestoneClaim.rows.map((r) => r.milestoneLevel)).toContain(deedNotchMark(camp.mark, 4))
  })

  it('knows the notches opened before the account kept them', async () => {
    use(makeTx({ climbedOnce: [climbed(2), climbed(3)] }))
    expect((await post(start, { character_id: 'hero', deed_id: 'camp', notch: 3 })).status).toBe(200)
    use(makeTx({ climbedOnce: [climbed(2)] }))
    expect((await post(start, { character_id: 'hero', deed_id: 'camp', notch: 3 })).status).toBe(409)
  })

  it('opens it at a place that has already paid too', async () => {
    use(makeTx({ go: on(1, { pays: false, stamina: 0 }), paidToday: ['camp'] }))
    expect(await (await post(finish, settle())).json()).toMatchObject({ paid: false, notch_opened: 2 })
  })

  it('opens nothing for a loss, a lower notch, a small share, the tenth, or a second time in a day', async () => {
    const opened = async (options: Parameters<typeof makeTx>[0], over = {}) => {
      use(makeTx(options))
      return (await (await post(finish, settle(over))).json()).notch_opened
    }
    expect(await opened({ go: on(1) }, { win: false })).toBeNull()
    expect(await opened({ go: on(2), climbed: [climbed(5)] })).toBeNull()
    expect(await opened({ go: on(1) }, { share: 0.49 })).toBeNull()
    expect(await opened({ go: on(1) }, { share: 0.5 })).toBe(2)
    expect(await opened({ go: on(10), climbed: [climbed(10)] })).toBeNull()
    expect(await opened({ go: on(2), climbed: [climbed(2, new Date())] })).toBeNull()
  })

  it('tells a repeated finish the same', async () => {
    use(makeTx({ go: on(3, {}) && goRow({ status: 'claimed', claimedGold: 90, result: { win: true, share: 1, xp: 40, opened: 4 } }) }))
    expect((await (await post(finish, settle())).json()).notch_opened).toBe(4)
  })

  it('a place with one button has none', async () => {
    const tx = use(makeTx())
    expect(await (await post(start, { character_id: 'hero', deed_id: 'lantern', notch: 1 })).json()).toMatchObject({ notch: null, climbs: false })
    expect(tx.minigameSession.create.mock.calls[0][0].data.secretData).not.toHaveProperty('notch')
  })
})
