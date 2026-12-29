/**
 * How long the server takes to answer, and how many trips to the database it
 * makes on the way. Real route handlers against a real Postgres; only the
 * sign-in check and the request limiter are stood in for, since they talk to
 * services the bench does not have.
 *
 *   PERF_DATABASE_URL=postgres://… npx vitest run --config vitest.perf.config.ts
 *
 * Writes PERF_OUT (default perf-result.json): per route the first answer of a
 * fresh process ("cold"), then median and p95 of PERF_RUNS warm answers and
 * the queries of one warm answer.
 */
import fs from 'node:fs'
import { afterAll, beforeAll, expect, it, vi } from 'vitest'
import { PrismaClient } from '@prisma/client'
import { NextRequest } from 'next/server'

const h = vi.hoisted(() => ({
  user: { id: '00000000-0000-4000-8000-0000000be9c4', email: 'bench@perf.local' },
}))

vi.mock('@/lib/auth', async (original) => ({
  ...(await original<object>()),
  getAuthUser: async () => h.user,
  getSupabaseAuthUser: async () => h.user,
}))
vi.mock('@/lib/rate-limit', async (original) => ({
  ...(await original<object>()),
  rateLimit: async () => true,
  shopRateLimit: async () => true,
  checkRateLimit: async (_key: string, limit: number) => ({ allowed: true, limit, remaining: limit, resetAt: Date.now() + 60_000 }),
}))

const url = process.env.PERF_DATABASE_URL
const RUNS = Number(process.env.PERF_RUNS ?? 25)
const OUT = process.env.PERF_OUT ?? 'perf-result.json'

let queries = 0
const prisma = new PrismaClient({ datasourceUrl: url, log: [{ emit: 'event', level: 'query' }] })
prisma.$on('query', () => { queries += 1 })
// The routes take their client from here (src/lib/prisma.ts).
;(globalThis as unknown as { prisma: PrismaClient }).prisma = prisma

type Handler = (req: NextRequest, ctx: { params: Promise<Record<string, string>> }) => Promise<Response>
type Case = { name: string; call: () => Promise<Response>; before?: () => Promise<void> }
type Row = { name: string; status: number; coldMs: number; coldQueries: number; medianMs: number; p95Ms: number; queries: number; bytes: number }

const request = (path: string, body?: unknown) =>
  new NextRequest(`http://bench.local/api/${path}`, {
    method: body === undefined ? 'GET' : 'POST',
    headers: { authorization: 'Bearer bench', 'content-type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  })

const route = async (path: string, method: 'GET' | 'POST') =>
  ((await import(`../../src/app/api/${path}/route.ts`)) as Record<string, Handler>)[method]

const none = { params: Promise.resolve({}) }
const quantile = (sorted: number[], q: number) => sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * q))]

let heroId = ''
const rows: Row[] = []

async function measure(test: Case): Promise<Row> {
  await test.before?.()
  queries = 0
  let start = performance.now()
  const first = await test.call()
  const text = await first.text()
  const row: Row = {
    name: test.name, status: first.status, coldMs: performance.now() - start, coldQueries: queries,
    medianMs: 0, p95Ms: 0, queries: 0, bytes: Buffer.byteLength(text),
  }
  for (let i = 0; i < 3; i++) { await test.before?.(); await (await test.call()).text() }
  const times: number[] = []
  for (let i = 0; i < RUNS; i++) {
    await test.before?.()
    queries = 0
    start = performance.now()
    const answer = await test.call()
    await answer.text()
    times.push(performance.now() - start)
    row.queries = queries
    row.status = answer.status
  }
  times.sort((a, b) => a - b)
  row.medianMs = quantile(times, 0.5)
  row.p95Ms = quantile(times, 0.95)
  return row
}

beforeAll(async () => {
  if (!url) return
  await prisma.user.upsert({
    where: { id: h.user.id },
    create: { id: h.user.id, email: h.user.email, authProvider: 'email', gold: 250_000, gems: 5_000 },
    update: { gold: 250_000, gems: 5_000 },
  })
  let hero = await prisma.character.findFirst({ where: { userId: h.user.id }, select: { id: true } })
  if (!hero) {
    const create = await route('characters', 'POST')
    const made = await create(request('characters', { character_name: 'BenchHero', class: 'warrior', origin: 'human', gender: 'male' }), none)
    expect(made.status, await made.clone().text()).toBeLessThan(300)
    hero = await prisma.character.findFirstOrThrow({ where: { userId: h.user.id }, select: { id: true } })
  }
  heroId = hero.id
  // A hero in the middle of the game: every building open, a bag with things in it.
  await prisma.character.update({ where: { id: heroId }, data: { level: 20, tutorialCompleted: true, currentStamina: 120, pvpWins: 30, pvpLosses: 20 } })
  if ((await prisma.equipmentInventory.count({ where: { characterId: heroId } })) < 20) {
    const items = await prisma.item.findMany({ where: { itemLevel: { lte: 20 } }, select: { id: true }, take: 24 })
    await prisma.equipmentInventory.createMany({
      data: items.map((item) => ({ characterId: heroId, itemId: item.id, upgradeLevel: 0, durability: 100, maxDurability: 100 })),
    })
  }
})

