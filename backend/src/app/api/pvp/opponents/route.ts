import { rivalEye, RIVAL_EYE } from '@/lib/game/arena-bots'
import { markActive } from '@/lib/game/mark-active'
import { shownHall } from '@/lib/game/hero-halls'
import { wearableFrame } from '@/lib/game/portrait-frames'
import { NextRequest, NextResponse } from 'next/server'
import type { Prisma } from '@prisma/client'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { arenaOdds } from '@/lib/game/arena-odds'
import { courageRule } from '@/lib/game/courage'
import { shouldFaceBots, generateBotCombatStats, generateBotOpponentCard, botClassFor, isNpcBot, MIN_OPPONENTS, NPC_FIGHT_THRESHOLD } from '@/lib/game/npc-bots'
import { pickBotFighters } from '@/lib/game/bot-roster'
import type { CharacterClassType } from '@/lib/game/combat'
import { excludeOwnCharacters } from '@/lib/game/pvp-opponent'
import { getEloConfig, getMatchmakingConfig } from '@/lib/game/live-config'
import { restingRivals } from '@/lib/game/rated-fights'
import { loadCombatCharacter } from '@/lib/game/combat-loader'

const MAX_OPPONENTS = 5
// LEVEL_RANGE / GEAR_SCORE_TOLERANCE come from live-config `matchmaking.*`
// (admin Game Balance → Matchmaking). Hardcoded until AUDIT-2026-10-13 H7.
const RATING_RANGE = 200 // ±200 ELO for Phase 1 matchmaking
const PHASE_SIZE = 15

