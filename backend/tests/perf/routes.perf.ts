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
/// <reference types="vite/client" />
import fs from 'node:fs'
import { afterAll, beforeAll, expect, it, vi } from 'vitest'
import { PrismaClient } from '@prisma/client'
import { NextRequest } from 'next/server'
import { flushAfterResponse } from '@/lib/after-response'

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
// The statements of the call being timed, so a slow route can be read query by query.
let statements: string[] = []
const prisma = new PrismaClient({ datasourceUrl: url, log: [{ emit: 'event', level: 'query' }] })
prisma.$on('query', (event: { query: string }) => {
  queries += 1
  statements.push(event.query.replace(/"public"\./g, '').replace(/\s+/g, ' ').slice(0, 150))
})
// The routes take their client from here (src/lib/prisma.ts).
;(globalThis as unknown as { prisma: PrismaClient }).prisma = prisma

type Handler = (req: NextRequest, ctx: { params: Promise<Record<string, string>> }) => Promise<Response>
type Case = { name: string; call: () => Promise<Response>; before?: () => Promise<void> }
type Row = { name: string; status: number; coldMs: number; coldQueries: number; medianMs: number; p95Ms: number; queries: number; bytes: number; error?: string; sql?: string[] }

const request = (path: string, body?: unknown) =>
  new NextRequest(`http://bench.local/api/${path}`, {
    method: body === undefined ? 'GET' : 'POST',
    headers: { authorization: 'Bearer bench', 'content-type': 'application/json' },
    body: body === undefined ? undefined : JSON.stringify(body),
  })

// Every route file, loaded on first use (a plain `import()` with a variable only sees one folder deep).
const routeFiles = import.meta.glob<Record<string, Handler>>('../../src/app/api/**/route.ts')
const route = async (path: string, method: 'GET' | 'POST') => {
  const load = routeFiles[`../../src/app/api/${path}/route.ts`]
  if (!load) throw new Error(`no route file for ${path}`)
  const handler = (await load())[method]
  if (!handler) throw new Error(`${path} has no ${method}`)
  return handler
}

const none = { params: Promise.resolve({}) }
const quantile = (sorted: number[], q: number) => sorted[Math.min(sorted.length - 1, Math.floor(sorted.length * q))]

let heroId = ''
const rows: Row[] = []

async function measure(test: Case): Promise<Row> {
  // Work a route leaves for after its answer (afterResponse) is let finish
  // between calls, outside the clock, so it is not billed to the next one.
  await test.before?.()
  await flushAfterResponse()
  queries = 0
  let start = performance.now()
  const first = await test.call()
  const text = await first.text()
  const row: Row = {
    name: test.name, status: first.status, coldMs: performance.now() - start, coldQueries: queries,
    medianMs: 0, p95Ms: 0, queries: 0, bytes: Buffer.byteLength(text),
  }
  if (first.status >= 400) {
    row.error = text.slice(0, 160)
    console.log(`[perf] ${test.name} answered ${first.status}: ${row.error}`)
  }
  for (let i = 0; i < 3; i++) { await test.before?.(); await (await test.call()).text(); await flushAfterResponse() }
  const times: number[] = []
  for (let i = 0; i < RUNS; i++) {
    await test.before?.()
    await flushAfterResponse()
    queries = 0
    statements = []
    start = performance.now()
    const answer = await test.call()
    await answer.text()
    times.push(performance.now() - start)
    row.queries = queries
    row.status = answer.status
    row.sql = [...statements]
  }
  await flushAfterResponse()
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
      data: items.map((item: { id: string }) => ({ characterId: heroId, itemId: item.id, upgradeLevel: 0, durability: 100, maxDurability: 100 })),
    })
  }
})

