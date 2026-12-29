import { isBotAccount, OWNER_KIND } from '@/lib/game/arena-bots'
import { shownHall } from '@/lib/game/hero-halls'
import { wearableFrame } from '@/lib/game/portrait-frames'
import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { shouldFaceBots, generateBotOpponentCard, botClassFor, MIN_OPPONENTS, NPC_FIGHT_THRESHOLD } from '@/lib/game/npc-bots'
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
      ...OWNER_KIND,
    } as const

    // Run all 4 matchmaking phases in parallel (was: sequential, each waiting on the previous).
    // Phase 1 (tightest): rating + level + gear. Phase 4 (broadest): any character.
    const [resting, phase1, phase2, phase3, phase4] = await Promise.all([
      restingRivals(prisma, user.id, new Date(), RATED_PER_RIVAL_PER_DAY),
      // Phase 1: Rating + Level + Gear score (tightest match)
      prisma.character.findMany({
        where: {
          ...excludeOwnCharacters(characterId, user.id),
          level: { gte: minLevel, lte: maxLevel },
          gearScore: { gte: minGear, lte: maxGear },
          pvpRating: { gte: minRating, lte: maxRating },
        },
        select: selectFields,
        orderBy: { level: 'asc' },
        take: 15,
      }),
      // Phase 2: Level + Gear score only (drop rating filter)
      prisma.character.findMany({
        where: {
          ...excludeOwnCharacters(characterId, user.id),
          level: { gte: minLevel, lte: maxLevel },
          gearScore: { gte: minGear, lte: maxGear },
        },
        select: selectFields,
        orderBy: { level: 'asc' },
        take: 15,
      }),
      // Phase 3: Level only (drop gear filter)
      prisma.character.findMany({
        where: {
          ...excludeOwnCharacters(characterId, user.id),
          level: { gte: minLevel, lte: maxLevel },
        },
        select: selectFields,
        orderBy: { level: 'asc' },
        take: 15,
      }),
      // Phase 4: Any characters (last resort for small player pools).
      // No DB-side orderBy — Prisma can't ORDER BY ABS(level - playerLevel).
      // We fetch a wide sample and sort by level-proximity below in JS so
      // a high-level player in a sparse pool gets the closest-level opponents
      // (e.g. Lv18 → Lv7), not the lowest-level ones (Lv18 → Lv1).
      prisma.character.findMany({
        where: { ...excludeOwnCharacters(characterId, user.id) },
        select: selectFields,
        take: 100,
      }),
    ])

    // Sort Phase 4 by level proximity to the player. Phases 1–3 already
    // constrain by level band, so proximity only matters for the fallback.
    const phase4ByProximity = [...phase4].sort(
      (a, b) => Math.abs(a.level - character.level) - Math.abs(b.level - character.level)
    )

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
      // Whose account it is stays on the server: undefined is not sent.
      .map((opp) => ({ ...opp, userId: undefined, user: undefined, isBot: isBotAccount(opp.user) }))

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
      const playerStats = await loadCombatCharacter(characterId).catch(() => null)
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
