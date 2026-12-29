/**
 * POST /api/world/deeds/start
 *
 * Opens a go at a spot's own business (lib/game/world-deeds.ts). While the
 * place still pays today the go costs its stamina, taken here; once it has
 * paid this account, a go is free and pays nothing. A go that is dropped keeps
 * its stamina: the price is for trying.
 *
 * A place that is a fight (the Crossroads, lib/game/deed-duel.ts) also names
 * who waits there: `rival`. The app then opens the dice duel against him with
 * /pvp/match/start { deed_session_id }, and that fight settles the go. Such a
 * place can be fought while the `world_deeds` flag is shut, for nothing.
 *
 * Your Outline (`shadow`) is such a fight against the hero's own copy.
 *
 * `notch` (1 to 10) is how hard it is played: any that is open to the account.
 * Without one (an older app) the go is paid as the first and opens nothing.
 *
 * Body:     { character_id, deed_id, notch? }
 * Response: { session_id, pays, stamina_cost, gold, xp, stamina: { current, max }, expires_at, notch, climbs, rival? }
 *           `climbs`: a win of this go opens the next notch.
 *           `stamina_cost` is what this go took; `gold` and `xp` what a clean win of it pays.
 *           `rival`: { id, character_name, class, origin, level, avatar, max_hp }, at a duel only.
 */
import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { refuseWalledGuest } from '@/lib/game/guest-bind'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { getStaminaConfig } from '@/lib/game/live-config'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import {
  DEED_FLAG, DEED_GAME_TYPE, DEED_SESSION_TTL_SEC, canClimb, climbAt, deedClimbs, deedPay, deedsPaidToday, isNotch,
  worldDeed, type DeedGo,
} from '@/lib/game/world-deeds'
import { outlineOf, pickDeedRival, RIVAL_SELECT, rivalView, type DeedRival } from '@/lib/game/deed-duel'

const ERRORS: Record<string, [number, string]> = {
  NOT_FOUND: [404, 'Character not found'],
  FORBIDDEN: [403, 'Forbidden'],
  LOCKED: [403, 'This place is not open to this hero yet'],
  NOTCH_SHUT: [409, 'This notch is not open yet'],
  NO_RIVAL: [409, 'Nobody waits there today'],
}

class OutOfStamina extends Error {
  constructor(readonly current: number, readonly required: number) {
    super('NOT_ENOUGH_STAMINA')
  }
}

