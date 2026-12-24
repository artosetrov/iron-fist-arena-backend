/**
 * Runaway Cart: the Gold Mine's bonus ride (2026-12-24).
 *
 * Replaces the falling-coins round. The player loads gold on the left or the
 * right of a moving cart; a cart that leans too far tips and half the load is
 * lost. Three depths, a lift after each: haul up, or go deeper for more.
 *
 * The ride is a real-time game on the client, so what it carried is reported,
 * not known. The server owns everything that has a price: whether this cart's
 * tunnel hides a secret wall, what the chest behind it holds, how deep a ride
 * of this length can have gone, and the most it can pay.
 *
 * One ride per cart and RIDES_PER_DAY per account. The day's limit is what
 * holds the economy: carts can go 18 times a day per hero, an account can have
 * five heroes on one wallet, and ECONOMY_RULES R13 keeps the whole mine under a
 * quarter of an active player's gold (tests/economy/gold-mine-share.test.ts).
 * Legacy app versions still play the old round through /slot-minigame
 * (shaft-catalog.ts).
 */

export const RIDE_GAME_TYPE = 'gold_mine_cart' as const

/** Seconds per depth. Mirrors `CartTuning.legSeconds` in CartRideEngine.swift. */
export const RIDE_LEG_SECONDS = 20
export const RIDE_DEPTHS = 3
/** Rides wait at the lift for a decision, so the session outlives the 60 s. */
export const RIDE_SESSION_TTL_SEC = 600

/** Rides an account has per UTC day. Live key `gold_mine.rides_per_day`. */
export const RIDES_PER_DAY = 3

/** The most one ride can pay, chest aside. */
export const RIDE_MAX_GOLD = 150
/** Share of the load that is left when the cart tips. */
export const RIDE_TIP_KEEP = 0.5
/** One gem lies in the last depth. */
export const RIDE_GEM_CAP = 1
/**
 * More than anybody can carry out of a depth: about 5 % above the best of 500
 * bot rides tapping five times a second (94 / 230 / 439).
 */
export const RIDE_CARRY_CEILING: readonly number[] = [100, 240, 460]

/** Chance that a cart's tunnel hides a secret wall. */
export const SECRET_WALL_CHANCE = 0.35
/** A chest without gear counts up to this; the last one holds rare gear or better. */
export const SECRET_CHEST_PITY = 20
export const SECRET_CHEST_GOLD_MIN = 30
export const SECRET_CHEST_GOLD_MAX = 60
export const SECRET_CHEST_POTION = 'stamina_potion_small' as const

export type ChestTier = 'gold' | 'potion' | 'rare' | 'epic' | 'legendary'
export type GearTier = Extract<ChestTier, 'rare' | 'epic' | 'legendary'>

/** Percent. Shown to the player on the mine screen, so this is a promise. */
const CHEST_ODDS: Readonly<Record<ChestTier, number>> = {
  gold: 78,
  potion: 17,
  rare: 4.2,
  epic: 0.7,
  legendary: 0.1,
}
const TIER_ORDER: readonly ChestTier[] = ['gold', 'potion', 'rare', 'epic', 'legendary']

/** The catalog has no gear of the tier below these levels (drops reach level + 2). */
const GEAR_FROM_LEVEL: Readonly<Record<GearTier, number>> = { rare: 1, epic: 8, legendary: 13 }

export function isGearTier(tier: ChestTier): tier is GearTier {
  return tier === 'rare' || tier === 'epic' || tier === 'legendary'
}

/** The odds at this level: a tier with no gear yet falls to the one below it. */
export function chestOdds(gearLevel: number): Record<ChestTier, number> {
  const odds = { ...CHEST_ODDS }
  if (gearLevel < GEAR_FROM_LEVEL.legendary) {
    odds.epic += odds.legendary
    odds.legendary = 0
  }
  if (gearLevel < GEAR_FROM_LEVEL.epic) {
    odds.rare += odds.epic
    odds.epic = 0
  }
  return odds
}

export function chestOddsList(gearLevel: number): Array<{ tier: ChestTier; percent: number }> {
  const odds = chestOdds(gearLevel)
  return TIER_ORDER.filter((tier) => odds[tier] > 0).map((tier) => ({
    tier,
    percent: Math.round(odds[tier] * 10) / 10,
  }))
}

