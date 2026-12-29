// =============================================================================
// dungeon.ts — Dungeon floor generation
// =============================================================================

// --- Types ---

export interface BossAbility {
  name: string;
  type: 'damage_aoe' | 'heal_self' | 'buff_self' | 'debuff_player' | 'summon' | 'enrage';
  trigger: 'hp_threshold' | 'every_n_turns' | 'on_start';
  triggerValue: number; // HP% threshold or turn interval
  power: number;        // Effect magnitude (damage%, heal%, etc.)
  description: string;
}

export interface Enemy {
  id: string;
  name: string;
  level: number;
  maxHp: number;
  str: number;
  agi: number;
  armor: number;
  magicResist: number;
  isBoss: boolean;
  abilities?: BossAbility[];
  damageType?: 'physical' | 'magical' | 'poison';
  /**
   * BUG-44/45/46 (QA 2026-04-10) — passive training target (e.g. Straw Dummy).
   * Enemy receives damage but never attacks. Used for tutorial practice where
   * lore describes the target as a "lifeless target" / mannequin.
   */
  isPassive?: boolean;
}

export type RoomType = 'combat' | 'treasure' | 'trap' | 'shrine' | 'merchant' | 'rest';

export interface DungeonRoom {
  type: RoomType;
  floor: number;
  // For combat rooms
  enemies?: Enemy[];
  isBoss?: boolean;
  // For treasure rooms
  goldReward?: number;
  itemChance?: number;
  // For trap rooms
  damagePercent?: number; // % of max HP
  // For shrine rooms
  buffType?: 'attack' | 'defense' | 'speed' | 'heal';
  buffAmount?: number;
  // For rest rooms
  healPercent?: number;
}

export interface DungeonFloor {
  enemies: Enemy[];
  isBoss: boolean;
  room?: DungeonRoom; // Variety room data (null = standard combat)
}

// --- Configuration ---

// Stat multiplier (damage, defense, speed, level) per difficulty.
const DIFFICULTY_MULTIPLIERS: Record<string, number> = {
  easy: 0.8,
  normal: 1.0,
  hard: 1.4,
};

// HP takes a smaller step than the stats: ×1.4 on HP *and* defense pushed
// every hard-mode boss past the 15-turn cap for a level-appropriate hero
// (2026-10-16 balance audit §5). Hard now hits harder but dies on time.
/** Boss magic resist as a share of its defense. */
export const BOSS_MAGIC_RESIST_FACTOR = 0.3;

const DIFFICULTY_HP_MULTIPLIERS: Record<string, number> = {
  easy: 0.8,
  normal: 1.0,
  hard: 1.2,
};

// Boss data per dungeon, matching iOS client definitions exactly.
// Each dungeon has 10 bosses. floor 1 = boss[0], floor 2 = boss[1], etc.
// BUG-44/45/46 (QA 2026-04-10): `isPassive` marks tutorial targets that never
// fight back. Straw Dummy is a lifeless training mannequin — the player should
// be able to practice auto-attacks + skills on it without dying.
// `dmg` scales the damage formula of generateBossForDungeon (2026-12-25): the end
// of the Forge was a wall, 6% wins in rare gear, right before a much easier L30
// dungeon. 2026-12-27: Catacombs and Forge again, for a hero who spends his skill
// points (BOSS_CURVE_TALENTS_2026-12-27.md). 2026-12-29: both again, for the gear
// heroes really wear: epics from level 8, nothing else from 21. In it every boss
// fell in 100% of the fights on auto play (BOSS_CURVE_REAL_GEAR_2026-12-29.md;
// the factors are REAL_GEAR_FACTOR in scripts/generate-boss-curve-real-gear-migration.ts).
// HP is also shown by the iOS client (DungeonInfo.swift): change both.
const DUNGEON_BOSSES: Record<string, Array<{ name: string; level: number; hp: number; dmg?: number; isPassive?: boolean }>> = {
  training_camp: [
    // Straw Dummy: passive mannequin. 120 HP lets a fresh Lv.1-2 warrior clear
    // it in 4-8 turns without risk (old 250 HP + active attacks killed Lv.2).
    { name: 'Straw Dummy', level: 1, hp: 120, isPassive: true },
    { name: 'Rusty Golem', level: 2, hp: 187 },
    { name: 'Cave Spider', level: 3, hp: 222 },
    { name: 'Bone Warrior', level: 4, hp: 262 },
    { name: 'Fire Imp', level: 5, hp: 292 },
    { name: 'Scarecrow Mage', level: 6, hp: 338 },
    { name: 'Shadow Stalker', level: 7, hp: 379 },
    { name: 'Iron Guardian', level: 8, hp: 438 },
    { name: 'Plague Bearer', level: 9, hp: 496 },
    // The app shows him as Bragg Bonebreaker (`BossNames`). Older apps find his
    // picture by this name, so it stays here.
    { name: 'Arena Warden', level: 10, hp: 583 },
  ],
  desecrated_catacombs: [
    { name: 'Tomb Rat King', level: 10, hp: 670, dmg: 2.03 },
    { name: 'Crypt Walker', level: 11, hp: 770, dmg: 2.44 },
    { name: 'Ghoul Brute', level: 12, hp: 855, dmg: 2.82 },
    { name: 'Banshee', level: 13, hp: 915, dmg: 3.17 },
    { name: 'Skeleton Knight', level: 14, hp: 955, dmg: 3.48 },
    { name: 'Corpse Weaver', level: 15, hp: 1045, dmg: 3.54 },
    { name: 'Wraith Assassin', level: 16, hp: 1135, dmg: 3.45 },
    { name: 'Bone Colossus', level: 17, hp: 1270, dmg: 3.37 },
    { name: 'Necro Priest', level: 18, hp: 1400, dmg: 3.32 },
    { name: 'Lich King Verath', level: 20, hp: 1720, dmg: 3.13 },
  ],
  volcanic_forge: [
    { name: 'Lava Crawler', level: 20, hp: 1030, dmg: 3.31 },
    { name: 'Ember Sprite', level: 21, hp: 1185, dmg: 3.31 },
    { name: 'Slag Brute', level: 22, hp: 1415, dmg: 3.32 },
    { name: 'Flame Hound', level: 23, hp: 1600, dmg: 3.26 },
    { name: 'Molten Shaman', level: 24, hp: 1850, dmg: 3.18 },
    { name: 'Obsidian Knight', level: 25, hp: 2035, dmg: 3.11 },
    { name: 'Furnace Worm', level: 26, hp: 2215, dmg: 3.08 },
    { name: 'Cinderlord', level: 27, hp: 2450, dmg: 3.04 },
    { name: 'Magma Titan', level: 28, hp: 2520, dmg: 2.97 },
    { name: 'Pyrox the Eternal', level: 30, hp: 2620, dmg: 2.93 },
  ],
};

