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

// ── Where players get stuck, and one player's trail (2026-12-31) ─────────────
// Until real players come these blocks are empty for "people": the pages take
// `who = 'own'` to read our own accounts instead, so the queries can be seen working.

export type Who = 'people' | 'own'
const whoIs = (who: Who) => (who === 'own' ? OWN : PEOPLE)
/** Screens every road passes through: not a choice the player made. */
const PASSING = Prisma.sql`('combatResult', 'interactiveBattle', 'combat', 'hub', 'arena', 'game', 'sessionSummary', 'dungeonTrail', 'dungeonMap', 'dungeonRoom', 'characterSelect')`
const SCREEN = Prisma.sql`split_part(e.props->>'screen', '(', 1)`
/** Fights `m` of hero `h` of user `u`, settled, in the last `days` days. */
const settled = (who: Who, days: number) => Prisma.sql`
  FROM pvp_matches m JOIN characters h ON h.id = m.player1_id JOIN users u ON u.id = h.user_id
  WHERE ${whoIs(who)} AND m.status = 'completed' AND m.played_at >= ${since(days - 1)}`

/** The first thing a player did in the ten minutes after a lost fight. */
export function getAfterLoss(who: Who, days = 30) {
  return prisma.$queryRaw<{ kind: string; next: string; n: number }[]>(Prisma.sql`
    SELECT CASE WHEN COALESCE(m.opponent_type, 'pvp') IN ('pvp', 'bot') THEN 'arena' ELSE 'boss' END AS kind,
      COALESCE(nx.step, 'left') AS next, count(*)::int AS n
    ${settled(who, days)} AND m.winner_id IS DISTINCT FROM h.id
    LEFT JOIN LATERAL (
      SELECT CASE WHEN e.name = 'pvp_fight_start' THEN 'fight' ELSE ${SCREEN} END AS step
      FROM analytics_events e
      WHERE e.user_id = u.id AND e.created_at > COALESCE(m.updated_at, m.played_at)
        AND e.created_at <= COALESCE(m.updated_at, m.played_at) + interval '10 minutes'
        AND (e.name = 'pvp_fight_start' OR (e.name = 'screen_view' AND ${SCREEN} NOT IN ${PASSING}))
      ORDER BY e.created_at LIMIT 1) nx ON true
    GROUP BY 1, 2 ORDER BY 1, 3 DESC`)
}

/** Bosses and beasts that beat heroes: who met them, who lost, who lost twice and more. */
export function getWalls(who: Who, days = 30) {
  return prisma.$queryRaw<{ foe: string; level: number | null; fights: number; losses: number; heroes: number; stuck: number }[]>(Prisma.sql`
    WITH f AS (
      SELECT h.id AS hero, COALESCE(m.opponent_snapshot->>'character_name', 'без имени') AS foe,
        NULLIF(m.opponent_snapshot->>'level', '')::int AS level, (m.winner_id = h.id) AS won
      ${settled(who, days)} AND COALESCE(m.opponent_type, 'pvp') IN ('dungeon_boss', 'world_beast', 'quest_boss')),
    per AS (SELECT foe, level, hero, count(*) AS n, count(*) FILTER (WHERE won IS NOT TRUE) AS lost FROM f GROUP BY 1, 2, 3)
    SELECT foe, level, sum(n)::int AS fights, sum(lost)::int AS losses, count(*)::int AS heroes, count(*) FILTER (WHERE lost >= 2)::int AS stuck
    FROM per GROUP BY 1, 2 HAVING sum(lost) > 0 ORDER BY 4 DESC, 3 DESC LIMIT 15`)
}

/** Players silent for `idle` days and more: the last screen they opened, and who they are. */
export async function getGone(who: Who, idle = 3) {
  const gone = Prisma.sql`
    WITH act AS (
      SELECT e.user_id, max(e.created_at) AS seen FROM analytics_events e WHERE e.user_id IS NOT NULL GROUP BY 1),
    g AS (
      SELECT u.id, u.username, act.seen,
        (SELECT ${SCREEN} FROM analytics_events e WHERE e.user_id = u.id AND e.name = 'screen_view' ORDER BY e.created_at DESC LIMIT 1) AS screen,
        (SELECT h.character_name FROM characters h WHERE h.user_id = u.id ORDER BY h.level DESC LIMIT 1) AS hero,
        (SELECT max(h.level) FROM characters h WHERE h.user_id = u.id) AS level,
        (SELECT (m.winner_id = hh.id) FROM pvp_matches m JOIN characters hh ON hh.id = m.player1_id WHERE hh.user_id = u.id AND m.status = 'completed' ORDER BY m.played_at DESC LIMIT 1) AS "wonLast"
      FROM users u JOIN act ON act.user_id = u.id
      WHERE ${whoIs(who)} AND act.seen < now() - make_interval(days => ${idle}::int))`
  const [screens, players] = await Promise.all([
    prisma.$queryRaw<{ screen: string | null; n: number }[]>(Prisma.sql`${gone} SELECT screen, count(*)::int AS n FROM g GROUP BY 1 ORDER BY 2 DESC`),
    prisma.$queryRaw<{ id: string; username: string | null; hero: string | null; level: number | null; seen: Date; screen: string | null; wonLast: boolean | null }[]>(
      Prisma.sql`${gone} SELECT id, username, hero, level::int AS level, seen, screen, "wonLast" FROM g ORDER BY seen DESC LIMIT 30`),
  ])
  return { screens, players }
}

