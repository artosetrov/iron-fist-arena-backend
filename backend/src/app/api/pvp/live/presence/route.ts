import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { afterResponse } from '@/lib/after-response'
import type { DiceState } from '@/lib/game/dice'
import {
  challengeRings, isOnline, JOIN_MS, PRESENCE_EVERY_MS, PRESENCE_SHUT_EVERY_MS, PRESENCE_WRITE_MS, RING_MS, tableWaits,
} from '@/lib/game/live-duel'
import { liveDuelsOpen } from '@/lib/game/live-flag'
import { FRIENDLY_MATCH_TYPE } from '@/lib/game/friendly-duel'

const RIVAL = {
  id: true, characterName: true, class: true, origin: true, level: true, avatar: true, pvpRating: true,
} as const

type Rival = { id: string; characterName: string; class: string; origin: string; level: number; avatar: string | null; pvpRating: number }

const card = (hero: Rival) => ({
  id: hero.id,
  character_name: hero.characterName,
  class: hero.class,
  origin: hero.origin,
  level: hero.level,
  avatar: hero.avatar,
  pvp_rating: hero.pvpRating,
})

/**
 * POST /api/pvp/live/presence — "I am in the city" (lib/game/live-duel.ts).
 *
 * The app calls it every few seconds while the hero is free to be called to a
 * table (not in a fight). It marks him online and tells him who calls him now.
 *
 * Body: { character_id, watch_challenge? }
 * Returns: { calls: [...], watch, every_ms }
 *   calls — what rings for him, the most urgent first:
 *     type "table": a duel is open and keeps his chair (join with /pvp/live/join);
 *     type "challenge": a challenge sent a moment ago by somebody still waiting
 *       (accept it by opening its duel: /pvp/match/start { challenge_id, live }).
 *   watch — a challenge he sent and waits on: its status, the duel once it is
 *     open, and whether the one he called is still in the game.
 *   every_ms — when to call again.
 *
 * While live duels are shut for the caller (live-flag.ts) nothing rings and
 * nothing is read or written: `{ calls: [], watch: null }` and a long `every_ms`.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`live-presence:${user.id}`, 90, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => null)
    const characterId = body?.character_id
    const watchId = typeof body?.watch_challenge === 'string' && body.watch_challenge.length > 0 ? body.watch_challenge : null
    if (typeof characterId !== 'string') {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    // Shut for him: nobody can call him and he can call nobody. The app is told
    // to ask rarely, only to learn when that changes.
    if (!(await liveDuelsOpen(user.id))) {
      return NextResponse.json({ calls: [], watch: null, every_ms: PRESENCE_SHUT_EVERY_MS })
    }

    const hero = await prisma.character.findUnique({
      where: { id: characterId },
      select: { id: true, userId: true, lastActiveAt: true },
    })
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (hero.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    const at = new Date()
    const now = at.getTime()
    // The answer does not carry it, and a mark a few seconds old is fresh enough.
    if (!hero.lastActiveAt || now - hero.lastActiveAt.getTime() > PRESENCE_WRITE_MS) {
      afterResponse('live presence', () => prisma.character.update({
        where: { id: hero.id },
        data: { lastActiveAt: at },
        select: { id: true },
      }))
    }

    const [tables, challenges, watched] = await Promise.all([
      prisma.pvpMatch.findMany({
        where: {
          player2Id: hero.id,
          status: 'in_progress',
          matchType: { in: ['challenge', FRIENDLY_MATCH_TYPE] },
          playedAt: { gte: new Date(now - JOIN_MS - 5_000) },
        },
        select: { id: true, matchType: true, interactiveActives: true, player1: { select: RIVAL } },
        orderBy: { playedAt: 'desc' },
        take: 3,
      }),
      prisma.challenge.findMany({
        where: {
          defenderId: hero.id,
          status: 'pending',
          createdAt: { gte: new Date(now - RING_MS) },
          expiresAt: { gt: at },
        },
        select: {
          id: true, status: true, createdAt: true, expiresAt: true,
          challenger: { select: { ...RIVAL, lastActiveAt: true, userId: true } },
        },
        orderBy: { createdAt: 'desc' },
        take: 3,
      }),
      watchId
        ? prisma.challenge.findUnique({
            where: { id: watchId },
            select: { challengerId: true, status: true, matchId: true, defender: { select: { lastActiveAt: true } } },
          })
        : Promise.resolve(null),
    ])

    const calls: Array<Record<string, unknown>> = []
    for (const table of tables) {
      const state = (table.interactiveActives as unknown as { dice?: DiceState } | null)?.dice
      if (!state?.live || !tableWaits(state, now)) continue
      calls.push({
        id: table.id,
        type: 'table',
        kind: table.matchType === FRIENDLY_MATCH_TYPE ? 'friendly' : 'challenge',
        match_id: table.id,
        challenge_id: null,
        from: card(table.player1),
        ms_left: Math.max(0, state.live.joinBy - now),
      })
    }
    for (const challenge of challenges) {
      if (!challengeRings(challenge, challenge.challenger.lastActiveAt, now)) continue
      // A live duel takes two: a sender it is shut for gets his answer by letter.
      if (!(await liveDuelsOpen(challenge.challenger.userId))) continue
      calls.push({
        id: challenge.id,
        type: 'challenge',
        kind: 'challenge',
        match_id: null,
        challenge_id: challenge.id,
        from: card(challenge.challenger),
        ms_left: Math.max(0, RING_MS - (now - challenge.createdAt.getTime())),
      })
    }

    const watch = watched && watched.challengerId === hero.id
      ? { status: watched.status, match_id: watched.matchId, rival_online: isOnline(watched.defender.lastActiveAt, now) }
      : null

    return NextResponse.json({ calls, watch, every_ms: PRESENCE_EVERY_MS })
  } catch (error) {
    console.error('pvp live/presence error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
