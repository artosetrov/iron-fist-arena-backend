// =============================================================================
// live-config.ts — Centralized live game config reader
// Reads from GameConfig DB with balance.ts constants as fallbacks
// =============================================================================

import { RIDES_PER_DAY } from './runaway-cart'
import { getGameConfig, getGameConfigs } from './config'
import { resolveTierRanges, ladderContract, type PvPLadderContract } from './tier'
import {
  STAMINA, HP_REGEN, GOLD_REWARDS, XP_REWARDS, FIRST_WIN_BONUS,
  COMBAT, ELO, PRESTIGE, BATTLE_PASS, SKILLS, PASSIVES,
  GEM_COSTS, GUEST_BIND, INVENTORY, EXTRA_PVP, DROP_CHANCES, RARITY_DISTRIBUTION,
  UPGRADE_CHANCES, WIN_STREAK_BONUSES, DAILY_LOGIN_REWARDS, PVP_RANKS,
  STAMINA_REFILL_DR, STAMINA_POTION_DR, TRAINING_XP_DR, MATCHMAKING, ZONE_MATRIX, DICE, DUNGEON_LAPS,
  type DailyLoginRewardDef,
  LEVEL_GAP,
  COURAGE,
  DUNGEON_PAY,
} from './balance'

// --- Stamina ---
export async function getStaminaConfig() {
  const configs = await getGameConfigs({
    'stamina.max': STAMINA.MAX,
    'stamina.regen_rate': STAMINA.REGEN_RATE,
    'stamina.regen_interval_minutes': STAMINA.REGEN_INTERVAL_MINUTES,
    'stamina.pvp_cost': STAMINA.PVP_COST,
    'stamina.dungeon_easy': STAMINA.DUNGEON_EASY,
    'stamina.dungeon_normal': STAMINA.DUNGEON_NORMAL,
    'stamina.dungeon_hard': STAMINA.DUNGEON_HARD,
    'stamina.boss': STAMINA.BOSS,
    'stamina.training': STAMINA.TRAINING,
    'stamina.free_pvp_per_day': STAMINA.FREE_PVP_PER_DAY,
  })
  return {
    MAX: configs['stamina.max'] as number,
    REGEN_RATE: configs['stamina.regen_rate'] as number,
    REGEN_INTERVAL_MINUTES: configs['stamina.regen_interval_minutes'] as number,
    PVP_COST: configs['stamina.pvp_cost'] as number,
    DUNGEON_EASY: configs['stamina.dungeon_easy'] as number,
    DUNGEON_NORMAL: configs['stamina.dungeon_normal'] as number,
    DUNGEON_HARD: configs['stamina.dungeon_hard'] as number,
    BOSS: configs['stamina.boss'] as number,
    TRAINING: configs['stamina.training'] as number,
    FREE_PVP_PER_DAY: configs['stamina.free_pvp_per_day'] as number,
  }
}

// --- HP Regen ---
export async function getHpRegenConfig() {
  const configs = await getGameConfigs({
    'hp_regen.regen_rate': HP_REGEN.REGEN_RATE,
    'hp_regen.regen_interval_minutes': HP_REGEN.REGEN_INTERVAL_MINUTES,
  })
  return {
    REGEN_RATE: configs['hp_regen.regen_rate'] as number,
    REGEN_INTERVAL_MINUTES: configs['hp_regen.regen_interval_minutes'] as number,
  }
}

// --- Gold Rewards ---
export async function getGoldRewardsConfig() {
  const configs = await getGameConfigs({
    'gold_rewards.pvp_win_base': GOLD_REWARDS.PVP_WIN_BASE,
    'gold_rewards.pvp_loss_base': GOLD_REWARDS.PVP_LOSS_BASE,
    'gold_rewards.training_win': GOLD_REWARDS.TRAINING_WIN,
    'gold_rewards.training_loss': GOLD_REWARDS.TRAINING_LOSS,
    'gold_rewards.revenge_multiplier': GOLD_REWARDS.REVENGE_MULTIPLIER,
    'gold_rewards.defender_reward_share': GOLD_REWARDS.DEFENDER_REWARD_SHARE,
    'gold_rewards.defender_paid_per_day': GOLD_REWARDS.DEFENDER_PAID_PER_DAY,
  })
  return {
    PVP_WIN_BASE: configs['gold_rewards.pvp_win_base'] as number,
    PVP_LOSS_BASE: configs['gold_rewards.pvp_loss_base'] as number,
    TRAINING_WIN: configs['gold_rewards.training_win'] as number,
    TRAINING_LOSS: configs['gold_rewards.training_loss'] as number,
    REVENGE_MULTIPLIER: configs['gold_rewards.revenge_multiplier'] as number,
    DEFENDER_REWARD_SHARE: configs['gold_rewards.defender_reward_share'] as number,
    DEFENDER_PAID_PER_DAY: configs['gold_rewards.defender_paid_per_day'] as number,
  }
}

