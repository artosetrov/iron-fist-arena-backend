import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { STORY_FLAG, advanceStory, isStoryTalk, type StoryTalk } from '@/lib/game/story-quests'

const refuse = (error: string, status: number) => NextResponse.json({ error }, { status })

/** The book opened: under the hero's row lock, so two looks at once do not undo each other. */
async function read(userId: string, characterId: string, talk?: StoryTalk) {
  if (!(await isFeatureOpen(STORY_FLAG, userId))) return NextResponse.json({ open: false, story: null })
  const story = await prisma.$transaction(async (tx) => {
    const [hero] = await tx.$queryRawUnsafe<Array<{ user_id: string; level: number; pvp_wins: number }>>(
      `SELECT user_id, level, pvp_wins FROM characters WHERE id = $1 FOR UPDATE`, characterId,
    )
    if (!hero || hero.user_id !== userId) return null
    return advanceStory(tx, characterId, { level: hero.level, arenaWins: hero.pvp_wins }, talk)
  })
  return story ? NextResponse.json({ open: true, story }) : refuse('Character not found', 404)
}

/**
 * GET /api/quests/story?character_id= : the quest book (lib/game/story-quests.ts).
 * What the hero did since is counted first. `open: false` while the
 * `story_quests` flag keeps the book shut for this account.
 *
 * Response: { open, story: { done: [id], current: { id, act, level, open, have, need } | null,
 *             acts: [{ act, level, quests }], heard: [id] } }
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return refuse('Unauthorized', 401)
  if (!(await rateLimit(`story:${user.id}`, 60, 60_000))) return refuse('Too many requests', 429)
  const characterId = req.nextUrl.searchParams.get('character_id')
  if (!characterId) return refuse('character_id is required', 400)
  try {
    return await read(user.id, characterId)
  } catch (error) {
    console.error('story state error:', error)
    return refuse('Failed to open the book', 500)
  }
}

/**
 * POST /api/quests/story { character_id, heard }
 * The hero has listened to somebody or looked at something: `velmor`,
 * `grotmund`, `herald`, `season`, `names`. Pays nothing; safe to repeat.
 * Answers as GET does.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return refuse('Unauthorized', 401)
  if (!(await rateLimit(`story-heard:${user.id}`, 30, 60_000))) return refuse('Too many requests', 429)
  try {
    const body = await req.json().catch(() => ({}))
    if (typeof body?.character_id !== 'string' || !body.character_id) return refuse('character_id is required', 400)
    if (!isStoryTalk(body.heard)) return refuse('Nobody tells that', 400)
    return await read(user.id, body.character_id, body.heard)
  } catch (error) {
    console.error('story heard error:', error)
    return refuse('Failed to write that down', 500)
  }
}
