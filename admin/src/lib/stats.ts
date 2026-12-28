import 'server-only'
import { cache } from 'react'
import { Prisma } from '@prisma/client'
import { prisma } from './prisma'
import { TZ } from './ru'

/**
 * Every figure the panel shows about players is computed here from real rows.
 * Real players only. Two groups are left out:
 *  - the 150 arena bots, users with auth_provider = 'bot';
 *  - our own accounts: staff roles, and any account marked "свой" on its card.
 * The mark lives in the journal (admin_logs, action 'mark_own'): the newest
 * entry for a user wins, and no config restore can lose it. The game reads it in
 * one place: whose sandbox purchases count (backend/src/lib/iap-sandbox.ts).
 * Days are Florida days; timestamps are stored in UTC without a zone.
 */
const BOT = Prisma.sql`u.auth_provider IS NOT DISTINCT FROM 'bot'`
const OWN_IDS = Prisma.sql`(
  SELECT o.id FROM users o
  LEFT JOIN (SELECT DISTINCT ON (target) target, details->>'own' AS own FROM admin_logs WHERE action = 'mark_own' ORDER BY target, created_at DESC) mark ON mark.target = o.id
  WHERE COALESCE(mark.own = 'true', COALESCE(o.role, 'player') <> 'player'))`
const HUMAN = Prisma.sql`NOT (${BOT})`
const OWN = Prisma.sql`(${HUMAN} AND u.id IN ${OWN_IDS})`
const PEOPLE = Prisma.sql`(${HUMAN} AND u.id NOT IN ${OWN_IDS})`
/** Fights `m` started by a real player. */
const FOUGHT_BY_PEOPLE = Prisma.sql`m.player1_id IN (SELECT c.id FROM characters c JOIN users u ON u.id = c.user_id WHERE ${PEOPLE})`

/** Ids of real players, for the pages that count through Prisma models. */
export const getRealPlayerIds = cache(async () => (await prisma.$queryRaw<{ id: string }[]>(Prisma.sql`SELECT u.id FROM users u WHERE ${PEOPLE}`)).map((r) => r.id))

export async function isOwnAccount(userId: string) {
  return (await one<{ n: number }>(Prisma.sql`SELECT count(*)::int AS n FROM users u WHERE u.id = ${userId} AND ${OWN}`)).n > 0
}
const localDay = (column: Prisma.Sql) => Prisma.sql`((${column} AT TIME ZONE 'UTC') AT TIME ZONE ${TZ})::date`
const TODAY = Prisma.sql`(now() AT TIME ZONE ${TZ})::date`
/** Florida midnight `days` days ago, back in the stored UTC form. Keeps created_at indexes usable. */
const since = (days: number) => Prisma.sql`(((${TODAY} - ${days}::int)::timestamp AT TIME ZONE ${TZ}) AT TIME ZONE 'UTC')`

const one = async <T>(sql: Prisma.Sql): Promise<T> => (await prisma.$queryRaw<T[]>(sql))[0]

/** Days on which a person did anything the game recorded. */
const ACTIVITY = Prisma.sql`
  SELECT e.user_id, ${localDay(Prisma.sql`e.created_at`)} AS day FROM analytics_events e WHERE e.user_id IS NOT NULL
  UNION
  SELECT c.user_id, ${localDay(Prisma.sql`m.played_at`)} AS day FROM pvp_matches m JOIN characters c ON c.id = m.player1_id`

