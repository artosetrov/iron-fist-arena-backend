import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { cacheGet, cacheSet } from '@/lib/cache'
import { getMaxRank } from '@/lib/game/passives'
import { getPassivesConfig } from '@/lib/game/live-config'

const CACHE_TTL = 5 * 60 * 1000 // 5 minutes

// GET — Get a character's unlocked passive nodes
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    const character = await prisma.character.findUnique({
      where: { id: characterId },
      select: { userId: true, passivePointsAvailable: true, lastFreeRespecAt: true },
    })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    // Free weekly respec (same rule as /passives/respec), so the Talents tab can
    // say "free" before the player taps. Not cached: it changes with time.
    const PASSIVES = await getPassivesConfig()
    const windowMs = PASSIVES.FREE_RESPEC_WINDOW_DAYS * 24 * 60 * 60 * 1000
    const lastFree = character.lastFreeRespecAt
    const freeRespecAvailable = lastFree == null || Date.now() - lastFree.getTime() >= windowMs
    const respec = {
      free_respec_available: freeRespecAvailable,
      next_free_respec_at: freeRespecAvailable || !lastFree ? null : new Date(lastFree.getTime() + windowMs).toISOString(),
      respec_gem_cost: PASSIVES.RESPEC_GEM_COST,
    }

    // v2 — added isActivatable + active_* fields
    const cacheKey = `passives:char:v2:${characterId}`
    const cached = await cacheGet<unknown[]>(cacheKey)
    if (cached) {
      return NextResponse.json({
        passive_points_available: character.passivePointsAvailable,
        unlocked_nodes: cached,
        ...respec,
      })
    }

    const passives = await prisma.characterPassive.findMany({
      where: { characterId },
      include: {
        node: {
          select: {
            id: true, nodeKey: true, name: true, description: true,
            bonusType: true, bonusStat: true, bonusValue: true,
            tier: true, cost: true, icon: true,
            isActivatable: true, activeActionType: true,
            activeCooldown: true, activeMagnitude: true,
          },
        },
      },
    })

    // Talents v2: include current_rank + max_rank so the client can render
    // ring progress and rank-up CTAs without recomputing locally.
    const unlocked_nodes = passives.map((p) => ({
      id: p.id,
      node_id: p.nodeId,
      node_key: p.node.nodeKey,
      name: p.node.name,
      description: p.node.description,
      bonus_type: p.node.bonusType,
      bonus_stat: p.node.bonusStat,
      bonus_value: p.node.bonusValue,
      tier: p.node.tier,
      cost: p.node.cost,
      icon: p.node.icon,
      is_activatable: p.node.isActivatable,
      active_action_type: p.node.activeActionType,
      active_cooldown: p.node.activeCooldown,
      active_magnitude: p.node.activeMagnitude,
      current_rank: p.currentRank,
      max_rank: getMaxRank(p.node.cost),
      unlocked_at: p.unlockedAt,
    }))

    await cacheSet(cacheKey, unlocked_nodes, CACHE_TTL)

    return NextResponse.json({
      passive_points_available: character.passivePointsAvailable,
      unlocked_nodes,
      ...respec,
    })
  } catch (error) {
    console.error('passives character error:', error)
    return NextResponse.json({ error: 'Failed to fetch character passives' }, { status: 500 })
  }
}
