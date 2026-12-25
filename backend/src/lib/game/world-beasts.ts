// =============================================================================
// world-beasts.ts — the beasts hiding at points of the open world
// =============================================================================
//
// Six of them, two per tier: one is dressed in the Brood armour, the other
// holds the weapons. The fight is a dice duel (`/pvp/match/start`,
// opponent_type `world_beast`), paid with stamina like a dungeon run. The
// first win of the UTC day over a beast rolls its drop; later wins that day
// pay nothing, so there is nothing to farm.

import type { PrismaClient } from '@prisma/client'
import {
  BROOD_ITEMS, broodSet, setPowerFor, type BroodClass, type BroodItem, type BroodTier, type SetPower,
} from './brood-sets'
import { weaponTrait, type WeaponTrait } from './weapon-traits'
import type { Enemy } from './dungeon'
import { grantCatalogItem } from './dungeon-loot'
import type { LootResponseItem } from './loot'

export interface WorldBeast {
  id: string
  name: string
  /** `WorldSpot.name` in the app (WorldMap.swift). */
  spot: string
  tier: Exclude<BroodTier, 'skargath'>
  holds: 'armour' | 'weapon'
  level: number
  hp: number
  damage: number
  defense: number
  speed: number
  /** Percent, for the first win of the day. */
  dropChance: number
  line: string
}

export const ARMOUR_CHANCE = 40
export const WEAPON_CHANCE = 20

// 1.7 of the health and damage of the last dungeon floor at that level. Dungeon
// bosses are tuned for a hero without gear; these are for a dressed one. In a
// simulation a naked hero of the tier's level wins about one hunt in five.
export const WORLD_BEASTS: readonly WorldBeast[] = [
  { id: 'beast_rootmother', name: 'The Rootmother', spot: 'Root Burrow', tier: 'rot', holds: 'armour',
    level: 30, hp: 1210, damage: 53, defense: 57, speed: 34, dropChance: ARMOUR_CHANCE,
    line: 'The roots are not hers. She is theirs.' },
  { id: 'beast_pool_keeper', name: 'The Pool Keeper', spot: 'Glow Pool', tier: 'rot', holds: 'weapon',
    level: 32, hp: 1280, damage: 54, defense: 58, speed: 37, dropChance: WEAPON_CHANCE,
    line: 'Everyone who drank left something at the bottom. He keeps it sharp.' },
  { id: 'beast_face_in_the_ice', name: 'The Face in the Ice', spot: 'Glacier Edge', tier: 'frost', holds: 'armour',
    level: 40, hp: 1520, damage: 61, defense: 68, speed: 40, dropChance: ARMOUR_CHANCE,
    line: 'It has been waiting for somebody to look back.' },
  { id: 'beast_rime_scavenger', name: 'The Rime Scavenger', spot: 'Beast Bones', tier: 'frost', holds: 'weapon',
    level: 42, hp: 1590, damage: 63, defense: 69, speed: 44, dropChance: WEAPON_CHANCE,
    line: 'It eats the hunters and collects what they dropped.' },
  { id: 'beast_snuffer', name: 'The Snuffer', spot: 'The Hanged Lantern', tier: 'eclipse', holds: 'armour',
    level: 50, hp: 1720, damage: 66, defense: 75, speed: 44, dropChance: ARMOUR_CHANCE,
    line: 'The lantern is not a light. It is bait.' },
  { id: 'beast_nameless_drowned', name: 'The Nameless Drowned', spot: 'The Drowned Yard', tier: 'eclipse', holds: 'weapon',
    level: 50, hp: 1780, damage: 68, defense: 76, speed: 47, dropChance: WEAPON_CHANCE,
    line: 'It wants a name back. Yours will do.' },
]

export const worldBeast = (id: string): WorldBeast | undefined => WORLD_BEASTS.find((b) => b.id === id)

const TIER_LEVEL = { rot: 30, frost: 40, eclipse: 50 } as const
/** The beast shows itself from the first level of its tier. */
export const beastUnlockLevel = (b: WorldBeast): number => TIER_LEVEL[b.tier]

export function beastEnemy(b: WorldBeast): Enemy {
  return {
    id: b.id, name: b.name, level: b.level, maxHp: b.hp, str: b.damage, agi: b.speed,
    // Magic resist is 0.3 of the defence, as for dungeon bosses.
    armor: b.defense, magicResist: Math.round(b.defense * 0.3), isBoss: true,
  }
}

/** What this beast can drop for a class. */
export function beastDrops(b: WorldBeast, cls: string): BroodItem[] {
  return BROOD_ITEMS.filter((i) =>
    i.cls === (cls as BroodClass) && broodSet(i.set).tier === b.tier && (i.slot === 'weapon') === (b.holds === 'weapon'))
}

