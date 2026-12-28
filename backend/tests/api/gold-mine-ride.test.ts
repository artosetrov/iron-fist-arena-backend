import { beforeEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { auth, store, slots, prismaMock } = vi.hoisted(() => ({
  auth: vi.fn(),
  store: { loadRideHistory: vi.fn(), openSecretChest: vi.fn(), countRidesToday: vi.fn(), markRideUsed: vi.fn() },
  slots: vi.fn(),
  prismaMock: { $transaction: vi.fn() },
}))
vi.mock('@/lib/auth', () => ({ getAuthUser: auth }))
vi.mock('@/lib/prisma', () => ({ prisma: prismaMock }))
vi.mock('@/lib/game/gold-mine', () => ({ buildSlotsArray: slots }))
vi.mock('@/lib/game/item-balance', () => ({ loadItemPowerContext: vi.fn(async () => ({})) }))
vi.mock('@/lib/game/live-config', () => ({ getGoldMineConfig: vi.fn(async () => ({ RIDES_PER_DAY: 3 })) }))
vi.mock('@/lib/game/runaway-cart-store', () => store)

import { POST as start } from '@/app/api/minigames/gold-mine/ride/start/route'
import { POST as finish } from '@/app/api/minigames/gold-mine/ride/finish/route'

const secret = { wall: true, tier: 'gold', gold: 40 }
const ago = (seconds: number) => new Date(Date.now() - seconds * 1000)
const CHEST = { tier: 'gold', gold: 40, consumable: null, item: null }

function rideRow(over: Record<string, unknown> = {}) {
  return {
    id: 'ride', characterId: 'hero', gameType: 'gold_mine_cart', status: 'pending', secretData: secret,
    createdAt: ago(65), expiresAt: ago(-300), claimedGold: null, claimedGems: null, result: null, ...over,
  }
}

function makeTx(options: { ride?: Record<string, unknown> | null; cart?: Record<string, unknown> | null } = {}) {
  const cart = options.cart === undefined
    ? { id: 'cart', reward: 70, minigame_played_at: null, minigame_session_id: null }
    : options.cart
  return {
    character: { findUnique: vi.fn(async () => ({ userId: 'me', level: 20, prestigeLevel: 0, goldMineSlots: 1 })) },
    $queryRawUnsafe: vi.fn(async () => (cart ? [cart] : [])),
    minigameSession: {
      findUnique: vi.fn(async () => (options.ride === undefined ? rideRow() : options.ride)),
      create: vi.fn(async ({ data }) => ({ id: 'new', ...data })),
      update: vi.fn(),
    },
    goldMineSession: { update: vi.fn() },
    user: { update: vi.fn(), findUniqueOrThrow: vi.fn(async () => ({ gold: 1000, gems: 5 })) },
  }
}

function use(tx: ReturnType<typeof makeTx>) {
  prismaMock.$transaction.mockImplementation(async (run: (t: unknown) => unknown) => run(tx))
  return tx
}
const post = (route: typeof start, body: unknown) =>
  route(makeNextRequest('http://localhost/api', { method: 'POST', body: JSON.stringify(body) }) as never)
const claim = (over = {}) => ({
  character_id: 'hero', slot_index: 0, session_id: 'ride', depth: 3, gold_carried: 120, tipped: false,
  gem: true, wall_broken: true, ...over,
})

beforeEach(() => {
  vi.clearAllMocks()
  auth.mockResolvedValue({ id: 'me' })
  slots.mockResolvedValue([])
  store.loadRideHistory.mockResolvedValue({ found: 3, sinceGear: 3, best: 120 })
  store.openSecretChest.mockResolvedValue(CHEST)
  store.countRidesToday.mockResolvedValue(0)
})

describe('ride/start', () => {
  it('opens a ride and tells the wall, never the chest', async () => {
    const tx = use(makeTx())
    const response = await post(start, { character_id: 'hero', slot_index: 0 })
    const body = await response.json()
    expect(response.status).toBe(200)
    expect(body.ride).toMatchObject({ id: 'new', slot_index: 0, max_gold: 150 })
    expect(typeof body.ride.secret_wall).toBe('boolean')
    expect(JSON.stringify(body)).not.toContain('tier')
    expect(tx.goldMineSession.update).toHaveBeenCalled()
  })

  it('gives a dropped ride the same tunnel, not a new roll', async () => {
    const tx = use(makeTx({
      cart: { id: 'cart', reward: 70, minigame_played_at: null, minigame_session_id: 'ride' },
      ride: rideRow({ expiresAt: ago(5) }),
    }))
    await post(start, { character_id: 'hero', slot_index: 0 })
    expect(tx.minigameSession.create.mock.calls[0][0].data.secretData).toEqual(secret)
  })

  it('refuses the fourth ride of the day, counting the ones still open', async () => {
    const tx = use(makeTx())
    store.countRidesToday.mockResolvedValue(3)
    const response = await post(start, { character_id: 'hero', slot_index: 0 })
    expect(response.status).toBe(409)
    expect((await response.json()).error).toBe('No rides left today')
    expect(store.countRidesToday).toHaveBeenCalledWith(tx, 'me', expect.any(Date), { open: true })
    expect(tx.minigameSession.create).not.toHaveBeenCalled()
  })

  it('lets a player back into a running ride when the day is used up', async () => {
    use(makeTx({ cart: { id: 'cart', reward: 70, minigame_played_at: null, minigame_session_id: 'ride' } }))
    store.countRidesToday.mockResolvedValue(3)
    const response = await post(start, { character_id: 'hero', slot_index: 0 })
    expect(response.status).toBe(200)
    expect((await response.json()).ride.id).toBe('ride')
  })

  it('refuses a second ride on one cart', async () => {
    use(makeTx({ cart: { id: 'cart', reward: 70, minigame_played_at: new Date(), minigame_session_id: null } }))
    expect((await post(start, { character_id: 'hero', slot_index: 0 })).status).toBe(409)
  })
})

describe('ride/finish', () => {
  it('pays gold, the gem and the chest once', async () => {
    const tx = use(makeTx())
    const body = await (await post(finish, claim())).json()
    expect(body).toMatchObject({ ride_gold: 120, ride_gems: 1, chest: CHEST, chests_since_gear: 3 })
    expect(tx.user.update).toHaveBeenCalledWith({
      where: { id: 'me' }, data: { gold: { increment: 120 }, gems: { increment: 1 }, walletReason: 'mine_ride', walletCharacterId: expect.any(String) },
    })
    // Written down against the account's day, once.
    expect(store.markRideUsed).toHaveBeenCalledTimes(1)
    expect(store.markRideUsed).toHaveBeenCalledWith(tx, 'me', expect.any(Date))
  })

  it('pays no chest the server did not hide', async () => {
    use(makeTx({ ride: rideRow({ secretData: { ...secret, wall: false } }) }))
    expect((await (await post(finish, claim())).json()).chest).toBeNull()
    expect(store.openSecretChest).not.toHaveBeenCalled()
  })

  it('repeats the payout of a settled ride without paying again', async () => {
    const tx = use(makeTx({
      ride: rideRow({ status: 'claimed', claimedGold: 120, claimedGems: 1, result: { chest: 'gold', payout: CHEST } }),
    }))
    const body = await (await post(finish, claim())).json()
    expect(body).toMatchObject({ ride_gold: 120, ride_gems: 1, chest: CHEST })
    expect(tx.user.update).not.toHaveBeenCalled()
    expect(store.markRideUsed).not.toHaveBeenCalled()
    expect(store.openSecretChest).not.toHaveBeenCalled()
  })

  it('refuses a three-depth ride that took ten seconds', async () => {
    use(makeTx({ ride: rideRow({ createdAt: ago(10) }) }))
    expect((await post(finish, claim())).status).toBe(400)
  })

  it('refuses somebody else\'s character and nonsense', async () => {
    use(makeTx())
    auth.mockResolvedValue({ id: 'other' })
    expect((await post(finish, claim())).status).toBe(403)
    auth.mockResolvedValue({ id: 'me' })
    expect((await post(finish, claim({ depth: 7 }))).status).toBe(400)
  })
})
