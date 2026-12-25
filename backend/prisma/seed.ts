import { traitText } from '../src/lib/game/weapon-traits'
import { PrismaClient, CharacterClass, CharacterOrigin, ItemType, Rarity } from '@prisma/client'
import { randomUUID } from 'crypto'
import { BOT_ROSTER } from '../src/lib/game/bot-roster'

const prisma = new PrismaClient()
const DEFAULT_SUPABASE_URL = 'https://gqnyozmqbhgzprsftdzp.supabase.co'
const SUPABASE_PUBLIC_URL = (process.env.NEXT_PUBLIC_SUPABASE_URL || DEFAULT_SUPABASE_URL).replace(/\/$/, '')

const CLASSES: CharacterClass[] = ['warrior', 'rogue', 'mage', 'tank']
const ORIGINS: CharacterOrigin[] = ['human', 'orc', 'skeleton', 'demon', 'dogfolk']
const GENDERS = ['male', 'female'] as const

const NAME_PREFIXES = [
  'Iron', 'Shadow', 'Crimson', 'Storm', 'Void', 'Blood', 'Ash', 'Frost',
  'Ember', 'Dusk', 'Night', 'Steel', 'Grim', 'Bone', 'Wild', 'Death',
  'Soul', 'Ice', 'Thunder', 'Dark', 'Fire', 'Stone', 'Ghost', 'War',
  'Doom', 'Rage', 'Scar', 'Venom', 'Thorn', 'Rune',
]
const NAME_SUFFIXES = [
  'Bane', 'Fist', 'Edge', 'Breaker', 'Walker', 'Thorn', 'Pyre', 'Warden',
  'Claw', 'Raider', 'Stalker', 'Veil', 'Forge', 'Crusher', 'Fury',
  'Mark', 'Reaver', 'Fang', 'Blaze', 'Strike', 'Guard', 'Blade', 'Horn',
  'Maw', 'Skull', 'Heart', 'Bite', 'Shade', 'Spark', 'Grip',
]

function randInt(min: number, max: number): number {
  return Math.floor(Math.random() * (max - min + 1)) + min
}

// Generate unique bot names (need 150)
function generateBotNames(count: number): string[] {
  const names = new Set<string>()
  for (const p of NAME_PREFIXES) {
    for (const s of NAME_SUFFIXES) {
      names.add(p + s)
      if (names.size >= count) return Array.from(names)
    }
  }
  return Array.from(names).slice(0, count)
}

// Stat allocation weights by class (STR, AGI, VIT, END, INT, WIS, LUK, CHA)
const CLASS_WEIGHTS: Record<CharacterClass, number[]> = {
  warrior: [30, 12, 20, 18, 3, 3, 7, 7],
  rogue:   [12, 30, 8, 8, 5, 5, 22, 10],
  mage:    [3, 8, 12, 8, 30, 22, 10, 7],
  tank:    [18, 5, 25, 28, 3, 5, 8, 8],
}

function botStatsForLevel(cls: CharacterClass, level: number) {
  const base = { str: 10, agi: 10, vit: 10, end: 10, int: 10, wis: 10, luk: 10, cha: 10 }
  const keys: (keyof typeof base)[] = ['str', 'agi', 'vit', 'end', 'int', 'wis', 'luk', 'cha']
  const weights = CLASS_WEIGHTS[cls]
  const totalWeight = weights.reduce((a, b) => a + b, 0)

  // 3 stat points per level (level 1 = 0 bonus)
  const bonusPoints = 3 * (level - 1)

  // Distribute points by weight with some randomness
  let remaining = bonusPoints
  for (let i = 0; i < keys.length; i++) {
    const share = Math.round((bonusPoints * weights[i]) / totalWeight)
    const jitter = randInt(-1, 1)
    const pts = Math.max(0, Math.min(remaining, share + jitter))
    base[keys[i]] += pts
    remaining -= pts
  }
  // Dump leftover into primary stat
  if (remaining > 0) base[keys[weights.indexOf(Math.max(...weights))]] += remaining

  // Derived stats
  const maxHp = 80 + base.vit * 5 + base.end * 3
  const armor = Math.floor(base.end * 2 + base.str * 0.5)
  const magicResist = Math.floor(base.wis * 2 + base.int * 0.5)

  return { ...base, maxHp, armor, magicResist }
}

function pvpRatingForLevel(level: number): number {
  // Level 1 ~ 1000, scales ~16 per level, with jitter
  return Math.max(100, 1000 + (level - 1) * 16 + randInt(-40, 40))
}

const MAX_LEVEL = 50
const BOTS_PER_LEVEL = 3