// --- Boss Abilities per dungeon (bosses 5 and 10 get special mechanics) ---
const BOSS_ABILITIES: Record<string, Record<number, BossAbility[]>> = {
  training_camp: {
    4: [{ name: 'Bone Shield', type: 'buff_self', trigger: 'hp_threshold', triggerValue: 50, power: 30, description: 'Raises armor by 30% below 50% HP' }],
    9: [
      { name: 'Arena Challenge', type: 'enrage', trigger: 'hp_threshold', triggerValue: 30, power: 50, description: 'Attack +50% below 30% HP' },
      { name: 'Warden\'s Slam', type: 'damage_aoe', trigger: 'every_n_turns', triggerValue: 3, power: 25, description: 'Deals 25% of max HP as damage every 3 turns' },
    ],
  },
  desecrated_catacombs: {
    4: [{ name: 'Soul Drain', type: 'heal_self', trigger: 'every_n_turns', triggerValue: 4, power: 15, description: 'Heals 15% HP every 4 turns' }],
    5: [{ name: 'Corpse Explosion', type: 'damage_aoe', trigger: 'hp_threshold', triggerValue: 40, power: 30, description: 'Explodes for 30% max HP damage at 40% HP' }],
    9: [
      { name: 'Undead Army', type: 'summon', trigger: 'hp_threshold', triggerValue: 60, power: 2, description: 'Summons 2 skeleton minions at 60% HP' },
      { name: 'Death Pact', type: 'enrage', trigger: 'hp_threshold', triggerValue: 20, power: 75, description: 'Attack +75% below 20% HP (final stand)' },
    ],
  },
  volcanic_forge: {
    4: [{ name: 'Lava Pool', type: 'debuff_player', trigger: 'on_start', triggerValue: 0, power: 10, description: 'Player takes 10% fire damage each turn' }],
    6: [{ name: 'Forge Armor', type: 'buff_self', trigger: 'hp_threshold', triggerValue: 50, power: 50, description: 'Armor +50% below 50% HP' }],
    9: [
      { name: 'Volcanic Eruption', type: 'damage_aoe', trigger: 'every_n_turns', triggerValue: 2, power: 20, description: '20% max HP fire damage every 2 turns' },
      { name: 'Molten Core', type: 'heal_self', trigger: 'hp_threshold', triggerValue: 25, power: 20, description: 'Heals 20% HP at 25% HP (once)' },
      { name: 'Eternal Flame', type: 'enrage', trigger: 'hp_threshold', triggerValue: 15, power: 100, description: 'Attack doubles below 15% HP' },
    ],
  },
};

