import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { FINDS_FLAG, findMark, payingToday } from '@/lib/game/world-finds'

/**
 * GET /api/world/finds
 * What lies about beyond the wall for this account today, and which of the
 * walkers still has a coin (lib/game/world-finds.ts). `open: false` with no rows
 * while the `world_finds` flag is shut: the app then shows no finds at all.
 *
 * Response: { open, finds: [{ id, taken }] } — `<kind>-<place>`, or a walker's id.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`world-finds:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  try {
    if (!(await isFeatureOpen(FINDS_FLAG, user.id))) return NextResponse.json({ open: false, finds: [] })
    const now = new Date()
    const ids = payingToday(user.id, now)
    const marks = ids.map((id) => findMark(id, user.id, now))
    const rows = await prisma.minigameSession.findMany({ where: { id: { in: marks } }, select: { id: true } })
    const taken = new Set(rows.map((row) => row.id))
    return NextResponse.json({ open: true, finds: ids.map((id, i) => ({ id, taken: taken.has(marks[i]) })) })
  } catch (error) {
    console.error('world finds error:', error)
    return NextResponse.json({ error: 'Failed to load the finds' }, { status: 500 })
  }
}
