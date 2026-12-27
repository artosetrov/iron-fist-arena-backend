import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { recalculateDerivedStats } from '@/lib/game/equipment-stats'
import { invalidateSkillCache, invalidatePassiveCache } from '@/lib/game/combat-loader'
import { rateLimit } from '@/lib/rate-limit'
import { CharacterOrigin } from '@prisma/client'
import { baseStatsFor, STAT_KEYS } from '@/lib/game/creation-stats'
import { withFreshDailyPvp } from '@/lib/game/daily-counter'
import { lockCharacterRow, lockUserRow } from '@/lib/row-locks'
import { walletNote } from '@/lib/wallet-ledger'



const RESPEC_GEM_COST = 50

// POST — Respec (reset) all base stats to initial values, refund stat points. Costs gems.
export async function POST(
  req: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`respec-stats:${user.id}`, 5, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const { id } = await params

    await prisma.$transaction(async (tx) => {
      // Hero first, then the wallet: a double tap used to pass both checks and
      // charge the gems twice (or below zero) for one reset.
      await lockCharacterRow(tx, id)
      const character = await tx.character.findUnique({
        where: { id },
        select: {
          userId: true, level: true, origin: true, class: true,
          str: true, agi: true, vit: true, end: true,
          int: true, wis: true, luk: true, cha: true,
          statPointsAvailable: true,
        },
      })
      if (!character) throw new Error('NOT_FOUND')
      if (character.userId !== user.id) throw new Error('FORBIDDEN')

      // Check gems on user
      const dbUser = await lockUserRow(tx, user.id)
      if (!dbUser || dbUser.gems < RESPEC_GEM_COST) {
        throw new Error('NOT_ENOUGH_GEMS')
      }

      // Calculate base stats (initial values for this origin)
      const baseStats: Record<string, number> = baseStatsFor(character.class, character.origin)

      // Calculate total allocated points (current stats minus base stats)
      let totalAllocated = 0
      for (const key of STAT_KEYS) {
        const current = (character as unknown as Record<string, number>)[key]
        // Clamp per stat: a character created before class bonuses existed
        // can sit below the new baseline until the backfill migration runs.
        totalAllocated += Math.max(0, current - baseStats[key])
      }

      if (totalAllocated <= 0) {
        throw new Error('NO_STATS_TO_RESET')
      }

      // Reset stats to base values, refund all allocated points
      await tx.character.update({
        where: { id },
        data: {
          str: baseStats.str,
          agi: baseStats.agi,
          vit: baseStats.vit,
          end: baseStats.end,
          int: baseStats.int,
          wis: baseStats.wis,
          luk: baseStats.luk,
          cha: baseStats.cha,
          statPointsAvailable: character.statPointsAvailable + totalAllocated,
        },
      })

      // Deduct gems
      await tx.user.update({
        where: { id: user.id },
        data: { gems: { decrement: RESPEC_GEM_COST }, ...walletNote('stat_respec', id) },
      })

      await recalculateDerivedStats(id, tx)
    })

    // Invalidate combat caches
    await invalidateSkillCache(id)
    await invalidatePassiveCache(id)

    const [updated, wallet] = await Promise.all([
      prisma.character.findUnique({ where: { id } }),
      prisma.user.findUnique({ where: { id: user.id }, select: { gold: true, gems: true } }),
    ])
    return NextResponse.json({ character: { ...(updated && withFreshDailyPvp(updated)), gold: wallet?.gold ?? 0, gems: wallet?.gems ?? 0 } })
  } catch (error) {
    if (error instanceof Error) {
      const map: Record<string, { msg: string; status: number }> = {
        NOT_FOUND: { msg: 'Character not found', status: 404 },
        FORBIDDEN: { msg: 'Forbidden', status: 403 },
        NOT_ENOUGH_GEMS: { msg: 'Not enough gems (need 50)', status: 400 },
        NO_STATS_TO_RESET: { msg: 'No stat points to reset', status: 400 },
      }
      const mapped = map[error.message]
      if (mapped) return NextResponse.json({ error: mapped.msg }, { status: mapped.status })
    }
    console.error('respec-stats error:', error)
    return NextResponse.json({ error: 'Failed to respec stats' }, { status: 500 })
  }
}
