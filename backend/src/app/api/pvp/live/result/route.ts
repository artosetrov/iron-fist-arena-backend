import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { loadLiveMatch } from '@/lib/game/dice-match'
import { pvpMatchKind } from '@/lib/game/pvp-match-kind'

/** After this long a settled duel is told without the letter's numbers. */
const LETTER_WAIT_MS = 6_000

const HERO = {
  id: true, characterName: true, class: true, origin: true, level: true, avatar: true, currentHp: true,
} as const

interface LetterBody {
  matchId?: string
  goldReward?: number
  xpReward?: number
  ratingBefore?: number
  ratingAfter?: number
}

/** What the fighter's own letter about this duel says he got (lib/game/battle-mail.ts). */
async function letterAbout(characterId: string, matchId: string): Promise<LetterBody | null> {
  const mail = await prisma.mailMessage.findFirst({
    where: {
      senderType: 'arena_result',
      body: { contains: matchId },
      recipients: { some: { characterId } },
    },
    select: { body: true },
    orderBy: { createdAt: 'desc' },
  })
  if (!mail) return null
  try {
    const body = JSON.parse(mail.body) as LetterBody
    return body.matchId === matchId ? body : null
  } catch {
    return null
  }
}

/**
 * POST /api/pvp/live/result — how a live duel ended, for either fighter.
 *
 * /pvp/match/complete settles a duel and answers its owner. The fighter in the
 * far seat reads his own side here (and so does the owner when the far seat
 * settled first). Nothing is paid by this route: it reads what was settled.
 *
 * Body: { match_id }
 * Returns: { pending: true } while the duel is not settled or its letter is on
 * the way; then the CombatData of /pvp/match/complete, the caller as `player`.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`live-result:${user.id}`, 40, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = await req.json().catch(() => null)
    const loaded = await loadLiveMatch(user.id, body?.match_id)
    if (!loaded.ok) return loaded.res
    const { match, state, seat } = loaded
    if (match.status === 'in_progress') return NextResponse.json({ pending: true })

    const heroes = await prisma.character.findMany({
      where: { id: { in: [match.player1Id, ...(match.player2Id ? [match.player2Id] : [])] } },
      select: HERO,
    })
    const owner = heroes.find((h) => h.id === match.player1Id)
    const guest = heroes.find((h) => h.id === match.player2Id)
    if (!owner || !guest) return NextResponse.json({ error: 'Fighters not found' }, { status: 409 })
    const [me, rival] = seat === 'p' ? [owner, guest] : [guest, owner]
    const [mySide, rivalSide] = seat === 'p' ? [state.p, state.o] : [state.o, state.p]

    const kind = pvpMatchKind(match.matchType, match.isRevenge)
    const iWon = match.winnerId === me.id
    let ratingBefore = seat === 'p' ? match.player1RatingBefore : match.player2RatingBefore
    let ratingAfter = seat === 'p' ? match.player1RatingAfter : match.player2RatingAfter
    let gold = 0
    let xp = 0
    // A friendly duel pays nothing, and a table its owner walked out of pays nobody:
    // only a duel fought to the end has a letter with numbers in it.
    if (kind !== 'friendly' && state.finished) {
      const letter = await letterAbout(me.id, match.id)
      if (letter) {
        gold = letter.goldReward ?? 0
        xp = letter.xpReward ?? 0
        ratingBefore = letter.ratingBefore ?? ratingBefore
        ratingAfter = letter.ratingAfter ?? ratingAfter
      } else if (Date.now() - match.updatedAt.getTime() < LETTER_WAIT_MS) {
        return NextResponse.json({ pending: true })
      } else if (iWon) {
        // The row keeps the winner's pay (/pvp/match/complete).
        gold = match.goldReward
        xp = match.xpReward
      }
    }

    const combatLog = Array.isArray(match.combatLog) ? match.combatLog : []
    return NextResponse.json({
      player: {
        id: me.id, character_name: me.characterName, class: me.class, origin: me.origin, level: me.level,
        max_hp: mySide.maxHp, current_hp: me.currentHp, avatar: me.avatar,
      },
      enemy: {
        id: rival.id, character_name: rival.characterName, class: rival.class, origin: rival.origin, level: rival.level,
        max_hp: rivalSide.maxHp, current_hp: Math.max(0, rivalSide.hp), avatar: rival.avatar, is_bot: false,
      },
      combat_log: combatLog,
      result: {
        is_win: iWon, winner_id: match.winnerId,
        gold_reward: gold, xp_reward: xp,
        turns_taken: match.turnsTaken, rating_change: ratingAfter - ratingBefore,
        rating_before: ratingBefore, rating_after: ratingAfter,
        first_win_bonus: false, leveled_up: false,
      },
      post_combat_hp: { player: me.currentHp, enemy: Math.max(0, rivalSide.hp) },
      rewards: { gold, xp },
      activeEvents: [],
      loot: [],
      // "challenge" keeps the Guild Hall button on the result screen, as /pvp/match/complete answers.
      source: 'challenge',
      match_kind: kind,
      opponent_type: 'pvp',
      matchId: match.id,
      durability_changes: [],
    })
  } catch (error) {
    console.error('pvp live/result error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
