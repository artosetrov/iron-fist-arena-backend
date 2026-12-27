/**
 * POST /api/world/deeds/finish
 *
 * Ends a go at a spot's own business and pays it (lib/game/world-deeds.ts).
 * The app reports whether it was won and how well (`share`, 1 is a clean win);
 * the server bounds the share and pays the place's gold and XP once per UTC day
 * per account. A lost go, or a win at a place that has already paid, pays
 * nothing.
 *
 * Safe to repeat: a go that was already settled answers with the same payout,
 * so a lost response never costs the player a reward. While the `world_deeds`
 * flag is shut nothing is settled: shutting it stops every payout at once.
 *
 * Body:     { character_id, session_id, win, share? }
 * Response: { paid, deed_gold, deed_xp, gold, xp, leveled_up, new_level,
 *             stat_points_awarded, passive_points_awarded }
 */
import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { invalidatePassiveCache, invalidateSkillCache } from '@/lib/game/combat-loader'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import type { LevelUpResult } from '@/lib/game/progression'
import { grantRewardEntries } from '@/lib/game/reward-grants'
import {
  DEED_FLAG, DEED_GAME_TYPE, deedPay, deedShare, deedsPaidToday, parseDeedGo, worldDeed,
} from '@/lib/game/world-deeds'

interface FinishBody {
  character_id?: string
  session_id?: string
  win?: boolean
  share?: number
}

const ERRORS: Record<string, [number, string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
  NO_DEED: [404, 'Deed not found'],
  DEED_CLOSED: [409, 'This deed is over'],
}

/** A go that is over: what it paid is kept in its own row. */
const SETTLED = new Set(['claimed', 'played', 'lost'])

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`world-deed-finish:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const body = (await req.json()) as FinishBody
    const { character_id, session_id } = body
    if (!character_id || !session_id || typeof body.win !== 'boolean') {
      return NextResponse.json({ error: 'character_id, session_id and win are required' }, { status: 400 })
    }
    const won = body.win
    if (!(await isFeatureOpen(DEED_FLAG, user.id))) {
      return NextResponse.json({ error: 'The deeds are not open yet', code: 'DEEDS_CLOSED' }, { status: 403 })
    }

    const result = await prisma.$transaction(async (tx) => {
      // One go of a hero settles at a time.
      await tx.$queryRawUnsafe(`SELECT id FROM characters WHERE id = $1 FOR UPDATE`, character_id)
      const hero = await tx.character.findUnique({
        where: { id: character_id },
        select: { userId: true },
      })
      if (!hero) throw new Error('NOT_FOUND')
      if (hero.userId !== user.id) throw new Error('FORBIDDEN')

      const go = await tx.minigameSession.findUnique({ where: { id: session_id } })
      const promised = go?.gameType === DEED_GAME_TYPE ? parseDeedGo(go.secretData) : null
      const deed = promised ? worldDeed(promised.deed) : undefined
      if (!go || go.characterId !== character_id || !promised || !deed) throw new Error('NO_DEED')

      let paid = { gold: 0, xp: 0 }
      let levelUp: LevelUpResult | null = null
      if (SETTLED.has(go.status)) {
        const saved = go.result as { xp?: number } | null
        paid = { gold: go.claimedGold ?? 0, xp: saved?.xp ?? 0 }
      } else {
        const now = new Date()
        if (go.status !== 'pending' || (go.expiresAt && go.expiresAt < now)) throw new Error('DEED_CLOSED')

        // The wallet's row is the lock: the place pays one of the account's heroes a day.
        await tx.$queryRawUnsafe(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, user.id)
        const pays = won && promised.pays && !(await deedsPaidToday(tx, user.id, now)).has(deed.id)
        if (pays) {
          paid = deedPay(deed, promised.level, deedShare(body.share))
          const granted = await grantRewardEntries(tx, {
            userId: user.id,
            characterId: character_id,
            rewards: [
              { type: 'gold', quantity: paid.gold },
              { type: 'xp', quantity: paid.xp },
            ],
          })
          levelUp = granted.levelUpResult
        }
        await tx.minigameSession.update({
          where: { id: go.id },
          data: {
            status: pays ? 'claimed' : won ? 'played' : 'lost',
            claimedGold: paid.gold,
            claimedAt: now,
            result: { win: won, share: deedShare(body.share), xp: paid.xp },
          },
        })
      }

      // What the hero has now, for the app's counters (a level-up moves the XP).
      const wallet = await tx.user.findUniqueOrThrow({ where: { id: user.id }, select: { gold: true } })
      const after = await tx.character.findUniqueOrThrow({ where: { id: character_id }, select: { currentXp: true } })
      return { paid, levelUp, gold: wallet.gold, xp: after.currentXp }
    }, { maxWait: 5_000, timeout: 10_000 })

    // The reward is committed: a cache that would not clear must not turn it into an error.
    if (result.levelUp?.leveledUp) {
      try {
        await invalidateSkillCache(character_id)
        await invalidatePassiveCache(character_id)
      } catch (error) {
        console.error('world deeds finish: cache not cleared after level up:', error)
      }
    }

    return NextResponse.json({
      paid: result.paid.gold > 0 || result.paid.xp > 0,
      deed_gold: result.paid.gold,
      deed_xp: result.paid.xp,
      gold: result.gold,
      xp: result.xp,
      leveled_up: result.levelUp?.leveledUp ?? false,
      new_level: result.levelUp?.newLevel,
      stat_points_awarded: result.levelUp?.statPointsAwarded,
      passive_points_awarded: result.levelUp?.passivePointsAwarded,
    })
  } catch (error) {
    const known = error instanceof Error ? ERRORS[error.message] : undefined
    if (known) return NextResponse.json({ error: known[1] }, { status: known[0] })
    console.error('world deeds finish error:', error)
    return NextResponse.json({ error: 'Failed to settle the deed' }, { status: 500 })
  }
}