// --- XP Rewards ---
export async function getXpRewardsConfig() {
  const configs = await getGameConfigs({
    'xp_rewards.pvp_win_xp': XP_REWARDS.PVP_WIN_XP,
    'xp_rewards.pvp_loss_xp': XP_REWARDS.PVP_LOSS_XP,
    'xp_rewards.training_win_xp': XP_REWARDS.TRAINING_WIN_XP,
    'xp_rewards.training_loss_xp': XP_REWARDS.TRAINING_LOSS_XP,
  })
  return {
    PVP_WIN_XP: configs['xp_rewards.pvp_win_xp'] as number,
    PVP_LOSS_XP: configs['xp_rewards.pvp_loss_xp'] as number,
    TRAINING_WIN_XP: configs['xp_rewards.training_win_xp'] as number,
    TRAINING_LOSS_XP: configs['xp_rewards.training_loss_xp'] as number,
  }
}

// --- First Win Bonus ---
export async function getFirstWinBonusConfig() {
  const configs = await getGameConfigs({
    'first_win_bonus.gold_mult': FIRST_WIN_BONUS.GOLD_MULT,
    'first_win_bonus.xp_mult': FIRST_WIN_BONUS.XP_MULT,
  })
  return {
    GOLD_MULT: configs['first_win_bonus.gold_mult'] as number,
    XP_MULT: configs['first_win_bonus.xp_mult'] as number,
  }
}