export async function getPulse() {
  return one<{
    today: number; yesterday: number; week: number; month: number
    new7: number; new30: number; gold: number; topGold: number; purchases: number; iapStarted: number
    fightsToday: number; fightsYesterday: number; arenaToday: number; arenaYesterday: number
  }>(Prisma.sql`
    WITH act AS (${ACTIVITY}), a AS (SELECT act.* FROM act JOIN users u ON u.id = act.user_id WHERE ${PEOPLE}),
    m AS (SELECT ${localDay(Prisma.sql`played_at`)} AS day, COALESCE(opponent_type, 'pvp') AS kind FROM pvp_matches m WHERE played_at >= ${since(1)} AND ${FOUGHT_BY_PEOPLE})
    SELECT
      (SELECT count(DISTINCT user_id) FROM a WHERE day = ${TODAY})::int AS today,
      (SELECT count(DISTINCT user_id) FROM a WHERE day = ${TODAY} - 1)::int AS yesterday,
      (SELECT count(DISTINCT user_id) FROM a WHERE day > ${TODAY} - 7)::int AS week,
      (SELECT count(DISTINCT user_id) FROM a WHERE day > ${TODAY} - 30)::int AS month,
      (SELECT count(*) FROM users u WHERE ${PEOPLE} AND u.created_at >= ${since(6)})::int AS new7,
      (SELECT count(*) FROM users u WHERE ${PEOPLE} AND u.created_at >= ${since(29)})::int AS new30,
      (SELECT COALESCE(sum(u.gold), 0) FROM users u WHERE ${PEOPLE})::float8 AS gold,
      (SELECT COALESCE(max(u.gold), 0) FROM users u WHERE ${PEOPLE})::float8 AS "topGold",
      (SELECT count(*) FROM iap_transactions t JOIN users u ON u.id = t.user_id WHERE t.status = 'verified' AND ${PEOPLE})::int AS purchases,
      (SELECT count(*) FROM analytics_events e JOIN users u ON u.id = e.user_id WHERE e.name = 'iap_started' AND ${PEOPLE})::int AS "iapStarted",
      (SELECT count(*) FROM m WHERE day = ${TODAY})::int AS "fightsToday",
      (SELECT count(*) FROM m WHERE day = ${TODAY} - 1)::int AS "fightsYesterday",
      (SELECT count(*) FROM m WHERE day = ${TODAY} AND kind = 'pvp')::int AS "arenaToday",
      (SELECT count(*) FROM m WHERE day = ${TODAY} - 1 AND kind = 'pvp')::int AS "arenaYesterday"`)
}

export function getFightDays(days = 14) {
  return prisma.$queryRaw<{ day: string; arena: number; pve: number; bot: number }[]>(Prisma.sql`
    SELECT to_char(d.day, 'YYYY-MM-DD') AS day,
      count(m.id) FILTER (WHERE COALESCE(m.opponent_type, 'pvp') = 'pvp')::int AS arena,
      count(m.id) FILTER (WHERE m.opponent_type NOT IN ('pvp', 'bot'))::int AS pve,
      count(m.id) FILTER (WHERE m.opponent_type = 'bot')::int AS bot
    FROM generate_series(${TODAY} - ${days - 1}::int, ${TODAY}, interval '1 day') AS d(day)
    LEFT JOIN pvp_matches m ON m.played_at >= ${since(days)} AND ${FOUGHT_BY_PEOPLE} AND ${localDay(Prisma.sql`m.played_at`)} = d.day::date
    GROUP BY 1 ORDER BY 1`)
}

/** People per screen over `days` days. Screens with parameters are folded into one name. */
export function getScreens(days = 30) {
  return prisma.$queryRaw<{ screen: string; people: number }[]>(Prisma.sql`
    SELECT split_part(e.props->>'screen', '(', 1) AS screen, count(DISTINCT e.user_id)::int AS people
    FROM analytics_events e JOIN users u ON u.id = e.user_id
    WHERE e.name = 'screen_view' AND ${PEOPLE} AND e.created_at >= ${since(days - 1)}
    GROUP BY 1 ORDER BY 2 DESC, 1`)
}

/** People who opened any screen of each building. */
export async function getBuildings(map: Record<string, string[]>, days = 30): Promise<Record<string, number>> {
  const pairs = Object.entries(map).flatMap(([building, screens]) => screens.map((screen) => ({ building, screen })))
  const rows = await prisma.$queryRaw<{ building: string; people: number }[]>(Prisma.sql`
    SELECT b.building, count(DISTINCT u.id)::int AS people
    FROM (VALUES ${Prisma.join(pairs.map((p) => Prisma.sql`(${p.building}, ${p.screen})`))}) AS b(building, screen)
    JOIN analytics_events e ON e.name = 'screen_view' AND split_part(e.props->>'screen', '(', 1) = b.screen AND e.created_at >= ${since(days - 1)}
    JOIN users u ON u.id = e.user_id AND ${PEOPLE}
    GROUP BY 1`)
  return Object.fromEntries(rows.map((r) => [r.building, r.people]))
}

