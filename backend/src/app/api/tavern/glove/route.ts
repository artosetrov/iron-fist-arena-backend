import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { claimAccountOnce } from '@/lib/game/account-once'
import { putCatalogItem } from '@/lib/game/dungeon-loot'
import { THIEF_GLOVE } from '@/lib/game/tavern'

/**
 * POST /api/tavern/glove: the Thief, caught in the city, gives the hero's glove back
 * (body: { character_id }). Once per account (ECONOMY_RULES R22). Answers { glove };
 * 409 ALREADY_TAKEN afterwards.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`tavern-glove:${user.id}`, 5, 10_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => ({}))
    const characterId = typeof body?.character_id === 'string' ? body.character_id : null
    if (!characterId) return NextResponse.json({ error: 'character_id is required' }, { status: 400 })

    const character = await prisma.character.findUnique({
      where: { id: characterId }, select: { id: true, userId: true, level: true },
    })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    if (character.level < THIEF_GLOVE.fromLevel) {
      return NextResponse.json({ error: 'Too early', code: 'LEVEL_TOO_LOW' }, { status: 403 })
    }

    const given = await prisma.$transaction(async (tx) => {
      if (!(await claimAccountOnce(tx, user.id, 'thiefGlove', characterId))) return null
      const item = await putCatalogItem(tx, characterId, THIEF_GLOVE.catalogId)
      // Nothing given: the mark goes back with the transaction, and he can be asked again.
      if (!item) throw new Error(`${THIEF_GLOVE.catalogId} could not be given`)
      return item
    })
    if (!given) return NextResponse.json({ error: 'Already given back', code: 'ALREADY_TAKEN' }, { status: 409 })

    return NextResponse.json({
      glove: { name: given.name, rarity: given.rarity, image_key: given.image_key, is_shard: given.shard != null },
    })
  } catch (error) {
    console.error('[tavern/glove]', error)
    return NextResponse.json({ error: 'Failed to give the glove back' }, { status: 500 })
  }
}
