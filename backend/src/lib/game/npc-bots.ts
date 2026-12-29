// =============================================================================
// npc-bots.ts — NPC bot generation for new player onboarding
//
// New players (< NPC_FIGHT_THRESHOLD total PvP fights) face NPC bots
// with reduced stats to guarantee a positive first experience.
// Bots are virtual — they do NOT exist in the database.
// =============================================================================

import type { PrismaClient } from '@prisma/client'
import type { CharacterStats, CharacterClassType } from './combat'
import { emptyPassiveBonuses } from './passives'
import { excludeOwnCharacters } from './pvp-opponent'
import {
  BOT_ROSTER,
  rosterForClass,
  styleMultiplier,
  type BotFighter,
  type LeanStat,
} from './bot-roster'

/** Number of bot fights before transitioning to real PvP */
export const NPC_FIGHT_THRESHOLD = 3

/** Bot ID prefix — used to detect bot opponents throughout the PvP pipeline */
export const NPC_BOT_PREFIX = 'npc_'

/** Check if an opponent ID belongs to an NPC bot */
export function isNpcBot(opponentId: string): boolean {
  return opponentId.startsWith(NPC_BOT_PREFIX)
}

/** Check if a player still qualifies for bot matches */
export function shouldFaceBots(pvpWins: number, pvpLosses: number): boolean {
  return (pvpWins + pvpLosses) < NPC_FIGHT_THRESHOLD
}

/** Fewer real rivals than this, and /pvp/opponents fills the list with bots. */
export const MIN_OPPONENTS = 3
/** A newcomer's list lives on the phone while he fights through it: its last bot still answers. */
const FIGHTS_FROM_ONE_LIST = 5

/** Whether /pvp/opponents puts bots before this hero, or did a list ago. Nobody else can fight one. */
export async function facesBots(
  db: Pick<PrismaClient, 'character'>,
  hero: { id: string; userId: string; pvpWins: number; pvpLosses: number },
): Promise<boolean> {
  if (hero.pvpWins + hero.pvpLosses < NPC_FIGHT_THRESHOLD + FIGHTS_FROM_ONE_LIST) return true
  const rivals = await db.character.findMany({
    where: excludeOwnCharacters(hero.id, hero.userId), select: { id: true }, take: MIN_OPPONENTS,
  })
  return rivals.length < MIN_OPPONENTS
}

// --- Bot stat scaling per fight number ---
// Fight 1: 50% stats, Fight 2: 65%, Fight 3: 80%. At 65% a fresh L1 warrior
// on auto lost the very first arena fight to a rogue bot (11 rounds, the bot
// stuck at 44/131 for five rounds) — QA 2026-12-20, B13. The first fights of a
// new player must be near-certain wins; the dice supply the tension.
export const BOT_DIFFICULTY: Record<number, number> = {
  0: 0.5,
  1: 0.65,
  2: 0.8,
}

function getBotDifficulty(totalFights: number): number {
  return BOT_DIFFICULTY[totalFights] ?? 0.8
}

/** The bot fighter an id names: `npc_{class}_{fightIndex}_{timestamp}_{rosterIndex}`.
 *  Ids from before the roster (no fourth part) get a fixed fighter of their
 *  class, so a fight started on an old card still has a real skin. */
export function botFighterForId(botId: string): BotFighter {
  const parts = botId.replace(NPC_BOT_PREFIX, '').split('_')
  const cls = (BOT_CLASSES.includes(parts[0] as CharacterClassType) ? parts[0] : 'warrior') as CharacterClassType
  const rosterIndex = Number.parseInt(parts[3] ?? '', 10)
  const named = Number.isInteger(rosterIndex) ? BOT_ROSTER[rosterIndex] : undefined
  if (named && named.class === cls) return named
  const pool = rosterForClass(cls)
  const fightIndex = Math.max(0, Number.parseInt(parts[1] ?? '', 10) || 0)
  return pool[fightIndex % pool.length]
}

const BOT_CLASSES: CharacterClassType[] = ['warrior', 'rogue', 'mage', 'tank']

/** Bot class differs from the player's and rotates with the fight index. */
export function botClassFor(playerClass: CharacterClassType, fightIndex: number): CharacterClassType {
  const at = BOT_CLASSES.indexOf(playerClass)
  return BOT_CLASSES[(Math.max(0, at) + fightIndex + 1) % BOT_CLASSES.length]
}

/**
 * Generate a unique bot ID that encodes the class, the fight number and the
 * roster fighter. Format: npc_{class}_{fightIndex}_{timestamp}_{rosterIndex}
 */
export function generateBotId(fighter: BotFighter, fightIndex: number): string {
  return `${NPC_BOT_PREFIX}${fighter.class}_${fightIndex}_${Date.now()}_${fighter.index}`
}

