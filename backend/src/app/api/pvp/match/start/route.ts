import { DESCENT_DUNGEON_ID } from '@/lib/game/descent/content'
import { diceFightSides, isDescentState, type DescentState } from '@/lib/game/descent/engine'
import type { DiceState } from '@/lib/game/dice'
import { NextRequest, NextResponse } from 'next/server'
import { wearableFrame } from '@/lib/game/portrait-frames'
import { getAuthUser } from '@/lib/auth'
import { refuseWalledGuest } from '@/lib/game/guest-bind'
import { freePvpPerDay, PREMIUM_ENTITLEMENT_USER_SELECT } from '@/lib/game/premium'
import { prisma } from '@/lib/prisma'
import { rivalEye } from '@/lib/game/arena-bots'
import { markActive } from '@/lib/game/mark-active'
import { minFightHp } from '@/lib/game/fight-hp'
import { isFeatureOpen, isKillSwitchOn } from '@/lib/game/feature-flags'
import { rateLimit } from '@/lib/rate-limit'
import { createSeededRng, diceHitProfile, initCombatConfig, type CharacterStats } from '@/lib/game/combat'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import { isRepeatLap } from '@/lib/game/dungeon-laps'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import { getDiceConfig, getDungeonLapsConfig, getLevelGapConfig, getStaminaConfig } from '@/lib/game/live-config'
import { courage, courageousKind, courageRule, courageView, withCourage } from '@/lib/game/courage'
import { levelGap, levelGapView, withLevelGap } from '@/lib/game/level-gap'
import { GOLD_REWARDS, levelScaledReward } from '@/lib/game/balance'
import { wornHall } from '@/lib/game/hero-halls'
import { wornNest } from '@/lib/game/dice-nests'
import { loadWornLook } from '@/lib/game/worn-look'
import { facesBots, isNpcBot, generateBotCombatStats } from '@/lib/game/npc-bots'
import { generateDungeonFloorFromDB, type Enemy } from '@/lib/game/dungeon'
import { Prisma } from '@prisma/client'
import { randomUUID } from 'crypto'
import { sameOwner, selfFarmResponse } from '@/lib/game/pvp-opponent'
import { forfeitAbandonedMatches } from '@/lib/game/pvp-forfeit'
import { checkChallengeEntry, checkRevengeEntry, type PvpMatchKind } from '@/lib/game/pvp-match-kind'
import { isBlockedPair } from '@/lib/game/blocks'
import { befriendFromLink, evenSides, friendlyDuelsToday, FRIENDLY_DUELS_PER_DAY } from '@/lib/game/friendly-duel'
import { normalizeReferralCode } from '@/lib/game/tutorial'
import { freeRematchSpentToday, isFreeRematchOf, REMATCH_SELECT, spendFreeRematch } from '@/lib/game/free-rematch'
import { checkDuelGo, OUTLINE_ID, outlineOf } from '@/lib/game/deed-duel'
import { updateBattleInviteStatus } from '@/lib/game/battle-mail'
import { afterResponse } from '@/lib/after-response'
import { createDiceState, monsterWard, pourDrink, publicView, rollRound } from '@/lib/game/dice'
import { DRINK_EFFECTS, drinkForFight, spendDrink } from '@/lib/game/tavern-drinks'
import { LIVE_MATCH_TIMEOUT_MS, liveInfo, liveView, openLive } from '@/lib/game/live-duel'
import { isOnline } from '@/lib/game/live-presence'
import { liveDuelsOpenForBoth } from '@/lib/game/live-flag'
import { botDiceLoadout, emptyLoadout, loadDiceLoadout, runeInfoFor } from '@/lib/game/dice-loadout'
import { diceTableFor } from '@/lib/game/dice-tables'
import { beastEnemy, beastUnlockLevel, beastsBeatenToday, loadFightGear, worldBeast } from '@/lib/game/world-beasts'
import { knotEnemy, knotRefusal, loadFaceDoor } from '@/lib/game/face-door'
import { botTrait } from '@/lib/game/weapon-traits'
import { deriveCombatSeed } from '@/lib/game/combat-seed'
import { track as trackAnalytics } from '@/lib/analytics'
import { FIGHT_SKIP_FLAG, skipIsOffered } from '@/lib/game/fight-skip'
import { FIGHT_SKIP_FLAG, autoWinChance, skipIsOffered } from '@/lib/game/fight-skip'
import {
  applyArtifactStatBoosts, applyRushBuffs, effectiveHp, generateRushEnemy, isCombatRoom,
  RUSH_ARTIFACTS, type RushArtifact, type RushState,
} from '@/lib/game/dungeon-rush'

type OpponentType = 'pvp' | 'bot' | 'dungeon_boss' | 'dungeon_rush' | 'descent' | 'world_beast' | 'quest_boss'
const VALID_OPPONENT_TYPES: readonly OpponentType[] = ['pvp', 'bot', 'dungeon_boss', 'dungeon_rush', 'descent', 'world_beast', 'quest_boss']
function isOpponentType(v: unknown): v is OpponentType {
  return typeof v === 'string' && (VALID_OPPONENT_TYPES as readonly string[]).includes(v)
}

interface DungeonRunFightState {
  enemies: Enemy[]
  isBoss: boolean
  floorsCleared: number
  totalGoldEarned: number
  totalXpEarned: number
}

/// Mirrors `enemyToCharacterStats` in /api/dungeons/run/[id]/fight. Kept inline
/// here to avoid a circular import from the dungeon route module; consider
/// hoisting both copies into lib/game/dungeon.ts once old combat is retired.
function dungeonEnemyToCharacterStats(enemy: Enemy): CharacterStats {
  return {
    id: enemy.id,
    name: enemy.name,
    class: 'warrior',
    level: enemy.level,
    str: enemy.str,
    agi: enemy.agi,
    vit: Math.round(enemy.maxHp / 8),
    end: Math.round(enemy.armor / 2),
    int: Math.round(enemy.magicResist),
    wis: 5,
    luk: 5,
    cha: 1,
    maxHp: enemy.maxHp,
    armor: enemy.armor,
    magicResist: enemy.magicResist,
    isPassiveTarget: enemy.isPassive === true,
  }
}