// --- Combat ---
export async function getCombatConfig() {
  const configs = await getGameConfigs({
    'combat.max_turns': COMBAT.MAX_TURNS,
    'combat.min_damage': COMBAT.MIN_DAMAGE,
    'combat.crit_multiplier': COMBAT.CRIT_MULTIPLIER,
    'combat.max_crit_chance': COMBAT.MAX_CRIT_CHANCE,
    'combat.max_dodge_chance': COMBAT.MAX_DODGE_CHANCE,
    'combat.rogue_dodge_bonus': COMBAT.ROGUE_DODGE_BONUS,
    'combat.tank_damage_reduction': COMBAT.TANK_DAMAGE_REDUCTION,
    'combat.damage_variance': COMBAT.DAMAGE_VARIANCE,
    'combat.poison_armor_penetration': COMBAT.POISON_ARMOR_PENETRATION,
    'combat.max_resist_reduction': COMBAT.MAX_RESIST_REDUCTION,
    'combat.poison_max_resist_reduction': COMBAT.POISON_MAX_RESIST_REDUCTION,
    'combat.magic_max_resist_reduction': COMBAT.MAGIC_MAX_RESIST_REDUCTION,
    'combat.magic_dodge_share': COMBAT.MAGIC_DODGE_SHARE,
    'combat.crit_per_luk': COMBAT.CRIT_PER_LUK,
    'combat.crit_per_agi': COMBAT.CRIT_PER_AGI,
    'combat.dodge_per_agi': COMBAT.DODGE_PER_AGI,
    'combat.dodge_per_luk': COMBAT.DODGE_PER_LUK,
    // W3.D1 — CHA miss chance (replaces legacy cha_intimidation_*)
    'combat.cha_miss_per_point': COMBAT.CHA_MISS_PER_POINT,
    'combat.cha_miss_cap': COMBAT.CHA_MISS_CAP,
    // W3.D2 — Rogue Execute finisher
    'combat.rogue_execute_hp_threshold': COMBAT.ROGUE_EXECUTE_HP_THRESHOLD,
    'combat.rogue_execute_damage_bonus': COMBAT.ROGUE_EXECUTE_DAMAGE_BONUS,
    // Combat v2 — zone matrix (COMBAT_V2_DESIGN.md §3). Env `COMBAT_V2=true`
    // is the deploy-time default; the game_config row wins when present so
    // the admin can flip it live.
    'combat.zone_matrix_v2': process.env.COMBAT_V2 === 'true',
    'combat.zone.head_crit_mult': ZONE_MATRIX.HEAD_CRIT_MULT,
    'combat.zone.head_blocked_mult': ZONE_MATRIX.HEAD_BLOCKED_MULT,
    'combat.zone.head_counter_mult': ZONE_MATRIX.HEAD_COUNTER_MULT,
    'combat.zone.chest_blocked_mult': ZONE_MATRIX.CHEST_BLOCKED_MULT,
    'combat.zone.legs_open_mult': ZONE_MATRIX.LEGS_OPEN_MULT,
    'combat.zone.legs_blocked_mult': ZONE_MATRIX.LEGS_BLOCKED_MULT,
  })
  return {
    MAX_TURNS: configs['combat.max_turns'] as number,
    MIN_DAMAGE: configs['combat.min_damage'] as number,
    CRIT_MULTIPLIER: configs['combat.crit_multiplier'] as number,
    MAX_CRIT_CHANCE: configs['combat.max_crit_chance'] as number,
    MAX_DODGE_CHANCE: configs['combat.max_dodge_chance'] as number,
    ROGUE_DODGE_BONUS: configs['combat.rogue_dodge_bonus'] as number,
    TANK_DAMAGE_REDUCTION: configs['combat.tank_damage_reduction'] as number,
    DAMAGE_VARIANCE: configs['combat.damage_variance'] as number,
    POISON_ARMOR_PENETRATION: configs['combat.poison_armor_penetration'] as number,
    MAX_RESIST_REDUCTION: configs['combat.max_resist_reduction'] as number,
    POISON_MAX_RESIST_REDUCTION: configs['combat.poison_max_resist_reduction'] as number,
    MAGIC_MAX_RESIST_REDUCTION: configs['combat.magic_max_resist_reduction'] as number,
    MAGIC_DODGE_SHARE: configs['combat.magic_dodge_share'] as number,
    CRIT_PER_LUK: configs['combat.crit_per_luk'] as number,
    CRIT_PER_AGI: configs['combat.crit_per_agi'] as number,
    DODGE_PER_AGI: configs['combat.dodge_per_agi'] as number,
    DODGE_PER_LUK: configs['combat.dodge_per_luk'] as number,
    // W3.D1 — CHA miss chance (replaces legacy cha_intimidation_*)
    CHA_MISS_PER_POINT: configs['combat.cha_miss_per_point'] as number,
    CHA_MISS_CAP: configs['combat.cha_miss_cap'] as number,
    // W3.D2 — Rogue Execute finisher
    ROGUE_EXECUTE_HP_THRESHOLD: configs['combat.rogue_execute_hp_threshold'] as number,
    ROGUE_EXECUTE_DAMAGE_BONUS: configs['combat.rogue_execute_damage_bonus'] as number,
    ZONE_MATRIX_V2: configs['combat.zone_matrix_v2'] === true || configs['combat.zone_matrix_v2'] === 'true',
    ZONE: {
      HEAD_CRIT_MULT: configs['combat.zone.head_crit_mult'] as number,
      HEAD_BLOCKED_MULT: configs['combat.zone.head_blocked_mult'] as number,
      HEAD_COUNTER_MULT: configs['combat.zone.head_counter_mult'] as number,
      CHEST_BLOCKED_MULT: configs['combat.zone.chest_blocked_mult'] as number,
      LEGS_OPEN_MULT: configs['combat.zone.legs_open_mult'] as number,
      LEGS_BLOCKED_MULT: configs['combat.zone.legs_blocked_mult'] as number,
    },
  }
}