export async function getJourney(days: number | null) {
  const cohort = Prisma.sql`SELECT u.id, ${localDay(Prisma.sql`u.created_at`)} AS born FROM users u WHERE ${PEOPLE} ${days ? Prisma.sql`AND u.created_at >= ${since(days - 1)}` : Prisma.empty}`
  const [funnel, retention] = await Promise.all([
    one<{ joined: number; hero: number; login: number; fight: number; days2: number; level5: number }>(Prisma.sql`
      WITH c AS (${cohort}), act AS (${ACTIVITY})
      SELECT count(*)::int AS joined,
        count(*) FILTER (WHERE EXISTS (SELECT 1 FROM characters h WHERE h.user_id = c.id))::int AS hero,
        count(*) FILTER (WHERE EXISTS (SELECT 1 FROM characters h WHERE h.user_id = c.id AND h.daily_bonus_date IS NOT NULL)
          OR EXISTS (SELECT 1 FROM analytics_events e WHERE e.user_id = c.id AND e.name = 'daily_login'))::int AS login,
        count(*) FILTER (WHERE EXISTS (SELECT 1 FROM pvp_matches m JOIN characters h ON h.id = m.player1_id WHERE h.user_id = c.id))::int AS fight,
        count(*) FILTER (WHERE (SELECT count(DISTINCT act.day) FROM act WHERE act.user_id = c.id) >= 2)::int AS days2,
        count(*) FILTER (WHERE EXISTS (SELECT 1 FROM characters h WHERE h.user_id = c.id AND h.level >= 5))::int AS level5
      FROM c`),
    prisma.$queryRaw<{ day: number; eligible: number; returned: number }[]>(Prisma.sql`
      WITH c AS (${cohort}), act AS (${ACTIVITY})
      SELECT n.day::int AS day,
        count(c.id) FILTER (WHERE c.born + n.day <= ${TODAY})::int AS eligible,
        count(c.id) FILTER (WHERE c.born + n.day <= ${TODAY} AND EXISTS (SELECT 1 FROM act WHERE act.user_id = c.id AND act.day = c.born + n.day))::int AS returned
      FROM (VALUES (1), (7), (30)) AS n(day) LEFT JOIN c ON true GROUP BY 1 ORDER BY 1`),
  ])
  return { funnel, retention }
}

export async function getEconomy() {
  const [totals, holders, items] = await Promise.all([
    one<{ people: number; gold: number; gems: number; median: number; top2: number; bots: number }>(Prisma.sql`
      SELECT count(*) FILTER (WHERE ${PEOPLE})::int AS people,
        COALESCE(sum(u.gold) FILTER (WHERE ${PEOPLE}), 0)::float8 AS gold,
        COALESCE(sum(u.gems) FILTER (WHERE ${PEOPLE}), 0)::float8 AS gems,
        COALESCE(percentile_disc(0.5) WITHIN GROUP (ORDER BY u.gold) FILTER (WHERE ${PEOPLE}), 0)::float8 AS median,
        COALESCE((SELECT sum(t.gold) FROM (SELECT u.gold FROM users u WHERE ${PEOPLE} ORDER BY u.gold DESC LIMIT 2) t), 0)::float8 AS top2,
        COALESCE(sum(u.gold) FILTER (WHERE ${BOT}), 0)::float8 AS bots
      FROM users u`),
    prisma.$queryRaw<{ id: string; username: string | null; hero: string | null; gold: number; gems: number }[]>(Prisma.sql`
      SELECT u.id, u.username, u.gold::float8 AS gold, u.gems::float8 AS gems,
        (SELECT h.character_name FROM characters h WHERE h.user_id = u.id ORDER BY h.level DESC, h.last_played DESC NULLS LAST LIMIT 1) AS hero
      FROM users u WHERE ${PEOPLE} ORDER BY u.gold DESC LIMIT 5`),
    prisma.$queryRaw<{ rarity: string; items: number; minLevel: number; maxLevel: number; minPrice: number; maxPrice: number }[]>(Prisma.sql`
      SELECT rarity::text AS rarity, count(*)::int AS items, min(item_level)::int AS "minLevel", max(item_level)::int AS "maxLevel",
        COALESCE(min(NULLIF(buy_price, 0)), 0)::int AS "minPrice", max(buy_price)::int AS "maxPrice"
      FROM items GROUP BY items.rarity ORDER BY items.rarity`),
  ])
  return { totals, holders, items }
}

/**
 * Where gold and gems come from and go to, from `wallet_ledger`: one row per
 * change of a wallet, written by a database trigger. Moving a guest's wallet to
 * a signed-in account is neither income nor spending.
 */