/**
 * POST /api/pvp/match/start — Interactive Combat v1 (FEATURE-FLAGGED)
 *
 * Creates an in-progress pvp_matches row. Reserves stamina / free-pvp slot
 * inside the same transaction. Does NOT run combat —
 * dice combat (DICE_RUNES_DESIGN.md) runs round-by-round via
 * /pvp/dice/act + /pvp/dice/resolve, then is finalized via
 * /pvp/match/complete (ELO + rewards). Round 1 is rolled here.
 *
 * Gate: `INTERACTIVE_COMBAT_V1` env flag. 404 when off, and only then: the app
 * reads a 404 as "no dice combat here" and goes to the old fights
 * (lib/game/old-fights.ts) till it is restarted. Whatever is missing is a 409.
 *
 * Body: { character_id, opponent_id, opponent_type?, dungeon_run_id?,
 *         revenge_id?, challenge_id?, friend_code?, deed_session_id?, rematch_of? }
 * `revenge_id` / `challenge_id` (player opponents only) open an arena revenge
 * or accept a guild-hall challenge as a dice duel (lib/game/pvp-match-kind.ts):
 * the revenge entry is spent and the challenge accepted with this match.
 * `friend_code` (the code of a duel link, must be the opponent's) opens a
 * friendly duel: even sides, nothing at stake (lib/game/friendly-duel.ts).
 * `deed_session_id` (a go opened by /world/deeds/start at a place that is a
 * fight, against the hero that go named) opens that place's duel: paid for by
 * the go, nothing of the arena moves (lib/game/deed-duel.ts).
 * `rematch_of` (the match just lost by a hair to this same arena rival) opens
 * today's free rematch: an ordinary arena fight that costs nothing
 * (lib/game/free-rematch.ts). Refused with 409 rather than charged for.
 * `live: true` (with `challenge_id` or `friend_code`, when the app has just seen
 * the rival in the game) opens the same duel with a chair kept for him: he may
 * sit down and throw his own dice (lib/game/live-duel.ts, /pvp/live/*). The
 * answer then carries `live`, and the duel is fought through /pvp/live/*.
 * Returns: { match_id, attacker{...}, defender{...}, stamina, max_rounds }
 */

function isNewUtcDay(date: Date | null): boolean {
  if (!date) return true
  const today = new Date()
  today.setUTCHours(0, 0, 0, 0)
  const d = new Date(date)
  d.setUTCHours(0, 0, 0, 0)
  return d.getTime() < today.getTime()
}

// Per-match round cap. If no KO by this point, /complete picks winner by HP%.
const MAX_ROUNDS = 15
// Match expires if no /complete call within this window.
const MATCH_TIMEOUT_MS = 10 * 60_000 // 10 min