export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`world-deed-start:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const walled = await refuseWalledGuest(user.id)
    if (walled) return walled

    const { character_id, deed_id, notch: asked } = (await req.json()) as {
      character_id?: string; deed_id?: string; notch?: unknown
    }
    const deed = deed_id ? worldDeed(deed_id) : undefined
    if (!character_id || !deed) {
      return NextResponse.json({ error: 'character_id and a known deed_id are required' }, { status: 400 })
    }
    if (asked != null && !isNotch(asked)) {
      return NextResponse.json({ error: 'notch must be a whole number from 1 to 10' }, { status: 400 })
    }
    // While the deeds are shut nothing is climbed: such a duel is fought as it always was.
    const wanted = isNotch(asked) && !deed.plain ? asked : undefined
    // The flag, and the stamina config warmed for calculateCurrentStamina: nothing
    // inside the transaction should have to read through the global client.
    const [open] = await Promise.all([isFeatureOpen(DEED_FLAG, user.id), getStaminaConfig()])
    // A fight needs no purse: while the deeds are shut it is fought for nothing.
    if (!open && !deed.duel) {
      return NextResponse.json({ error: 'The deeds are not open yet', code: 'DEEDS_CLOSED' }, { status: 403 })
    }

    const result = await prisma.$transaction(async (tx) => {
      const [hero] = await tx.$queryRawUnsafe<Array<{
        user_id: string; level: number; current_stamina: number; max_stamina: number; last_stamina_update: Date | null
      }>>(
        `SELECT user_id, level, current_stamina, max_stamina, last_stamina_update
           FROM characters WHERE id = $1 FOR UPDATE`,
        character_id,
      )
      if (!hero) throw new Error('NOT_FOUND')
      if (hero.user_id !== user.id) throw new Error('FORBIDDEN')
      if (hero.level < deed.level) throw new Error('LOCKED')

      const notch = open ? wanted : undefined

      // A fight: somebody has to wait there, or the go is not opened and costs nothing.
      let rival: DeedRival | null = null
      if (deed.duel) {
        if (deed.walker) {
          const self = await tx.character.findUnique({ where: { id: character_id }, select: { ...RIVAL_SELECT, userId: true } })
          rival = self && outlineOf(self)
        } else {
          rival = await pickDeedRival(tx, { id: character_id, userId: user.id, level: hero.level }, Math.random, notch)
        }
        if (!rival) throw new Error('NO_RIVAL')
      }

      // The wallet's row is the lock: two heroes cannot both open the place's paid go.
      await tx.$queryRawUnsafe(`SELECT id FROM users WHERE id = $1 FOR UPDATE`, user.id)
      const now = new Date()
      const pays = open && !(await deedsPaidToday(tx, user.id, now)).has(deed.id)
      const cost = pays ? deed.stamina : 0
      const climb = notch === undefined ? null : climbAt(await deedClimbs(tx, user.id, now), deed.id)
      if (climb && notch! > climb.open) throw new Error('NOTCH_SHUT')

      const { stamina, since } = await calculateCurrentStamina(
        hero.current_stamina, hero.max_stamina, hero.last_stamina_update ?? now,
      )
      if (stamina < cost) throw new OutOfStamina(stamina, cost)
      if (cost > 0) {
        await tx.character.update({
          where: { id: character_id },
          data: { currentStamina: stamina - cost, lastStaminaUpdate: since },
        })
      }

      // A hero is at one deed at a time: a go he left open is over.
      await tx.minigameSession.updateMany({
        where: { characterId: character_id, gameType: DEED_GAME_TYPE, status: 'pending' },
        data: { status: 'expired' },
      })
      const go: DeedGo = {
        deed: deed.id, pays, level: hero.level, stamina: cost,
        ...(notch === undefined ? {} : { notch }), ...(rival ? { rival: rival.id } : {}),
      }
      const session = await tx.minigameSession.create({
        data: {
          characterId: character_id,
          gameType: DEED_GAME_TYPE,
          status: 'pending',
          expiresAt: new Date(now.getTime() + DEED_SESSION_TTL_SEC * 1000),
          secretData: { ...go },
        },
      })
      const climbs = climb !== null && canClimb(climb, notch)
      return { session, pays, cost, notch, climbs, level: hero.level, stamina: stamina - cost, max: hero.max_stamina, rival }
    }, { maxWait: 5_000, timeout: 10_000 })

    const pay = result.pays ? deedPay(deed, result.level, 1, result.notch) : { gold: 0, xp: 0 }
    return NextResponse.json({
      session_id: result.session.id,
      pays: result.pays,
      stamina_cost: result.cost,
      gold: pay.gold,
      xp: pay.xp,
      stamina: { current: result.stamina, max: result.max },
      expires_at: result.session.expiresAt?.toISOString() ?? null,
      notch: result.notch ?? null,
      climbs: result.climbs,
      ...(result.rival ? { rival: rivalView(result.rival) } : {}),
    })
  } catch (error) {
    if (error instanceof OutOfStamina) {
      return NextResponse.json(
        { error: 'Not enough stamina', currentStamina: error.current, required: error.required },
        { status: 400 },
      )
    }
    const known = error instanceof Error ? ERRORS[error.message] : undefined
    if (known) return NextResponse.json({ error: known[1] }, { status: known[0] })
    console.error('world deeds start error:', error)
    return NextResponse.json({ error: 'Failed to start the deed' }, { status: 500 })
  }
}
