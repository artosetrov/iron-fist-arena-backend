/**
 * The fights from before the dice table answer nobody while dice combat is on
 * (lib/game/old-fights.ts), and the routes that no app calls are gone for good.
 */
import { afterEach, describe, expect, it, vi } from 'vitest'
import { makeNextRequest } from '../helpers/next-request'

const { auth } = vi.hoisted(() => ({ auth: vi.fn(async () => null) }))
vi.mock('@/lib/auth', () => ({ getAuthUser: auth }))
vi.mock('@/lib/prisma', () => ({ prisma: {} }))

import { POST as dungeonFight } from '@/app/api/dungeons/fight/route'
import { POST as runFight } from '@/app/api/dungeons/run/[id]/fight/route'
import { POST as prepare } from '@/app/api/pvp/prepare/route'
import { POST as resolve } from '@/app/api/pvp/resolve/route'
import { POST as revenge } from '@/app/api/pvp/revenge/[id]/route'
import { POST as arenaFight } from '@/app/api/pvp/fight/route'
import { POST as rushStart } from '@/app/api/dungeon-rush/start/route'
import { POST as coinsStart } from '@/app/api/minigames/gold-mine/slot-minigame/start/route'
import { POST as coinsSubmit } from '@/app/api/minigames/gold-mine/slot-minigame/submit/route'
import { POST as guildChallenge } from '@/app/api/guild-challenge/route'

type Route = (req: never, ctx: never) => Promise<Response>
const call = (route: unknown) => (route as Route)(
  makeNextRequest('http://localhost/api', { method: 'POST', body: '{}' }) as never, { params: Promise.resolve({ id: 'x' }) } as never)

afterEach(() => { vi.unstubAllEnvs(); auth.mockClear() })

describe('old fights', () => {
  const OLD = { dungeonFight, runFight, prepare, resolve, revenge }

  it.each(Object.entries(OLD))('%s is shut while dice combat is on', async (_name, route) => {
    const response = await call(route)
    expect(response.status).toBe(410)
    expect((await response.json()).code).toBe('OLD_FIGHT')
    expect(auth).not.toHaveBeenCalled()
  })

  it.each(Object.entries(OLD))('%s is back when dice combat is switched off', async (_name, route) => {
    vi.stubEnv('INTERACTIVE_COMBAT_V1', 'false')
    expect((await call(route)).status).toBe(401)
  })

  it.each(Object.entries({ arenaFight, rushStart, coinsStart, coinsSubmit, guildChallenge }))('%s is retired', async (_name, route) => {
    const response = await call(route)
    expect(response.status).toBe(410)
    expect((await response.json()).code).toBe('GONE')
  })
})