// --- Dice combat ---
// Every DICE constant is live-tunable as `dice.<snake_case>` (e.g. dice.damage_scale).
export async function getDiceConfig(): Promise<{ -readonly [K in keyof typeof DICE]: number }> {
  const keys = Object.keys(DICE) as Array<keyof typeof DICE>
  const defaults = Object.fromEntries(keys.map((k) => [`dice.${k.toLowerCase()}`, DICE[k]]))
  const configs = await getGameConfigs(defaults)
  const out = {} as { -readonly [K in keyof typeof DICE]: number }
  for (const k of keys) {
    const v = Number(configs[`dice.${k.toLowerCase()}`])
    out[k] = Number.isFinite(v) ? v : DICE[k]
  }
  return out
}

// --- Dungeon laps: every number of DUNGEON_LAPS, live as dungeon_laps.* ---
export async function getDungeonLapsConfig(): Promise<{ -readonly [K in keyof typeof DUNGEON_LAPS]: number }> {
  const keys = Object.keys(DUNGEON_LAPS) as Array<keyof typeof DUNGEON_LAPS>
  const configs = await getGameConfigs(Object.fromEntries(keys.map((k) => [`dungeon_laps.${k.toLowerCase()}`, DUNGEON_LAPS[k]])))
  const out = {} as { -readonly [K in keyof typeof DUNGEON_LAPS]: number }
  for (const k of keys) {
    const v = Number(configs[`dungeon_laps.${k.toLowerCase()}`])
    out[k] = Number.isFinite(v) && v >= 0 ? v : DUNGEON_LAPS[k]
  }
  return out
}

// --- What a dungeon boss pays: DUNGEON_PAY, live as dungeon_pay.* (shares of an arena win, 0…3) ---
export async function getDungeonPayConfig(): Promise<{ -readonly [K in keyof typeof DUNGEON_PAY]: number }> {
  const keys = Object.keys(DUNGEON_PAY) as Array<keyof typeof DUNGEON_PAY>
  const configs = await getGameConfigs(Object.fromEntries(keys.map((k) => [`dungeon_pay.${k.toLowerCase()}`, DUNGEON_PAY[k]])))
  const out = {} as { -readonly [K in keyof typeof DUNGEON_PAY]: number }
  for (const k of keys) {
    const v = Number(configs[`dungeon_pay.${k.toLowerCase()}`])
    out[k] = Number.isFinite(v) && v >= 0 && v <= 3 ? v : DUNGEON_PAY[k]
  }
  return out
}

// --- A hero who calls out a stronger one: COURAGE, live as courage.* (both 0…1) ---
export async function getCourageConfig(): Promise<{ -readonly [K in keyof typeof COURAGE]: number }> {
  const keys = Object.keys(COURAGE) as Array<keyof typeof COURAGE>
  const configs = await getGameConfigs(Object.fromEntries(keys.map((k) => [`courage.${k.toLowerCase()}`, COURAGE[k]])))
  const out = {} as { -readonly [K in keyof typeof COURAGE]: number }
  for (const k of keys) {
    const v = Number(configs[`courage.${k.toLowerCase()}`])
    out[k] = Number.isFinite(v) && v >= 0 && v <= 1 ? v : COURAGE[k]
  }
  return out
}

// --- A monster above the hero's level: every number of LEVEL_GAP, live as level_gap.* ---
// A value out of its range is not taken: a typo in the admin must not turn a
// dungeon into a wall or switch the rule's sign.
export async function getLevelGapConfig(): Promise<{ -readonly [K in keyof typeof LEVEL_GAP]: number }> {
  const keys = Object.keys(LEVEL_GAP) as Array<keyof typeof LEVEL_GAP>
  const max: Record<keyof typeof LEVEL_GAP, number> = { FREE_LEVELS: 50, STEP: 0.25, CAP: 0.9, FROM_LEVEL: 50 }
  const configs = await getGameConfigs(Object.fromEntries(keys.map((k) => [`level_gap.${k.toLowerCase()}`, LEVEL_GAP[k]])))
  const out = {} as { -readonly [K in keyof typeof LEVEL_GAP]: number }
  for (const k of keys) {
    const v = Number(configs[`level_gap.${k.toLowerCase()}`])
    out[k] = Number.isFinite(v) && v >= 0 && v <= max[k] ? v : LEVEL_GAP[k]
  }
  return out
}

