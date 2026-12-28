/**
 * Hero halls — the painted room a hero stands in on his card (hero page, his
 * profile as other players see it, his card on the arena). Art, 2026-12-19:
 * the room changes with the hero's level, and more rooms can be bought as
 * decoration, like portrait frames.
 *
 *  - level   — free, the hero's own once he reaches the level; with no hall worn
 *              the card shows the highest one he has reached;
 *  - shop    — bought for gold or gems;
 *  - iap     — bought for real money: its receipt grants it (`IAP_PRODUCTS[…].hall`);
 *  - dungeon — the lair of the dungeon's last boss, on a full clear;
 *  - feat    — paid once for something done (`HallFeat`).
 *
 * Everything but the level halls is owned per account (`Cosmetic`, type 'hall').
 *
 * Since 2026-12-27 the hall is also the room a duel is fought in: the rival's
 * behind the far side of the board, yours behind the near one, each with its own
 * nests for the dice (Art: 42 halls, all kept). The app draws both from the key.
 *
 * The worn hall is per hero: `Character.heroHall` (null = by level).
 */
import type { Prisma, PrismaClient } from '@prisma/client'
import { DEED_GAME_TYPE, WORLD_DEEDS, parseDeedGo } from './world-deeds'

export type HallSource =
  | { kind: 'level'; level: number }
  | { kind: 'shop'; currency: 'gold' | 'gems'; price: number }
  | { kind: 'iap'; productId: string }
  | { kind: 'dungeon'; dungeonSlug: string; dungeonName: string }
  | { kind: 'feat'; feat: HallFeat; how: string }

/**
 * What a feat hall is paid for:
 *  - rush       — Dungeon Rush climbed out of with the last guardian dead;
 *  - all-deeds  — every place of the open world won at least once;
 *  - all-dungeons — every open dungeon cleared;
 *  - beast      — a lucky first win of the day over a world beast;
 *  - blood-moon — an arena win while the Blood Moon hangs over the city.
 */
export type HallFeat = 'rush' | 'all-deeds' | 'all-dungeons' | 'beast' | 'blood-moon'

export interface HeroHallDef {
  key: string
  name: string
  source: HallSource
}

/** A dungeon's hall: its key is the slug with hyphens, like the app's `bg-pit-*`. */
function lair(dungeonSlug: string, dungeonName: string): HeroHallDef {
  return { key: dungeonSlug.replaceAll('_', '-'), name: dungeonName, source: { kind: 'dungeon', dungeonSlug, dungeonName } }
}

