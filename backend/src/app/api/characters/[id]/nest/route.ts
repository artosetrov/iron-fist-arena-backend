import { NextRequest, NextResponse } from 'next/server'
import { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { DICE_NESTS, NEST_CHANCE, NEST_PITY, diceNestByKey, ownedNests, wornNest, type DiceNestDef } from '@/lib/game/dice-nests'
import { walletNote } from '@/lib/wallet-ledger'

/**
 * Dice nests for one hero (lib/game/dice-nests.ts).
 *
 * GET   → what is sold, what bosses drop, and the halls' nests that are his.
 * PATCH { nest: key | null } → lay one down (null = his hall's). A shop nest the
 *         account doesn't own yet is bought in the same call, under the user row
 *         lock; any other must already be his.
 */

function nestPayload(def: DiceNestDef, owned: Set<string>) {
  const s = def.source
  return {
    key: def.key,
    name: def.name,
    rarity: def.rarity,
    lore: def.lore,
    owned: owned.has(def.key),
    source: {
      kind: s.kind,
      currency: s.kind === 'shop' ? s.currency : null,
      price: s.kind === 'shop' ? s.price : null,
      boss: s.kind === 'boss' ? s.boss : null,
      dungeonId: s.kind === 'boss' ? s.dungeonSlug : null,
      dungeonName: s.kind === 'boss' ? s.dungeonName : null,
      hallName: s.kind === 'hall' ? s.hallName : null,
    },
  }
}

async function loadOwnedHero(userId: string, id: string) {
  const hero = await prisma.character.findUnique({
    where: { id },
    select: { id: true, userId: true, level: true, diceNest: true },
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
      ownedNests(prisma, user.id, found.hero.level),
      prisma.user.findUnique({ where: { id: user.id }, select: { gold: true, gems: true } }),
    ])
    return NextResponse.json({
      equipped: wornNest(found.hero.diceNest),
      // A hall's own nest is listed once the hall is his: there is nothing to do about it before.
      nests: DICE_NESTS.filter((n) => n.source.kind !== 'hall' || owned.has(n.key)).map((n) => nestPayload(n, owned)),
      drop: { chance: NEST_CHANCE, pity: NEST_PITY },
      wallet: { gold: wallet?.gold ?? 0, gems: wallet?.gems ?? 0 },
    })
  } catch (error) {
    console.error('dice nests list error:', error)
    return NextResponse.json({ error: 'Failed to load nests' }, { status: 500 })
  }
}

export async function PATCH(req: NextRequest, { params }: { params: Promise<{ id: string }> }) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  try {
    const { id } = await params
    const body = await req.json().catch(() => null)
    const raw = body?.nest
    if (raw !== null && typeof raw !== 'string') {
      return NextResponse.json({ error: 'nest must be a nest key or null' }, { status: 400 })
    }
    const def = raw === null ? null : diceNestByKey(raw)
    if (raw !== null && !def) return NextResponse.json({ error: 'Unknown nest' }, { status: 400 })

    const found = await loadOwnedHero(user.id, id)
    if ('error' in found) return found.error

    const result = await prisma.$transaction(
      async (tx) => {
        const [userRow] = await tx.$queryRaw<Array<{ gold: number; gems: number }>>`
          SELECT gold, gems FROM users WHERE id = ${user.id} FOR UPDATE`
        if (!userRow) throw new Error('USER_NOT_FOUND')
        let { gold, gems } = userRow
        let purchased: string | null = null

        if (def && !(await ownedNests(tx, user.id, found.hero.level)).has(def.key)) {
          if (def.source.kind !== 'shop') throw new Error('NEST_NOT_OWNED')
          const { currency, price } = def.source
          if (currency === 'gold' && gold < price) throw new Error('NOT_ENOUGH_GOLD')
          if (currency === 'gems' && gems < price) throw new Error('NOT_ENOUGH_GEMS')
          await tx.user.update({
            where: { id: user.id },
            data: { ...(currency === 'gold' ? { gold: { decrement: price } } : { gems: { decrement: price } }), ...walletNote('nest', id) },
          })
          if (currency === 'gold') gold -= price
          else gems -= price
          await tx.cosmetic.create({ data: { userId: user.id, type: 'nest', refId: def.key } })
          purchased = def.key
        }

        await tx.character.update({ where: { id }, data: { diceNest: def?.key ?? null } })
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
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
      if (error.message === 'NOT_ENOUGH_GEMS') return NextResponse.json({ error: 'Not enough gems' }, { status: 400 })
      if (error.message === 'NEST_NOT_OWNED') return NextResponse.json({ error: 'This nest is not yours yet' }, { status: 403 })
    }
    console.error('dice nest change error:', error)
    return NextResponse.json({ error: 'Failed to change the nest' }, { status: 500 })
  }
}