// --- ELO ---
export async function getEloConfig() {
  const configs = await getGameConfigs({
    'elo.k_calibration': ELO.K_CALIBRATION,
    'elo.k_default': ELO.K_DEFAULT,
    'elo.calibration_games': ELO.CALIBRATION_GAMES,
    'elo.min_rating': ELO.MIN_RATING,
    'elo.rated_per_rival_per_day': ELO.RATED_PER_RIVAL_PER_DAY,
  })
  return {
    K_CALIBRATION: configs['elo.k_calibration'] as number,
    K_DEFAULT: configs['elo.k_default'] as number,
    CALIBRATION_GAMES: configs['elo.calibration_games'] as number,
    MIN_RATING: configs['elo.min_rating'] as number,
    RATED_PER_RIVAL_PER_DAY: configs['elo.rated_per_rival_per_day'] as number,
  }
}

// --- PvP Ranks (W3.D5 — Variant A ladder rewrite) ---
// Added Master + Platinum shifted. Each tier is 750 ELO wide with 3 divisions.
// Challenger is computed from leaderboard rank in tier.ts, not stored here.
export async function getPvpRanksConfig() {
  const configs = await getGameConfigs({
    'pvp_ranks.bronze': PVP_RANKS.BRONZE,
    'pvp_ranks.silver': PVP_RANKS.SILVER,
    'pvp_ranks.gold': PVP_RANKS.GOLD,
    'pvp_ranks.platinum': PVP_RANKS.PLATINUM,
    'pvp_ranks.diamond': PVP_RANKS.DIAMOND,
    'pvp_ranks.master': PVP_RANKS.MASTER,
    'pvp_ranks.grandmaster': PVP_RANKS.GRANDMASTER,
  })
  return {
    BRONZE: configs['pvp_ranks.bronze'] as number,
    SILVER: configs['pvp_ranks.silver'] as number,
    GOLD: configs['pvp_ranks.gold'] as number,
    PLATINUM: configs['pvp_ranks.platinum'] as number,
    DIAMOND: configs['pvp_ranks.diamond'] as number,
    MASTER: configs['pvp_ranks.master'] as number,
    GRANDMASTER: configs['pvp_ranks.grandmaster'] as number,
  }
}

/**
 * The live PvP ladder — the frozen table from tier.ts with the admin panel's
 * `pvp_ranks.*` floors applied (and rejected wholesale if they do not form a
 * valid ascending ladder; see `resolveTierRanges`).
 *
 * Every tier answer the server gives — leaderboard badges, and the contract
 * iOS renders from — must come through here, so that one edit in the balance
 * panel moves the whole game and not just one screen.
 */
export async function getPvpLadderRanges() {
  const floors = await getPvpRanksConfig()
  return resolveTierRanges({
    bronze: floors.BRONZE,
    silver: floors.SILVER,
    gold: floors.GOLD,
    platinum: floors.PLATINUM,
    diamond: floors.DIAMOND,
    master: floors.MASTER,
    grandmaster: floors.GRANDMASTER,
  })
}

/** Serializable ladder for `/api/game/init` → iOS `PvPLadder`. */
export async function getPvpLadderContract(): Promise<PvPLadderContract> {
  return ladderContract(await getPvpLadderRanges())
}

// --- Prestige ---
export async function getPrestigeConfig() {
  const configs = await getGameConfigs({
    'prestige.max_level': PRESTIGE.MAX_LEVEL,
    'prestige.stat_bonus_per_prestige': PRESTIGE.STAT_BONUS_PER_PRESTIGE,
    'prestige.stat_points_per_level': PRESTIGE.STAT_POINTS_PER_LEVEL,
  })
  return {
    MAX_LEVEL: configs['prestige.max_level'] as number,
    STAT_BONUS_PER_PRESTIGE: configs['prestige.stat_bonus_per_prestige'] as number,
    STAT_POINTS_PER_LEVEL: configs['prestige.stat_points_per_level'] as number,
  }
}

