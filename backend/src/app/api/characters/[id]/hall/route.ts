import { NextRequest, NextResponse } from 'next/server'
import { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { HERO_HALLS, heroHallByKey, shownHall, syncEarnedHalls, type HeroHallDef } from '@/lib/game/hero-halls'
import { walletNote } from '@/lib/wallet-ledger'

/**
 * Hero halls for one hero (lib/game/hero-halls.ts).
 *
 * GET   → the catalog: what the account owns, what this hero's level has
 *         opened, what he wears and what his card shows.
 * PATCH { hall: key | null } → wear a hall (null = by level). A shop hall the
 *         account doesn't own yet is bought in the same call, under the user
 *         row lock; a level hall needs the level; a real-money, dungeon or feat
 *         hall must already be the account's.
 */

function hallPayload(def: HeroHallDef, owned: Set<string>, level: number) {
  const s = def.source
  return {
    key: def.key,
    name: def.name,
    owned: s.kind === 'level' ? level >= s.level : owned.has(def.key),
    source: {
      kind: s.kind,
      level: s.kind === 'level' ? s.level : null,
      currency: s.kind === 'shop' ? s.currency : null,
      price: s.kind === 'shop' ? s.price : null,
      productId: s.kind === 'iap' ? s.productId : null,
      how: s.kind === 'dungeon' ? `Clear ${s.dungeonName}` : s.kind === 'feat' ? s.how : null,
    },
  }
}

async function loadOwnedHero(userId: string, id: string) {
  const hero = await prisma.character.findUnique({
    where: { id },
    select: { id: true, userId: true, level: true, heroHall: true },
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
    const [owned, wallet] = await Promise.all([
      // Catches up on halls earned on a path without a hook.
      syncEarnedHalls(prisma, user.id),
      prisma.user.findUnique({ where: { id: user.id }, select: { gold: true, gems: true } }),
    ])
    const { level, heroHall } = found.hero
    return NextResponse.json({
      equipped: heroHall && heroHallByKey(heroHall) ? heroHall : null,
      shown: shownHall(heroHall, level),
      halls: HERO_HALLS.map((h) => hallPayload(h, owned, level)),
      wallet: { gold: wallet?.gold ?? 0, gems: wallet?.gems ?? 0 },
    })
  } catch (error) {
    console.error('hero halls list error:', error)
    return NextResponse.json({ error: 'Failed to load halls' }, { status: 500 })
  }
}

export async function PATCH(req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  try {
    const { id } = await params
    const body = await req.json().catch(() => null)
    const raw = body?.hall
    if (raw !== null && typeof raw !== 'string') {
      return NextResponse.json({ error: 'hall must be a hall key or null' }, { status: 400 })
    }
    const def = raw === null ? null : heroHallByKey(raw)
    if (raw !== null && !def) return NextResponse.json({ error: 'Unknown hall' }, { status: 400 })

    const found = await loadOwnedHero(user.id, id)
    if ('error' in found) return found.error
    if (def?.source.kind === 'level' && found.hero.level < def.source.level) {
      return NextResponse.json({ error: `Reach level ${def.source.level} to open this hall` }, { status: 400 })
    }

    const result = await prisma.$transaction(
      async (tx) => {
        const [userRow] = await tx.$queryRaw<Array<{ gold: number; gems: number }>>`
          SELECT gold, gems FROM users WHERE id = ${user.id} FOR UPDATE`
        if (!userRow) throw new Error('USER_NOT_FOUND')
        let gold = userRow.gold
        let gems = userRow.gems
        let purchased: string | null = null

        if (def && def.source.kind !== 'level') {
          const owned = await tx.cosmetic.findFirst({
            where: { userId: user.id, type: 'hall', refId: def.key },
            select: { id: true },
          })
          if (!owned && def.source.kind !== 'shop') throw new Error('HALL_NOT_OWNED')
          if (!owned && def.source.kind === 'shop') {
            const { currency, price } = def.source
            if (currency === 'gold' && gold < price) throw new Error('NOT_ENOUGH_GOLD')
            if (currency === 'gems' && gems < price) throw new Error('NOT_ENOUGH_GEMS')
            await tx.user.update({
              where: { id: user.id },
              data: { ...(currency === 'gold' ? { gold: { decrement: price } } : { gems: { decrement: price } }), ...walletNote('hall', id) },
            })
            if (currency === 'gold') gold -= price
            else gems -= price
            await tx.cosmetic.create({ data: { userId: user.id, type: 'hall', refId: def.key } })
            purchased = def.key
          }
        }

        await tx.character.update({ where: { id }, data: { heroHall: def?.key ?? null } })
        return { gold, gems, purchased }
      },
      { isolationLevel: Prisma.TransactionIsolationLevel.Serializable },
    )

    return NextResponse.json({
      equipped: def?.key ?? null,
      shown: shownHall(def?.key ?? null, found.hero.level),
      purchased: result.purchased,
      wallet: { gold: result.gold, gems: result.gems },
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
      if (error.message === 'HALL_NOT_OWNED') return NextResponse.json({ error: 'This hall is not yours yet' }, { status: 403 })
      if (error.message === 'NOT_ENOUGH_GEMS') return NextResponse.json({ error: 'Not enough gems' }, { status: 400 })
    }
    console.error('hero hall change error:', error)
    return NextResponse.json({ error: 'Failed to change hall' }, { status: 500 })
  }
}