async function main() {
  console.log('🌱 Seeding bot opponents (3 per level, levels 1–50)...')

  const botNames = generateBotNames(MAX_LEVEL * BOTS_PER_LEVEL)
  let created = 0
  let skipped = 0
  let nameIdx = 0

  for (let level = 1; level <= MAX_LEVEL; level++) {
    for (let b = 0; b < BOTS_PER_LEVEL; b++) {
      const name = botNames[nameIdx++]
      const cls = CLASSES[(level * 3 + b) % CLASSES.length]
      const origin = ORIGINS[(level + b) % ORIGINS.length]
      const gender = GENDERS[(level + b) % 2]
      // A bundled hero skin of the bot's origin, gender and class (the arena bot roster)
      const skins = BOT_ROSTER.filter((f) => f.origin === origin && f.gender === gender && f.class === cls)
      const avatar = skins.length > 0 ? skins[(level * 3 + b) % skins.length].skinKey : undefined
      const rating = pvpRatingForLevel(level)
      const wins = randInt(level * 2, level * 5)
      const losses = randInt(level, level * 3)
      const stats = botStatsForLevel(cls, level)

      const existing = await prisma.character.findUnique({
        where: { characterName: name },
      })
      if (existing) { skipped++; continue }

      const userId = randomUUID()

      await prisma.user.create({
        data: {
          id: userId,
          email: `bot_${name.toLowerCase()}@arena.bot`,
          username: name,
          authProvider: 'bot',
          gold: 500 + level * 100,
          characters: {
            create: {
              characterName: name,
              class: cls,
              origin,
              gender,
              avatar,
              level,
              pvpRating: rating,
              pvpWins: wins,
              pvpLosses: losses,
              pvpWinStreak: randInt(0, Math.min(level, 10)),
              highestPvpRank: rating + randInt(0, 80),
              pvpCalibrationGames: 10,
              ...stats,
              currentHp: stats.maxHp,
            },
          },
        },
      })

      created++
      console.log(`  ✓ Lv${level} ${name} (${cls}, rating: ${rating})`)
    }
  }

  console.log(`\n✅ Bots: ${created} created, ${skipped} already existed.`)

  // =========================================================================
  // Seed shop items
  // =========================================================================
  console.log('\n🗡️  Seeding shop items...')

  interface ItemDef {
    catalogId: string
    itemName: string
    itemType: ItemType
    rarity: Rarity
    itemLevel: number
    buyPrice: number
    sellPrice: number
    baseStats: Record<string, number>
    description: string
    specialEffect?: string
    classRestriction?: string
    setName?: string
    dropChance?: number // >0 = droppable in combat, 0 = shop-only
    imageKey?: string
  }

  // dropChance: 0 = shop-only (won't drop in combat), >0 = droppable weight
  const ITEMS: ItemDef[] = [
    // ══════════════════════════════════════════════════════════
    // TIER 1 — Levels 1-5 (Starter)
    // ══════════════════════════════════════════════════════════

    // ── WEAPONS ──────────────────────────────────────────────
    { catalogId: 'wpn_rusty_sword', itemName: 'Rusty Sword', itemType: 'weapon', classRestriction: 'warrior', rarity: 'common', itemLevel: 1, buyPrice: 100, sellPrice: 25, baseStats: { str: 3, agi: 1 }, description: 'A worn blade, still sharp enough.', dropChance: 1 },
    { catalogId: 'wpn_wooden_staff', itemName: 'Wooden Staff', itemType: 'weapon', classRestriction: 'mage', rarity: 'common', itemLevel: 1, buyPrice: 100, sellPrice: 25, baseStats: { int: 3, wis: 1 }, description: 'A simple mage staff.', dropChance: 1 },
    { catalogId: 'wpn_iron_dagger', itemName: 'Iron Dagger', itemType: 'weapon', classRestriction: 'rogue', rarity: 'common', itemLevel: 1, buyPrice: 120, sellPrice: 30, baseStats: { agi: 3, luk: 1 }, description: 'Quick and deadly.', dropChance: 1 },
    { catalogId: 'wpn_training_mace', itemName: 'Training Mace', itemType: 'weapon', classRestriction: 'tank', rarity: 'common', itemLevel: 1, buyPrice: 110, sellPrice: 28, baseStats: { str: 2, vit: 2 }, description: 'Heavy but reliable.', dropChance: 1 },
    { catalogId: 'wpn_steel_longsword', itemName: 'Steel Longsword', itemType: 'weapon', classRestriction: 'warrior', rarity: 'uncommon', itemLevel: 3, buyPrice: 350, sellPrice: 88, baseStats: { str: 6, agi: 2 }, description: 'A well-forged blade.', dropChance: 1 },
    { catalogId: 'wpn_arcane_wand', itemName: 'Arcane Wand', itemType: 'weapon', classRestriction: 'mage', rarity: 'uncommon', itemLevel: 3, buyPrice: 350, sellPrice: 88, baseStats: { int: 6, wis: 2 }, description: 'Pulses with arcane energy.', dropChance: 1 },
    { catalogId: 'wpn_shadow_knife', itemName: 'Shadow Knife', itemType: 'weapon', classRestriction: 'rogue', rarity: 'uncommon', itemLevel: 3, buyPrice: 380, sellPrice: 95, baseStats: { agi: 5, luk: 3 }, description: 'Vanishes into shadow mid-strike.', dropChance: 1 },
    { catalogId: 'wpn_war_hammer', itemName: 'War Hammer', itemType: 'weapon', classRestriction: 'tank', rarity: 'uncommon', itemLevel: 4, buyPrice: 400, sellPrice: 100, baseStats: { str: 7, end: 2 }, description: 'Crushes armor on impact.', dropChance: 1 },

    // ── HELMETS ──────────────────────────────────────────────
    { catalogId: 'helm_leather_cap', itemName: 'Leather Cap', itemType: 'helmet', rarity: 'common', itemLevel: 1, buyPrice: 80, sellPrice: 20, baseStats: { vit: 2 }, description: 'Basic head protection.', dropChance: 1 },
    { catalogId: 'helm_iron_helm', itemName: 'Iron Helm', itemType: 'helmet', rarity: 'uncommon', itemLevel: 3, buyPrice: 280, sellPrice: 70, baseStats: { vit: 4, end: 2 }, description: 'Sturdy iron headgear.', dropChance: 1 },
    { catalogId: 'helm_mystic_hood', itemName: 'Mystic Hood', itemType: 'helmet', rarity: 'uncommon', itemLevel: 3, buyPrice: 280, sellPrice: 70, baseStats: { int: 3, wis: 3 }, description: 'Enhances mental focus.', dropChance: 1 },

    // ── CHEST ARMOR ─────────────────────────────────────────
    { catalogId: 'chest_cloth_robe', itemName: 'Cloth Robe', itemType: 'chest', rarity: 'common', itemLevel: 1, buyPrice: 120, sellPrice: 30, baseStats: { vit: 2, wis: 1 }, description: 'Simple cloth protection.', dropChance: 1 },
    { catalogId: 'chest_chain_mail', itemName: 'Chain Mail', itemType: 'chest', rarity: 'uncommon', itemLevel: 3, buyPrice: 400, sellPrice: 100, baseStats: { vit: 5, end: 3 }, description: 'Linked metal rings.', dropChance: 1 },
    { catalogId: 'chest_mage_robe', itemName: 'Enchanted Robe', itemType: 'chest', rarity: 'uncommon', itemLevel: 4, buyPrice: 420, sellPrice: 105, baseStats: { int: 4, wis: 4 }, description: 'Woven with protective spells.', dropChance: 1 },

    // ── GLOVES ───────────────────────────────────────────────
    { catalogId: 'glove_cloth_wraps', itemName: 'Cloth Wraps', itemType: 'gloves', rarity: 'common', itemLevel: 1, buyPrice: 60, sellPrice: 15, baseStats: { agi: 1, str: 1 }, description: 'Simple hand protection.', dropChance: 1 },
    { catalogId: 'glove_iron_gauntlets', itemName: 'Iron Gauntlets', itemType: 'gloves', rarity: 'uncommon', itemLevel: 3, buyPrice: 250, sellPrice: 63, baseStats: { str: 3, vit: 2 }, description: 'Heavy iron gloves.', dropChance: 1 },

    // ── LEGS ─────────────────────────────────────────────────
    { catalogId: 'legs_cloth_pants', itemName: 'Cloth Pants', itemType: 'legs', rarity: 'common', itemLevel: 1, buyPrice: 90, sellPrice: 23, baseStats: { vit: 2, end: 1 }, description: 'Basic leg cover.', dropChance: 1 },
    { catalogId: 'legs_chain_leggings', itemName: 'Chain Leggings', itemType: 'legs', rarity: 'uncommon', itemLevel: 3, buyPrice: 320, sellPrice: 80, baseStats: { vit: 4, end: 3 }, description: 'Flexible chain protection.', dropChance: 1 },

    // ── BOOTS ────────────────────────────────────────────────
    { catalogId: 'boot_sandals', itemName: 'Leather Sandals', itemType: 'boots', rarity: 'common', itemLevel: 1, buyPrice: 70, sellPrice: 18, baseStats: { agi: 2 }, description: 'Light footwear.', dropChance: 1 },
    { catalogId: 'boot_iron_treads', itemName: 'Iron Treads', itemType: 'boots', rarity: 'uncommon', itemLevel: 3, buyPrice: 260, sellPrice: 65, baseStats: { agi: 3, end: 2 }, description: 'Heavy but stable.', dropChance: 1 },

    // ── ACCESSORIES ──────────────────────────────────────────
    { catalogId: 'acc_wooden_shield', itemName: 'Wooden Shield', itemType: 'accessory', rarity: 'common', itemLevel: 1, buyPrice: 90, sellPrice: 23, baseStats: { vit: 2, end: 1 }, description: 'Basic shield.', dropChance: 1 },
    { catalogId: 'acc_iron_shield', itemName: 'Iron Shield', itemType: 'accessory', rarity: 'uncommon', itemLevel: 3, buyPrice: 300, sellPrice: 75, baseStats: { vit: 4, end: 3 }, description: 'Solid iron defense.', dropChance: 1 },

    // ── AMULETS ──────────────────────────────────────────────
    { catalogId: 'amu_copper_chain', itemName: 'Copper Chain', itemType: 'amulet', rarity: 'common', itemLevel: 1, buyPrice: 80, sellPrice: 20, baseStats: { cha: 2 }, description: 'A simple necklace.', dropChance: 1 },
    { catalogId: 'amu_silver_pendant', itemName: 'Silver Pendant', itemType: 'amulet', rarity: 'uncommon', itemLevel: 3, buyPrice: 300, sellPrice: 75, baseStats: { wis: 3, cha: 2 }, description: 'Gleams in moonlight.', dropChance: 1 },

    // ── BELTS ────────────────────────────────────────────────
    { catalogId: 'belt_rope', itemName: 'Rope Belt', itemType: 'belt', rarity: 'common', itemLevel: 1, buyPrice: 50, sellPrice: 13, baseStats: { end: 2 }, description: 'Keeps things together.', dropChance: 1 },
    { catalogId: 'belt_leather', itemName: 'Leather Belt', itemType: 'belt', rarity: 'uncommon', itemLevel: 3, buyPrice: 220, sellPrice: 55, baseStats: { end: 3, vit: 2 }, description: 'Sturdy waist protection.', dropChance: 1 },

    // ── RINGS ────────────────────────────────────────────────
    { catalogId: 'ring_copper', itemName: 'Copper Ring', itemType: 'ring', rarity: 'common', itemLevel: 1, buyPrice: 60, sellPrice: 15, baseStats: { luk: 2 }, description: 'A plain copper band.', dropChance: 1 },
    { catalogId: 'ring_silver', itemName: 'Silver Ring', itemType: 'ring', rarity: 'uncommon', itemLevel: 3, buyPrice: 250, sellPrice: 63, baseStats: { luk: 3, agi: 2 }, description: 'Polished silver.', dropChance: 1 },

    // ── NECKLACES ────────────────────────────────────────────
    { catalogId: 'neck_bone_charm', itemName: 'Bone Charm', itemType: 'necklace', rarity: 'common', itemLevel: 1, buyPrice: 70, sellPrice: 18, baseStats: { wis: 2 }, description: 'Crude but effective.', dropChance: 1 },
    { catalogId: 'neck_emerald', itemName: 'Emerald Necklace', itemType: 'necklace', rarity: 'uncommon', itemLevel: 4, buyPrice: 320, sellPrice: 80, baseStats: { wis: 3, vit: 2 }, description: 'Green gem radiates life.', dropChance: 1 },

    // ── RELICS ───────────────────────────────────────────────
    { catalogId: 'relic_old_coin', itemName: 'Ancient Coin', itemType: 'relic', rarity: 'uncommon', itemLevel: 3, buyPrice: 300, sellPrice: 75, baseStats: { luk: 4 }, description: 'Brings good fortune.', dropChance: 1 },

    // ══════════════════════════════════════════════════════════
    // TIER 2 — Levels 5-12 (Rare zone)
    // ══════════════════════════════════════════════════════════

    // ── WEAPONS ──────────────────────────────────────────────
    { catalogId: 'wpn_flamebrand', itemName: 'Flamebrand', itemType: 'weapon', classRestriction: 'warrior', rarity: 'rare', itemLevel: 6, buyPrice: 900, sellPrice: 225, baseStats: { str: 10, agi: 4 }, description: 'Burns with eternal flame.', dropChance: 1 },
    { catalogId: 'wpn_frostbite_staff', itemName: 'Frostbite Staff', itemType: 'weapon', classRestriction: 'mage', rarity: 'rare', itemLevel: 6, buyPrice: 900, sellPrice: 225, baseStats: { int: 10, wis: 4 }, description: 'Chills the air around it.', dropChance: 1 },
    { catalogId: 'wpn_venom_fang', itemName: 'Venom Fang', itemType: 'weapon', classRestriction: 'rogue', rarity: 'rare', itemLevel: 7, buyPrice: 1100, sellPrice: 275, baseStats: { agi: 8, luk: 5 }, description: 'Drips with deadly poison.', dropChance: 1 },

    // ── HELMETS ──────────────────────────────────────────────
    { catalogId: 'helm_dragon_visage', itemName: 'Dragon Visage', itemType: 'helmet', rarity: 'rare', itemLevel: 7, buyPrice: 850, sellPrice: 213, baseStats: { vit: 8, str: 4, end: 3 }, description: 'Forged from dragon scales.', specialEffect: '+5% fire resist', dropChance: 1 },

    // ── CHEST ARMOR ─────────────────────────────────────────
    { catalogId: 'chest_plate_armor', itemName: 'Plate Armor', itemType: 'chest', rarity: 'rare', itemLevel: 6, buyPrice: 1000, sellPrice: 250, baseStats: { vit: 10, end: 5, str: 3 }, description: 'Heavy steel plates.', specialEffect: '+5% physical resist', dropChance: 1 },
    { catalogId: 'chest_shadow_vest', itemName: 'Shadow Vest', itemType: 'chest', rarity: 'rare', itemLevel: 7, buyPrice: 1050, sellPrice: 263, baseStats: { agi: 8, luk: 4, vit: 4 }, description: 'Light as a whisper.', specialEffect: '+5% dodge', dropChance: 1 },

    // ── GLOVES ───────────────────────────────────────────────
    { catalogId: 'glove_assassin', itemName: 'Assassin Gloves', itemType: 'gloves', rarity: 'rare', itemLevel: 6, buyPrice: 750, sellPrice: 188, baseStats: { agi: 6, luk: 4 }, description: 'Precise and silent.', specialEffect: '+5% crit chance', dropChance: 1 },

    // ── LEGS ─────────────────────────────────────────────────
    { catalogId: 'legs_shadow_pants', itemName: 'Shadow Leggings', itemType: 'legs', rarity: 'rare', itemLevel: 6, buyPrice: 800, sellPrice: 200, baseStats: { agi: 7, luk: 3, vit: 3 }, description: 'Move without sound.', specialEffect: '+5% evasion', dropChance: 1 },

    // ── BOOTS ────────────────────────────────────────────────
    { catalogId: 'boot_windwalkers', itemName: 'Windwalker Boots', itemType: 'boots', rarity: 'rare', itemLevel: 6, buyPrice: 780, sellPrice: 195, baseStats: { agi: 7, luk: 3 }, description: 'Fast as the wind.', specialEffect: '+5% movement speed', dropChance: 1 },

    // ── ACCESSORIES ──────────────────────────────────────────
    { catalogId: 'acc_magic_orb', itemName: 'Arcane Orb', itemType: 'accessory', rarity: 'rare', itemLevel: 6, buyPrice: 850, sellPrice: 213, baseStats: { int: 6, wis: 4 }, description: 'Amplifies magical power.', specialEffect: '+5% spell crit', dropChance: 1 },

    // ── BELTS ────────────────────────────────────────────────
    { catalogId: 'belt_titan', itemName: 'Titan Belt', itemType: 'belt', rarity: 'rare', itemLevel: 7, buyPrice: 900, sellPrice: 225, baseStats: { end: 6, vit: 4, str: 3 }, description: 'Girdle of immense power.', specialEffect: '+5% max stamina', dropChance: 1 },

    // ── RINGS ────────────────────────────────────────────────
    { catalogId: 'ring_blood_ruby', itemName: 'Blood Ruby Ring', itemType: 'ring', rarity: 'rare', itemLevel: 7, buyPrice: 950, sellPrice: 238, baseStats: { str: 5, luk: 4, vit: 3 }, description: 'Pulses with crimson light.', specialEffect: '+3% lifesteal', dropChance: 1 },

    // ── NECKLACES ────────────────────────────────────────────
    { catalogId: 'neck_dragon_tooth', itemName: 'Dragon Tooth Necklace', itemType: 'necklace', rarity: 'rare', itemLevel: 7, buyPrice: 900, sellPrice: 225, baseStats: { str: 5, vit: 4, cha: 3 }, description: 'Taken from a slain dragon.', specialEffect: '+5% intimidation', dropChance: 1 },

    // ── RELICS ───────────────────────────────────────────────
    { catalogId: 'relic_skull', itemName: 'Crystal Skull', itemType: 'relic', rarity: 'rare', itemLevel: 7, buyPrice: 1000, sellPrice: 250, baseStats: { int: 6, wis: 4 }, description: 'Whispers forgotten knowledge.', specialEffect: '+5% XP gain', dropChance: 1 },

    // ══════════════════════════════════════════════════════════
    // TIER 3 — Levels 10-20 (Epic zone)
    // ══════════════════════════════════════════════════════════

    // ── WEAPONS ──────────────────────────────────────────────
    { catalogId: 'wpn_stormbringer', itemName: 'Stormbringer', itemType: 'weapon', classRestriction: 'warrior', rarity: 'epic', itemLevel: 10, buyPrice: 2500, sellPrice: 625, baseStats: { str: 16, agi: 8, luk: 4 }, description: 'Thunder follows every strike.', dropChance: 0.8 },
    { catalogId: 'wpn_void_scepter', itemName: 'Void Scepter', itemType: 'weapon', classRestriction: 'mage', rarity: 'epic', itemLevel: 10, buyPrice: 2500, sellPrice: 625, baseStats: { int: 16, wis: 8, luk: 4 }, description: 'Channels the power of the void.', dropChance: 0.8 },
    { catalogId: 'wpn_bonecleaver', itemName: 'Bonecleaver', itemType: 'weapon', classRestriction: 'tank', rarity: 'epic', itemLevel: 15, buyPrice: 3200, sellPrice: 800, baseStats: { str: 20, agi: 10, vit: 5 }, description: 'Cleaves through bone and steel alike.', dropChance: 0.7 },
    { catalogId: 'wpn_nightmare_staff', itemName: 'Nightmare Staff', itemType: 'weapon', classRestriction: 'mage', rarity: 'epic', itemLevel: 18, buyPrice: 3800, sellPrice: 950, baseStats: { int: 22, wis: 12, luk: 6 }, description: 'Channels the terrors of the dreaming.', dropChance: 0.6 },

    // ── HELMETS ──────────────────────────────────────────────
    { catalogId: 'helm_crown_of_thorns', itemName: 'Crown of Thorns', itemType: 'helmet', rarity: 'epic', itemLevel: 10, buyPrice: 2200, sellPrice: 550, baseStats: { vit: 12, str: 6, end: 6 }, description: 'Pain grants power.', specialEffect: '+10% damage when HP < 50%', dropChance: 0.8 },
    { catalogId: 'helm_dread_visor', itemName: 'Dread Visor', itemType: 'helmet', rarity: 'epic', itemLevel: 16, buyPrice: 3000, sellPrice: 750, baseStats: { vit: 16, end: 8, str: 6 }, description: 'Inspires fear in all who see it.', specialEffect: '+8% intimidation', dropChance: 0.7 },

    // ── CHEST ARMOR ─────────────────────────────────────────
    { catalogId: 'chest_titan_cuirass', itemName: 'Titan Cuirass', itemType: 'chest', rarity: 'epic', itemLevel: 10, buyPrice: 2800, sellPrice: 700, baseStats: { vit: 15, end: 8, str: 5 }, description: 'Armor of the ancient titans.', specialEffect: '+10% max HP', dropChance: 0.8 },
    { catalogId: 'chest_bloodweave', itemName: 'Bloodweave Armor', itemType: 'chest', rarity: 'epic', itemLevel: 16, buyPrice: 3400, sellPrice: 850, baseStats: { vit: 18, str: 8, agi: 6 }, description: 'Woven from the sinew of fell beasts.', specialEffect: '+5% lifesteal', dropChance: 0.7 },

    // ── GLOVES ───────────────────────────────────────────────
    { catalogId: 'glove_berserker', itemName: 'Berserker Gauntlets', itemType: 'gloves', rarity: 'epic', itemLevel: 10, buyPrice: 2000, sellPrice: 500, baseStats: { str: 10, agi: 5, luk: 3 }, description: 'Rage-infused.', specialEffect: '+8% attack speed', dropChance: 0.8 },
    { catalogId: 'glove_plaguegrip', itemName: 'Plaguegrip Gloves', itemType: 'gloves', rarity: 'epic', itemLevel: 15, buyPrice: 2800, sellPrice: 700, baseStats: { agi: 12, luk: 6, int: 4 }, description: 'Drip with venomous ichor.', specialEffect: '+8% poison damage', dropChance: 0.7 },

    // ── LEGS ─────────────────────────────────────────────────
    { catalogId: 'legs_titan_greaves', itemName: 'Titan Greaves', itemType: 'legs', rarity: 'epic', itemLevel: 10, buyPrice: 2200, sellPrice: 550, baseStats: { vit: 12, end: 6, str: 4 }, description: 'Immovable legs.', specialEffect: '+8% stun resist', dropChance: 0.8 },
    { catalogId: 'legs_nightstalker', itemName: 'Nightstalker Leggings', itemType: 'legs', rarity: 'epic', itemLevel: 15, buyPrice: 2800, sellPrice: 700, baseStats: { agi: 14, luk: 6, vit: 5 }, description: 'Bend light around the wearer.', specialEffect: '+8% dodge', dropChance: 0.7 },

    // ── BOOTS ────────────────────────────────────────────────
    { catalogId: 'boot_titan_stompers', itemName: 'Titan Stompers', itemType: 'boots', rarity: 'epic', itemLevel: 10, buyPrice: 2100, sellPrice: 525, baseStats: { vit: 8, end: 6, agi: 4 }, description: 'Each step shakes the ground.', specialEffect: '+8% knockback resist', dropChance: 0.8 },
    { catalogId: 'boot_wraithstep', itemName: 'Wraithstep Boots', itemType: 'boots', rarity: 'epic', itemLevel: 16, buyPrice: 2900, sellPrice: 725, baseStats: { agi: 14, luk: 5, vit: 4 }, description: 'Leave no footprints.', specialEffect: '+10% evasion', dropChance: 0.7 },

    // ── ACCESSORIES ──────────────────────────────────────────
    { catalogId: 'acc_aegis', itemName: 'Aegis Shield', itemType: 'accessory', rarity: 'epic', itemLevel: 12, buyPrice: 2400, sellPrice: 600, baseStats: { vit: 10, end: 8, str: 4 }, description: 'Legendary shield of protection.', specialEffect: '+10% block chance', dropChance: 0.8 },

    // ── AMULETS ──────────────────────────────────────────────
    { catalogId: 'amu_phoenix_heart', itemName: 'Phoenix Heart Amulet', itemType: 'amulet', rarity: 'epic', itemLevel: 10, buyPrice: 2400, sellPrice: 600, baseStats: { vit: 8, wis: 6, cha: 4 }, description: 'Burns with inner fire.', specialEffect: 'Revive once per battle with 20% HP', dropChance: 0.5 },
    { catalogId: 'amu_soulchain', itemName: 'Soulchain Pendant', itemType: 'amulet', rarity: 'epic', itemLevel: 15, buyPrice: 3000, sellPrice: 750, baseStats: { int: 10, wis: 8, cha: 5 }, description: 'Binds wandering spirits.', specialEffect: '+10% magic resist', dropChance: 0.7 },

    // ── BELTS ────────────────────────────────────────────────
    { catalogId: 'belt_warbrand', itemName: 'Warbrand Belt', itemType: 'belt', rarity: 'epic', itemLevel: 12, buyPrice: 2200, sellPrice: 550, baseStats: { end: 10, str: 6, vit: 4 }, description: 'Forged in the fires of war.', specialEffect: '+8% max stamina', dropChance: 0.8 },

    // ── RINGS ────────────────────────────────────────────────
    { catalogId: 'ring_void', itemName: 'Void Ring', itemType: 'ring', rarity: 'epic', itemLevel: 10, buyPrice: 2300, sellPrice: 575, baseStats: { int: 8, luk: 6, wis: 4 }, description: 'Bends reality around the wearer.', specialEffect: '+10% magic penetration', dropChance: 0.8 },
    { catalogId: 'ring_shadowfang', itemName: 'Shadowfang Ring', itemType: 'ring', rarity: 'epic', itemLevel: 15, buyPrice: 2800, sellPrice: 700, baseStats: { agi: 10, luk: 8, str: 4 }, description: 'Cut from the fang of a shadow wolf.', specialEffect: '+8% crit damage', dropChance: 0.7 },

    // ── NECKLACES ────────────────────────────────────────────
    { catalogId: 'neck_dreadstone', itemName: 'Dreadstone Collar', itemType: 'necklace', rarity: 'epic', itemLevel: 12, buyPrice: 2500, sellPrice: 625, baseStats: { vit: 8, wis: 6, end: 5 }, description: 'Cold to the touch.', specialEffect: '+8% frost resist', dropChance: 0.8 },

    // ── RELICS ───────────────────────────────────────────────
    { catalogId: 'relic_warhorn', itemName: 'Warhorn of the Fallen', itemType: 'relic', rarity: 'epic', itemLevel: 12, buyPrice: 2600, sellPrice: 650, baseStats: { str: 8, cha: 6, end: 5 }, description: 'Echoes with battle cries of the dead.', specialEffect: '+10% team morale', dropChance: 0.8 },

    // ══════════════════════════════════════════════════════════
    // TIER 4 — Levels 20-35 (High epic / rare+)
    // ══════════════════════════════════════════════════════════

    { catalogId: 'wpn_hellfire_blade', itemName: 'Hellfire Blade', itemType: 'weapon', classRestriction: 'warrior', rarity: 'epic', itemLevel: 22, buyPrice: 4500, sellPrice: 1125, baseStats: { str: 28, agi: 12, luk: 6 }, description: 'Forged in abyssal flames.', dropChance: 0.6 },
    { catalogId: 'wpn_crystalcore_staff', itemName: 'Crystalcore Staff', itemType: 'weapon', classRestriction: 'mage', rarity: 'epic', itemLevel: 22, buyPrice: 4500, sellPrice: 1125, baseStats: { int: 28, wis: 14, luk: 5 }, description: 'A shard of pure mana crystallised.', dropChance: 0.6 },
    { catalogId: 'wpn_serrated_cleaver', itemName: 'Serrated Cleaver', itemType: 'weapon', classRestriction: 'warrior', rarity: 'rare', itemLevel: 20, buyPrice: 2200, sellPrice: 550, baseStats: { str: 16, agi: 8 }, description: 'Its teeth never dull.', dropChance: 1 },
    { catalogId: 'wpn_fey_bow', itemName: 'Feywisp Bow', itemType: 'weapon', classRestriction: 'rogue', rarity: 'rare', itemLevel: 20, buyPrice: 2200, sellPrice: 550, baseStats: { agi: 14, luk: 8, int: 4 }, description: 'Guided by woodland spirits.', dropChance: 1 },

    { catalogId: 'helm_warskull', itemName: 'Warskull Helm', itemType: 'helmet', rarity: 'epic', itemLevel: 22, buyPrice: 4000, sellPrice: 1000, baseStats: { vit: 20, str: 10, end: 8 }, description: 'Skull of a defeated champion.', specialEffect: '+12% damage when HP < 50%', dropChance: 0.6 },
    { catalogId: 'helm_moonveil', itemName: 'Moonveil Hood', itemType: 'helmet', rarity: 'rare', itemLevel: 20, buyPrice: 2000, sellPrice: 500, baseStats: { int: 10, wis: 8, vit: 4 }, description: 'Woven from moonlight.', specialEffect: '+6% magic resist', dropChance: 1 },

    { catalogId: 'chest_dragonhide', itemName: 'Dragonhide Cuirass', itemType: 'chest', rarity: 'epic', itemLevel: 22, buyPrice: 4800, sellPrice: 1200, baseStats: { vit: 22, end: 12, str: 8 }, description: 'Scales of an elder dragon.', specialEffect: '+12% all resist', dropChance: 0.6 },
    { catalogId: 'chest_spiritweave', itemName: 'Spiritweave Robe', itemType: 'chest', rarity: 'rare', itemLevel: 20, buyPrice: 2400, sellPrice: 600, baseStats: { int: 12, wis: 10, vit: 5 }, description: 'Ghosts woven into silk.', specialEffect: '+8% spell crit', dropChance: 1 },

    { catalogId: 'glove_irongrip', itemName: 'Irongrip Gauntlets', itemType: 'gloves', rarity: 'epic', itemLevel: 22, buyPrice: 3600, sellPrice: 900, baseStats: { str: 16, agi: 8, end: 6 }, description: 'Grip that never fails.', specialEffect: '+10% disarm resist', dropChance: 0.6 },
    { catalogId: 'legs_boneguard', itemName: 'Boneguard Greaves', itemType: 'legs', rarity: 'epic', itemLevel: 22, buyPrice: 3800, sellPrice: 950, baseStats: { vit: 18, end: 10, str: 6 }, description: 'Reinforced with monster bone.', specialEffect: '+10% stun resist', dropChance: 0.6 },
    { catalogId: 'boot_stormstriders', itemName: 'Stormstrider Boots', itemType: 'boots', rarity: 'epic', itemLevel: 22, buyPrice: 3600, sellPrice: 900, baseStats: { agi: 18, luk: 8, vit: 5 }, description: 'Ride the lightning.', specialEffect: '+12% movement speed', dropChance: 0.6 },
    { catalogId: 'belt_wyrmskin', itemName: 'Wyrmskin Belt', itemType: 'belt', rarity: 'epic', itemLevel: 22, buyPrice: 3400, sellPrice: 850, baseStats: { end: 14, vit: 8, str: 5 }, description: 'Scaled girdle of protection.', specialEffect: '+10% max stamina', dropChance: 0.6 },
    { catalogId: 'ring_eclipse', itemName: 'Eclipse Band', itemType: 'ring', rarity: 'epic', itemLevel: 22, buyPrice: 3600, sellPrice: 900, baseStats: { int: 12, luk: 10, wis: 6 }, description: 'Darkens the light around it.', specialEffect: '+12% shadow damage', dropChance: 0.6 },
    { catalogId: 'neck_bloodstone', itemName: 'Bloodstone Pendant', itemType: 'necklace', rarity: 'epic', itemLevel: 22, buyPrice: 3600, sellPrice: 900, baseStats: { str: 10, vit: 8, luk: 6 }, description: 'Pulses with stolen vitality.', specialEffect: '+5% lifesteal', dropChance: 0.6 },
    { catalogId: 'amu_doomward', itemName: 'Doomward Amulet', itemType: 'amulet', rarity: 'epic', itemLevel: 22, buyPrice: 3600, sellPrice: 900, baseStats: { vit: 10, wis: 8, cha: 6 }, description: 'Wards against instant death.', specialEffect: 'Survive lethal hit once (1 HP)', dropChance: 0.5 },
    { catalogId: 'relic_demon_eye', itemName: 'Demon Eye', itemType: 'relic', rarity: 'epic', itemLevel: 22, buyPrice: 3800, sellPrice: 950, baseStats: { int: 12, luk: 8, wis: 5 }, description: 'Sees through all deception.', specialEffect: '+10% crit chance', dropChance: 0.6 },
    { catalogId: 'acc_tower_shield', itemName: 'Obsidian Tower Shield', itemType: 'accessory', rarity: 'epic', itemLevel: 22, buyPrice: 4000, sellPrice: 1000, baseStats: { vit: 14, end: 12, str: 6 }, description: 'An immovable wall of volcanic glass.', specialEffect: '+15% block chance', dropChance: 0.6 },

    // ══════════════════════════════════════════════════════════
    // TIER 5 — Levels 30-40 (Legendary zone)
    // ══════════════════════════════════════════════════════════

    // Legendary weapons
    { catalogId: 'wpn_excalibur', itemName: 'Excalibur', itemType: 'weapon', classRestriction: 'warrior', rarity: 'legendary', itemLevel: 15, buyPrice: 8000, sellPrice: 2000, baseStats: { str: 25, agi: 12, vit: 8, luk: 5 }, description: 'The legendary sword of kings.', dropChance: 0.3 },
    { catalogId: 'wpn_worldbreaker', itemName: 'Worldbreaker', itemType: 'weapon', classRestriction: 'warrior', rarity: 'legendary', itemLevel: 30, buyPrice: 15000, sellPrice: 3750, baseStats: { str: 40, agi: 18, vit: 12, luk: 8 }, description: 'Shatters the fabric of reality.', dropChance: 0.2 },
    { catalogId: 'wpn_soulreaver', itemName: 'Soulreaver', itemType: 'weapon', classRestriction: 'warrior', rarity: 'legendary', itemLevel: 40, buyPrice: 22000, sellPrice: 5500, baseStats: { str: 50, agi: 22, luk: 15, vit: 10 }, description: 'Consumes the essence of the fallen.', dropChance: 0.1 },
    { catalogId: 'wpn_astral_codex', itemName: 'Astral Codex', itemType: 'weapon', classRestriction: 'mage', rarity: 'legendary', itemLevel: 35, buyPrice: 18000, sellPrice: 4500, baseStats: { int: 45, wis: 25, luk: 12, cha: 8 }, description: 'Written by the gods themselves.', dropChance: 0.15 },

    // Legendary armor
    { catalogId: 'helm_abyssal_crown', itemName: 'Abyssal Crown', itemType: 'helmet', rarity: 'legendary', itemLevel: 30, buyPrice: 12000, sellPrice: 3000, baseStats: { vit: 28, str: 14, end: 12, int: 8 }, description: 'Crown of the abyss lords.', specialEffect: '+15% all resist, +10% max HP', dropChance: 0.2 },
    { catalogId: 'chest_godplate', itemName: 'Godplate Armor', itemType: 'chest', rarity: 'legendary', itemLevel: 35, buyPrice: 18000, sellPrice: 4500, baseStats: { vit: 35, end: 20, str: 12, agi: 8 }, description: 'Worn by the divine sentinels.', specialEffect: '+20% max HP, +15% all resist', dropChance: 0.15 },
    { catalogId: 'glove_demongrasps', itemName: 'Demongrasps', itemType: 'gloves', rarity: 'legendary', itemLevel: 30, buyPrice: 12000, sellPrice: 3000, baseStats: { str: 20, agi: 15, luk: 10, vit: 8 }, description: 'Hands of a demon lord.', specialEffect: '+15% crit damage, +10% attack speed', dropChance: 0.2 },
    { catalogId: 'legs_voidwalker', itemName: 'Voidwalker Greaves', itemType: 'legs', rarity: 'legendary', itemLevel: 32, buyPrice: 14000, sellPrice: 3500, baseStats: { vit: 25, agi: 15, end: 12, luk: 8 }, description: 'Walk between dimensions.', specialEffect: '+15% dodge, +10% movement speed', dropChance: 0.2 },
    { catalogId: 'boot_eternaltread', itemName: 'Eternal Treads', itemType: 'boots', rarity: 'legendary', itemLevel: 30, buyPrice: 12000, sellPrice: 3000, baseStats: { agi: 22, vit: 12, luk: 10, end: 8 }, description: 'Have walked since the dawn of time.', specialEffect: '+15% movement, +10% dodge', dropChance: 0.2 },

    // Legendary accessories
    { catalogId: 'acc_mirror_shield', itemName: 'Mirror Shield', itemType: 'accessory', rarity: 'legendary', itemLevel: 35, buyPrice: 16000, sellPrice: 4000, baseStats: { vit: 20, end: 18, wis: 10, str: 8 }, description: 'Reflects spells back at casters.', specialEffect: '25% reflect magic damage', dropChance: 0.15 },
    { catalogId: 'amu_heart_of_eternity', itemName: 'Heart of Eternity', itemType: 'amulet', rarity: 'legendary', itemLevel: 35, buyPrice: 16000, sellPrice: 4000, baseStats: { vit: 18, wis: 15, cha: 12, luk: 10 }, description: 'Beats with the pulse of forever.', specialEffect: 'Revive with 50% HP once per battle', dropChance: 0.15 },
    { catalogId: 'belt_worldserpent', itemName: 'Worldserpent Belt', itemType: 'belt', rarity: 'legendary', itemLevel: 30, buyPrice: 12000, sellPrice: 3000, baseStats: { end: 20, vit: 15, str: 10, agi: 8 }, description: 'Coiled from the world serpent\'s scale.', specialEffect: '+15% max stamina, +10% all resist', dropChance: 0.2 },
    { catalogId: 'ring_oblivion', itemName: 'Ring of Oblivion', itemType: 'ring', rarity: 'legendary', itemLevel: 35, buyPrice: 15000, sellPrice: 3750, baseStats: { int: 18, luk: 15, agi: 10, wis: 8 }, description: 'Erases existence itself.', specialEffect: '+20% magic pen, +15% crit', dropChance: 0.15 },
    { catalogId: 'neck_soulbinder', itemName: 'Soulbinder Chain', itemType: 'necklace', rarity: 'legendary', itemLevel: 32, buyPrice: 14000, sellPrice: 3500, baseStats: { wis: 18, int: 12, vit: 10, cha: 8 }, description: 'Chains that bind the spirit world.', specialEffect: '+15% magic resist, +10% HP regen', dropChance: 0.2 },
    { catalogId: 'relic_orb_of_ages', itemName: 'Orb of Ages', itemType: 'relic', rarity: 'legendary', itemLevel: 15, buyPrice: 7500, sellPrice: 1875, baseStats: { int: 15, wis: 12, luk: 8 }, description: 'Contains the wisdom of millennia.', specialEffect: '+15% all magic, +10% XP', dropChance: 0.3 },
    { catalogId: 'relic_crown_of_ashes', itemName: 'Crown of Ashes', itemType: 'relic', rarity: 'legendary', itemLevel: 40, buyPrice: 20000, sellPrice: 5000, baseStats: { int: 20, wis: 18, luk: 12, cha: 10 }, description: 'Remains of a burnt god.', specialEffect: '+20% all magic, +15% XP, +10% crit', dropChance: 0.1 },

    // ══════════════════════════════════════════════════════════
    // TIER 6 — Levels 41-50 (Ascendant zone)
    //
    // The catalog used to stop at itemLevel 40 against a level cap of 50, so
    // the last ten levels (a third of the ×3 XP curve in wall-clock) had no
    // gear to chase. One L44 and one L50 weapon per class, a universal armor
    // set at L42–46 and accessories at L44–50. Art: no dedicated PNGs yet —
    // imageKey borrows a legendary sibling of the same slot on purpose, so
    // the client renders real art instead of a placeholder.
    // ══════════════════════════════════════════════════════════

    // Ascendant weapons — L44 (one per class)
    { catalogId: 'wpn_dawnbreaker', itemName: 'Dawnbreaker', itemType: 'weapon', rarity: 'legendary', itemLevel: 44, buyPrice: 25000, sellPrice: 6250, baseStats: { str: 54, agi: 24, vit: 14, luk: 10 }, description: 'Forged in the first light after the long night. It does not dull.', classRestriction: 'warrior', dropChance: 0.1, imageKey: 'wpn_dawnbreaker' },
    { catalogId: 'wpn_colossus_maul', itemName: 'Colossus Maul', itemType: 'weapon', rarity: 'legendary', itemLevel: 44, buyPrice: 25000, sellPrice: 6250, baseStats: { str: 46, vit: 28, end: 18, luk: 6 }, description: 'Too heavy for anyone who has not spent a lifetime holding a line.', classRestriction: 'tank', dropChance: 0.1, imageKey: 'wpn_colossus_maul' },
    { catalogId: 'wpn_eclipse_fangs', itemName: 'Eclipse Fangs', itemType: 'weapon', rarity: 'legendary', itemLevel: 44, buyPrice: 25000, sellPrice: 6250, baseStats: { agi: 52, luk: 26, str: 12, vit: 8 }, description: 'Twin blades that bite between heartbeats.', classRestriction: 'rogue', dropChance: 0.1, imageKey: 'wpn_eclipse_fangs' },
    { catalogId: 'wpn_starfall_codex', itemName: 'Starfall Codex', itemType: 'weapon', rarity: 'legendary', itemLevel: 44, buyPrice: 25000, sellPrice: 6250, baseStats: { int: 54, wis: 28, luk: 14, cha: 8 }, description: 'Every page is a sky that has already fallen.', classRestriction: 'mage', dropChance: 0.1, imageKey: 'wpn_starfall_codex' },

    // Rogue weapons for L10-43: between Feywisp Bow (L20 rare) and Eclipse Fangs
    // (L44) the class had nothing (2026-12-25).
    { catalogId: 'wpn_gutter_kisses', itemName: 'Gutter Kisses', itemType: 'weapon', rarity: 'epic', itemLevel: 10, buyPrice: 2500, sellPrice: 625, baseStats: { agi: 16, luk: 7, str: 3, vit: 2 }, description: 'Two quick ones, and the alley is yours.', classRestriction: 'rogue', dropChance: 0.8, imageKey: 'wpn_gutter_kisses' },
    { catalogId: 'wpn_widowmakers', itemName: 'Widowmakers', itemType: 'weapon', rarity: 'epic', itemLevel: 22, buyPrice: 4500, sellPrice: 1125, baseStats: { agi: 28, luk: 11, str: 4, vit: 3 }, description: 'A matched pair. The marriages were not.', classRestriction: 'rogue', dropChance: 0.6, imageKey: 'wpn_widowmakers' },
    { catalogId: 'wpn_nightreapers', itemName: 'Nightreapers', itemType: 'weapon', rarity: 'legendary', itemLevel: 30, buyPrice: 45000, sellPrice: 3750, baseStats: { agi: 41, luk: 20, str: 9, vit: 8 }, description: 'They take the harvest while the field sleeps.', classRestriction: 'rogue', dropChance: 0.2, imageKey: 'wpn_nightreapers' },
    { catalogId: 'wpn_quiet_pair', itemName: 'The Quiet Pair', itemType: 'weapon', rarity: 'legendary', itemLevel: 40, buyPrice: 66000, sellPrice: 5500, baseStats: { agi: 51, luk: 25, str: 12, vit: 9 }, description: 'Nobody who heard them has said so.', classRestriction: 'rogue', dropChance: 0.1, imageKey: 'wpn_quiet_pair' },

    // Mage and rogue gear where the catalog had only strength pieces, and the
    // mage weapon missing between L22 and L35 (2026-12-25).
    { catalogId: 'glove_inkstained', itemName: 'Inkstained Gloves', itemType: 'gloves', rarity: 'rare', itemLevel: 7, buyPrice: 750, sellPrice: 188, baseStats: { int: 5, vit: 3, end: 2 }, description: 'The ink is older than the spells.', dropChance: 1.0, imageKey: 'glove_inkstained' },
    { catalogId: 'chest_battle_robe', itemName: 'Battle Mage\'s Robe', itemType: 'chest', rarity: 'rare', itemLevel: 20, buyPrice: 2400, sellPrice: 600, baseStats: { int: 11, vit: 9, end: 7 }, description: 'Quilted by someone who expected to be hit.', dropChance: 1.0, imageKey: 'chest_battle_robe' },
    { catalogId: 'chest_hedge_robe', itemName: 'Hedge Wizard\'s Robe', itemType: 'chest', rarity: 'epic', itemLevel: 10, buyPrice: 2800, sellPrice: 700, baseStats: { vit: 11, int: 10, end: 7 }, description: 'Patched by nine owners. Eight of them learned something.', dropChance: 0.8, imageKey: 'chest_hedge_robe' },
    { catalogId: 'glove_cutpurse', itemName: 'Cutpurse Gloves', itemType: 'gloves', rarity: 'epic', itemLevel: 10, buyPrice: 2000, sellPrice: 500, baseStats: { agi: 10, luk: 5, vit: 3 }, description: 'The purse was light. The owner is lighter.', dropChance: 0.8, imageKey: 'glove_cutpurse' },
    { catalogId: 'legs_rooftop', itemName: 'Rooftop Leggings', itemType: 'legs', rarity: 'epic', itemLevel: 10, buyPrice: 2200, sellPrice: 550, baseStats: { agi: 10, vit: 8, end: 4 }, description: 'The street is for people with nothing to hide.', dropChance: 0.8, imageKey: 'legs_rooftop' },
    { catalogId: 'glove_cinderhand', itemName: 'Cinderhand Gloves', itemType: 'gloves', rarity: 'epic', itemLevel: 14, buyPrice: 2800, sellPrice: 700, baseStats: { int: 10, vit: 6, end: 5 }, description: 'Burned once. Burning since.', dropChance: 0.7, imageKey: 'glove_cinderhand' },
    { catalogId: 'wpn_captive_comet', itemName: 'Captive Comet', itemType: 'weapon', rarity: 'legendary', itemLevel: 30, buyPrice: 45000, sellPrice: 3750, baseStats: { int: 38, vit: 16, wis: 16, luk: 8 }, description: 'It fell for a thousand years. Now it waits for the door.', classRestriction: 'mage', dropChance: 0.2, imageKey: 'wpn_captive_comet' },

    { catalogId: 'ring_blind_witness', itemName: 'Blind Witness', itemType: 'ring', rarity: 'epic', itemLevel: 10, buyPrice: 2300, sellPrice: 575, baseStats: { agi: 10, luk: 8 }, description: 'It was there. It saw nothing. It will swear to that.', dropChance: 0.8, imageKey: 'ring_blind_witness' },
    // Guardian maces for L22-43 and a mage wand for L20 (2026-12-25).
    { catalogId: 'wpn_ember_wand', itemName: 'Ember Wand', itemType: 'weapon', rarity: 'rare', itemLevel: 20, buyPrice: 2200, sellPrice: 550, baseStats: { int: 15, wis: 6, vit: 3 }, description: 'Someone put out the fire. It took this personally.', classRestriction: 'mage', dropChance: 1.0, imageKey: 'wpn_ember_wand' },
    { catalogId: 'wpn_bell_ringer', itemName: 'Bell Ringer', itemType: 'weapon', rarity: 'epic', itemLevel: 22, buyPrice: 4500, sellPrice: 1125, baseStats: { str: 22, vit: 13, end: 8, luk: 3 }, description: 'One note. Everyone hears it once.', classRestriction: 'tank', dropChance: 0.6, imageKey: 'wpn_bell_ringer' },
    { catalogId: 'wpn_gravemaker', itemName: 'Gravemaker', itemType: 'weapon', rarity: 'legendary', itemLevel: 30, buyPrice: 45000, sellPrice: 3750, baseStats: { str: 37, vit: 22, end: 14, luk: 5 }, description: 'Digs the hole and fills it with the same swing.', classRestriction: 'tank', dropChance: 0.2, imageKey: 'wpn_gravemaker' },
    { catalogId: 'wpn_last_argument', itemName: 'Last Argument', itemType: 'weapon', rarity: 'legendary', itemLevel: 40, buyPrice: 66000, sellPrice: 5500, baseStats: { str: 46, vit: 27, end: 18, luk: 6 }, description: 'Shields are an opinion.', classRestriction: 'tank', dropChance: 0.1, imageKey: 'wpn_last_argument' },

    // Ascendant weapons — L50 capstones (one per class)
    { catalogId: 'wpn_ascendant_blade', itemName: 'Ascendant Blade', itemType: 'weapon', rarity: 'legendary', itemLevel: 50, buyPrice: 32000, sellPrice: 8000, baseStats: { str: 62, agi: 26, vit: 16, luk: 12 }, description: 'Carried by the last fighter to leave the arena standing.', classRestriction: 'warrior', dropChance: 0.08, imageKey: 'wpn_ascendant_blade' },
    { catalogId: 'wpn_ascendant_bulwark', itemName: 'Ascendant Bulwark', itemType: 'weapon', rarity: 'legendary', itemLevel: 50, buyPrice: 32000, sellPrice: 8000, baseStats: { str: 52, vit: 32, end: 22, luk: 8 }, description: 'Half hammer, half wall. Both halves win.', classRestriction: 'tank', dropChance: 0.08, imageKey: 'wpn_ascendant_bulwark' },
    { catalogId: 'wpn_ascendant_edge', itemName: 'Ascendant Edge', itemType: 'weapon', rarity: 'legendary', itemLevel: 50, buyPrice: 32000, sellPrice: 8000, baseStats: { agi: 60, luk: 28, str: 14, vit: 10 }, description: 'You will not see it. That is the point.', classRestriction: 'rogue', dropChance: 0.08, imageKey: 'wpn_ascendant_edge' },
    { catalogId: 'wpn_ascendant_staff', itemName: 'Ascendant Staff', itemType: 'weapon', rarity: 'legendary', itemLevel: 50, buyPrice: 32000, sellPrice: 8000, baseStats: { int: 62, wis: 30, luk: 16, cha: 10 }, description: 'The staff remembers every spell ever cast through it.', classRestriction: 'mage', dropChance: 0.08, imageKey: 'wpn_ascendant_staff' },

    // Ascendant armor — universal, L42-46
    { catalogId: 'helm_ascendant_crown', itemName: 'Ascendant Crown', itemType: 'helmet', rarity: 'legendary', itemLevel: 42, buyPrice: 20000, sellPrice: 5000, baseStats: { vit: 32, str: 16, end: 14, int: 10 }, description: 'Worn by those who stopped asking permission.', specialEffect: '+15% all resist, +12% max HP', dropChance: 0.1, imageKey: 'helm_ascendant_crown' },
    { catalogId: 'glove_ascendant_grips', itemName: 'Ascendant Grips', itemType: 'gloves', rarity: 'legendary', itemLevel: 42, buyPrice: 20000, sellPrice: 5000, baseStats: { str: 24, agi: 18, luk: 12, vit: 10 }, description: 'They do not let go.', specialEffect: '+15% crit damage, +10% attack speed', dropChance: 0.1, imageKey: 'glove_ascendant_grips' },
    { catalogId: 'boot_ascendant_treads', itemName: 'Ascendant Treads', itemType: 'boots', rarity: 'legendary', itemLevel: 43, buyPrice: 21000, sellPrice: 5250, baseStats: { agi: 26, vit: 14, luk: 12, end: 10 }, description: 'Every step lands where the ground is strongest.', specialEffect: '+15% dodge, +10% movement', dropChance: 0.1, imageKey: 'boot_ascendant_treads' },
    { catalogId: 'legs_ascendant_greaves', itemName: 'Ascendant Greaves', itemType: 'legs', rarity: 'legendary', itemLevel: 45, buyPrice: 24000, sellPrice: 6000, baseStats: { vit: 30, agi: 18, end: 14, luk: 10 }, description: 'Plated for the climb, not the parade.', specialEffect: '+15% dodge, +10% max HP', dropChance: 0.1, imageKey: 'legs_ascendant_greaves' },
    { catalogId: 'chest_ascendant_plate', itemName: 'Ascendant Plate', itemType: 'chest', rarity: 'legendary', itemLevel: 46, buyPrice: 26000, sellPrice: 6500, baseStats: { vit: 42, end: 24, str: 14, agi: 10 }, description: 'Dented in a hundred places. Pierced in none.', specialEffect: '+20% max HP, +15% all resist', dropChance: 0.1, imageKey: 'chest_ascendant_plate' },

    // Ascendant accessories — universal, L44-50
    { catalogId: 'belt_titanbind', itemName: 'Titanbind', itemType: 'belt', rarity: 'legendary', itemLevel: 44, buyPrice: 22000, sellPrice: 5500, baseStats: { end: 24, vit: 18, str: 12, agi: 10 }, description: 'Cut from a chain that once held something much larger.', specialEffect: '+15% max stamina, +12% all resist', dropChance: 0.1, imageKey: 'belt_titanbind' },
    { catalogId: 'neck_starbound_chain', itemName: 'Starbound Chain', itemType: 'necklace', rarity: 'legendary', itemLevel: 46, buyPrice: 25000, sellPrice: 6250, baseStats: { wis: 22, int: 14, vit: 12, cha: 10 }, description: 'Each link is a night you did not give up.', specialEffect: '+15% magic resist, +12% HP regen', dropChance: 0.1, imageKey: 'neck_starbound_chain' },
    { catalogId: 'acc_aegis_of_dawn', itemName: 'Aegis of Dawn', itemType: 'accessory', rarity: 'legendary', itemLevel: 48, buyPrice: 28000, sellPrice: 7000, baseStats: { vit: 24, end: 22, wis: 12, str: 10 }, description: 'It has never been raised in vain.', specialEffect: '25% reflect physical damage', dropChance: 0.08, imageKey: 'acc_aegis_of_dawn' },
    { catalogId: 'amu_eye_of_the_ascendant', itemName: 'Eye of the Ascendant', itemType: 'amulet', rarity: 'legendary', itemLevel: 48, buyPrice: 28000, sellPrice: 7000, baseStats: { vit: 22, wis: 18, cha: 14, luk: 12 }, description: 'It has seen the end of the climb. It is not impressed.', specialEffect: 'Revive with 60% HP once per battle', dropChance: 0.08, imageKey: 'amu_eye_of_the_ascendant' },
    { catalogId: 'ring_singularity', itemName: 'Ring of Singularity', itemType: 'ring', rarity: 'legendary', itemLevel: 48, buyPrice: 27000, sellPrice: 6750, baseStats: { int: 22, luk: 18, agi: 12, wis: 10 }, description: 'Everything bends toward it, eventually.', specialEffect: '+25% magic pen, +15% crit', dropChance: 0.08, imageKey: 'ring_singularity' },
    { catalogId: 'relic_heart_of_the_void', itemName: 'Heart of the Void', itemType: 'relic', rarity: 'legendary', itemLevel: 50, buyPrice: 32000, sellPrice: 8000, baseStats: { int: 24, wis: 22, luk: 15, cha: 12 }, description: 'Still beating. Nobody knows for whom.', specialEffect: '+25% all magic, +15% XP, +12% crit', dropChance: 0.08, imageKey: 'relic_heart_of_the_void' },

    // ══════════════════════════════════════════════════════════
    // CONSUMABLES (shop-only, dropChance: 0)
    // ══════════════════════════════════════════════════════════

    { catalogId: 'stamina_potion_small', itemName: 'Small Stamina Potion', itemType: 'consumable', rarity: 'common', itemLevel: 1, buyPrice: 100, sellPrice: 25, baseStats: {}, description: 'Restores 30 stamina.', specialEffect: '+30 stamina', dropChance: 0, imageKey: 'pot_stamina_small' },
    { catalogId: 'stamina_potion_medium', itemName: 'Medium Stamina Potion', itemType: 'consumable', rarity: 'uncommon', itemLevel: 1, buyPrice: 250, sellPrice: 63, baseStats: {}, description: 'Restores 60 stamina.', specialEffect: '+60 stamina', dropChance: 0, imageKey: 'pot_stamina_medium' },
    { catalogId: 'stamina_potion_large', itemName: 'Large Stamina Potion', itemType: 'consumable', rarity: 'rare', itemLevel: 1, buyPrice: 500, sellPrice: 125, baseStats: {}, description: 'Fully restores stamina to maximum.', specialEffect: 'Full stamina restore', dropChance: 0, imageKey: 'pot_stamina_large' },
    { catalogId: 'health_potion_small', itemName: 'Small Health Potion', itemType: 'consumable', rarity: 'common', itemLevel: 1, buyPrice: 150, sellPrice: 38, baseStats: {}, description: 'Restores 25% of max HP.', specialEffect: '+25% HP', dropChance: 0 },
    { catalogId: 'health_potion_medium', itemName: 'Medium Health Potion', itemType: 'consumable', rarity: 'uncommon', itemLevel: 1, buyPrice: 350, sellPrice: 88, baseStats: {}, description: 'Restores 50% of max HP.', specialEffect: '+50% HP', dropChance: 0 },
    { catalogId: 'health_potion_large', itemName: 'Large Health Potion', itemType: 'consumable', rarity: 'rare', itemLevel: 1, buyPrice: 700, sellPrice: 175, baseStats: {}, description: 'Fully restores HP.', specialEffect: 'Full HP restore', dropChance: 0 },
  ]

  let itemsCreated = 0
  let itemsSkipped = 0

  for (const item of ITEMS) {
    const existing = await prisma.item.findUnique({ where: { catalogId: item.catalogId } })
    if (existing) { itemsSkipped++; continue }

    await prisma.item.create({
      data: {
        catalogId: item.catalogId,
        itemName: item.itemName,
        itemType: item.itemType,
        rarity: item.rarity,
        itemLevel: item.itemLevel,
        // Legendary gear sells at 12x its sell price (migration
        // 20261218_legendary_shop_price); the rows above still carry the old 4x.
        buyPrice: item.rarity === 'legendary' ? item.sellPrice * 12 : item.buyPrice,
        sellPrice: item.sellPrice,
        baseStats: item.baseStats,
        description: item.description,
        specialEffect: traitText(item.catalogId) ?? item.specialEffect ?? null,
        classRestriction: item.classRestriction ?? null,
        setName: item.setName ?? null,
        dropChance: item.dropChance ?? 0,
        imageKey: item.imageKey ?? item.catalogId,
        imageUrl: `${SUPABASE_PUBLIC_URL}/storage/v1/object/public/assets/items/${item.imageKey ?? item.catalogId}.png`,
      },
    })
    itemsCreated++
  }

  console.log(`\n🗡️  Items: ${itemsCreated} created, ${itemsSkipped} already existed.`)
}

main()
  .catch((e) => { console.error(e); process.exit(1) })
  .finally(async () => await prisma.$disconnect())
