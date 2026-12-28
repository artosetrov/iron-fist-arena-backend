import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { walletNote } from '@/lib/wallet-ledger'
import { getGoldRewardsConfig } from '@/lib/game/live-config'
import {
  NEST_PURSES, claimPurse, faceDoorView, isFaceDoorAction, loadFaceDoor, moveFaceDoor, purseGold, pursesTaken,
} from '@/lib/game/face-door'

const refuse = (error: string, status: number, code?: string) =>
  NextResponse.json(code ? { error, code } : { error }, { status })

/** GET /api/quests/face-door?character_id= : where the hero stands with the door with a face. */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return refuse('Unauthorized', 401)
  if (!(await rateLimit(`face-door:${user.id}`, 60, 60_000))) return refuse('Too many requests', 429)

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) return refuse('character_id is required', 400)
    const [hero, state, purses] = await Promise.all([
      prisma.character.findFirst({ where: { id: characterId, userId: user.id }, select: { level: true } }),
      loadFaceDoor(prisma, characterId),
      pursesTaken(prisma, user.id),
    ])
    if (!hero) return refuse('Character not found', 404)
    return NextResponse.json({ quest: faceDoorView(state, hero.level, purses) })
  } catch (error) {
    console.error('face door state error:', error)
    return refuse('Failed to load the quest', 500)
  }
}

/**
 * POST /api/quests/face-door { character_id, action, place? }
 *   take   the quest, from Gretta
 *   shard  the half of the jaw in the nest (the Knot has to be dead)
 *   purse  a purse of the nest, `place` 0 or 1; once per account
 *   open   both halves into the door
 * Answers { quest, gold?, paid? }. A step taken already answers the same again; one
 * whose time has not come is 409 NOT_YET. The fight is /pvp/match/start with
 * opponent_type `quest_boss` and opponent_id `the_knot`.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return refuse('Unauthorized', 401)
  if (!(await rateLimit(`face-door-act:${user.id}`, 20, 60_000))) return refuse('Too many requests', 429)

  try {
    const body = await req.json().catch(() => ({}))
    const characterId = typeof body?.character_id === 'string' ? body.character_id : null
    const action: unknown = body?.action
    const place: unknown = body?.place
    if (!characterId) return refuse('character_id is required', 400)
    if (action !== 'purse' && !isFaceDoorAction(action)) return refuse('Unknown action', 400)
    if (action === 'purse' && !(Number.isInteger(place) && (place as number) >= 0 && (place as number) < NEST_PURSES)) {
      return refuse('No purse lies there', 400)
    }
    // Read before the transaction: config goes through the global client.
    const winBase = action === 'purse' ? (await getGoldRewardsConfig()).PVP_WIN_BASE : 0

    const done = await prisma.$transaction(async (tx) => {
      const [hero] = await tx.$queryRawUnsafe<Array<{ user_id: string; level: number }>>(
        `SELECT user_id, level FROM characters WHERE id = $1 FOR UPDATE`, characterId,
      )
      if (!hero || hero.user_id !== user.id) throw new Error('NOT_FOUND')

      if (action !== 'purse') {
        const state = await moveFaceDoor(tx, characterId, hero.level, action)
        if (!state) throw new Error('NOT_YET')
        return { state, level: hero.level, gold: null, paid: null }
      }
      const claim = await claimPurse(tx, user.id, characterId, place as number)
      if (claim === 'early') throw new Error('NOT_YET')
      const state = await loadFaceDoor(tx, characterId)
      if (claim === 'gone') return { state, level: hero.level, gold: null, paid: 0 }
      const paid = purseGold(winBase, hero.level)
      const wallet = await tx.user.update({
        where: { id: user.id },
        data: { gold: { increment: paid }, ...walletNote('dungeon_find', characterId) },
        select: { gold: true },
      })
      return { state, level: hero.level, gold: wallet.gold, paid }
    })

    return NextResponse.json({
      quest: faceDoorView(done.state, done.level, await pursesTaken(prisma, user.id)),
      ...(done.paid === null ? {} : { paid: done.paid }),
      ...(done.gold === null ? {} : { gold: done.gold }),
    })
  } catch (error) {
    if (error instanceof Error && error.message === 'NOT_FOUND') return refuse('Character not found', 404)
    if (error instanceof Error && error.message === 'NOT_YET') return refuse('It is not time for that yet', 409, 'NOT_YET')
    console.error('face door action error:', error)
    return refuse('Failed to go on with the quest', 500)
  }
}