// Prices sit on the frame ladder: 2,500 / 5,000 / 8,000 gold, 300 / 500 gems.
export const HERO_HALLS: readonly HeroHallDef[] = [
  { key: 'cell', name: "Prisoner's Cell", source: { kind: 'level', level: 1 } },
  { key: 'barracks', name: 'Barracks', source: { kind: 'level', level: 10 } },
  { key: 'war-chamber', name: 'War Chamber', source: { kind: 'level', level: 20 } },
  { key: 'throne', name: 'Throne Hall', source: { kind: 'level', level: 30 } },
  { key: 'hoard', name: 'Dragon Hoard', source: { kind: 'level', level: 40 } },
  { key: 'chapel', name: 'Moonlit Chapel', source: { kind: 'shop', currency: 'gold', price: 2500 } },
  { key: 'warcamp', name: "Warlord's Tent", source: { kind: 'shop', currency: 'gold', price: 5000 } },
  { key: 'crypt', name: 'Frozen Crypt', source: { kind: 'shop', currency: 'gold', price: 8000 } },
  { key: 'sewers', name: 'Rat Sewers', source: { kind: 'shop', currency: 'gold', price: 1500 } },
  { key: 'butcher', name: "Butcher's Cellar", source: { kind: 'shop', currency: 'gold', price: 2500 } },
  { key: 'plague', name: 'Plague Ward', source: { kind: 'shop', currency: 'gold', price: 3500 } },
  { key: 'tavern', name: 'Smoked Tavern', source: { kind: 'shop', currency: 'gold', price: 4000 } },
  { key: 'witch', name: "Witch's Hut", source: { kind: 'shop', currency: 'gold', price: 4500 } },
  { key: 'inferno', name: 'Infernal Forge', source: { kind: 'shop', currency: 'gems', price: 300 } },
  { key: 'sanctum', name: 'Celestial Sanctum', source: { kind: 'shop', currency: 'gems', price: 500 } },
  { key: 'thorns', name: 'Thorn Garden', source: { kind: 'shop', currency: 'gems', price: 350 } },
  // Real money (Art, 2026-12-27). The price is Apple's; the list one is in IAP_PRODUCTS.
  { key: 'spider', name: "Weaver's Lair", source: { kind: 'iap', productId: 'hall_weavers_lair' } },
  { key: 'library', name: 'Burnt Library', source: { kind: 'iap', productId: 'hall_burnt_library' } },
  { key: 'tomb', name: "Sand King's Tomb", source: { kind: 'iap', productId: 'hall_sand_kings_tomb' } },
  { key: 'baths', name: 'Crimson Baths', source: { kind: 'iap', productId: 'hall_crimson_baths' } },
  { key: 'storm', name: 'Storm Spire', source: { kind: 'iap', productId: 'hall_storm_spire' } },
  { key: 'mirrors', name: 'Hall of Black Mirrors', source: { kind: 'iap', productId: 'hall_black_mirrors' } },
  // The lairs.
  lair('training_camp', 'Training Camp'),
  lair('desecrated_catacombs', 'Desecrated Catacombs'),
  lair('volcanic_forge', 'Volcanic Forge'),
  lair('fungal_grotto', 'Fungal Grotto'),
  lair('scorched_mines', 'Scorched Mines'),
  lair('frozen_abyss', 'Frozen Abyss'),
  lair('clockwork_citadel', 'Clockwork Citadel'),
  lair('realm_of_light', 'Realm of Light'),
  lair('abyssal_depths', 'Abyssal Depths'),
  lair('shadow_realm', 'Shadow Realm'),
  lair('infernal_throne', 'Infernal Throne'),
  // Feats.
  { key: 'ribs', name: 'Ribs of a First One', source: { kind: 'feat', feat: 'rush', how: 'Clear every depth of Dungeon Rush' } },
  { key: 'eyes', name: 'Court of Eyes', source: { kind: 'feat', feat: 'all-deeds', how: 'Win at every place of the open world' } },
  { key: 'dragon', name: "Dragon's Coil", source: { kind: 'feat', feat: 'all-dungeons', how: 'Clear every dungeon' } },
  { key: 'hides', name: 'Hall of Hides', source: { kind: 'feat', feat: 'beast', how: 'Dropped by the beasts beyond the wall' } },
  { key: 'blood-moon', name: 'Blood Moon Roof', source: { kind: 'feat', feat: 'blood-moon', how: 'Win in the arena under the Blood Moon' } },
] as const

const BY_KEY = new Map(HERO_HALLS.map((h) => [h.key, h]))

export function heroHallByKey(key: string): HeroHallDef | undefined {
  return BY_KEY.get(key)
}

/** The highest level hall this level has reached. */
export function levelHall(level: number): string {
  let best = HERO_HALLS[0].key
  for (const h of HERO_HALLS) {
    if (h.source.kind === 'level' && level >= h.source.level) best = h.key
  }
  return best
}

/**
 * The hall the card shows: the worn one when it is still valid (a level hall
 * the hero has reached, or any other — ownership is checked when it is
 * worn), else the one his level has reached.
 */
export function shownHall(worn: string | null | undefined, level: number): string {
  const def = worn ? BY_KEY.get(worn) : undefined
  if (def && (def.source.kind !== 'level' || level >= def.source.level)) return def.key
  return levelHall(level)
}

/** The hall he chose and may still wear; null = none, and he stands in his class's room. */
export function wornHall(worn: string | null | undefined, level: number): string | null {
  return worn && shownHall(worn, level) === worn && BY_KEY.has(worn) ? worn : null
}

type Db = Prisma.TransactionClient | PrismaClient

export async function ownedHalls(db: Db, userId: string): Promise<Set<string>> {
  const rows = await db.cosmetic.findMany({ where: { userId, type: 'hall' }, select: { refId: true } })
  return new Set(rows.map((r) => r.refId))
}

// ── Halls that are earned ───────────────────────────────────────────────────

/** Percent, on the first win of the day over a world beast. */
export const HIDES_CHANCE = 10

/** A hall just won, for the app to show. */
export interface WonHall { key: string; name: string }