export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')

    if (!characterId) {
      return NextResponse.json(
        { error: 'character_id is required' },
        { status: 400 }
      )
    }

    const character = await prisma.character.findUnique({
      where: { id: characterId },
      select: { userId: true, pvpRating: true, level: true, gearScore: true, pvpWins: true, pvpLosses: true, class: true },
    })

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    if (character.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    const [{ LEVEL_RANGE, GEAR_SCORE_TOLERANCE }, { RATED_PER_RIVAL_PER_DAY }] = await Promise.all([
      getMatchmakingConfig(), getEloConfig(),
    ])
    const minLevel = Math.max(1, character.level - LEVEL_RANGE)
    const maxLevel = character.level + LEVEL_RANGE

    // Gear score range: ±80% (minimum floor of 0)
    const playerGearScore = character.gearScore ?? 0
    const minGear = Math.max(0, Math.floor(playerGearScore * (1 - GEAR_SCORE_TOLERANCE)))
    const maxGear = Math.ceil(playerGearScore * (1 + GEAR_SCORE_TOLERANCE)) + 10

    markActive(characterId)

    // Rating range: ±200 ELO
    const playerRating = character.pvpRating ?? 1000
    const minRating = Math.max(0, playerRating - RATING_RANGE)
    const maxRating = playerRating + RATING_RANGE

    const selectFields = {
      id: true,
      userId: true,
      characterName: true,
      class: true,
      origin: true,
      level: true,
      pvpRating: true,
      pvpWins: true,
      pvpLosses: true,
      pvpWinStreak: true,
      maxHp: true,
      armor: true,
      magicResist: true,
      gender: true,
      avatar: true,
      heroHall: true,
      portraitFrame: true,
      gearScore: true,
      str: true,
      agi: true,
      vit: true,
      int: true,
      wis: true,
      luk: true,
      ...RIVAL_EYE,
    } as const

    // The nearest by level, half from below and half from above. The phases used
    // to take the fifteen LOWEST of the band ("level asc"), so a level 10 hero in
    // a band of 1–20 was shown level 3 and never the level 9–11 standing next to
    // him (QA 2026-12-28). Prisma cannot order by distance, hence two reads.
    const nearest = async (where: Prisma.CharacterWhereInput) => {
      const base = { ...where, ...excludeOwnCharacters(characterId, user.id) }
      const [below, above] = await Promise.all([
        prisma.character.findMany({
          where: { ...base, level: { gte: minLevel, lte: character.level } },
          select: selectFields, orderBy: { level: 'desc' }, take: PHASE_SIZE,
        }),
        prisma.character.findMany({
          where: { ...base, level: { gt: character.level, lte: maxLevel } },
          select: selectFields, orderBy: { level: 'asc' }, take: PHASE_SIZE,
        }),
      ])
      return byLevelDistance([...below, ...above]).slice(0, PHASE_SIZE)
    }
    const byLevelDistance = <T extends { level: number }>(list: T[]) =>
      [...list].sort((a, b) => Math.abs(a.level - character.level) - Math.abs(b.level - character.level))

    // Run all 4 matchmaking phases in parallel (was: sequential, each waiting on the previous).
    // Phase 1 (tightest): rating + level + gear. Phase 4 (broadest): any character.
    const [resting, phase1, phase2, phase3, below, above] = await Promise.all([
      restingRivals(prisma, user.id, new Date(), RATED_PER_RIVAL_PER_DAY),
      nearest({ gearScore: { gte: minGear, lte: maxGear }, pvpRating: { gte: minRating, lte: maxRating } }),
      nearest({ gearScore: { gte: minGear, lte: maxGear } }),
      nearest({}),
      // Phase 4: outside the band, for small pools. The nearest again: a read of
      // "any 100" with no order handed over whichever hundred came first.
      prisma.character.findMany({
        where: { ...excludeOwnCharacters(characterId, user.id), level: { lt: minLevel } },
        select: selectFields, orderBy: { level: 'desc' }, take: PHASE_SIZE,
      }),
      prisma.character.findMany({
        where: { ...excludeOwnCharacters(characterId, user.id), level: { gt: maxLevel } },
        select: selectFields, orderBy: { level: 'asc' }, take: PHASE_SIZE,
      }),
    ])
    const phase4ByProximity = byLevelDistance([...below, ...above])

    // Merge phases in priority order, deduplicating by id
    const seen = new Set<string>()
    const candidates: typeof phase1 = []
    for (const batch of [phase1, phase2, phase3, phase4ByProximity]) {
      for (const c of batch) {
        if (!seen.has(c.id)) {
          seen.add(c.id)
          candidates.push(c)
        }
        if (candidates.length >= MAX_OPPONENTS * 3) break // enough to sort from
      }
      if (candidates.length >= MAX_OPPONENTS * 3) break
    }

    // Sort by level proximity first, then rating, then gear score.
    // Level is the primary match signal — a Lv7 opponent is a better fight for a
    // Lv18 than a Lv5 with a slightly closer rating. Within the same level (e.g.
    // Phase 1 tight band), rating and gear break the tie.
    // Before all that: among rivals of his own level range those who can still
    // move the rating today (lib/game/rated-fights.ts) stand before those who can't.
    const queue = (opp: { userId: string; levelDiff: number }) =>
      opp.levelDiff > LEVEL_RANGE ? 2 : resting.has(opp.userId) ? 1 : 0
    const sorted = candidates
      .map((opp) => ({
        ...opp,
        // The room his card stands in (by level, or the one he wears).
        heroHall: shownHall(opp.heroHall, opp.level),
        portraitFrame: wearableFrame(opp.portraitFrame),
        ratingDiff: Math.abs((opp.pvpRating ?? 1000) - playerRating),
        levelDiff: Math.abs(opp.level - character.level),
        gearDiff: Math.abs((opp.gearScore ?? 0) - playerGearScore),
      }))
      .sort((a, b) => queue(a) - queue(b) || a.levelDiff - b.levelDiff || a.ratingDiff - b.ratingDiff || a.gearDiff - b.gearDiff)
      .slice(0, MAX_OPPONENTS)
      // Whose account it is and when he was here stay on the server: undefined is not sent.
      .map((opp) => ({ ...opp, userId: undefined, user: undefined, lastActiveAt: undefined, lastPlayed: undefined, ...rivalEye(opp) }))

    // --- NPC Bot injection ---
    // Two independent reasons we mix in bots:
    //   1) New-player onboarding: players with < NPC_FIGHT_THRESHOLD fights see bots so the
    //      first 5–10 matches are predictable wins (smooth onboarding curve).
    //   2) Sparse-pool fallback: real candidate count < MIN_OPPONENTS (e.g. immediately after
    //      a DB reset, off-peak hours, or a brand-new region) — backfill so the player always
    //      sees a full list, never an empty Arena.
    // Bots are placed at the TOP of the list so the player picks them first.
    const totalFights = character.pvpWins + character.pvpLosses
    let opponents = sorted as Record<string, unknown>[]
    const me = await loadCombatCharacter(characterId).catch(() => null)

    const newPlayerBots = shouldFaceBots(character.pvpWins, character.pvpLosses)
      ? Math.min(NPC_FIGHT_THRESHOLD - totalFights, MAX_OPPONENTS)
      : 0
    const sparsePoolBots = sorted.length < MIN_OPPONENTS
      ? MAX_OPPONENTS - sorted.length
      : 0
    const botsNeeded = Math.max(newPlayerBots, sparsePoolBots)

    if (botsNeeded > 0) {
      // The fight builds the bot from the player's combat stats
      // (match/start → generateBotCombatStats); the card must show the same
      // bot, or the preview HP and win chance lie. Falls back to the plain
      // card if the stats can't be loaded.
      const playerStats = me
      // A fresh draw from the 80-fighter roster on every call: one face per
      // card, different origins while there are any left (bot-roster.ts).
      const playerClass = character.class as CharacterClassType
      const fighters = pickBotFighters(
        Array.from({ length: botsNeeded }, (_, i) => botClassFor(playerClass, totalFights + i)),
      )
      const bots: Record<string, unknown>[] = fighters.map((fighter, i) =>
        generateBotOpponentCard(
          character.level,
          playerClass,
          totalFights + i,
          playerStats ? { playerStats, totalFights } : undefined,
          fighter,
        ),
      )
      // Bots first, then real opponents to fill remaining slots
      opponents = [...bots, ...sorted.slice(0, MAX_OPPONENTS - botsNeeded)]
    }

    // The chance on the card, from the numbers the fight is fought with.
    if (me) {
      const brave = await courageRule(user.id)
      opponents = await Promise.all(opponents.map(async (rival) => {
        const id = rival.id as string
        const him = isNpcBot(id) ? generateBotCombatStats(id, me, totalFights) : await loadCombatCharacter(id).catch(() => null)
        return him ? { ...rival, odds: await arenaOdds(me, him, isNpcBot(id) ? null : brave) } : rival
      }))
    }

    return NextResponse.json({
      opponents,
      playerRating: character.pvpRating,
      playerLevel: character.level,
      playerGearScore,
      searchRange: { minLevel, maxLevel, minGear, maxGear },
    })
  } catch (error) {
    console.error('pvp opponents error:', error)
    return NextResponse.json(
      { error: 'Failed to fetch opponents' },
      { status: 500 }
    )
  }
}