/** Energy ran out, an offer was shown: how often, to how many, and how many paid within ten minutes. */
export async function getPaywalls(who: Who, days = 30) {
  const paid = (reasons: Prisma.Sql) => Prisma.sql`EXISTS (
    SELECT 1 FROM wallet_ledger w WHERE w.user_id = e.user_id AND w.reason IN ${reasons}
      AND w.created_at > e.created_at AND w.created_at <= e.created_at + interval '10 minutes')`
  const energy = Prisma.sql`('stamina_refill', 'shop_potion', 'shop_potion_large')`
  return prisma.$queryRaw<{ what: string; times: number; people: number; paid: number }[]>(Prisma.sql`
    SELECT x.what, count(*)::int AS times, count(DISTINCT x.user_id)::int AS people, count(*) FILTER (WHERE x.paid)::int AS paid
    FROM (
      SELECT 'stamina_out' AS what, e.user_id, ${paid(energy)} AS paid
      FROM analytics_events e JOIN users u ON u.id = e.user_id
      WHERE e.name = 'stamina_out' AND ${whoIs(who)} AND e.created_at >= ${since(days - 1)}
      UNION ALL
      SELECT 'offer:' || COALESCE(e.props->>'offer', '?'), e.user_id, ${paid(Prisma.sql`('stamina_refill')`)}
      FROM analytics_events e JOIN users u ON u.id = e.user_id
      WHERE e.name = 'offer_seen' AND ${whoIs(who)} AND e.created_at >= ${since(days - 1)}
    ) x GROUP BY 1 ORDER BY 2 DESC`)
}

export interface TrailRow {
  at: Date
  kind: 'event' | 'wallet' | 'fight'
  name: string
  hero: string | null
  level: number | null
  gold: number
  gems: number
  props: Record<string, unknown> | null
}

/** Everything one account did, newest first: events, every move of the wallet, every fight. */
export function getTrail(userId: string, opts: { screens: boolean; before: Date | null; limit: number }) {
  const until = opts.before ? Prisma.sql`${opts.before}::timestamp` : Prisma.sql`(now() AT TIME ZONE 'UTC') + interval '1 day'`
  return prisma.$queryRaw<TrailRow[]>(Prisma.sql`
    SELECT * FROM (
      SELECT e.created_at AS at, 'event' AS kind, e.name, h.character_name AS hero, NULL::int AS level, 0::float8 AS gold, 0::float8 AS gems, e.props::jsonb AS props
      FROM analytics_events e LEFT JOIN characters h ON h.id = e.character_id
      WHERE e.user_id = ${userId} AND e.name NOT IN ('pvp_fight_start', 'fight_end') ${opts.screens ? Prisma.empty : Prisma.sql`AND e.name <> 'screen_view'`}
      UNION ALL
      SELECT w.created_at, 'wallet', w.reason, h.character_name, w.level::int, w.gold_delta::float8, w.gems_delta::float8,
        jsonb_build_object('goldAfter', w.gold_after, 'gemsAfter', w.gems_after)
      FROM wallet_ledger w LEFT JOIN characters h ON h.id = w.character_id
      WHERE w.user_id = ${userId}
      UNION ALL
      SELECT m.played_at, 'fight', COALESCE(m.opponent_type, 'pvp'), h.character_name, NULLIF(fe.props->>'heroLevel', '')::int, 0, 0,
        jsonb_build_object(
          'status', m.status, 'won', m.winner_id = h.id,
          'foe', COALESCE(m.opponent_snapshot->>'character_name', foe.character_name),
          'foeLevel', COALESCE(m.opponent_snapshot->>'level', foe.level::text),
          'rounds', CASE WHEN jsonb_typeof(m.interactive_choices) = 'array' THEN jsonb_array_length(m.interactive_choices) END,
          'hp', m.interactive_actives->'dice'->'p'->'hp', 'hpMax', m.interactive_actives->'dice'->'p'->'maxHp',
          'foeHp', m.interactive_actives->'dice'->'o'->'hp', 'foeHpMax', m.interactive_actives->'dice'->'o'->'maxHp',
          'seconds', fe.props->'seconds', 'actions', fe.props->'actions')
      FROM pvp_matches m JOIN characters h ON h.id = m.player1_id
      LEFT JOIN characters foe ON foe.id = m.player2_id
      LEFT JOIN analytics_events fe ON fe.name = 'fight_end' AND fe.user_id = h.user_id AND fe.props->>'matchId' = m.id
      WHERE h.user_id = ${userId}
    ) t WHERE t.at < ${until} ORDER BY t.at DESC LIMIT ${opts.limit}`)
}

export function getTrailOwner(userId: string) {
  return prisma.$queryRaw<{ id: string; username: string | null; hero: string | null; level: number | null; gold: number; gems: number; createdAt: Date }[]>(Prisma.sql`
    SELECT u.id, u.username, u.gold::float8 AS gold, u.gems::float8 AS gems, u.created_at AS "createdAt",
      (SELECT h.character_name FROM characters h WHERE h.user_id = u.id ORDER BY h.level DESC LIMIT 1) AS hero,
      (SELECT max(h.level)::int FROM characters h WHERE h.user_id = u.id) AS level
    FROM users u WHERE u.id = ${userId}`).then((rows) => rows[0] ?? null)
}
