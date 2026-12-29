import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { isBotAccount, OWNER_KIND } from '@/lib/game/arena-bots'
import { courageOfMatch } from '@/lib/game/courage'
import { prisma } from '@/lib/prisma'
import { DEED_MATCH_TYPE } from '@/lib/game/deed-duel'

const DEFAULT_LIMIT = 20
const MAX_LIMIT = 100

/** A starter bot has no character row; who it was is kept on the match. */
function botOpponent(snapshot: unknown) {
  if (!snapshot || typeof snapshot !== 'object') return null
  const bot = snapshot as Record<string, unknown>
  if (typeof bot.id !== 'string' || typeof bot.character_name !== 'string' || typeof bot.class !== 'string') return null
  return {
    id: bot.id,
    characterName: bot.character_name,
    class: bot.class,
    level: typeof bot.level === 'number' ? bot.level : 1,
    avatar: typeof bot.avatar === 'string' ? bot.avatar : null,
  }
}

export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    const limitParam = req.nextUrl.searchParams.get('limit')
    // A new hero's first three fights are against bots, so without them the tab
    // said "no history" next to a 3-0 record. Opt-in: older builds offer everyone
    // in this list as an ally and open his profile, and a bot has neither.
    const includeBots = req.nextUrl.searchParams.get('include_bots') === '1'

    if (!characterId) {
      return NextResponse.json(
        { error: 'character_id is required' },
        { status: 400 }
      )
    }

    const character = await prisma.character.findUnique({
      where: { id: characterId },
      select: { userId: true },
    })

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    if (character.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    const limit = Math.min(
      Math.max(1, parseInt(limitParam ?? '', 10) || DEFAULT_LIMIT),
      MAX_LIMIT
    )

    const matches = await prisma.pvpMatch.findMany({
      where: {
        AND: [
          { OR: [{ player1Id: characterId }, { player2Id: characterId }] },
          // Interactive fights are written as 'in_progress' with no winner on
          // /pvp/match/start — listing them read as a loss ("beat you 5m ago").
          // Legacy rows may carry a NULL status; they are finished fights.
          { OR: [{ status: null }, { status: { not: 'in_progress' } }] },
          // Arena fights only. Dungeon and Descent fights share the table: they
          // were dropped after the query and ate places in the page.
          { OR: [{ player2Id: { not: null } }, ...(includeBots ? [{ opponentType: 'bot' }] : [])] },
          // The Crossroads has no witnesses: neither side finds that fight here.
          { matchType: { not: DEED_MATCH_TYPE } },
        ],
      },
      orderBy: { playedAt: 'desc' },
      take: limit,
      include: {
        player1: {
          select: { id: true, characterName: true, class: true, level: true, avatar: true, ...OWNER_KIND },
        },
        player2: {
          select: { id: true, characterName: true, class: true, level: true, avatar: true, ...OWNER_KIND },
        },
      },
    })

    // Shape the response to indicate win/loss from this character's perspective
    const history = matches.flatMap((match) => {
      const isPlayer1 = match.player1Id === characterId
      const hero = isPlayer1 ? match.player2 : match.player1
      const opponent =
        hero ??
        (includeBots && match.opponentType === 'bot' ? botOpponent(match.opponentSnapshot) : null)
      if (!opponent) {
        return []
      }

      const brave = courageOfMatch(match.interactiveActives)
      const won = match.winnerId === characterId
      const ratingBefore = isPlayer1
        ? match.player1RatingBefore
        : match.player2RatingBefore
      const ratingAfter = isPlayer1
        ? match.player1RatingAfter
        : match.player2RatingAfter

      return [{
        matchId: match.id,
        opponent: {
          id: opponent.id,
          name: opponent.characterName,
          class: opponent.class,
          level: opponent.level,
          avatar: opponent.avatar,
          // A generated rival carries no account: he is a bot by his kind.
          isBot: hero ? isBotAccount(hero.user) : match.opponentType === 'bot',
        },
        won,
        ratingBefore,
        ratingAfter,
        ratingChange: ratingAfter - ratingBefore,
        goldReward: match.goldReward,
        xpReward: match.xpReward,
        turnsTaken: match.turnsTaken,
        matchType: match.matchType,
        isRevenge: match.isRevenge,
        // The one who called fought with Courage: both sides are told. `mine`: it was this hero.
        courage: brave ? { ...brave, mine: isPlayer1 } : null,
        playedAt: match.playedAt,
      }]
    })

    return NextResponse.json({
      history,
      total: history.length,
      characterId,
    })
  } catch (error) {
    console.error('pvp history error:', error)
    return NextResponse.json(
      { error: 'Failed to fetch PvP history' },
      { status: 500 }
    )
  }
}