/** The roll: a piece the hero does not own yet comes first. */
export function pickBeastDrop(
  b: WorldBeast, cls: string, owned: ReadonlySet<string>, rng: () => number = Math.random,
): BroodItem | null {
  if (rng() * 100 >= b.dropChance) return null
  const all = beastDrops(b, cls)
  const missing = all.filter((i) => !owned.has(i.catalogId))
  const pool = missing.length > 0 ? missing : all
  return pool[Math.min(pool.length - 1, Math.floor(rng() * pool.length))] ?? null
}

export const utcDayStart = (at: Date): Date => new Date(Date.UTC(at.getUTCFullYear(), at.getUTCMonth(), at.getUTCDate()))

const wonToday = (characterId: string, now: Date) => ({
  player1Id: characterId, opponentType: 'world_beast', status: 'completed', winnerId: characterId,
  playedAt: { gte: utcDayStart(now) },
})

export async function beastsBeatenToday(db: PrismaClient, characterId: string, now: Date = new Date()): Promise<Set<string>> {
  const rows = await db.pvpMatch.findMany({ where: wonToday(characterId, now), select: { bossKey: true } })
  return new Set(rows.flatMap((r) => (r.bossKey ? [r.bossKey] : [])))
}

/**
 * Rolls the drop of a won and already settled hunt. Start refuses a beast
 * beaten today, but two hunts opened side by side could both be won: only the
 * day's first match (by start, then id) pays.
 */
export async function rollBeastDrop(
  db: PrismaClient,
  hero: { id: string; class: string },
  match: { id: string; playedAt: Date; bossKey: string | null },
  rng: () => number = Math.random,
): Promise<LootResponseItem | null> {
  const beast = match.bossKey ? worldBeast(match.bossKey) : undefined
  if (!beast) return null
  if (!(await isFirstWinOfDay(db, hero.id, match))) return null

  const held = await db.equipmentInventory.findMany({
    where: { characterId: hero.id, item: { catalogId: { in: beastDrops(beast, hero.class).map((i) => i.catalogId) } } },
    select: { item: { select: { catalogId: true } } },
  })
  const won = pickBeastDrop(beast, hero.class, new Set(held.map((h) => h.item.catalogId)), rng)
  return won ? grantCatalogItem(db, hero.id, won.catalogId) : null
}

export async function isFirstWinOfDay(
  db: PrismaClient, characterId: string, match: { id: string; playedAt: Date; bossKey: string | null },
): Promise<boolean> {
  const day = utcDayStart(match.playedAt)
  const first = await db.pvpMatch.findFirst({
    where: { ...wonToday(characterId, day), bossKey: match.bossKey, playedAt: { gte: day, lt: new Date(day.getTime() + 86_400_000) } },
    orderBy: [{ playedAt: 'asc' }, { id: 'asc' }],
    select: { id: true },
  })
  return first?.id === match.id
}

/** The table for the app: who hides where, and what the hero can take from them. */
export function beastTable(cls: string, level: number, beatenToday: ReadonlySet<string>, stamina: number) {
  return WORLD_BEASTS.map((b) => ({
    id: b.id,
    name: b.name,
    spot: b.spot,
    line: b.line,
    level: b.level,
    hp: b.hp,
    unlock_level: beastUnlockLevel(b),
    unlocked: level >= beastUnlockLevel(b),
    beaten_today: beatenToday.has(b.id),
    stamina_cost: stamina,
    drop_chance: b.dropChance,
    set_name: broodSet(beastDrops(b, cls)[0]?.set ?? 'seven_scars').name,
    drops: beastDrops(b, cls).map((i) => ({
      name: i.name, type: i.slot, rarity: i.rarity, level: i.level, image_key: i.imageKey,
      base_stats: i.stats, class_restriction: i.cls, description: i.description,
    })),
  }))
}

/** The trait of the weapon a hero walks into a fight with. A broken weapon has none. */
export async function loadWeaponTrait(db: PrismaClient, characterId: string): Promise<WeaponTrait | null> {
  const worn = await db.equipmentInventory.findFirst({
    where: { characterId, isEquipped: true, durability: { gt: 0 }, item: { itemType: 'weapon' } },
    select: { item: { select: { catalogId: true } } },
  })
  return weaponTrait(worn?.item.catalogId)
}

/** The Brood set a hero walks into a fight with. Broken pieces do not count. */
export async function loadSetPower(db: PrismaClient, characterId: string): Promise<SetPower | null> {
  const worn = await db.equipmentInventory.findMany({
    where: { characterId, isEquipped: true, durability: { gt: 0 }, item: { catalogId: { startsWith: 'brood_' } } },
    select: { item: { select: { catalogId: true } } },
  })
  return setPowerFor(worn.map((w) => w.item.catalogId))
}