// --- Battle Pass ---
export async function getBattlePassConfig() {
  const configs = await getGameConfigs({
    'battle_pass.bp_xp_per_pvp': BATTLE_PASS.BP_XP_PER_PVP,
    'battle_pass.bp_xp_per_dungeon_floor': BATTLE_PASS.BP_XP_PER_DUNGEON_FLOOR,
    'battle_pass.bp_xp_per_quest': BATTLE_PASS.BP_XP_PER_QUEST,
    'battle_pass.bp_xp_per_achievement': BATTLE_PASS.BP_XP_PER_ACHIEVEMENT,
  })
  return {
    BP_XP_PER_PVP: configs['battle_pass.bp_xp_per_pvp'] as number,
    BP_XP_PER_DUNGEON_FLOOR: configs['battle_pass.bp_xp_per_dungeon_floor'] as number,
    BP_XP_PER_QUEST: configs['battle_pass.bp_xp_per_quest'] as number,
    BP_XP_PER_ACHIEVEMENT: configs['battle_pass.bp_xp_per_achievement'] as number,
  }
}

// --- Skills ---
export async function getSkillsConfig() {
  const configs = await getGameConfigs({
    'skills.max_equipped_slots': SKILLS.MAX_EQUIPPED_SLOTS,
    'skills.upgrade_gold_base': SKILLS.UPGRADE_GOLD_BASE,
    'skills.upgrade_gold_per_rank': SKILLS.UPGRADE_GOLD_PER_RANK,
    'skills.learn_gold_cost': SKILLS.LEARN_GOLD_COST,
  })
  return {
    MAX_EQUIPPED_SLOTS: configs['skills.max_equipped_slots'] as number,
    UPGRADE_GOLD_BASE: configs['skills.upgrade_gold_base'] as number,
    UPGRADE_GOLD_PER_RANK: configs['skills.upgrade_gold_per_rank'] as number,
    LEARN_GOLD_COST: configs['skills.learn_gold_cost'] as number,
  }
}

// --- Passives ---
export async function getPassivesConfig() {
  const configs = await getGameConfigs({
    'passives.points_per_level': PASSIVES.POINTS_PER_LEVEL,
    'passives.max_passive_points': PASSIVES.MAX_PASSIVE_POINTS,
    'passives.respec_gem_cost': PASSIVES.RESPEC_GEM_COST,
    'passives.free_respec_per_week': PASSIVES.FREE_RESPEC_PER_WEEK,
    'passives.free_respec_window_days': PASSIVES.FREE_RESPEC_WINDOW_DAYS,
  })
  return {
    POINTS_PER_LEVEL: configs['passives.points_per_level'] as number,
    MAX_PASSIVE_POINTS: configs['passives.max_passive_points'] as number,
    RESPEC_GEM_COST: configs['passives.respec_gem_cost'] as number,
    FREE_RESPEC_PER_WEEK: configs['passives.free_respec_per_week'] as number,
    FREE_RESPEC_WINDOW_DAYS: configs['passives.free_respec_window_days'] as number,
  }
}

// --- Gem Costs ---
export async function getGemCostsConfig() {
  const configs = await getGameConfigs({
    'gem_costs.stamina_refill': GEM_COSTS.STAMINA_REFILL,
    'gem_costs.stamina_refill_first_ever': GEM_COSTS.STAMINA_REFILL_FIRST_EVER,
    'gem_costs.extra_pvp_combat': GEM_COSTS.EXTRA_PVP_COMBAT,
    'gem_costs.battle_pass_premium': GEM_COSTS.BATTLE_PASS_PREMIUM,
    'gem_costs.gold_mine_buy_slot': GEM_COSTS.GOLD_MINE_BUY_SLOT,
    'gem_costs.gold_mine_boost': GEM_COSTS.GOLD_MINE_BOOST,
  })
  return {
    STAMINA_REFILL: configs['gem_costs.stamina_refill'] as number,
    STAMINA_REFILL_FIRST_EVER: configs['gem_costs.stamina_refill_first_ever'] as number,
    EXTRA_PVP_COMBAT: configs['gem_costs.extra_pvp_combat'] as number,
    BATTLE_PASS_PREMIUM: configs['gem_costs.battle_pass_premium'] as number,
    GOLD_MINE_BUY_SLOT: configs['gem_costs.gold_mine_buy_slot'] as number,
    GOLD_MINE_BOOST: configs['gem_costs.gold_mine_boost'] as number,
  }
}

// --- Gold Mine ---
export async function getGoldMineConfig() {
  const configs = await getGameConfigs({ 'gold_mine.rides_per_day': RIDES_PER_DAY })
  return { RIDES_PER_DAY: configs['gold_mine.rides_per_day'] as number }
}