afterAll(async () => {
  if (rows.length > 0) {
    fs.writeFileSync(OUT, JSON.stringify({ runs: RUNS, rows: rows.map((row) => ({ ...row, sql: undefined })) }, null, 1))
    fs.writeFileSync(OUT.replace(/\.json$/, '.sql.txt'), rows.map((r) => `## ${r.name} (${r.queries})\n${(r.sql ?? []).map((q, i) => `${String(i + 1).padStart(3)}  ${q}`).join('\n')}`).join('\n\n'))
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

  // A whole fight, as the arena plays it: open, throw until one falls, settle.
  const post = async (path: string, body: unknown) => {
    const handler = await route(path, 'POST')
    await flushAfterResponse()
    queries = 0
    statements = []
    const start = performance.now()
    const answer = await handler(request(path, body), none)
    const text = await answer.text()
    return { ms: performance.now() - start, queries, status: answer.status, bytes: Buffer.byteLength(text), json: JSON.parse(text || '{}'), sql: [...statements] }
  }
  type Sample = Awaited<ReturnType<typeof post>>
  const fight: Record<string, Sample[]> = { 'POST pvp/match/start': [], 'POST pvp/dice/act': [], 'POST pvp/dice/resolve': [], 'POST pvp/match/complete': [] }
  try {
    const list = await (await (await route('pvp/opponents', 'GET'))(request(`pvp/opponents?character_id=${heroId}`), none)).json()
    const rivals: Array<{ id: string }> = list.opponents ?? []
    const rival = rivals.find((r) => !r.id.startsWith('npc_')) ?? rivals[0]
    if (!rival) throw new Error('the arena is empty')
    const FIGHTS = Math.max(6, Math.round(RUNS / 2))
    for (let i = 0; i < FIGHTS; i++) {
      const hero = await prisma.character.findUniqueOrThrow({ where: { id: heroId }, select: { maxHp: true, maxStamina: true } })
      await prisma.character.update({
        where: { id: heroId },
        data: { currentHp: hero.maxHp, lastHpUpdate: new Date(), currentStamina: hero.maxStamina, lastStaminaUpdate: new Date(), freePvpToday: 0 },
      })
      const opened = await post('pvp/match/start', { character_id: heroId, opponent_id: rival.id })
      fight['POST pvp/match/start'].push(opened)
      if (opened.status >= 400) throw new Error(`start answered ${opened.status}: ${JSON.stringify(opened.json).slice(0, 160)}`)
      let round: number = opened.json.dice?.round ?? 1
      for (let turn = 0; turn < 80; turn++) {
        // Every other fight the hero rerolls his guard die first, when he can pay for it.
        if (i % 2 === 1 && turn === 0) {
          const acted = await post('pvp/dice/act', { match_id: opened.json.match_id, round, action: { type: 'reroll', die: 'd' } })
          if (acted.status < 400) fight['POST pvp/dice/act'].push(acted)
        }
        const thrown = await post('pvp/dice/resolve', { match_id: opened.json.match_id, round })
        fight['POST pvp/dice/resolve'].push(thrown)
        if (thrown.status >= 400) throw new Error(`resolve answered ${thrown.status}: ${JSON.stringify(thrown.json).slice(0, 160)}`)
        if (thrown.json.match_finished) break
        round = thrown.json.dice.round
      }
      const settled = await post('pvp/match/complete', { match_id: opened.json.match_id })
      fight['POST pvp/match/complete'].push(settled)
      if (settled.status >= 400) throw new Error(`complete answered ${settled.status}: ${JSON.stringify(settled.json).slice(0, 160)}`)
    }
  } catch (error) {
    console.log(`[perf] the fight stopped: ${error instanceof Error ? error.message : String(error)}`)
  }
  for (const [name, samples] of Object.entries(fight)) {
    if (samples.length === 0) { rows.push({ name, status: 599, coldMs: 0, coldQueries: 0, medianMs: 0, p95Ms: 0, queries: 0, bytes: 0, error: 'never ran' }); continue }
    const warm = (samples.length > 3 ? samples.slice(1) : samples)
    const times = warm.map((x) => x.ms).sort((a, b) => a - b)
    const counts = warm.map((x) => x.queries).sort((a, b) => a - b)
    rows.push({
      name, status: samples[samples.length - 1].status, coldMs: samples[0].ms, coldQueries: samples[0].queries,
      medianMs: quantile(times, 0.5), p95Ms: quantile(times, 0.95), queries: quantile(counts, 0.5), bytes: samples[samples.length - 1].bytes,
      sql: samples[samples.length - 1].sql,
    })
  }

  for (const test of cases) {
    try {
      rows.push(await measure(test))
    } catch (error) {
      const message = error instanceof Error ? error.message.split('\n').filter(Boolean).slice(-1)[0] : String(error)
      rows.push({ name: test.name, status: 599, coldMs: 0, coldQueries: 0, medianMs: 0, p95Ms: 0, queries: 0, bytes: 0, error: message })
      console.log(`[perf] ${test.name} threw: ${message}`)
    }
  }
  expect(rows.length).toBe(cases.length + 4)
})