export async function getWalletFlow(days = 7) {
  const flow = Prisma.sql`
    FROM wallet_ledger w JOIN users u ON u.id = w.user_id
    WHERE ${PEOPLE} AND w.reason <> 'account_merge' AND w.created_at >= ${since(days - 1)}`
  const [reasons, levels, start] = await Promise.all([
    prisma.$queryRaw<{ reason: string; goldIn: number; goldOut: number; gemsIn: number; gemsOut: number }[]>(Prisma.sql`
      SELECT w.reason,
        COALESCE(sum(w.gold_delta) FILTER (WHERE w.gold_delta > 0), 0)::float8 AS "goldIn",
        COALESCE(-sum(w.gold_delta) FILTER (WHERE w.gold_delta < 0), 0)::float8 AS "goldOut",
        COALESCE(sum(w.gems_delta) FILTER (WHERE w.gems_delta > 0), 0)::float8 AS "gemsIn",
        COALESCE(-sum(w.gems_delta) FILTER (WHERE w.gems_delta < 0), 0)::float8 AS "gemsOut"
      ${flow} GROUP BY 1`),
    prisma.$queryRaw<{ from: number; people: number; goldIn: number; goldOut: number; wallet: number }[]>(Prisma.sql`
      SELECT ((w.level - 1) / 5 * 5 + 1)::int AS "from", count(DISTINCT w.user_id)::int AS people,
        COALESCE(sum(w.gold_delta) FILTER (WHERE w.gold_delta > 0), 0)::float8 AS "goldIn",
        COALESCE(-sum(w.gold_delta) FILTER (WHERE w.gold_delta < 0), 0)::float8 AS "goldOut",
        percentile_disc(0.5) WITHIN GROUP (ORDER BY w.gold_after)::float8 AS wallet
      ${flow} AND w.level IS NOT NULL GROUP BY 1 ORDER BY 1`),
    one<{ at: Date | null }>(Prisma.sql`SELECT min(created_at) AS at FROM wallet_ledger`),
  ])
  return { reasons, levels, start: start.at }
}

export async function getFights() {
  const [arena, classes, ranks, stuck, dungeons] = await Promise.all([
    one<{ total: number; people: number; turns: number }>(Prisma.sql`
      SELECT count(*)::int AS total, count(*) FILTER (WHERE ${HUMAN} AND u.id IS NOT NULL)::int AS people, COALESCE(avg(NULLIF(m.turns_taken, 0)), 0)::float8 AS turns
      FROM pvp_matches m LEFT JOIN characters c ON c.id = m.player2_id LEFT JOIN users u ON u.id = c.user_id
      WHERE m.status = 'completed' AND COALESCE(m.opponent_type, 'pvp') = 'pvp' AND m.played_at >= ${since(29)} AND ${FOUGHT_BY_PEOPLE}`),
    prisma.$queryRaw<{ class: string; heroes: number; fights: number; wins: number }[]>(Prisma.sql`
      SELECT k.class,
        (SELECT count(*) FROM characters c JOIN users u ON u.id = c.user_id WHERE c.class::text = k.class AND ${PEOPLE})::int AS heroes,
        count(m.id)::int AS fights, count(m.id) FILTER (WHERE m.winner_id = m.player1_id)::int AS wins
      FROM (VALUES ('warrior'), ('rogue'), ('mage'), ('tank')) AS k(class)
      LEFT JOIN characters c ON c.class::text = k.class
      LEFT JOIN pvp_matches m ON m.player1_id = c.id AND m.status = 'completed' AND COALESCE(m.opponent_type, 'pvp') = 'pvp' AND m.played_at >= ${since(29)} AND ${FOUGHT_BY_PEOPLE}
      GROUP BY 1`),
    prisma.$queryRaw<{ rating: number; bot: boolean; n: number }[]>(Prisma.sql`
      SELECT (c.pvp_rating / 50 * 50)::int AS rating, (${BOT}) AS bot, count(*)::int AS n FROM characters c JOIN users u ON u.id = c.user_id WHERE ${BOT} OR ${PEOPLE} GROUP BY 1, 2`),
    getStuckFights(),
    prisma.dungeon.findMany({
      orderBy: [{ levelReq: 'asc' }, { sortOrder: 'asc' }],
      select: { id: true, slug: true, name: true, levelReq: true, isActive: true, energyCost: true, bosses: { select: { name: true }, orderBy: { floorNumber: 'desc' }, take: 1 }, _count: { select: { bosses: true } } },
    }),
  ])
  return { arena, classes, ranks, stuck, dungeons }
}

export async function getStuckFights() {
  return (await one<{ n: number }>(Prisma.sql`SELECT count(*)::int AS n FROM pvp_matches WHERE status = 'in_progress' AND played_at < now() AT TIME ZONE 'UTC' - interval '1 day'`)).n
}

export type PlayerSegment = 'all' | 'today' | 'five' | 'nohero' | 'rich' | 'banned' | 'own' | 'bots'

