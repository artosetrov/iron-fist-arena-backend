/**
 * Dice nests — the border round each of a fighter's two dice on the duel board
 * (Art, 2026-12-27: "the border for the dice is top; it can be sold too, and some
 * drop from bosses by the lore … and the other player sees it").
 *
 *  - none worn — the nest of the hall he stands in, or of his class's room: free;
 *  - shop — bought for gold or gems, without its hall;
 *  - boss — a chance on every win over one boss (`NEST_CHANCE`), more for each win
 *           that gave nothing (`NEST_PITY`), until the account has it;
 *  - hall — comes with a hall that is not sold for gold or gems.
 *
 * A hall that is the account's brings its nest, whatever the nest's own source.
 * Owned per account (`Cosmetic`, type 'nest'), worn per hero (`Character.diceNest`).
 * Looks only. The app draws `duel-nest-<key>`; a hall's nest has the hall's key.
 */
import type { Prisma, PrismaClient } from '@prisma/client'
import { HERO_HALLS, heroHallByKey, ownedHalls } from './hero-halls'

export type NestSource =
  | { kind: 'shop'; currency: 'gold' | 'gems'; price: number }
  | { kind: 'boss'; dungeonSlug: string; dungeonName: string; floor: number; boss: string }
  | { kind: 'hall'; hallName: string }

export type NestRarity = 'common' | 'uncommon' | 'rare' | 'epic' | 'legendary'

export interface DiceNestDef {
  key: string
  name: string
  rarity: NestRarity
  /** Whose death it remembers, or what it is made of. */
  lore: string
  source: NestSource
}

/** Percent on a win over its boss, and what each win without it adds. */
export const NEST_CHANCE = 10
export const NEST_PITY = 5

const gold = (price: number): NestSource => ({ kind: 'shop', currency: 'gold', price })
const gems = (price: number): NestSource => ({ kind: 'shop', currency: 'gems', price })
const camp = (floor: number, boss: string): NestSource => ({ kind: 'boss', dungeonSlug: 'training_camp', dungeonName: 'Training Camp', floor, boss })
const crypts = (floor: number, boss: string): NestSource => ({ kind: 'boss', dungeonSlug: 'desecrated_catacombs', dungeonName: 'Desecrated Catacombs', floor, boss })
const forge = (floor: number, boss: string): NestSource => ({ kind: 'boss', dungeonSlug: 'volcanic_forge', dungeonName: 'Volcanic Forge', floor, boss })
const grotto = (floor: number, boss: string): NestSource => ({ kind: 'boss', dungeonSlug: 'fungal_grotto', dungeonName: 'Fungal Grotto', floor, boss })

/** Sold and dropped. A shop hall's nest alone costs about a third of the hall. */
const OWN: readonly DiceNestDef[] = [
  { key: 'sewers', name: 'Sewer Pipe', rarity: 'uncommon', source: gold(500), lore: 'What drips from it was somebody. The rats say several.' },
  { key: 'butcher', name: "Butcher's Hooks", rarity: 'uncommon', source: gold(800), lore: 'The hooks are clean. The butcher licks them himself.' },
  { key: 'chapel', name: 'Chapel Glass', rarity: 'uncommon', source: gold(800), lore: 'Blue is for mercy. There was only so much blue.' },
  { key: 'plague', name: 'Sickbed Planks', rarity: 'uncommon', source: gold(1200), lore: 'Bound with what came off the patients. Do not unwind it.' },
  { key: 'tavern', name: 'Barrel Hoop', rarity: 'uncommon', source: gold(1300), lore: 'The ale was thin. Then they found who was in the barrel.' },
  { key: 'witch', name: 'Crow Nest', rarity: 'uncommon', source: gold(1500), lore: 'The crows brought the twigs. The skulls were in the hut already.' },
  { key: 'warcamp', name: "Warlord's Tusks", rarity: 'rare', source: gold(1700), lore: 'Four chiefs came to talk. Four tusks were enough.' },
  { key: 'crypt', name: 'Frozen Masonry', rarity: 'rare', source: gold(2700), lore: 'Breathe on it. The one inside breathes back.' },
  { key: 'n-teeth', name: "Debtor's Teeth", rarity: 'rare', source: gold(3000), lore: 'The tavern takes what a man has on him. Then what he has in him.' },
  { key: 'inferno', name: 'Smelter Iron', rarity: 'epic', source: gems(100), lore: 'It has never cooled. Neither has the hand stuck to it.' },
  { key: 'thorns', name: 'Thorn Bed', rarity: 'epic', source: gems(120), lore: 'The roses are red only where someone has reached for them.' },
  { key: 'sanctum', name: 'Star Lattice', rarity: 'epic', source: gems(170), lore: 'Each star was a watcher. Each watcher looked too long.' },
  { key: 'n-axe', name: "Headsman's Tally", rarity: 'epic', source: gems(250), lore: 'A notch for every neck. He ran out of steel before he ran out of necks.' },
  // Taken from bosses: each keeps what is left of the one he killed (fallen-hundred.ts).
  { key: 'n-spider', name: 'Venom Snare', rarity: 'rare', source: camp(3, 'Cave Spider'), lore: 'Low sold venom and milked her alive for it. She kept the vials. And Low.' },
  { key: 'n-rat', name: "The King's Tails", rarity: 'rare', source: crypts(1, 'Tomb Rat King'), lore: "The treasurer's ring was found on a tail. The finger was not found." },
  { key: 'n-weaver', name: "The Widow's Seam", rarity: 'epic', source: crypts(6, 'Corpse Weaver'), lore: "Ingrid came for her husband's body. He offered to sew them together. She agreed." },
  { key: 'n-spears', name: "Ruud's Hundred", rarity: 'epic', source: crypts(8, 'Bone Colossus'), lore: 'A hundred spearmen marched in, in step. They still stand in rank, inside it.' },
  { key: 'n-obsidian', name: "Caspar's Proof", rarity: 'epic', source: forge(6, 'Obsidian Knight'), lore: 'Caspar made a blade that never dulls. The Knight tried it on Caspar.' },
  { key: 'n-worm', name: 'Down the Throat', rarity: 'legendary', source: forge(7, 'Furnace Worm'), lore: 'Juna jumped in with a crowbar. She got as far as the heart. Not back.' },
  { key: 'n-rope', name: "Sisters' Rope", rarity: 'epic', source: grotto(3, 'Vine Strangler'), lore: 'Iva and Via tied themselves together, so as not to be lost. They were not.' },
]