export async function POST(req: NextRequest) {
  if (process.env.INTERACTIVE_COMBAT_V1 === 'false') {
    return NextResponse.json({ error: 'Not Found' }, { status: 404 })
  }

  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  // Rate limit and kill switch (admin → Feature Flags → pvp_enabled) are read
  // together; the answers are checked in the old order.
  const [withinLimit, pvpOn] = await Promise.all([
    rateLimit(`pvp-match-start:${user.id}`, 10, 60_000),
    isKillSwitchOn('pvp_enabled', user.id),
  ])
  if (!withinLimit) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  if (!pvpOn) {
    return NextResponse.json(
      { error: 'The Arena is closed for maintenance. Please try again soon.', code: 'PVP_DISABLED' },
      { status: 503 },
    )
  }

  try {
    // Independent reads run together; see LATENCY notes in the iOS audit.
    const [STAMINA, body] = await Promise.all([getStaminaConfig(), req.json()])
    const {
      character_id,
      opponent_id,
      opponent_type: rawOpponentType,
      dungeon_run_id,
      revenge_id,
      challenge_id,
      friend_code,
      deed_session_id,
      rematch_of,
      live: wantsLiveRaw,
      hall: knowsHallRaw,
    } = body ?? {}

    if (typeof character_id !== 'string' || typeof opponent_id !== 'string') {
      return NextResponse.json({ error: 'character_id and opponent_id required' }, { status: 400 })
    }

    // Derive opponent_type: explicit field wins; otherwise infer from opponent_id prefix.
    // Old iOS clients without opponent_type will still get bot mode when firing at npc_* ids.
    const opponentType: OpponentType = isOpponentType(rawOpponentType)
      ? rawOpponentType
      : isNpcBot(opponent_id)
        ? 'bot'
        : 'pvp'

    if (opponentType === 'pvp' && character_id === opponent_id) {
      return NextResponse.json({ error: 'Cannot fight yourself' }, { status: 400 })
    }

    // Arena revenge and guild-hall challenges are duels against a player
    // (lib/game/pvp-match-kind.ts). The old auto-combat paths (/pvp/resolve
    // with revenge_id, the challenge accept) stay for older app builds.
    const revengeId = typeof revenge_id === 'string' && revenge_id.length > 0 ? revenge_id : null
    const challengeId = typeof challenge_id === 'string' && challenge_id.length > 0 ? challenge_id : null
    const friendCode = typeof friend_code === 'string' && friend_code.length > 0 ? normalizeReferralCode(friend_code) : null
    const deedGoId = typeof deed_session_id === 'string' && deed_session_id.length > 0 ? deed_session_id : null
    if ([revengeId, challengeId, friendCode, deedGoId].filter(Boolean).length > 1) {
      return NextResponse.json({ error: 'A duel is a revenge, a challenge, a friendly one or a deed, not several' }, { status: 400 })
    }
    if ((revengeId || challengeId || friendCode || deedGoId) && opponentType !== 'pvp') {
      return NextResponse.json({ error: 'Revenge, challenges, friendly duels and deeds are fought against a player' }, { status: 400 })
    }
    const matchKind: PvpMatchKind = revengeId ? 'revenge' : challengeId ? 'challenge' : friendCode ? 'friendly' : deedGoId ? 'deed' : 'ranked'
    const isRevenge = matchKind === 'revenge'
    const isChallenge = matchKind === 'challenge'
    const isFriendly = matchKind === 'friendly'
    // The fight of a place beyond the wall: its go has paid for it.
    const isDeed = matchKind === 'deed'
    // The hero's own copy: he has no row of his own (lib/game/deed-duel.ts).
    const isOutline = isDeed && opponent_id === OUTLINE_ID

    // Fought live when the rival sits down, against his shadow when he doesn't:
    // the duel a challenge or a friend's link opens anyway (lib/game/live-duel.ts).
    const asksLive = wantsLiveRaw === true && (isChallenge || isFriendly)

    // Today's free rematch of a duel lost by a hair: an arena fight, only free.
    const rematchOf = typeof rematch_of === 'string' && rematch_of.length > 0 ? rematch_of : null
    if (rematchOf && !(matchKind === 'ranked' && (opponentType === 'pvp' || opponentType === 'bot'))) {
      return NextResponse.json({ error: 'Only an arena fight has a rematch' }, { status: 400 })
    }

    // A boss of a run already begun and a deed already paid for are fought out;
    // the wall stands at their start (/dungeons/start, /world/deeds/start).
    if ((opponentType === 'pvp' || opponentType === 'bot' || opponentType === 'world_beast') && !isDeed) {
      const walled = await refuseWalledGuest(user.id)
      if (walled) return walled
    }

    if ((opponentType === 'dungeon_boss' || opponentType === 'dungeon_rush' || opponentType === 'descent') && typeof dungeon_run_id !== 'string') {
      return NextResponse.json(
        { error: `dungeon_run_id required for ${opponentType} opponent_type` },
        { status: 400 },
      )
    }

    const select = {
      id: true, userId: true, characterName: true, class: true, origin: true, gender: true,
      level: true, avatar: true, portraitFrame: true, heroHall: true, diceNest: true, maxHp: true, currentHp: true, lastHpUpdate: true,
      currentStamina: true, maxStamina: true, lastStaminaUpdate: true,
      pvpRating: true, freePvpToday: true, freePvpDate: true,
      user: { select: { ...PREMIUM_ENTITLEMENT_USER_SELECT, authProvider: true } },
      pvpWins: true, pvpLosses: true, referralCode: true,
      lastActiveAt: true, lastPlayed: true,
    } as const

    // For PvP mode, defender is a real character row. For bot / dungeon_boss,
    // defender is synthesized from a generator / dungeon state respectively.
    // Both rows are read in parallel; the checks below run in the same order
    // as before, so error responses are unchanged.
    // Settle duels this character walked away from before opening a new one
    // (loss counted, see pvp-forfeit.ts). Scoped to the caller's own
    // characters; the ownership check below still guards everything else.
    const owned = await prisma.character.findFirst({
      where: { id: character_id, userId: user.id },
      select: { id: true },
    })
    if (owned) {
      try {
        await forfeitAbandonedMatches(prisma, character_id)
      } catch (error) {
        // Never block a new fight on the cleanup; the next start retries it.
        console.error('pvp match start: forfeit failed', error)
      }
    }

    const [attacker, found] = await Promise.all([
      prisma.character.findUnique({ where: { id: character_id }, select }),
      opponentType === 'pvp' && !isOutline
        ? prisma.character.findUnique({ where: { id: opponent_id }, select })
        : Promise.resolve(null),
    ])
    if (!attacker) return NextResponse.json({ error: 'Character not found' }, { status: 409 })
    if (attacker.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    const defender = isOutline ? outlineOf(attacker) : found
    if (opponentType === 'pvp' && !defender) {
      return NextResponse.json({ error: 'Opponent not found' }, { status: 409 })
    }
    // A chair is kept only for somebody who is in the game right now: nobody
    // waits half a minute for a hero whose app is shut.
    // And only between two players live duels are open for (live-flag.ts): shut,
    // the duel is the one it always was.
    const wantsLive = asksLive && !!found && isOnline(found.lastActiveAt, Date.now())
      && (await liveDuelsOpenForBoth(user.id, found.userId))
    if (defender && sameOwner(attacker, defender)) {
      console.warn(`[pvp] self-farm blocked on match start: user ${user.id}, ${character_id} vs ${opponent_id}`)
      return selfFarmResponse()
    }
    if (opponentType === 'bot' && !isNpcBot(opponent_id)) {
      return NextResponse.json({ error: 'Invalid bot opponent id (expected npc_* prefix)' }, { status: 400 })
    }
    // A rematch is checked against the fight it repeats, below.
    if (opponentType === 'bot' && !rematchOf && !(await facesBots(prisma, attacker))) {
      return NextResponse.json({ error: 'That fighter has left the Arena. Pick another one.' }, { status: 409 })
    }

    // The link's code must be the opponent's own, or anyone could open a
    // friendly duel (and mail its result) against any hero by id.
    if (isFriendly && defender) {
      if (!defender.referralCode || normalizeReferralCode(defender.referralCode) !== friendCode) {
        return NextResponse.json({ error: 'This duel link is not valid' }, { status: 400 })
      }
      const [blocked, today] = await Promise.all([
        isBlockedPair(prisma, attacker, defender),
        friendlyDuelsToday(prisma, attacker.id, new Date()),
      ])
      if (blocked) return NextResponse.json({ error: 'This opponent is not available.' }, { status: 403 })
      if (today >= FRIENDLY_DUELS_PER_DAY) {
        return NextResponse.json({ error: 'Enough friendly duels for today. Come back tomorrow!' }, { status: 429 })
      }
    }

    // The revenge entry / challenge must be the caller's and still open. The
    // transaction below spends / accepts it again under a conditional update,
    // so two taps can't open two duels on one entry.
    if (revengeId) {
      const entry = await prisma.revengeQueue.findUnique({
        where: { id: revengeId },
        select: { victimId: true, attackerId: true, isUsed: true, expiresAt: true },
      })
      const check = checkRevengeEntry(entry, attacker.id, opponent_id, new Date())
      if (!check.ok) return NextResponse.json({ error: check.error }, { status: check.status })
    }
    if (challengeId) {
      const entry = await prisma.challenge.findUnique({
        where: { id: challengeId },
        select: { challengerId: true, defenderId: true, status: true, expiresAt: true },
      })
      const check = checkChallengeEntry(entry, attacker.id, opponent_id, new Date())
      if (!check.ok) {
        if (check.expired) {
          await prisma.challenge.updateMany({ where: { id: challengeId, status: 'pending' }, data: { status: 'expired' } })
        }
        return NextResponse.json({ error: check.error }, { status: check.status })
      }
    }

    // A deed's fight is against the hero its go named, and a go is one fight.
    // The transaction below checks the go again under the hero's row lock.
    if (deedGoId) {
      const row = await prisma.minigameSession.findUnique({ where: { id: deedGoId } })
      const check = checkDuelGo(row, attacker.id, opponent_id, new Date())
      if (!check.ok) return NextResponse.json({ error: check.error }, { status: check.status })
    }

    // Spent for good in the transaction below, under the hero's row lock.
    if (rematchOf) {
      const [lost, spent] = await Promise.all([
        prisma.pvpMatch.findUnique({ where: { id: rematchOf }, select: REMATCH_SELECT }),
        freeRematchSpentToday(prisma, attacker.id, new Date()),
      ])
      if (spent || !isFreeRematchOf(lost, attacker.id, opponent_id, new Date())) {
        return NextResponse.json({ error: 'The free rematch is gone. Fight again in the Arena.', code: 'REMATCH_UNAVAILABLE' }, { status: 409 })
      }
    }

    // For dungeon_boss, pre-load the run so we can bail early with a clean
    // error before any DB writes (stamina / match create).
    const dungeonRun =
      opponentType === 'dungeon_boss'
        ? await prisma.dungeonRun.findFirst({
            where: {
              id: dungeon_run_id as string,
              characterId: attacker.id,
              difficulty: { not: 'rush' },
            },
          })
        : null
    if (opponentType === 'dungeon_boss' && !dungeonRun) {
      return NextResponse.json({ error: 'No active dungeon run found' }, { status: 409 })
    }

    // Pull the first boss enemy from the current floor's state. Matches the
    // dungeon-run fight contract (one boss per floor).
    let dungeonBoss: Enemy | null =
      dungeonRun !== null
        ? (((dungeonRun.state as unknown as DungeonRunFightState | null)?.enemies?.[0]) ?? null)
        : null
    // Runs that landed on an old variety floor (3/5/7/9) carry `enemies: []`.
    // Every floor is a boss now — regenerate it instead of bricking the run.
    if (opponentType === 'dungeon_boss' && dungeonRun && !dungeonBoss) {
      const floor = await generateDungeonFloorFromDB(dungeonRun.currentFloor, dungeonRun.difficulty, dungeonRun.dungeonId)
      dungeonBoss = floor.enemies[0] ?? null
    }
    if (opponentType === 'dungeon_boss' && !dungeonBoss) {
      return NextResponse.json({ error: 'Dungeon floor has no boss to fight' }, { status: 409 })
    }

    // Dungeon Rush — the current combat room of the caller's rush run. The
    // fight is played on dice here and settled by /dungeon-rush/fight with
    // this match_id (rewards, HP%, next room stay in the rush route).
    const rushRun =
      opponentType === 'dungeon_rush'
        ? await prisma.dungeonRun.findFirst({
            where: { id: dungeon_run_id as string, characterId: attacker.id, difficulty: 'rush', dungeonId: { not: DESCENT_DUNGEON_ID } },
          })
        : null
    const rushState = rushRun ? (rushRun.state as unknown as RushState | null) : null
    const rushRoom = rushState?.rooms?.[rushState.currentRoomIndex] ?? null
    if (opponentType === 'dungeon_rush') {
      if (!rushRun || !rushState || !Array.isArray(rushState.rooms)) {
        return NextResponse.json({ error: 'No active dungeon rush found' }, { status: 409 })
      }
      if (!rushRoom || !isCombatRoom(rushRoom.type) || rushRoom.resolved) {
        return NextResponse.json({ error: 'Current rush room is not an open combat room' }, { status: 409 })
      }
    }
    const rushEnemy = rushRoom && opponentType === 'dungeon_rush'
      ? generateRushEnemy(rushRoom.index, rushRoom.type, rushRoom.seed)
      : null

    // Descent (2026-12-19) — the current fight of the caller's Descent run,
    // played on the arena's dice board and taken back by
    // /dungeon-rush/v2/act { action: 'settle_fight', match_id }. Both sides
    // come from the run (its HP, relics, the mob's traits as runes).
    const isDescent = opponentType === 'descent'
    let descentState: DescentState | null = null
    let descentResume: DiceState | null = null
    if (isDescent) {
      const run = await prisma.dungeonRun.findFirst({
        where: { id: dungeon_run_id as string, characterId: attacker.id, difficulty: 'rush', dungeonId: DESCENT_DUNGEON_ID },
      })
      if (!run || !isDescentState(run.state)) {
        return NextResponse.json({ error: 'No active descent found' }, { status: 409 })
      }
      descentState = run.state as unknown as DescentState
      if (descentState.screen !== 'combat' || !descentState.combat) {
        return NextResponse.json({ error: 'There is nothing to fight.' }, { status: 409 })
      }
      // One fight = one duel. A finished duel must be taken back first; a
      // duel left mid-way is replaced, and the new one starts from the HP it
      // had — walking out does not heal anyone.
      const earlier = await prisma.pvpMatch.findMany({
        where: { player1Id: attacker.id, dungeonRunId: run.id, opponentType: 'descent', status: 'in_progress' },
        orderBy: { playedAt: 'desc' },
      })
      for (const m of earlier) {
        const snap = m.opponentSnapshot as unknown as { descent_seq?: number } | null
        const d = (m.interactiveActives as unknown as { dice?: DiceState } | null)?.dice
        if (snap?.descent_seq !== descentState.seq || !d) continue
        if (d.finished) {
          return NextResponse.json(
            { error: 'This fight is over. Taking its result back.', code: 'DESCENT_SETTLE', match_id: m.id },
            { status: 409 },
          )
        }
        if (!descentResume) descentResume = d
      }
      if (earlier.length) {
        await prisma.pvpMatch.updateMany({
          where: { id: { in: earlier.map((m) => m.id) }, status: 'in_progress' },
          data: { status: 'abandoned' },
        })
      }
    }

    // World beast (2026-12-25): it hides at a point of the open world, shows
    // itself from its tier's level, and falls once a day.
    const isBeast = opponentType === 'world_beast'
    const beast = isBeast ? worldBeast(opponent_id) : undefined
    if (isBeast) {
      if (!beast) return NextResponse.json({ error: 'Nothing hides there' }, { status: 409 })
      if (attacker.level < beastUnlockLevel(beast)) {
        return NextResponse.json({ error: `${beast.name} shows itself at level ${beastUnlockLevel(beast)}` }, { status: 403 })
      }
      if ((await beastsBeatenToday(prisma, attacker.id)).has(beast.id)) {
        return NextResponse.json({ error: 'You beat it today. It crawls back tomorrow.' }, { status: 409 })
      }
    }

    // The boss of a quest (lib/game/face-door.ts): fought when the quest has come
    // to it, once, and at no cost but the health it takes to stand up to it.
    const isQuestBoss = opponentType === 'quest_boss'
    if (isQuestBoss) {
      const refusal = knotRefusal(opponent_id, await loadFaceDoor(prisma, attacker.id))
      if (refusal) return NextResponse.json({ error: refusal }, { status: 409 })
    }
    const questEnemy = isQuestBoss ? knotEnemy() : null

    // Pre-check HP + stamina (authoritative re-check happens inside transaction).
    // On the first lap dungeon bosses skip the stamina gate: entry has paid for
    // all ten. From the second lap on each boss costs stamina of his own, or ten
    // rooms of gold and gear go for the price of two arena fights (R6.6).
    const preHp = attacker.currentHp
    const minHp = minFightHp(attacker.maxHp)
    // Rush carries its own HP% between rooms — the character HP gate doesn't apply.
    const isRush = opponentType === 'dungeon_rush'
    // Nor does it to a duel with another hero: that one starts at full HP (Art,
    // 2026-12-28), and gear that raised max HP after a fight could shut the arena.
    const needsRestHp = opponentType !== 'pvp' && opponentType !== 'bot' && !isRush && !isDescent && !isFriendly && !isDeed
    if (needsRestHp && preHp < minHp) {
      return NextResponse.json(
        { error: 'Not enough health to fight. Use a health potion first!',
          currentHp: preHp, minHealthRequired: minHp, maxHp: attacker.maxHp },
        { status: 400 }
      )
    }
    const lapStamina = dungeonRun && await isRepeatLap(prisma, attacker.id, dungeonRun.dungeonId)
      ? (await getDungeonLapsConfig()).REPEAT_STAMINA
      : 0
    // A challenge is free for the one who accepts it: the challenger paid on send.
    // A deed's fight was paid for when its go was opened.
    const isLapBoss = lapStamina > 0
    const skipStaminaGate = (opponentType === 'dungeon_boss' && !isLapBoss) || isRush || isDescent || isChallenge || isFriendly || isDeed || isQuestBoss || rematchOf !== null
    const preStamina = await calculateCurrentStamina(
      attacker.currentStamina, attacker.maxStamina,
      attacker.lastStaminaUpdate ?? new Date()
    )
    const freePvpAllowance = freePvpPerDay(attacker.user, STAMINA.FREE_PVP_PER_DAY)
    const preFreeUsed = isNewUtcDay(attacker.freePvpDate) ? 0 : attacker.freePvpToday
    // Revenge costs stamina like any fight and never uses a free one
    // (the same rule as /pvp/resolve).
    // A hunt costs what a dungeon run costs, and never a free arena fight.
    const fightCost = isBeast ? STAMINA.DUNGEON_NORMAL : isLapBoss ? lapStamina : STAMINA.PVP_COST
    const preHasFree = !isRevenge && !isBeast && !isLapBoss && preFreeUsed < freePvpAllowance
    if (!skipStaminaGate && !preHasFree && preStamina.stamina < fightCost) {
      trackAnalytics({
        name: 'stamina_out', userId: user.id, characterId: attacker.id,
        opponentType, stamina: preStamina.stamina, required: fightCost,
      })
      return NextResponse.json(
        { error: 'Not enough stamina', currentStamina: preStamina.stamina, required: fightCost },
        { status: 400 }
      )
    }

    // Whose numbers, runes and gear the other side fights with.
    const defenderSource = isOutline ? attacker.id : defender?.id
    // Combat config, both fighters' stats, the dice config and the players'
    // dice loadouts are independent of each other.
    const [, loadedAttackerStats, loadedDefenderStats, DICE_CFG, loadoutP, playerLoadoutO, gearP, playerGearO, wornP, wornO] = await Promise.all([
      initCombatConfig(),
      loadCombatCharacter(attacker.id),
      opponentType === 'pvp' && defenderSource ? loadCombatCharacter(defenderSource) : Promise.resolve(null),
      getDiceConfig(),
      isFriendly ? Promise.resolve(emptyLoadout()) : loadDiceLoadout(attacker.id, attacker.class, attacker.level),
      opponentType === 'pvp' && defender
        ? loadDiceLoadout(isOutline ? attacker.id : defender.id, defender.class, defender.level)
        : Promise.resolve(null),
      // Sets, weapon traits and slot effects: not in a friendly duel (even
      // sides) nor in the Descent (its numbers come from the run).
      isFriendly || isDescent
        ? Promise.resolve(null)
        : loadFightGear(prisma, attacker.id),
      opponentType === 'pvp' && defender && !isFriendly
        ? loadFightGear(prisma, isOutline ? attacker.id : defender.id)
        : Promise.resolve(null),
      // What each is seen striking and guarding with: every kind of fight.
      loadWornLook(prisma, attacker.id),
      opponentType === 'pvp' && defenderSource ? loadWornLook(prisma, defenderSource) : Promise.resolve(null),
    ])
    let attackerStats = loadedAttackerStats
    // Rush: buffs + artifacts change the hero's stats, and HP% carries over.
    let attackerMaxHp = attacker.maxHp
    let attackerStartHp = attacker.maxHp
    if (isRush && rushState) {
      const artifacts: RushArtifact[] = (rushState.artifacts ?? []).map(
        (a) => RUSH_ARTIFACTS.find((r) => r.id === a.id) ?? (a as RushArtifact),
      )
      attackerStats = applyArtifactStatBoosts(applyRushBuffs(attackerStats, rushState.buffs), artifacts)
      attackerMaxHp = attackerStats.maxHp
      attackerStartHp = effectiveHp(attackerMaxHp, rushState.currentHpPercent)
    }
    let descentSides: ReturnType<typeof diceFightSides> | null = null
    if (isDescent && descentState) {
      descentSides = diceFightSides(descentState, DICE_CFG.DAMAGE_SCALE)
      attackerMaxHp = descentSides.hero.maxHp
      attackerStartHp = descentResume ? Math.max(1, descentResume.p.hp) : descentSides.hero.hp
    }
    const descentFoe = descentSides?.foe ?? null
    const descentCombat = descentState?.combat ?? null
    let defenderStats: CharacterStats =
      descentFoe && descentCombat
        ? {
            ...generateBotCombatStats(opponent_id, attackerStats, 0),
            id: `descent_${descentCombat.key}`,
            name: descentFoe.name,
            level: descentCombat.level,
            maxHp: descentFoe.maxHp,
            avatar: descentCombat.art,
          }
        : opponentType === 'pvp' && defender && loadedDefenderStats
        ? (isOutline ? { ...loadedDefenderStats, id: defender.id, name: defender.characterName } : loadedDefenderStats)
        : opponentType === 'dungeon_boss' && dungeonBoss
          ? dungeonEnemyToCharacterStats(dungeonBoss)
          : beast
          ? dungeonEnemyToCharacterStats(beastEnemy(beast))
          : questEnemy
          ? dungeonEnemyToCharacterStats(questEnemy)
          : isRush && rushEnemy
            ? dungeonEnemyToCharacterStats(rushEnemy)
            : generateBotCombatStats(opponent_id, attackerStats, attacker.pvpWins + attacker.pvpLosses)

    const now = new Date()
    // Two fighters take their time by turns: a live duel may run longer.
    const timeoutAt = new Date(now.getTime() + (wantsLive ? LIVE_MATCH_TIMEOUT_MS : MATCH_TIMEOUT_MS))

    // Dice combat (DICE_RUNES_DESIGN.md) — snapshot both fighters' dice, runes
    // and per-strike hit at match start; the whole duel then runs on this
    // state. Active slots / consumables don't exist in dice combat.
    const matchId = randomUUID()
    // Friendly duel: both fight with the opener's numbers and bare dice.
    const even = isFriendly
      ? evenSides({ maxHp: attacker.maxHp, agi: attackerStats.agi }, (await diceHitProfile(attackerStats, attackerStats)).hit)
      : null
    if (even) defenderStats = { ...defenderStats, maxHp: even.maxHp, agi: even.agi }
    if (even) { attackerMaxHp = even.maxHp; attackerStartHp = even.maxHp }
    const [rawP, rawO] = even
      ? [{ hit: even.hit, lifesteal: 0 }, { hit: even.hit, lifesteal: 0 }]
      : descentSides
      ? [
          { hit: descentSides.hero.hit, lifesteal: descentSides.hero.lifesteal },
          { hit: descentSides.foe.hit, lifesteal: descentSides.foe.lifesteal },
        ]
      : await Promise.all([
          diceHitProfile(attackerStats, defenderStats),
          diceHitProfile(defenderStats, attackerStats),
        ])
    // A dungeon boss or a world beast above the hero's level: his blows land
    // weaker and its blows harder (lib/game/level-gap.ts). Nobody else.
    const gap = (opponentType === 'dungeon_boss' && dungeonBoss) || isBeast
      ? levelGap(attacker.level, defenderStats.level, await getLevelGapConfig())
      : levelGap(0, 0)
    const gapped = withLevelGap(rawP.hit, rawO.hit, gap)
    // A stronger hero, called out by this one (lib/game/courage.ts). Shut without its flag.
    const braveRule = opponentType === 'pvp' && courageousKind(matchKind) ? await courageRule(user.id) : null
    const brave = braveRule
      ? courage({ maxHp: attackerMaxHp, hit: rawP.hit }, { maxHp: defenderStats.maxHp, hit: rawO.hit }, braveRule)
      : null
    const blows = brave ? withCourage(gapped.heroHit, gapped.foeHit, brave) : gapped
    const braveView = brave ? courageView(brave) : null
    const hitP = { ...rawP, hit: blows.heroHit }
    const hitO = { ...rawO, hit: blows.foeHit }
    const loadoutO = even
      ? emptyLoadout()
      : descentSides
      ? { atk: descentSides.foe.atk, grd: descentSides.foe.grd }
      : playerLoadoutO
      ?? (opponentType === 'bot'
        ? botDiceLoadout(opponent_id, defenderStats.class, defenderStats.level)
        : emptyLoadout())
    const diceState = createDiceState(
      {
        id: attacker.id, name: attacker.characterName, maxHp: attackerMaxHp, hp: attackerStartHp,
        hit: hitP.hit, lifesteal: hitP.lifesteal, agi: descentSides ? descentSides.hero.agi : attackerStats.agi,
        atk: loadoutP.atk, grd: loadoutP.grd, set: gearP?.set, trait: gearP?.trait, gear: gearP?.gear,
        ward: opponentType === 'dungeon_boss' || isBeast || isQuestBoss || isRush ? monsterWard(attacker.class, attackerMaxHp, DICE_CFG) : 0,
      },
      {
        id: defenderStats.id, name: defenderStats.name, maxHp: defenderStats.maxHp,
        hp: descentFoe ? (descentResume ? Math.max(1, descentResume.o.hp) : descentFoe.hp) : undefined,
        hit: hitO.hit, lifesteal: hitO.lifesteal, agi: descentFoe ? descentFoe.agi : defenderStats.agi,
        atk: loadoutO.atk, grd: loadoutO.grd, set: playerGearO?.set,
        // An arena bot is built from the hero's stats and has no gear: it gets
        // its class's trait and the hero's own slot effects.
        trait: opponentType === 'bot' ? botTrait(defenderStats.class, gearP?.trait ?? null) : playerGearO?.trait,
        gear: opponentType === 'bot' ? gearP?.gear : playerGearO?.gear,
        boss: opponentType === 'dungeon_boss' || isBeast || isQuestBoss || (isRush && rushRoom?.type === 'miniboss') || (descentFoe?.boss ?? false),
      },
      DICE_CFG,
    )
    // Dungeon bosses only: PvP takes no consumables (ECONOMY_RULES R17), and the
    // Descent and Rush keep their own economy.
    if (opponentType === 'dungeon_boss' && DICE_CFG.FOCUS_POTION_WINS > 0) {
      diceState.focusPotion = {
        price: Math.round(levelScaledReward(GOLD_REWARDS.PVP_WIN_BASE, attacker.level) * DICE_CFG.FOCUS_POTION_WINS),
        used: false,
      }
    }
    // The rest of the fight at once, for gems: the arena, dungeon bosses and
    // beasts. Not a duel between two players at one table, nor a friendly one,
    // nor the runs that keep their own economy.
    if (skipIsOffered({ gems: DICE_CFG.SKIP_GEMS, opponentType, isBeast, special: wantsLive || isFriendly || isDescent || isRush || isQuestBoss })
      && await isFeatureOpen(FIGHT_SKIP_FLAG, user.id, { id: attacker.id, level: attacker.level, class: attacker.class })) {
      diceState.skip = { gems: DICE_CFG.SKIP_GEMS }
    }
    // What Grotmund poured (tavern-drinks.ts): bosses and beasts only, spent below with the fight.
    const drink = await drinkForFight(prisma, attacker.id, opponentType, defenderStats.name)
    if (drink) pourDrink(diceState, DRINK_EFFECTS[drink])
    // Before the first throw, with the drink already poured: what AUTO makes of this fight.
    if (diceState.skip) diceState.skip.chance = autoWinChance(matchId, diceState)
    rollRound(diceState, createSeededRng(deriveCombatSeed(matchId, 1, 'roll')))
    // Kept with the duel: the app shows it on the board, the history to both fighters.
    if (braveView) diceState.courage = braveView
    // A chair for the rival: until he sits down, or doesn't, nobody throws for him.
    // `hall`: this app can say Ready in the hall (/pvp/live/ready); an older one cannot, and is not made to.
    if (wantsLive) openLive(diceState, now.getTime(), knowsHallRaw === true)
    const interactiveActives = { dice: diceState }

    const { match, newStamina } = await prisma.$transaction(async (tx) => {
      // Lock attacker row
      const [locked] = await tx.$queryRawUnsafe<Array<{
        id: string; current_hp: number; max_hp: number;
        current_stamina: number; max_stamina: number; last_stamina_update: Date;
        free_pvp_today: number; free_pvp_date: Date | null
      }>>(
        `SELECT id, current_hp, max_hp, current_stamina, max_stamina, last_stamina_update, free_pvp_today, free_pvp_date
         FROM characters WHERE id = $1 FOR UPDATE`,
        attacker.id
      )
      if (!locked) throw new Error('ATTACKER_NOT_FOUND')

      const lockedMinHp = minFightHp(locked.max_hp)
      if (needsRestHp && locked.current_hp < lockedMinHp) throw new Error('NOT_ENOUGH_HP')

      const lockedSt = await calculateCurrentStamina(
        locked.current_stamina, locked.max_stamina,
        locked.last_stamina_update ?? new Date()
      )
      const lockedFreeUsed = isNewUtcDay(locked.free_pvp_date) ? 0 : locked.free_pvp_today
      const lockedHasFree = !isRevenge && !isBeast && !isLapBoss && lockedFreeUsed < freePvpAllowance
      // First-lap dungeon bosses take neither stamina nor a free-fight slot.
      const cost = skipStaminaGate ? 0 : lockedHasFree ? 0 : fightCost
      if (!skipStaminaGate && !lockedHasFree && lockedSt.stamina < fightCost) {
        throw new Error('NOT_ENOUGH_STAMINA')
      }
      const staminaAfter = lockedSt.stamina - cost

      const attackerUpdate: Record<string, unknown> = {
        currentStamina: staminaAfter,
        lastStaminaUpdate: lockedSt.since,
      }
      if (!skipStaminaGate && lockedHasFree) {
        attackerUpdate.freePvpToday = lockedFreeUsed + 1
        attackerUpdate.freePvpDate = now
      }
      await tx.character.update({ where: { id: attacker.id }, data: attackerUpdate })

      // Revenge: the entry is spent with the stamina, so it can't open a
      // second duel or be tried again after a walk-out (a forfeit is a loss).
      if (revengeId) {
        const spent = await tx.revengeQueue.updateMany({
          where: { id: revengeId, victimId: attacker.id, attackerId: opponent_id, isUsed: false, expiresAt: { gt: now } },
          data: { isUsed: true },
        })
        if (spent.count !== 1) throw new Error('REVENGE_UNAVAILABLE')
      }
      if (rematchOf && !(await spendFreeRematch(tx, rematchOf, attacker.id, opponent_id, now))) {
        throw new Error('REMATCH_UNAVAILABLE')
      }
      // Challenge: accepted here, closed by /match/complete.
      if (challengeId) {
        const taken = await tx.challenge.updateMany({
          where: { id: challengeId, defenderId: attacker.id, challengerId: opponent_id, status: 'pending', expiresAt: { gt: now } },
          data: { status: 'accepted', respondedAt: now },
        })
        if (taken.count !== 1) throw new Error('CHALLENGE_UNAVAILABLE')
      }

      // A deed's go is spent on this fight: the hero's row is locked, so two
      // taps cannot open two duels on one go.
      if (deedGoId) {
        const row = await tx.minigameSession.findUnique({ where: { id: deedGoId } })
        const check = checkDuelGo(row, attacker.id, opponent_id, now)
        if (!check.ok) throw new Error('DEED_GO_UNAVAILABLE')
        await tx.minigameSession.update({
          where: { id: deedGoId },
          data: { secretData: { ...check.go, match: matchId } as unknown as Prisma.InputJsonValue },
        })
      }

      // The hero's row is locked: one drink, one fight.
      if (drink && !(await spendDrink(tx, attacker.id, drink, matchId))) throw new Error('DRINK_GONE')

      // Non-PvP opponents don't exist as DB rows — stash their combat stats on
      // the match so /strike + /complete can reload them without touching
      // Character. For PvP, player2Id keeps the FK (legacy path).
      const opponentSnapshot =
        opponentType !== 'pvp'
          ? {
              kind: opponentType,
              id: defenderStats.id,
              character_name: defenderStats.name,
              class: defenderStats.class,
              level: defenderStats.level,
              avatar: defenderStats.avatar ?? null,
              max_hp: defenderStats.maxHp,
              combat_stats: defenderStats,
              // Rush: pins the room this match was started for, so
              // /dungeon-rush/fight can refuse a match from a stale room.
              ...(isRush && rushRoom
                ? { rush_room: { index: rushRoom.index, seed: rushRoom.seed, type: rushRoom.type } }
                : {}),
              // Descent: pins the fight (run step) this duel was started for.
              ...(isDescent && descentState && descentCombat
                ? { descent_seq: descentState.seq, descent_mob: descentCombat.key, descent_kind: descentCombat.kind }
                : {}),
            }
          : isOutline
            ? { kind: 'outline', id: defenderStats.id, character_name: defenderStats.name, class: defenderStats.class,
                level: defenderStats.level, avatar: attacker.avatar, max_hp: defenderStats.maxHp }
            : null

      const matchTypeForDb =
        opponentType === 'bot'
          ? 'bot'
          : opponentType === 'dungeon_boss' || opponentType === 'dungeon_rush' || opponentType === 'descent' || isBeast || isQuestBoss
            ? opponentType
            : matchKind

      const match = await tx.pvpMatch.create({
        data: {
          id: matchId,
          player1Id: attacker.id,
          player2Id: opponentType === 'pvp' && defender && !isOutline ? defender.id : null,
          player1RatingBefore: attacker.pvpRating,
          player1RatingAfter: attacker.pvpRating,   // updated on /complete
          player2RatingBefore: defender?.pvpRating ?? attacker.pvpRating,
          player2RatingAfter: defender?.pvpRating ?? attacker.pvpRating,
          winnerId: null,
          loserId: null,
          combatLog: [],
          turnsTaken: 0,
          goldReward: 0,
          xpReward: 0,
          matchType: matchTypeForDb,
          isRevenge,
          status: 'in_progress',
          interactiveStrikeIndex: 0,
          interactiveTimeoutAt: timeoutAt,
          interactiveChoices: [] as Prisma.JsonArray,
          interactiveActives: interactiveActives as unknown as Prisma.InputJsonValue,
          opponentType,
          opponentSnapshot: opponentSnapshot as unknown as Prisma.InputJsonValue,
          botKey: opponentType === 'bot' ? opponent_id : null,
          dungeonRunId: opponentType === 'dungeon_boss' || isRush || isDescent ? (dungeon_run_id as string) : null,
          bossKey: opponentType === 'dungeon_boss' || isBeast || isQuestBoss ? defenderStats.id : null,
        },
      })

      if (challengeId) {
        await tx.challenge.update({ where: { id: challengeId }, data: { matchId: match.id } })
      }

      return { match, newStamina: staminaAfter }
    })
    if (challengeId) {
      afterResponse(`pvp match/start invite ${challengeId}`, () => updateBattleInviteStatus(prisma, challengeId, 'accepted'))
    }

    if (isFriendly && defender) {
      afterResponse(`pvp match/start allies ${match.id}`, () => befriendFromLink(prisma, attacker.id, defender.id))
    }

    // Interactive Combat is a discrete duel — both fighters enter at full HP.
    // Classic `/fight` used persisted currentHp but the UI never rendered it;
    // Interactive Combat shows the HP bar from round 0, so persisted damage
    // looks like "enemy HP dropped before first strike". Use maxHp for both.
    // The 30% HP gate on the attacker above still prevents near-death PvP.
    const startAttackerHp = attackerStartHp
    const startDefenderHp = descentFoe ? diceState.o.hp : defenderStats.maxHp

    markActive(character_id)
    // The outline is the hero's own shadow: no eye over it.
    const eye = isOutline ? { isBot: null, isOnline: null } : rivalEye(defender)
    const defenderPayload = opponentType === 'pvp' && defender
      ? {
          id: defender.id,
          character_name: defender.characterName,
          class: defender.class,
          origin: defender.origin,
          level: defender.level,
          avatar: defender.avatar,
          frame: wearableFrame(defender.portraitFrame),
          // The room behind his side of the board. Null = none worn: his class's own.
          hero_hall: wornHall(defender.heroHall, defender.level),
          // The nests round his dice: the other player sees them. Null = his hall's.
          dice_nest: wornNest(defender.diceNest),
          worn: wornO,
          gender: defender.gender,
          // The eye over him: a bot's, or a living player's, open or shut.
          is_bot: eye.isBot,
          is_online: eye.isOnline,
          max_hp: defenderStats.maxHp,
          current_hp: startDefenderHp,
        }
      : {
          id: opponent_id,
          character_name: defenderStats.name,
          class: defenderStats.class,
          origin: null as string | null, // bots don't carry origin in stats
          level: defenderStats.level,
          avatar: defenderStats.avatar,
          frame: null as string | null, // bots and bosses wear no frame
          hero_hall: null as string | null, // nor a hall
          dice_nest: null as string | null,
          worn: null, // and nobody knows what they wear
          gender: null as string | null,
          // Null for monsters and the outline: nobody asks that of them.
          is_bot: opponentType === 'bot' ? true : (null as boolean | null),
          is_online: null as boolean | null,
          max_hp: defenderStats.maxHp,
          current_hp: startDefenderHp,
        }

    return NextResponse.json({
      match_id: match.id,
      max_rounds: MAX_ROUNDS,
      timeout_at: timeoutAt.toISOString(),
      opponent_type: opponentType,
      match_kind: opponentType === 'pvp' ? matchKind : null,
      attacker: {
        id: attacker.id,
        character_name: attacker.characterName,
        class: attacker.class,
        origin: attacker.origin,
        level: attacker.level,
        avatar: attacker.avatar,
        frame: wearableFrame(attacker.portraitFrame),
        // Null = none worn: his own card shows his class's room.
        hero_hall: wornHall(attacker.heroHall, attacker.level),
        dice_nest: wornNest(attacker.diceNest),
        worn: wornP,
        gender: attacker.gender,
        max_hp: attackerMaxHp,
        current_hp: startAttackerHp,
      },
      defender: defenderPayload,
      stamina: { current: newStamina, max: attacker.maxStamina },
      // Dice combat replaced active slots; kept empty for older clients' decoders.
      actives: { p1: [], p2: [] },
      dice: wantsLive ? liveView(diceState, 'p') : publicView(diceState),
      // A live duel: the chairs and the clocks (GET /pvp/live/state). Absent otherwise.
      ...(wantsLive ? { live: { ...liveInfo(diceState, 'p', Date.now()), over: null } } : {}),
      // Null unless the monster stands above the hero: { levels, hero_blow, boss_blow } in percent.
      level_gap: levelGapView(gap),
      rune_info: runeInfoFor(loadoutP, loadoutO),
      // The duel is fought on the defender's table (DICE_3D_THROW.md §7).
      dice_table: diceTableFor({
        opponentType,
        defenderClass: defenderStats.class,
        rushRoomType: isRush ? rushRoom?.type ?? null : isDescent ? descentCombat?.kind ?? null : null,
      }),
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_ENOUGH_STAMINA') {
        return NextResponse.json({ error: 'Not enough stamina' }, { status: 400 })
      }
      if (error.message === 'NOT_ENOUGH_HP') {
        return NextResponse.json({ error: 'Not enough health to fight. Use a health potion first!' }, { status: 400 })
      }
      if (error.message === 'REVENGE_UNAVAILABLE') {
        return NextResponse.json({ error: 'Revenge is no longer available' }, { status: 409 })
      }
      if (error.message === 'REMATCH_UNAVAILABLE') {
        return NextResponse.json({ error: 'The free rematch is gone. Fight again in the Arena.', code: 'REMATCH_UNAVAILABLE' }, { status: 409 })
      }
      if (error.message === 'CHALLENGE_UNAVAILABLE') {
        return NextResponse.json({ error: 'Challenge is no longer pending' }, { status: 409 })
      }
      if (error.message === 'DRINK_GONE') {
        return NextResponse.json({ error: 'The drink has worn off. Try again.' }, { status: 409 })
      }
      if (error.message === 'DEED_GO_UNAVAILABLE') {
        return NextResponse.json({ error: 'He did not wait. Come to the place again.' }, { status: 409 })
      }
    }
    const detail = error instanceof Error ? error.message : String(error)
    const stack = error instanceof Error ? error.stack : undefined
    console.error('pvp match/start error:', detail, '\nstack:', stack)
    return NextResponse.json(
      { error: 'Failed to start match', detail },
      { status: 500 }
    )
  }
}