export async function getPlayers(opts: { q: string; segment: PlayerSegment; page: number }) {
  const size = 40
  const q = `%${opts.q.trim()}%`
  const seen = Prisma.sql`EXISTS (SELECT 1 FROM analytics_events e WHERE e.user_id = u.id AND e.created_at >= ${since(0)})`
  const segment = {
    // A search looks through our own accounts too: finding one is how it gets unmarked.
    all: opts.q.trim() ? HUMAN : PEOPLE,
    today: Prisma.sql`${PEOPLE} AND (${seen} OR h.last_played >= ${since(0)})`,
    five: Prisma.sql`${PEOPLE} AND h.level >= 5`,
    nohero: Prisma.sql`${PEOPLE} AND h.id IS NULL`,
    rich: Prisma.sql`${PEOPLE} AND u.gold > 10000`,
    banned: Prisma.sql`u.is_banned`,
    own: OWN,
    bots: BOT,
  }[opts.segment]
  const base = Prisma.sql`
    FROM users u LEFT JOIN LATERAL (
      SELECT c.id, c.character_name, c.class::text AS class, c.origin::text AS origin, c.level, c.last_played FROM characters c WHERE c.user_id = u.id ORDER BY c.level DESC, c.last_played DESC NULLS LAST LIMIT 1
    ) h ON true
    WHERE ${segment} ${opts.q.trim() ? Prisma.sql`AND (u.username ILIKE ${q} OR u.email ILIKE ${q} OR u.id = ${opts.q.trim()} OR EXISTS (SELECT 1 FROM characters c WHERE c.user_id = u.id AND c.character_name ILIKE ${q}))` : Prisma.empty}`
  const [rows, total] = await Promise.all([
    prisma.$queryRaw<{ id: string; username: string | null; email: string | null; gold: number; gems: number; banned: boolean; joined: Date; hero: string | null; class: string | null; origin: string | null; level: number | null; seen: Date | null }[]>(Prisma.sql`
      SELECT u.id, u.username, u.email, u.gold::float8 AS gold, u.gems::float8 AS gems, u.is_banned AS banned, u.created_at AS joined,
        h.character_name AS hero, h.class, h.origin, h.level,
        GREATEST(h.last_played, (SELECT max(e.created_at) FROM analytics_events e WHERE e.user_id = u.id)) AS seen
      ${base} ORDER BY seen DESC NULLS LAST, u.created_at DESC LIMIT ${size} OFFSET ${(opts.page - 1) * size}`),
    one<{ n: number }>(Prisma.sql`SELECT count(*)::int AS n ${base}`),
  ])
  return { rows, total: total.n, pages: Math.max(1, Math.ceil(total.n / size)) }
}

export async function getPeopleCounts() {
  return one<{ people: number; heroes: number; own: number; bots: number }>(Prisma.sql`
    SELECT (SELECT count(*) FROM users u WHERE ${PEOPLE})::int AS people,
      (SELECT count(*) FROM characters c JOIN users u ON u.id = c.user_id WHERE ${PEOPLE})::int AS heroes,
      (SELECT count(*) FROM users u WHERE ${OWN})::int AS own,
      (SELECT count(*) FROM users u WHERE ${BOT})::int AS bots`)
}

export async function getHealth() {
  const [db, analytics, push, iap, stuck, season] = await Promise.all([
    one<{ size: number; connections: number }>(Prisma.sql`SELECT pg_database_size(current_database())::float8 AS size, (SELECT count(*) FROM pg_stat_activity WHERE datname = current_database())::int AS connections`),
    one<{ last: Date | null; today: number; yesterday: number }>(Prisma.sql`
      SELECT max(created_at) AS last, count(*) FILTER (WHERE created_at >= ${since(0)})::int AS today,
        count(*) FILTER (WHERE created_at < ${since(0)})::int AS yesterday FROM analytics_events WHERE created_at >= ${since(1)}`),
    one<{ devices: number; sent: number; failed: number }>(Prisma.sql`
      SELECT (SELECT count(*) FROM push_tokens WHERE is_active)::int AS devices,
        count(*)::int AS sent, count(*) FILTER (WHERE status <> 'sent')::int AS failed FROM push_logs WHERE created_at >= ${since(29)}`),
    one<{ waiting: number; cancelled: number }>(Prisma.sql`
      SELECT (SELECT count(*) FROM iap_transactions WHERE status <> 'verified')::int AS waiting,
        (SELECT count(*) FROM analytics_events WHERE name = 'iap_failed' AND created_at >= ${since(29)})::int AS cancelled`),
    getStuckFights(),
    prisma.season.findFirst({ orderBy: { endAt: 'desc' }, select: { number: true, endAt: true } }),
  ])
  return { db, analytics, push, iap, stuck, season }
}