afterAll(async () => {
  if (rows.length > 0) {
    fs.writeFileSync(OUT, JSON.stringify({ runs: RUNS, rows }, null, 1))
    const cell = (v: number) => v.toFixed(1).padStart(8)
    console.log(['route'.padEnd(34), 'status', '  cold ms', 'cold q', '  median', '     p95', 'queries', '  bytes'].join(' '))
    for (const r of rows) {
      console.log([r.name.padEnd(34), String(r.status).padStart(6), cell(r.coldMs), String(r.coldQueries).padStart(6),
        cell(r.medianMs), cell(r.p95Ms), String(r.queries).padStart(7), String(r.bytes).padStart(7)].join(' '))
    }
  }
  await prisma.$disconnect()
})

it.runIf(Boolean(url))('times the routes a session leans on', async () => {
  const get = (name: string, path: string, query = `character_id=${heroId}`): Case => ({
    name, call: async () => (await route(path, 'GET'))(request(`${path}?${query}`), none),
  })
  const cases: Case[] = [
    // Launch.
    get('GET game/init', 'game/init'),
    get('GET characters', 'characters', ''),
    get('GET appearances', 'appearances', ''),
    // What the hub and its buildings ask for.
    get('GET quests/daily', 'quests/daily'),
    get('GET quests/story', 'quests/story'),
    get('GET tutorial', 'tutorial'),
    get('GET social/status', 'social/status'),
    get('GET social/challenges', 'social/challenges'),
    get('GET mail/unread-count', 'mail/unread-count'),
    get('GET battle-pass', 'battle-pass'),
    get('GET achievements', 'achievements'),
    get('GET daily-login', 'daily-login'),
    get('GET minigames/gold-mine/status', 'minigames/gold-mine/status'),
    get('GET shop/items', 'shop/items'),
    get('GET shop/offers', 'shop/offers'),
    get('GET inventory', 'inventory'),
    get('GET dungeons', 'dungeons'),
    get('GET dungeons/list', 'dungeons/list'),
    get('GET world/deeds', 'world/deeds'),
    get('GET world/beasts', 'world/beasts'),
    get('GET leaderboard', 'leaderboard', `character_id=${heroId}&limit=50`),
    // The arena.
    get('GET pvp/opponents', 'pvp/opponents'),
    get('GET pvp/history', 'pvp/history', `character_id=${heroId}&limit=20`),
    get('GET pvp/revenge', 'pvp/revenge'),
  ]

  // A tap that changes something: put a thing on, take it off.
  const piece = await prisma.equipmentInventory.findFirst({
    where: { characterId: heroId, item: { itemType: { in: ['helmet', 'chest', 'boots', 'gloves'] } } },
    select: { id: true },
  })
  if (piece) {
    const body = { character_id: heroId, inventory_id: piece.id }
    cases.push({
      name: 'POST inventory/equip',
      before: async () => { await (await (await route('inventory/unequip', 'POST'))(request('inventory/unequip', body), none)).text() },
      call: async () => (await route('inventory/equip', 'POST'))(request('inventory/equip', body), none),
    })
    cases.push({
      name: 'POST inventory/unequip',
      before: async () => { await (await (await route('inventory/equip', 'POST'))(request('inventory/equip', body), none)).text() },
      call: async () => (await route('inventory/unequip', 'POST'))(request('inventory/unequip', body), none),
    })
  }

  for (const test of cases) {
    try {
      rows.push(await measure(test))
    } catch (error) {
      rows.push({ name: test.name, status: 599, coldMs: 0, coldQueries: 0, medianMs: 0, p95Ms: 0, queries: 0, bytes: 0 })
      console.error(`[perf] ${test.name} threw`, error)
    }
  }
  expect(rows.length).toBe(cases.length)
})