/** Adds the halls the account does not have yet. Safe to call again. Returns the new ones. */
export async function grantHalls(db: Db, userId: string, keys: readonly string[]): Promise<WonHall[]> {
  if (keys.length === 0) return []
  const have = await db.cosmetic.findMany({ where: { userId, type: 'hall', refId: { in: [...keys] } }, select: { refId: true } })
  const owned = new Set(have.map((c) => c.refId))
  const fresh = [...new Set(keys)].filter((k) => BY_KEY.has(k) && !owned.has(k))
  if (fresh.length > 0) {
    await db.cosmetic.createMany({ data: fresh.map((refId) => ({ userId, type: 'hall' as const, refId })) })
  }
  return fresh.map((key) => ({ key, name: BY_KEY.get(key)!.name }))
}

const featHall = (feat: HallFeat): string =>
  HERO_HALLS.find((h) => h.source.kind === 'feat' && h.source.feat === feat)!.key

export const grantFeatHall = (db: Db, userId: string, feat: HallFeat): Promise<WonHall[]> =>
  grantHalls(db, userId, [featHall(feat)])

export function dungeonHallFor(dungeonSlug: string): string | null {
  return HERO_HALLS.find((h) => h.source.kind === 'dungeon' && h.source.dungeonSlug === dungeonSlug)?.key ?? null
}

/** The lair of a dungeon just cleared to the end. */
export function grantDungeonClearHall(db: Db, userId: string, dungeonSlug: string): Promise<WonHall[]> {
  const key = dungeonHallFor(dungeonSlug)
  return key ? grantHalls(db, userId, [key]) : Promise.resolve([])
}

/**
 * The city's sky turns every three minutes, the same for everybody:
 * `CityWeather.order` and `turn` in the app (CityWeather.swift). The Blood Moon
 * is the fourth of its eight skies.
 */
const SKY_TURN_MS = 180_000
const SKIES = 8
const BLOOD_MOON = 3

export const isBloodMoon = (at: Date): boolean => Math.floor(at.getTime() / SKY_TURN_MS) % SKIES === BLOOD_MOON

/** Whether the Blood Moon stood over any of the fight, so one won as it sets still counts. */
export function foughtUnderBloodMoon(from: Date, to: Date): boolean {
  if (isBloodMoon(from) || isBloodMoon(to)) return true
  const first = Math.floor(from.getTime() / SKY_TURN_MS)
  const last = Math.floor(to.getTime() / SKY_TURN_MS)
  if (last < first) return false
  if (last - first >= SKIES) return true
  for (let slot = first; slot <= last; slot++) if (slot % SKIES === BLOOD_MOON) return true
  return false
}

/** Every place of the open world won at least once by the account's heroes. */
async function wonEveryDeed(db: Db, userId: string): Promise<boolean> {
  const rows = await db.minigameSession.findMany({
    where: { gameType: DEED_GAME_TYPE, status: { in: ['claimed', 'played'] }, character: { userId } },
    select: { secretData: true },
  })
  const won = new Set(rows.map((r) => parseDeedGo(r.secretData)?.deed))
  return WORLD_DEEDS.every((d) => d.walker || won.has(d.id))
}

/**
 * Catch-up for what was earned before the halls existed or on a path without a
 * hook: lairs of cleared dungeons, all dungeons, all deeds. Called from
 * /game/init and the halls list. Returns the account's full owned set.
 */
export async function syncEarnedHalls(db: Db, userId: string): Promise<Set<string>> {
  const owned = await ownedHalls(db, userId)
  const [cleared, open, everyDeed] = await Promise.all([
    db.dungeonProgress.findMany({ where: { character: { userId }, completed: true }, select: { dungeonId: true } }),
    owned.has(featHall('all-dungeons')) ? Promise.resolve([]) : db.dungeon.findMany({ where: { isActive: true }, select: { slug: true } }),
    owned.has(featHall('all-deeds')) ? Promise.resolve(false) : wonEveryDeed(db, userId),
  ])
  const done = new Set(cleared.map((c) => c.dungeonId))
  const earned = [...done].flatMap((slug) => dungeonHallFor(slug) ?? [])
  // Only the dungeons that have a lair hall: a seasonal or test one must not lock it.
  const story = open.filter((d) => dungeonHallFor(d.slug) !== null)
  if (story.length > 0 && story.every((d) => done.has(d.slug))) earned.push(featHall('all-dungeons'))
  if (everyDeed) earned.push(featHall('all-deeds'))
  for (const h of await grantHalls(db, userId, earned.filter((k) => !owned.has(k)))) owned.add(h.key)
  return owned
}