// --- Variety Room Generation ---
// Non-combat rooms appear on specific floors to break monotony
const VARIETY_ROOM_SCHEDULE: Record<number, RoomType[]> = {
  2: ['treasure', 'shrine'],      // Floor 3 (0-indexed 2): treasure or shrine
  4: ['rest', 'merchant'],         // Floor 5: rest stop or merchant
  6: ['trap', 'shrine', 'treasure'], // Floor 7: variety
  8: ['rest', 'merchant'],         // Floor 9: last stop before final boss
};

// 2026-10-18: OFF. The iOS client has no UI for variety rooms — every trail
// stop is a named boss (10 per dungeon). With the interactive dice fight
// (`/pvp/match/start`, opponent_type dungeon_boss) a variety floor stored
// `enemies: []` and floor 3 failed with "Dungeon floor has no boss to fight".
// Turn back on only together with a client room screen.
const VARIETY_ROOMS_ENABLED = false;

function generateVarietyRoom(floor: number): DungeonRoom | null {
  if (!VARIETY_ROOMS_ENABLED) return null;
  const options = VARIETY_ROOM_SCHEDULE[floor];
  if (!options) return null;

  const type = options[Math.floor(Math.random() * options.length)];
  const baseLevel = floor + 1;

  switch (type) {
    case 'treasure':
      return { type, floor, goldReward: 100 + baseLevel * 50, itemChance: 0.4 + floor * 0.05 };
    case 'shrine':
      const buffs: Array<'attack' | 'defense' | 'speed' | 'heal'> = ['attack', 'defense', 'speed', 'heal'];
      return { type, floor, buffType: buffs[Math.floor(Math.random() * buffs.length)], buffAmount: 10 + floor * 2 };
    case 'trap':
      return { type, floor, damagePercent: 10 + floor * 2 };
    case 'rest':
      return { type, floor, healPercent: 25 + floor * 3 };
    case 'merchant':
      return { type, floor, goldReward: 0 }; // Client handles merchant UI
    default:
      return null;
  }
}

// --- Helpers ---

function generateId(): string {
  return `enemy_${Date.now()}_${Math.random().toString(36).slice(2, 8)}`;
}

/**
 * Generate a boss enemy for a specific dungeon and floor (boss index).
 * Uses the exact boss data matching the iOS client. Only the dungeons that live
 * in the code: any other is what the database says, and a made-up boss for it
 * would be no match for its trophies.
 */
function generateBossForDungeon(
  dungeonId: string,
  bossIndex: number,
  difficultyMult: number,
  hpMult: number = difficultyMult,
): Enemy {
  const boss = Object.hasOwn(DUNGEON_BOSSES, dungeonId) ? DUNGEON_BOSSES[dungeonId][bossIndex] : undefined;
  if (!boss) throw new Error(`No boss ${bossIndex + 1} in dungeon "${dungeonId}"`);

  const abilities = BOSS_ABILITIES[dungeonId]?.[bossIndex] ?? [];
  // BUG-44/45/46: passive targets get zeroed offensive stats as a belt-and-
  // suspenders guard — `runCombat` already skips their attack turn, but if a
  // future refactor routes damage through a different path, a 0-str dummy
  // still can't meaningfully hurt the player.
  const isPassive = boss.isPassive === true;
  return {
    id: generateId(),
    name: boss.name,
    level: boss.level,
    maxHp: Math.round(boss.hp * hpMult),
    str: isPassive ? 0 : Math.round((10 + boss.level * 2.5) * (boss.dmg ?? 1) * difficultyMult),
    agi: isPassive ? 0 : Math.round((8 + boss.level * 1.8) * difficultyMult),
    armor: Math.round((6 + boss.level * 2) * difficultyMult),
    magicResist: Math.round((6 + boss.level * 2) * BOSS_MAGIC_RESIST_FACTOR * difficultyMult),
    isBoss: true,
    abilities: abilities.length > 0 ? abilities : undefined,
    isPassive: isPassive || undefined,
  };
}

/** The dungeons that live in the code: the first three of the game, by the level of their first boss. */
export const BUILT_IN_DUNGEONS: ReadonlyArray<{ slug: string; level: number; bosses: number }> =
  Object.entries(DUNGEON_BOSSES).map(([slug, bosses]) => ({ slug, level: bosses[0].level, bosses: bosses.length }));

/** The levels of a built-in dungeon's bosses, first to last; empty for any other dungeon. */
export const builtInBossLevels = (slug: string): number[] =>
  Object.hasOwn(DUNGEON_BOSSES, slug) ? DUNGEON_BOSSES[slug].map((b) => b.level) : [];

// --- Public API ---

/**
 * Generate enemies for a dungeon floor.
 *
 * Each floor = one boss fight (matching the iOS client's 10-boss-per-dungeon model).
 * Floor 1 = boss #1, floor 2 = boss #2, etc.
 *
 * @param floor      The floor number (1-based). Boss index = floor - 1.
 * @param difficulty  'easy' | 'normal' | 'hard'
 * @param dungeonId   The dungeon identifier (e.g. 'training_camp')
 * @returns           A single boss enemy for this floor
 */
