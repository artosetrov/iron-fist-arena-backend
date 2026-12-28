import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { refuseWalledGuest } from '@/lib/game/guest-bind'
import { prisma } from '@/lib/prisma'
import { afterResponse } from '@/lib/after-response'
import {
  buildSlotsArray,
  MINE_DURATION_HOURS,
  MINE_REWARD_MIN,
  MINE_REWARD_MAX,
  GEM_DROP_CHANCE,
  GEM_DROP_MIN,
  GEM_DROP_MAX,
} from '@/lib/game/gold-mine'
import { updateTutorialQuestProgress } from '@/lib/game/tutorial'
import { Prisma } from '@prisma/client'

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const walled = await refuseWalledGuest(user.id)
    if (walled) return walled

    const body = await req.json()
    const { character_id, slot_index } = body

    if (!character_id || slot_index == null) {
      return NextResponse.json(
        { error: 'character_id and slot_index are required' },
        { status: 400 }
      )
    }

    const character = await prisma.character.findUnique({
      where: { id: character_id },
    })

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    if (character.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    if (slot_index < 0 || slot_index >= character.goldMineSlots) {
      return NextResponse.json(
        { error: `Invalid slot index. You have ${character.goldMineSlots} slot(s) available (0-${character.goldMineSlots - 1})` },
        { status: 400 }
      )
    }

    const now = new Date()
    const endsAt = new Date(now.getTime() + MINE_DURATION_HOURS * 60 * 60 * 1000)
    const reward = Math.floor(
      Math.random() * (MINE_REWARD_MAX - MINE_REWARD_MIN + 1) + MINE_REWARD_MIN
    )

    // Roll for bonus gem drop (10% chance → 1-3 gems)
    const gemReward = Math.random() < GEM_DROP_CHANCE
      ? Math.floor(Math.random() * (GEM_DROP_MAX - GEM_DROP_MIN + 1) + GEM_DROP_MIN)
      : 0

    // One active session per slot. The check and the insert have to be atomic:
    // the old read-then-write let two concurrent taps both see an empty slot
    // and both create a session, which /collect-all then paid out twice.
    // The row lock serialises taps from the same character; the partial unique
    // index (migrations/20260912_gold_mine_active_slot_unique) is the backstop
    // that makes a duplicate impossible even across instances.
    try {
      await prisma.$transaction(async (tx) => {
        await tx.$queryRawUnsafe(
          `SELECT id FROM characters WHERE id = $1 FOR UPDATE`,
          character_id
        )

        const existingSession = await tx.goldMineSession.findFirst({
          where: {
            characterId: character_id,
            slotIndex: slot_index,
            collected: false,
          },
          select: { id: true },
        })

        if (existingSession) throw new Error('SLOT_BUSY')

        await tx.goldMineSession.create({
          data: {
            characterId: character_id,
            slotIndex: slot_index,
            startedAt: now,
            endsAt,
            reward,
            gemReward,
          },
        })
      })
    } catch (error) {
      const isSlotBusy = error instanceof Error && error.message === 'SLOT_BUSY'
      const isUniqueViolation =
        error instanceof Prisma.PrismaClientKnownRequestError && error.code === 'P2002'

      if (isSlotBusy || isUniqueViolation) {
        return NextResponse.json(
          { error: 'Slot already has an active mining session' },
          { status: 400 }
        )
      }
      throw error
    }

    const slots = await buildSlotsArray(prisma, character_id, character.goldMineSlots)

    // Tutorial quest progress (non-critical, fire-and-forget)
    afterResponse('tutorial quest', () => updateTutorialQuestProgress(prisma, character_id, 'start_mining'))

    return NextResponse.json({ slots })
  } catch (error) {
    console.error('gold-mine start error:', error)
    return NextResponse.json(
      { error: 'Failed to start gold mine session' },
      { status: 500 }
    )
  }
}
