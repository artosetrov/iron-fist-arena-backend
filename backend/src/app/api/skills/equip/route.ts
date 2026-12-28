import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getSkillsConfig } from '@/lib/game/live-config'
import { cacheDelete } from '@/lib/cache'
import { rateLimit } from '@/lib/rate-limit'

// POST — Equip or unequip a skill to a slot
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`skills-equip:${user.id}`, 20, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const SKILLS = await getSkillsConfig()
    const { character_id, skill_id, slot_index, equip } = await req.json()

    if (!character_id || !skill_id || equip === undefined) {
      return NextResponse.json({ error: 'character_id, skill_id, and equip are required' }, { status: 400 })
    }

    const result = await prisma.$transaction(async (tx) => {
      // One change of the slots at a time: an empty one has no row to wait on.
      await tx.$queryRawUnsafe(`SELECT id FROM characters WHERE id = $1 FOR UPDATE`, character_id)
      const character = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true },
      })
      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      const charSkill = await tx.characterSkill.findUnique({
        where: { characterId_skillId: { characterId: character_id, skillId: skill_id } },
      })
      if (!charSkill) throw new Error('NOT_LEARNED')

      if (equip) {
        // Validate slot index
        if (slot_index === undefined || slot_index < 0 || slot_index >= SKILLS.MAX_EQUIPPED_SLOTS) {
          throw new Error('INVALID_SLOT')
        }

        // Check if slot is occupied by another skill
        const occupying = await tx.characterSkill.findFirst({
          where: { characterId: character_id, isEquipped: true, slotIndex: slot_index },
        })
        if (occupying && occupying.skillId !== skill_id) {
          // Unequip the occupying skill first
          await tx.characterSkill.update({
            where: { id: occupying.id },
            data: { isEquipped: false, slotIndex: null },
          })
        }

        // Equip
        await tx.characterSkill.update({
          where: { id: charSkill.id },
          data: { isEquipped: true, slotIndex: slot_index },
        })
      } else {
        // Unequip
        await tx.characterSkill.update({
          where: { id: charSkill.id },
          data: { isEquipped: false, slotIndex: null },
        })
      }

      // Return all character skills
      return tx.characterSkill.findMany({
        where: { characterId: character_id },
        include: { skill: true },
        orderBy: [{ isEquipped: 'desc' }, { slotIndex: 'asc' }],
      })
    })

    // Invalidate cache
    await cacheDelete(`skills:char:${character_id}`)

    return NextResponse.json({
      skills: result.map((cs) => ({
        id: cs.id,
        skill_id: cs.skillId,
        name: cs.skill.name,
        rank: cs.rank,
        is_equipped: cs.isEquipped,
        slot_index: cs.slotIndex,
      })),
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'NOT_LEARNED') return NextResponse.json({ error: 'Skill not learned yet' }, { status: 400 })
      if (error.message === 'INVALID_SLOT') {
        try {
          const CONFIG = await getSkillsConfig()
          return NextResponse.json({ error: `Invalid slot index (0-${CONFIG.MAX_EQUIPPED_SLOTS - 1})` }, { status: 400 })
        } catch {
          return NextResponse.json({ error: 'Invalid slot index' }, { status: 400 })
        }
      }
    }
    console.error('equip skill error:', error)
    return NextResponse.json({ error: 'Failed to equip skill' }, { status: 500 })
  }
}
