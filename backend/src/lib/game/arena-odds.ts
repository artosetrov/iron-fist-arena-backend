// =============================================================================
// arena-odds.ts — what the rival's card says about the fight before it starts
//
// The app used to guess the chance itself from attack, armor, health and agility,
// without the worn gear's attributes: 10 to 45 points off the engine on average.
// The server has both fighters whole, so it counts how many blows each of them
// needs to finish the other. Within 4-10 points of 200 simulated fights at levels
// 3 to 50 (typical heroes against the arena's bots, half on AUTO). It knows
// nothing of runes, traits and sets: they are what is left of the error.
// =============================================================================

import { courage, courageView, type CourageConfig, type CourageView } from './courage'
import { attackPower, diceHitProfile, type CharacterStats } from './combat'

export interface ArenaOdds {
  /** Chance to win, percent. */
  win: number
  /** The rival's blow before dice, armor and talents: Status calls it attack power. */
  attack: number
  yourAttack: number
  /** What calling out this stronger rival gives (courage.ts); null without it. */
  courage: CourageView | null
}

const ATTRIBUTES = ['str', 'agi', 'vit', 'end', 'int', 'wis', 'luk', 'cha'] as const
export type AttributeTotals = Record<(typeof ATTRIBUTES)[number], number>

/** What he fights with: his own points, the worn gear, talents and prestige. */
export const attributeTotals = (c: CharacterStats): AttributeTotals =>
  Object.fromEntries(ATTRIBUTES.map((key) => [key, Math.round(c[key])])) as AttributeTotals

const STEEPNESS = 3
const [LEAST, MOST] = [5, 95]

/** `rule`: Courage's numbers when it is open for this player and the duel is one it belongs to. */
export async function arenaOdds(me: CharacterStats, rival: CharacterStats, rule: CourageConfig | null = null): Promise<ArenaOdds> {
  const [mine, his, yourAttack, attack] = await Promise.all([
    diceHitProfile(me, rival), diceHitProfile(rival, me), attackPower(me), attackPower(rival),
  ])
  const brave = rule ? courage({ maxHp: me.maxHp, hit: mine.hit }, { maxHp: rival.maxHp, hit: his.hit }, rule) : null
  const lead = Math.log((me.maxHp / (his.hit * (brave?.foe ?? 1))) / (rival.maxHp / (mine.hit * (brave?.hero ?? 1))))
  const win = 100 / (1 + Math.exp(-STEEPNESS * lead))
  return { win: Math.round(Math.min(MOST, Math.max(LEAST, win))), attack, yourAttack, courage: brave ? courageView(brave) : null }
}
