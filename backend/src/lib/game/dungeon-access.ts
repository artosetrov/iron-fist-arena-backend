// =============================================================================
// dungeon-access.ts — which dungeons there are, and which are open to a hero
// =============================================================================
//
// The rule of the app's map (`DungeonSelectViewModel.stateFor`): the dungeons
// stand in a line by level, the first asks for nothing, every next one for the
// last boss of the one before it. Three live in the code, the others in the
// database, where `is_active` takes one off the line.

import type { PrismaClient } from '@prisma/client'
import { BUILT_IN_DUNGEONS } from './dungeon'

export type DungeonGate = 'open' | 'locked' | 'unknown'

/** Every dungeon of the game in the order they open, with how many bosses each has. */
export async function dungeonLine(db: PrismaClient): Promise<Array<{ slug: string; level: number; bosses: number }>> {
  const rows = await db.dungeon.findMany({
    where: { isActive: true },
    select: { slug: true, levelReq: true, _count: { select: { bosses: true } } },
    orderBy: { sortOrder: 'asc' },
  })
  const served = rows.map((d) => ({ slug: d.slug, level: d.levelReq, bosses: d._count.bosses }))
  const slugs = new Set(served.map((d) => d.slug))
  return [...BUILT_IN_DUNGEONS.filter((d) => !slugs.has(d.slug)), ...served].sort((a, b) => a.level - b.level)
}

/** May this hero walk into the dungeon? */
export async function dungeonGate(db: PrismaClient, characterId: string, slug: string): Promise<DungeonGate> {
  const line = await dungeonLine(db)
  const at = line.findIndex((d) => d.slug === slug)
  if (at < 0) return 'unknown'
  if (at === 0) return 'open'
  const before = line[at - 1]
  const progress = await db.dungeonProgress.findUnique({
    where: { characterId_dungeonId: { characterId, dungeonId: before.slug } }, select: { bossIndex: true },
  })
  return (progress?.bossIndex ?? 0) >= before.bosses ? 'open' : 'locked'
}