// --- Binding a guest's hero ---
export async function getGuestBindConfig(): Promise<{ -readonly [K in keyof typeof GUEST_BIND]: number }> {
  const keys = Object.keys(GUEST_BIND) as (keyof typeof GUEST_BIND)[]
  const configs = await getGameConfigs(Object.fromEntries(keys.map((k) => [`guest_bind.${k.toLowerCase()}`, GUEST_BIND[k]])))
  return Object.fromEntries(
    keys.map((k) => [k, configs[`guest_bind.${k.toLowerCase()}`]]),
  ) as { -readonly [K in keyof typeof GUEST_BIND]: number }
}

// --- Inventory ---
// NOTE: `inventory.max_slots` removed from live-config (CRIT-04).
// MAX_SLOTS is a DERIVED value (BASE_SLOTS + MAX_EXPANSIONS*EXPAND_AMOUNT), not
// configurable. Per-character slot count lives on Character.inventorySlots.
// Do not re-introduce `inventory.max_slots` in game_config — it created
// a confusing two-source-of-truth bug where loot.ts read 100 while shop/expand
// correctly used per-character 28..58.
export async function getInventoryConfig() {
  const configs = await getGameConfigs({
    'inventory.base_slots': INVENTORY.BASE_SLOTS,
    'inventory.expand_amount': INVENTORY.EXPAND_AMOUNT,
    'inventory.expand_cost_gold': INVENTORY.EXPAND_COST_GOLD,
    'inventory.max_expansions': INVENTORY.MAX_EXPANSIONS,
  })
  const baseSlots = configs['inventory.base_slots'] as number
  const expandAmount = configs['inventory.expand_amount'] as number
  const maxExpansions = configs['inventory.max_expansions'] as number
  return {
    BASE_SLOTS: baseSlots,
    EXPAND_AMOUNT: expandAmount,
    EXPAND_COST_GOLD: configs['inventory.expand_cost_gold'] as number,
    MAX_EXPANSIONS: maxExpansions,
    /** Derived hard ceiling, not read from DB. */
    MAX_SLOTS: baseSlots + maxExpansions * expandAmount,
  }
}

// --- Drop Chances ---
export async function getDropChancesConfig() {
  const configs = await getGameConfigs({
    'drop_chances.pvp': DROP_CHANCES.pvp,
    'drop_chances.training': DROP_CHANCES.training,
    'drop_chances.dungeon_easy': DROP_CHANCES.dungeon_easy,
    'drop_chances.dungeon_normal': DROP_CHANCES.dungeon_normal,
    'drop_chances.dungeon_hard': DROP_CHANCES.dungeon_hard,
    'drop_chances.boss': DROP_CHANCES.boss,
  })
  return {
    pvp: configs['drop_chances.pvp'] as number,
    training: configs['drop_chances.training'] as number,
    dungeon_easy: configs['drop_chances.dungeon_easy'] as number,
    dungeon_normal: configs['drop_chances.dungeon_normal'] as number,
    dungeon_hard: configs['drop_chances.dungeon_hard'] as number,
    boss: configs['drop_chances.boss'] as number,
  }
}

// --- Rarity Distribution ---
export async function getRarityDistributionConfig() {
  const configs = await getGameConfigs({
    'rarity_distribution.common': RARITY_DISTRIBUTION.common,
    'rarity_distribution.uncommon': RARITY_DISTRIBUTION.uncommon,
    'rarity_distribution.rare': RARITY_DISTRIBUTION.rare,
    'rarity_distribution.epic': RARITY_DISTRIBUTION.epic,
    'rarity_distribution.legendary': RARITY_DISTRIBUTION.legendary,
  })
  return {
    common: configs['rarity_distribution.common'] as number,
    uncommon: configs['rarity_distribution.uncommon'] as number,
    rare: configs['rarity_distribution.rare'] as number,
    epic: configs['rarity_distribution.epic'] as number,
    legendary: configs['rarity_distribution.legendary'] as number,
  }
}

// --- Upgrade Chances ---
export async function getUpgradeChancesConfig(): Promise<number[]> {
  return await getGameConfig<number[]>('upgrade_chances', [...UPGRADE_CHANCES])
}