const HALL_RARITY: Record<string, NestRarity> = { level: 'common', dungeon: 'rare', feat: 'epic', iap: 'legendary', shop: 'uncommon' }

const OWN_KEYS = new Set(OWN.map((n) => n.key))
export const DICE_NESTS: readonly DiceNestDef[] = [
  ...OWN,
  ...HERO_HALLS.filter((h) => !OWN_KEYS.has(h.key)).map((h): DiceNestDef => ({
    key: h.key, name: h.name, rarity: HALL_RARITY[h.source.kind],
    lore: `Laid in ${h.name}. It goes wherever you fight.`,
    source: { kind: 'hall', hallName: h.name },
  })),
]

const BY_KEY = new Map(DICE_NESTS.map((n) => [n.key, n]))

export const diceNestByKey = (key: string): DiceNestDef | undefined => BY_KEY.get(key)

/** The nest he chose, for the app to draw; null = his hall's (unknown and retired keys too). */
export const wornNest = (key: string | null | undefined): string | null => (key && BY_KEY.has(key) ? key : null)

type Db = Prisma.TransactionClient | PrismaClient

/** Every nest the hero may lay down: bought, won, or brought by a hall that is his. */
export async function ownedNests(db: Db, userId: string, level: number): Promise<Set<string>> {
  const [rows, halls] = await Promise.all([
    db.cosmetic.findMany({ where: { userId, type: 'nest' }, select: { refId: true } }),
    ownedHalls(db, userId),
  ])
  const owned = new Set(rows.map((r) => r.refId))
  for (const n of DICE_NESTS) if (hallBrings(n.key, halls, level)) owned.add(n.key)
  return owned
}

function hallBrings(key: string, halls: Set<string>, level: number): boolean {
  const hall = heroHallByKey(key)
  if (!hall) return false
  return hall.source.kind === 'level' ? level >= hall.source.level : halls.has(key)
}

export function bossNestFor(dungeonSlug: string, floor: number): DiceNestDef | null {
  return DICE_NESTS.find((n) => n.source.kind === 'boss' && n.source.dungeonSlug === dungeonSlug && n.source.floor === floor) ?? null
}

/** Which boss leaves which nest, for his card in the app: the same table the roll reads. */
export const bossNestTable = () => DICE_NESTS.flatMap((n) => (n.source.kind === 'boss'
  ? [{ dungeon_id: n.source.dungeonSlug, floor: n.source.floor, key: n.key, name: n.name, rarity: n.rarity, lore: n.lore, chance: NEST_CHANCE }]
  : []))

/** The chance now, after `misses` wins that gave nothing. */
export const nestChance = (misses: number): number => Math.min(100, NEST_CHANCE + NEST_PITY * Math.max(0, misses))

/** A nest just won, for the app to show falling out of the boss. */
export interface WonNest { key: string; name: string; rarity: NestRarity; lore: string; boss: string; kill: number; chance: number }

const missKey = (key: string): string => `nest:${key}`

/**
 * One roll for the boss's nest. The wins without it are kept beside the trophies'
 * (`DungeonProgress.trophyMisses`), so this runs after `rollBossTrophy`, never
 * beside it: both write the whole note.
 */
export async function rollBossNest(
  db: PrismaClient,
  hero: { id: string; userId: string },
  dungeonId: string,
  floor: number,
  rng: () => number = Math.random,
): Promise<WonNest | null> {
  const nest = bossNestFor(dungeonId, floor)
  if (!nest || nest.source.kind !== 'boss') return null
  const [had, row] = await Promise.all([
    db.cosmetic.findFirst({ where: { userId: hero.userId, type: 'nest', refId: nest.key }, select: { id: true } }),
    db.dungeonProgress.findUnique({
      where: { characterId_dungeonId: { characterId: hero.id, dungeonId } }, select: { trophyMisses: true },
    }),
  ])
  if (had) return null
  const notes = { ...((row?.trophyMisses as Record<string, number> | null) ?? {}) }
  const misses = notes[missKey(nest.key)] ?? 0
  const chance = nestChance(misses)
  if (rng() * 100 >= chance) {
    notes[missKey(nest.key)] = misses + 1
    await db.dungeonProgress.updateMany({ where: { characterId: hero.id, dungeonId }, data: { trophyMisses: notes } })
    return null
  }
  await db.cosmetic.create({ data: { userId: hero.userId, type: 'nest', refId: nest.key } })
  return { key: nest.key, name: nest.name, rarity: nest.rarity, lore: nest.lore, boss: nest.source.boss, kill: misses + 1, chance }
}