export function rollChestTier(gearLevel: number, random: () => number = Math.random): ChestTier {
  const odds = chestOdds(gearLevel)
  const total = TIER_ORDER.reduce((sum, tier) => sum + odds[tier], 0)
  let roll = random() * total
  for (const tier of TIER_ORDER) {
    if (odds[tier] <= 0) continue
    roll -= odds[tier]
    if (roll < 0) return tier
  }
  return 'gold'
}

/** What this cart's tunnel hides. Decided when the ride opens, told when it ends. */
export interface RideSecret {
  wall: boolean
  tier: ChestTier
  gold: number
}

export function rollRideSecret(gearLevel: number, random: () => number = Math.random): RideSecret {
  const spread = SECRET_CHEST_GOLD_MAX - SECRET_CHEST_GOLD_MIN + 1
  return {
    wall: random() < SECRET_WALL_CHANCE,
    tier: rollChestTier(gearLevel, random),
    gold: SECRET_CHEST_GOLD_MIN + Math.min(spread - 1, Math.floor(random() * spread)),
  }
}

export function parseRideSecret(value: unknown): RideSecret | null {
  if (!value || typeof value !== 'object') return null
  const raw = value as Record<string, unknown>
  if (typeof raw.wall !== 'boolean' || typeof raw.gold !== 'number') return null
  if (!TIER_ORDER.includes(raw.tier as ChestTier)) return null
  return { wall: raw.wall, tier: raw.tier as ChestTier, gold: raw.gold }
}

/** `sinceGear` = chests opened since the last one with gear. */
export function tierWithPity(tier: ChestTier, sinceGear: number): ChestTier {
  return !isGearTier(tier) && sinceGear + 1 >= SECRET_CHEST_PITY ? 'rare' : tier
}

/**
 * The shortest a ride to this depth can have taken. A tipped cart may have
 * tipped right after the last lift. Slow motion only makes rides longer.
 */
export function minRideSeconds(depth: number, tipped: boolean): number {
  const full = tipped ? depth - 1 : depth
  // 5 % off: the client's clock starts after the session row is written, but
  // the two clocks may drift.
  return full * RIDE_LEG_SECONDS * 0.95
}

export interface RideClaim {
  depth: number
  carried: number
  tipped: boolean
  gem: boolean
}

export function settleRide(claim: RideClaim): { gold: number; gems: number } {
  const depth = Math.min(RIDE_DEPTHS, Math.max(1, Math.floor(claim.depth)))
  const carried = Math.min(RIDE_CARRY_CEILING[depth - 1], Math.max(0, Math.floor(claim.carried)))
  const kept = claim.tipped ? Math.floor(carried * RIDE_TIP_KEEP) : carried
  return {
    gold: Math.min(RIDE_MAX_GOLD, kept),
    gems: claim.gem && depth === RIDE_DEPTHS ? RIDE_GEM_CAP : 0,
  }
}

/** The UTC day `now` falls in. */
export function rideDay(now: Date): { start: Date; end: Date } {
  const start = new Date(Date.UTC(now.getUTCFullYear(), now.getUTCMonth(), now.getUTCDate()))
  return { start, end: new Date(start.getTime() + 24 * 60 * 60 * 1000) }
}

/** Everything the app prints about the ride. */
export function rideEconomyJson(gearLevel: number, history: { found: number; sinceGear: number; best: number }, day: { limit: number; taken: number; end: Date }) {
  return {
    max_gold: RIDE_MAX_GOLD,
    rides_per_day: day.limit,
    rides_left: Math.max(0, day.limit - day.taken),
    rides_reset_at: day.end.toISOString(),
    tip_keep_percent: Math.round(RIDE_TIP_KEEP * 100),
    leg_seconds: RIDE_LEG_SECONDS,
    depths: RIDE_DEPTHS,
    wall_chance_percent: Math.round(SECRET_WALL_CHANCE * 100),
    chest_odds: chestOddsList(gearLevel),
    chest_gold_min: SECRET_CHEST_GOLD_MIN,
    chest_gold_max: SECRET_CHEST_GOLD_MAX,
    chest_pity: SECRET_CHEST_PITY,
    chests_found: history.found,
    chests_since_gear: history.sinceGear,
    best_gold: history.best,
  }
}
