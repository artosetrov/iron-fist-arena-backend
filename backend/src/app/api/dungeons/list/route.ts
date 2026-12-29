import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { getDungeonPayConfig, getLevelGapConfig, getStaminaConfig } from '@/lib/game/live-config'
import { builtInDoors, doorBosses } from '@/lib/game/dungeon-doors'
import { bossNestTable } from '@/lib/game/dice-nests'
import { dungeonLootTables } from '@/lib/game/dungeon-loot'
import { fingerTable } from '@/lib/game/skargath/fingers'

/**
 * GET /api/dungeons/list
 * Returns all active dungeons with their bosses from the database.
 * This allows the iOS client to dynamically load dungeons
 * instead of relying solely on hardcoded data. With `character_id` the trophies'
 * chances are that hero's: every lap without one adds to them.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`dungeons-list-full:${user.id}`, 20, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const asked = req.nextUrl.searchParams.get('character_id')
    const hero = asked
      ? await prisma.character.findFirst({ where: { id: asked, userId: user.id }, select: { id: true, level: true } })
      : null

    // The client opens every run on `normal`, and /dungeons/start charges by
    // difficulty, so this is what a run really costs. The table's own
    // `energy_cost` (10–30) was shown on the buttons and never charged
    // (audit 2026-12-23, H1).
    const [staminaConfig, lootTables, fingers, payConfig, gapConfig] = await Promise.all([
      getStaminaConfig(), dungeonLootTables(prisma, hero?.id), fingerTable(prisma, user.id),
      getDungeonPayConfig(), getLevelGapConfig(),
    ])
    const runCost = staminaConfig.DUNGEON_NORMAL

    const dungeons = await prisma.dungeon.findMany({
      where: { isActive: true },
      orderBy: { sortOrder: 'asc' },
      include: {
        bosses: {
          orderBy: { floorNumber: 'asc' },
          select: {
            id: true,
            name: true,
            bossType: true,
            level: true,
            hp: true,
            damage: true,
            defense: true,
            speed: true,
            critChance: true,
            tagline: true,
            description: true,
            imageUrl: true,
            floorNumber: true,
            sortOrder: true,
          },
        },
      },
    })

    const result = dungeons.map((d) => ({
      id: d.id,
      slug: d.slug,
      name: d.name,
      description: d.description,
      lore: d.lore,
      level_req: d.levelReq,
      energy_cost: runCost,
      image_url: d.imageUrl,
      background_url: d.backgroundUrl,
      difficulty: d.difficulty,
      dungeon_type: d.dungeonType,
      gold_reward: d.goldReward,
      xp_reward: d.xpReward,
      sort_order: d.sortOrder,
      total_bosses: d.bosses.length,
      bosses: d.bosses.map((b) => ({
        id: b.id,
        name: b.name,
        boss_type: b.bossType,
        level: b.level,
        hp: b.hp,
        damage: b.damage,
        defense: b.defense,
        speed: b.speed,
        crit_chance: b.critChance,
        tagline: b.tagline,
        description: b.description,
        image_url: b.imageUrl,
        floor_number: b.floorNumber,
      })),
      // Kept for apps before `loot_tables`: the same drops, without their boss.
      drops: (lootTables.find((t) => t.dungeon_id === d.slug)?.drops ?? []).map((dr) => ({
        id: `${d.slug}-${dr.floor}-${dr.name}`,
        drop_chance: dr.chance,
        min_quantity: 1,
        max_quantity: 1,
        item: {
          id: `${d.slug}-${dr.floor}-${dr.name}`,
          name: dr.name,
          type: dr.type,
          rarity: dr.rarity,
          level: dr.level,
          image_url: dr.image_url,
          image_key: dr.image_key,
          description: dr.description,
        },
      })),
    }))

    // What every boss pays and, for this hero, what his level weighs against it
    // (lib/game/dungeon-doors.ts). The app shows these and counts nothing itself.
    const heroLevel = hero?.level ?? null
    const doors = [
      ...builtInDoors(heroLevel, payConfig, gapConfig),
      ...dungeons.map((d) => ({
        dungeon_id: d.slug,
        bosses: doorBosses(d.bosses.map((b) => ({ floor: b.floorNumber, level: b.level })), heroLevel, payConfig, gapConfig),
      })),
    ]

    return NextResponse.json({ dungeons: result, loot_tables: lootTables, nests: bossNestTable(), fingers, doors })
  } catch (error) {
    console.error('list dungeons error:', error)
    return NextResponse.json(
      { error: 'Failed to fetch dungeons' },
      { status: 500 },
    )
  }
}