/**
 * Calculate maxHp using the same formula as character creation.
 */
function calculateMaxHp(vit: number, end: number): number {
  return 80 + vit * 5 + end * 3
}

/**
 * Generate an NPC bot opponent card for the opponents list.
 * Returns the same shape as the Prisma character select in /pvp/opponents.
 */
export function generateBotOpponentCard(
  playerLevel: number,
  playerClass: CharacterClassType,
  fightIndex: number,
  /** The player's combat stats and fight count. With them the card shows the
   *  bot as /pvp/match/start will build it (generateBotCombatStats). The old
   *  base-10 card showed 128 HP for a bot that fought at 136, and its win
   *  chance was computed from the wrong stats (QA 2026-12-16). */
  real?: { playerStats: CharacterStats; totalFights: number },
  /** The roster fighter to show; /pvp/opponents picks them so a list never
   *  repeats a face. Defaults to the fixed fighter for this class and index. */
  fighter: BotFighter = rosterForClass(botClassFor(playerClass, fightIndex))[fightIndex % 20],
): Record<string, unknown> {
  const botId = generateBotId(fighter, fightIndex)
  const card = {
    id: botId,
    origin: fighter.origin,
    gender: fighter.gender,
    avatar: fighter.skinKey,
    // Client hints — do NOT affect gameplay
    isNpcBot: true,
    isBot: true,
    botTitle: fighter.style.title,
    botStyle: fighter.style.key,
    level: playerLevel,
    pvpRating: 1000,
    pvpWins: fightIndex,
    pvpLosses: 0,
    pvpWinStreak: 0,
    gearScore: 0,
    // Matchmaking sort fields
    ratingDiff: 0,
    levelDiff: 0,
    gearDiff: 0,
  }

  const base = real?.playerStats ?? plainPlayerStats(playerLevel)
  const fight = generateBotCombatStats(botId, base, real ? real.totalFights : fightIndex)
  return {
    ...card,
    characterName: fight.name,
    class: fight.class,
    maxHp: fight.maxHp,
    armor: fight.armor,
    magicResist: fight.magicResist,
    str: fight.str, agi: fight.agi, vit: fight.vit, int: fight.int, wis: fight.wis, luk: fight.luk, cha: fight.cha,
  }
}

/** Base-10 stand-in used when the player's combat stats could not be loaded. */
function plainPlayerStats(level: number): CharacterStats {
  return {
    id: 'stand-in', name: '', class: 'warrior', level,
    str: 10, agi: 10, vit: 10, end: 10, int: 10, wis: 10, luk: 10, cha: 10,
    maxHp: calculateMaxHp(10, 10), currentHp: calculateMaxHp(10, 10),
    armor: 5, magicResist: 5,
    combatStance: { attack: 'chest', defense: 'chest' },
    equippedSkills: [],
    passiveBonuses: emptyPassiveBonuses(),
  } as CharacterStats
}

/**
 * Generate full CharacterStats for an NPC bot (used by combat engine).
 * The bot has NO skills and NO passive bonuses — pure auto-attack.
 * Stats are the player's, scaled down by fight number and leaned by the
 * fighter's style; a style moves points between stats, never adds them.
 */
export function generateBotCombatStats(
  botId: string,
  playerStats: CharacterStats,
  totalFights: number,
): CharacterStats {
  const difficulty = getBotDifficulty(totalFights)
  const fighter = botFighterForId(botId)
  const style = fighter.style
  const leaned = (stat: LeanStat) =>
    Math.max(1, Math.floor(playerStats[stat] * difficulty * styleMultiplier(style, stat)))
  const defended = (value: number) => Math.max(1, Math.floor(value * difficulty * style.defense))

  const str = leaned('str')
  const agi = leaned('agi')
  const vit = leaned('vit')
  const end = leaned('end')
  const int_ = leaned('int')
  const wis = leaned('wis')
  // Bot LUK is heavily nerfed — reduces crit chance significantly
  const luk = Math.max(1, Math.floor(playerStats.luk * difficulty * 0.4))
  const cha = Math.max(1, Math.floor(playerStats.cha * difficulty))

  const maxHp = calculateMaxHp(vit, end)

  return {
    id: botId,
    name: fighter.name,
    class: fighter.class,
    level: playerStats.level,
    str,
    agi,
    vit,
    end,
    int: int_,
    wis,
    luk,
    cha,
    maxHp,
    currentHp: maxHp,
    armor: defended(playerStats.armor),
    magicResist: defended(playerStats.magicResist),
    avatar: fighter.skinKey,
    combatStance: { attack: 'chest', defense: 'chest' },
    equippedSkills: [], // Bots have no skills — auto-attack only
    passiveBonuses: emptyPassiveBonuses(), // No passive bonuses
  }
}
