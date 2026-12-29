import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { LAP_SELECT, lapView } from '@/lib/game/dungeon-laps'
import { FIND_DUNGEONS, FIND_SELECT, findsLeft } from '@/lib/game/dungeon-finds'
import { getDungeonBossCount } from '@/lib/game/dungeon'
import { getDungeonLapsConfig } from '@/lib/game/live-config'

export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`dungeons-list:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) {
      return NextResponse.json(
        { error: 'character_id is required' },
        { status: 400 },
      )
    }

    // Run all queries in parallel — verify ownership + fetch data simultaneously
    const [character, progressRecords, openRuns, LAPS] = await Promise.all([
      prisma.character.findFirst({
        where: { id: characterId, userId: user.id },
        select: { id: true },
      }),
      prisma.dungeonProgress.findMany({
        where: { characterId },
        select: { dungeonId: true, ...LAP_SELECT, ...FIND_SELECT },
        orderBy: { dungeonId: 'asc' },
      }),
      prisma.dungeonRun.findMany({
        where: {
          characterId,
          difficulty: { not: 'rush' },
        },
        select: { id: true, dungeonId: true, difficulty: true, currentFloor: true },
        orderBy: { createdAt: 'desc' },
      }),
      getDungeonLapsConfig(),
    ])

    if (!character) {
      return NextResponse.json(
        { error: 'Character not found' },
        { status: 404 },
      )
    }

    // Convert to dictionary: { dungeonId: bossIndex }
    const progress: Record<string, number> = {}
    for (const p of progressRecords) {
      progress[p.dungeonId] = p.bossIndex
    }

    const now = new Date()
    const runView = (run: (typeof openRuns)[number]) => ({
      id: run.id,
      dungeon_id: run.dungeonId,
      difficulty: run.difficulty,
      current_floor: run.currentFloor,
    })
    return NextResponse.json({
      // The furthest boss ever: what opens the next dungeon. Apps before laps
      // read only this.
      progress,
      laps: progressRecords.map((p) => lapView(p.dungeonId, p, getDungeonBossCount(p.dungeonId), now, LAPS.REPEAT_STAMINA)),
      // Small things still hidden at the ten places, also where he has never been.
      finds: FIND_DUNGEONS.map((id) => ({
        dungeon_id: id,
        things: findsLeft(id, progressRecords.find((p) => p.dungeonId === id) ?? null),
      })),
      // One run can stand open in each dungeon. `activeRun`, the newest, is what
      // apps up to 1.0.6 read; what they miss here /dungeons/start hands back.
      activeRun: openRuns.length > 0 ? runView(openRuns[0]) : null,
      activeRuns: openRuns.map(runView),
    })
  } catch (error) {
    console.error('list dungeon progress error:', error)
    return NextResponse.json(
      { error: 'Failed to fetch dungeon progress' },
      { status: 500 },
    )
  }
}