// --- Win Streak Bonuses ---
export async function getWinStreakConfig() {
  const configs = await getGameConfigs({
    // Fallbacks match the capped W3.D3 table; the old 0.2/0.5/1.0 would
    // have quietly restored the ×2 streak if the array ever shrank.
    'win_streak.3_bonus': WIN_STREAK_BONUSES[3] ?? 0.15,
    'win_streak.5_bonus': WIN_STREAK_BONUSES[5] ?? 0.3,
    'win_streak.8_bonus': WIN_STREAK_BONUSES[8] ?? 0.5,
  })
  return {
    BONUS_3: configs['win_streak.3_bonus'] as number,
    BONUS_5: configs['win_streak.5_bonus'] as number,
    BONUS_8: configs['win_streak.8_bonus'] as number,
  }
}

// --- Daily Login Rewards ---
export async function getDailyLoginRewardsConfig(): Promise<readonly DailyLoginRewardDef[]> {
  return await getGameConfig<readonly DailyLoginRewardDef[]>(
    'daily_login_rewards',
    DAILY_LOGIN_REWARDS,
  )
}

// --- Extra PVP ---
export async function getExtraPvpConfig() {
  const configs = await getGameConfigs({
    'extra_pvp.stamina_granted': EXTRA_PVP.STAMINA_GRANTED,
  })
  return {
    STAMINA_GRANTED: configs['extra_pvp.stamina_granted'] as number,
  }
}

// --- Stamina refill diminishing returns (admin: stamina_refill_dr.*) ---
export async function getStaminaRefillDRConfig() {
  const configs = await getGameConfigs({
    'stamina_refill_dr.daily_cap': STAMINA_REFILL_DR.DAILY_CAP,
    'stamina_refill_dr.cost_multipliers': [...STAMINA_REFILL_DR.COST_MULTIPLIERS],
  })
  const rawMults = configs['stamina_refill_dr.cost_multipliers']
  const mults = Array.isArray(rawMults)
    ? rawMults.map(Number).filter((n) => Number.isFinite(n) && n > 0)
    : [...STAMINA_REFILL_DR.COST_MULTIPLIERS]
  return {
    DAILY_CAP: Math.max(0, Number(configs['stamina_refill_dr.daily_cap']) || STAMINA_REFILL_DR.DAILY_CAP),
    COST_MULTIPLIERS: mults.length > 0 ? mults : [...STAMINA_REFILL_DR.COST_MULTIPLIERS],
  }
}

// --- Stamina potions a hero may drink a day (admin: stamina_potion_dr.*) ---
export async function getStaminaPotionDRConfig() {
  const configs = await getGameConfigs({
    'stamina_potion_dr.daily_cap': STAMINA_POTION_DR.DAILY_CAP,
  })
  const cap = Number(configs['stamina_potion_dr.daily_cap'])
  return { DAILY_CAP: Number.isFinite(cap) && cap >= 0 ? Math.floor(cap) : STAMINA_POTION_DR.DAILY_CAP }
}

// --- Training XP diminishing returns (admin: training_xp_dr.*) ---
export async function getTrainingXpDRConfig() {
  const configs = await getGameConfigs({
    'training_xp_dr.full_xp_clears': TRAINING_XP_DR.FULL_XP_CLEARS,
    'training_xp_dr.half_xp_clears': TRAINING_XP_DR.HALF_XP_CLEARS,
    'training_xp_dr.floor_multiplier': TRAINING_XP_DR.FLOOR_MULTIPLIER,
  })
  return {
    FULL_XP_CLEARS: configs['training_xp_dr.full_xp_clears'] as number,
    HALF_XP_CLEARS: configs['training_xp_dr.half_xp_clears'] as number,
    FLOOR_MULTIPLIER: configs['training_xp_dr.floor_multiplier'] as number,
  }
}

// --- Matchmaking (admin: matchmaking.*) ---
export async function getMatchmakingConfig() {
  const configs = await getGameConfigs({
    'matchmaking.level_range': MATCHMAKING.LEVEL_RANGE,
    'matchmaking.gear_score_tolerance': MATCHMAKING.GEAR_SCORE_TOLERANCE,
  })
  return {
    LEVEL_RANGE: configs['matchmaking.level_range'] as number,
    GEAR_SCORE_TOLERANCE: configs['matchmaking.gear_score_tolerance'] as number,
  }
}
