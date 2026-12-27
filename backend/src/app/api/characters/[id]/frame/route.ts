import { NextRequest, NextResponse } from 'next/server'
import { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getPvpLadderRanges } from '@/lib/game/live-config'
import {
  PORTRAIT_FRAMES,
  portraitFrameByKey,
  syncEarnedFrames,
  wearableFrame,
  type PortraitFrameDef,
} from '@/lib/game/portrait-frames'
import { walletNote } from '@/lib/wallet-ledger'

/**
 * Portrait frames for one hero (docs/06_game_systems/PORTRAIT_FRAMES.md).
 *
 * GET   → the catalog with what the account owns and what this hero wears.
 * PATCH { frame: key | null } → wear a frame (null = the plain ring). A shop
 *        frame the account doesn't own yet is bought in the same call, under
 *        the user row lock; dungeon and rank frames must already be earned.
 */

function framePayload(def: PortraitFrameDef, owned: Set<string>) {
  const s = def.source
  return {
    key: def.key,
    name: def.name,
    owned: owned.has(def.key),
    source: {
      kind: s.kind,
      currency: s.kind === 'shop' ? s.currency : null,
      price: s.kind === 'shop' ? s.price : null,
      dungeon_name: s.kind === 'dungeon' ? s.dungeonName : null,
      tier_name: s.kind === 'rank' ? s.tierName : null,
    },
  }
}

async function loadOwnedHero(userId: string, id: string) {
  const hero = await prisma.character.findUnique({
    where: { id },
    select: { id: true, userId: true, portraitFrame: true },
  })
  if (!hero) return { error: NextResponse.json({ error: 'Character not found' }, { status: 404 }) }
  if (hero.userId !== userId) return { error: NextResponse.json({ error: 'Forbidden' }, { status: 403 }) }
  return { hero }
}

export async function GET(req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const { id } = await params
    const found = await loadOwnedHero(user.id, id)
    if ('error' in found) return found.error

    const ranges = await getPvpLadderRanges()
    const owned = await syncEarnedFrames(prisma, user.id, ranges)
    const wallet = await prisma.user.findUnique({ where: { id: user.id }, select: { gold: true, gems: true } })

    return NextResponse.json({
      equipped: wearableFrame(found.hero.portraitFrame),
      frames: PORTRAIT_FRAMES.map((f) => framePayload(f, owned)),
      wallet: { gold: wallet?.gold ?? 0, gems: wallet?.gems ?? 0 },
    })
  } catch (error) {
    console.error('portrait frames list error:', error)
    return NextResponse.json({ error: 'Failed to load frames' }, { status: 500 })
  }
}

export async function PATCH(req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const { id } = await params
    const body = await req.json().catch(() => null)
    const raw = body?.frame
    if (raw !== null && typeof raw !== 'string') {
      return NextResponse.json({ error: 'frame must be a frame key or null' }, { status: 400 })
    }
    const def = raw === null ? null : portraitFrameByKey(raw)
    if (raw !== null && !def) return NextResponse.json({ error: 'Unknown frame' }, { status: 400 })

    const found = await loadOwnedHero(user.id, id)
    if ('error' in found) return found.error

    // Earned frames may not be recorded yet (earned before frames shipped):
    // sync outside the purchase transaction; it only ever adds rows.
    const ranges = await getPvpLadderRanges()
    await syncEarnedFrames(prisma, user.id, ranges)

    const result = await prisma.$transaction(
      async (tx) => {
        const [userRow] = await tx.$queryRaw<Array<{ gold: number; gems: number }>>`
          SELECT gold, gems FROM users WHERE id = ${user.id} FOR UPDATE`
        if (!userRow) throw new Error('USER_NOT_FOUND')

        let gold = userRow.gold
        let gems = userRow.gems
        let purchased: string | null = null

        if (def) {
          const owned = await tx.cosmetic.findFirst({
            where: { userId: user.id, type: 'frame', refId: def.key },
            select: { id: true },
          })
          if (!owned) {
            if (def.source.kind !== 'shop') throw new Error('NOT_EARNED')
            const { currency, price } = def.source
            if (currency === 'gold' && gold < price) throw new Error('NOT_ENOUGH_GOLD')
            if (currency === 'gems' && gems < price) throw new Error('NOT_ENOUGH_GEMS')
            await tx.user.update({
              where: { id: user.id },
              data: { ...(currency === 'gold' ? { gold: { decrement: price } } : { gems: { decrement: price } }), ...walletNote('frame', id) },
            })
            if (currency === 'gold') gold -= price
            else gems -= price
            await tx.cosmetic.create({ data: { userId: user.id, type: 'frame', refId: def.key } })
            purchased = def.key
          }
        }

        await tx.character.update({ where: { id }, data: { portraitFrame: def?.key ?? null } })
        return { gold, gems, purchased }
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    )

    return NextResponse.json({
      equipped: def?.key ?? null,
      purchased: result.purchased,
      wallet: { gold: result.gold, gems: result.gems },
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_EARNED') return NextResponse.json({ error: 'This frame is not earned yet' }, { status: 400 })
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
      if (error.message === 'NOT_ENOUGH_GEMS') return NextResponse.json({ error: 'Not enough gems' }, { status: 400 })
    }
    console.error('portrait frame change error:', error)
    return NextResponse.json({ error: 'Failed to change frame' }, { status: 500 })
  }
}
