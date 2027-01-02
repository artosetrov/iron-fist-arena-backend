import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getInventoryConfig } from '@/lib/game/live-config'
import { rateLimit } from '@/lib/rate-limit'
import { walletNote } from '@/lib/wallet-ledger'

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`inventory-expand:${user.id}`, 5, 10_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const INVENTORY = await getInventoryConfig()
    const body = await req.json()
    const { character_id } = body

    if (!character_id) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    const maxSlots = INVENTORY.BASE_SLOTS + INVENTORY.MAX_EXPANSIONS * INVENTORY.EXPAND_AMOUNT

    const result = await prisma.$transaction(async (tx) => {
      // Lock user row for update (gold balance)
      const [userRow] = await tx.$queryRawUnsafe<Array<{ id: string; gold: number }>>(
        `SELECT id, gold FROM users WHERE id = $1 FOR UPDATE`,
        user.id
      )

      if (!userRow) throw new Error('USER_NOT_FOUND')
      if (userRow.gold < INVENTORY.EXPAND_COST_GOLD) throw new Error('NOT_ENOUGH_GOLD')

      // Verify character ownership and inventory slots
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true, inventorySlots: true, bagGrid: true },
      })

      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')
      // A hero on the grid buys rows (/api/inventory/bag/row), not slots.
      if (character.bagGrid) throw new Error('ON_GRID')
      if (character.inventorySlots >= maxSlots) throw new Error('MAX_SLOTS')

      const updatedUser = await tx.user.update({
        where: { id: user.id },
        data: { gold: { decrement: INVENTORY.EXPAND_COST_GOLD }, ...walletNote('inventory_slots', character_id) },
      })

      const updatedCharacter = await tx.character.update({
        where: { id: character_id },
        data: { inventorySlots: { increment: INVENTORY.EXPAND_AMOUNT } },
      })

      return { updatedUser, updatedCharacter }
    })

    return NextResponse.json({
      inventorySlots: result.updatedCharacter.inventorySlots,
      gold: result.updatedUser.gold,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'NOT_ENOUGH_GOLD') return NextResponse.json({ error: 'Not enough gold' }, { status: 400 })
      if (error.message === 'MAX_SLOTS') return NextResponse.json({ error: 'Maximum inventory slots reached' }, { status: 400 })
      if (error.message === 'ON_GRID') return NextResponse.json({ error: 'The bag grows by rows now' }, { status: 409 })
    }
    console.error('inventory expand error:', error)
    return NextResponse.json({ error: 'Failed to expand inventory' }, { status: 500 })
  }
}