export function generateDungeonFloor(
  floor: number,
  difficulty: string,
  dungeonId: string = 'training_camp',
): DungeonFloor {
  const diffMult = DIFFICULTY_MULTIPLIERS[difficulty] ?? 1.0;
  const hpMult = DIFFICULTY_HP_MULTIPLIERS[difficulty] ?? diffMult;
  const bossIndex = Math.max(0, floor - 1);

  // Check for variety room (non-combat floors)
  const varietyRoom = generateVarietyRoom(bossIndex);
  if (varietyRoom) {
    return {
      enemies: [],
      isBoss: false,
      room: varietyRoom,
    };
  }

  return {
    enemies: [generateBossForDungeon(dungeonId, bossIndex, diffMult, hpMult)],
    isBoss: true,
  };
}

/** Total number of bosses for a given dungeon */
export function getDungeonBossCount(dungeonId: string): number {
  return DUNGEON_BOSSES[dungeonId]?.length ?? 10;
}

// --- DB-backed boss generation ---

import { prisma } from '@/lib/prisma';

/**
 * Try to load boss data from the database for a dungeon slug. One taken off the
 * map (`is_active`) keeps its bosses for the runs already begun in it; whether
 * a run may begin is dungeon-access.ts. Falls back to the hardcoded
 * DUNGEON_BOSSES, which only the first three dungeons have.
 */
export async function generateDungeonFloorFromDB(
  floor: number,
  difficulty: string,
  dungeonSlug: string,
): Promise<DungeonFloor> {
  const diffMult = DIFFICULTY_MULTIPLIERS[difficulty] ?? 1.0;
  const hpMult = DIFFICULTY_HP_MULTIPLIERS[difficulty] ?? diffMult;
  const bossIndex = Math.max(0, floor - 1);

  // Keep DB-backed dungeons behaviorally aligned with the hardcoded generator:
  // scheduled variety floors must short-circuit before any boss lookup.
  const varietyRoom = generateVarietyRoom(bossIndex);
  if (varietyRoom) {
    return {
      enemies: [],
      isBoss: false,
      room: varietyRoom,
    };
  }

  // Try DB first: find dungeon by slug, get boss at floor_number
  try {
    const dungeon = await prisma.dungeon.findFirst({
      where: { slug: dungeonSlug },
      select: { id: true },
    });

    if (dungeon) {
      const boss = await prisma.dungeonBoss.findFirst({
        where: { dungeonId: dungeon.id, floorNumber: floor },
      });

      if (boss) {
        // BUG-44/45/46 (QA 2026-04-10): Training Camp floor 1 is the tutorial
        // dummy. Whatever value the admin panel has in the DB, force passive
        // + capped HP so we can't accidentally brick onboarding from a data
        // tweak. Hardcoded list in DUNGEON_BOSSES is the same story.
        const isTutorialDummy = dungeonSlug === 'training_camp' && floor === 1;
        return {
          enemies: [{
            id: generateId(),
            name: boss.name,
            level: Math.round(boss.level * diffMult),
            maxHp: isTutorialDummy
              ? Math.min(Math.round(boss.hp * hpMult), 120)
              : Math.round(boss.hp * hpMult),
            str: isTutorialDummy ? 0 : Math.round((boss.damage ?? 15) * diffMult),
            agi: isTutorialDummy ? 0 : Math.round((boss.speed ?? 10) * diffMult),
            armor: Math.round((boss.defense ?? 10) * diffMult),
            // 0.3 (was 0.7): bosses resisted magic almost like armor, so a mage
            // won 23% on a floor where a warrior wins 50% (QA 2026-12-20, runCombat
            // sim on the v2 boss values). Only magic damage reads this.
            magicResist: Math.round(((boss.defense ?? 10) * BOSS_MAGIC_RESIST_FACTOR) * diffMult),
            isBoss: true,
            isPassive: isTutorialDummy || undefined,
          }],
          isBoss: true,
        };
      }
    }
  } catch {
    // DB error — fall through to hardcoded
  }

  // Fallback to hardcoded
  return generateDungeonFloor(floor, difficulty, dungeonSlug);
}

/** Get total boss count from DB first, fallback to hardcoded */
export async function getDungeonBossCountFromDB(dungeonSlug: string): Promise<number> {
  try {
    const dungeon = await prisma.dungeon.findFirst({
      where: { slug: dungeonSlug, isActive: true },
      select: { id: true },
    });
    if (dungeon) {
      const count = await prisma.dungeonBoss.count({ where: { dungeonId: dungeon.id } });
      if (count > 0) return count;
    }
  } catch {
    // fallback
  }
  return getDungeonBossCount(dungeonSlug);
}
