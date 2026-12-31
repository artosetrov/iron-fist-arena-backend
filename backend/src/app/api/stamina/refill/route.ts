import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import { getStaminaConfig, getGemCostsConfig, getStaminaRefillDRConfig } from '@/lib/game/live-config'
import { firstEverRefillCost, staminaRefillGemCost, staminaRefillQuote } from '@/lib/game/balance'
import { currentDailyValue } from '@/lib/game/daily-counter'
import { walletNote } from '@/lib/wallet-ledger'
import { track as trackAnalytics } from '@/lib/analytics'

/**
 * Whether the account has ever refilled, with any of its heroes. The wallet
 * ledger knows since 2026-12-27; a refill from before it does not count.
 */
async function hasRefilledBefore(db: Pick<typeof prisma, 'walletLedger'>, userId: string): Promise<boolean> {
  const row = await db.walletLedger.findFirst({
    where: { userId, reason: 'stamina_refill' },
    select: { id: true },
  })
  return row !== null
}

/**
 * GET /api/stamina/refill?character_id=
 * What the next refill of the day costs: the app asks before it takes the gems.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`stamina-refill-look:${user.id}`, 30, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) return NextResponse.json({ error: 'character_id is required' }, { status: 400 })

    const [hero, gemCosts, refills, refilledBefore] = await Promise.all([
      prisma.character.findFirst({
        where: { id: characterId, userId: user.id },
        select: { staminaRefillsToday: true, staminaRefillsDate: true, user: { select: { gems: true } } },
      }),
      getGemCostsConfig(),
      getStaminaRefillDRConfig(),
      hasRefilledBefore(prisma, user.id),
    ])
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })

    const used = currentDailyValue(hero.staminaRefillsToday, hero.staminaRefillsDate, new Date())
    const quote = staminaRefillQuote(gemCosts.STAMINA_REFILL, used, refills)
    const offer = firstEverRefillCost(gemCosts.STAMINA_REFILL_FIRST_EVER, quote.cost, used, refilledBefore)
    const shown = offer ?? quote.cost
    if (shown !== null) {
      trackAnalytics({
        name: 'offer_seen', userId: user.id, characterId,
        offer: offer === null ? 'stamina_refill' : 'stamina_refill_first', price: shown, currency: 'gems', canPay: hero.user.gems >= shown,
      })
    }
    return NextResponse.json({
      cost: offer ?? quote.cost,
      // The usual price beside the first refill's; null when there is no offer.
      regular_cost: offer === null ? null : quote.cost,
      next_cost: quote.nextCost,
      left: quote.left,
      gems: hero.user.gems,
    })
  } catch (error) {
    console.error('stamina refill look error:', error)
    return NextResponse.json({ error: 'Failed to look at the refill' }, { status: 500 })
  }
}

/**
 * POST /api/stamina/refill
 * Body: { character_id, expected_cost? }
 * Fully restores stamina. The Nth refill of the day costs more than the one
 * before it. `expected_cost` is what the app showed: if the price is another,
 * nothing is taken (409 PRICE_CHANGED). An app that sends none only ever showed
 * the day's first price, so it pays that (as the large potion does, R7.4).
 * The account's first refill ever is cheaper (`firstEverRefillCost`), in any app.
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  if (!(await rateLimit(`stamina-refill:${user.id}`, 5, 10_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }

  // Live: admin stamina_refill_dr.* (was a phantom key before AUDIT-2026-10-13 H7).
  // Resolved outside try so the cap is available to the 429 response below.
  const STAMINA_REFILL_DR = await getStaminaRefillDRConfig()
  let required: number | undefined

  try {
    const [STAMINA, GEM_COSTS] = await Promise.all([
      getStaminaConfig(),
      getGemCostsConfig(),
    ])
    const BASE_GEMS_PER_REFILL = GEM_COSTS.STAMINA_REFILL

    const body = await req.json()
    const { character_id, expected_cost } = body
    const showedCost = typeof expected_cost === 'number' ? expected_cost : null

    if (!character_id) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    // Use interactive transaction with row-level locks to prevent TOCTOU
    const result = await prisma.$transaction(async (tx) => {
      // Lock both user and character rows
      const [userRecord] = await tx.$queryRawUnsafe<Array<{ id: string; gems: number }>>(
        `SELECT id, gems FROM users WHERE id = $1 FOR UPDATE`,
        user.id
      )

      const [character] = await tx.$queryRawUnsafe<Array<{
        id: string; user_id: string; current_stamina: number;
        max_stamina: number; last_stamina_update: Date | null;
        stamina_refills_today: number; stamina_refills_date: Date | null;
      }>>(
        `SELECT id, user_id, current_stamina, max_stamina, last_stamina_update,
                stamina_refills_today, stamina_refills_date
         FROM characters WHERE id = $1 FOR UPDATE`,
        character_id
      )

      if (!character) throw new Error('NOT_FOUND')
      if (character.user_id !== user.id) throw new Error('FORBIDDEN')

      const staminaResult = await calculateCurrentStamina(
        character.current_stamina,
        character.max_stamina,
        character.last_stamina_update ?? new Date()
      )

      if (staminaResult.stamina >= STAMINA.MAX) throw new Error('STAMINA_FULL')

      const now = new Date()

      // W3.D4 — stamina refill diminishing returns + hard daily cap.
      // Lazy reset: if the stored date is not today, the counter is effectively 0.
      const refillsUsedToday = currentDailyValue(
        character.stamina_refills_today,
        character.stamina_refills_date,
        now,
      )

      const dayCost = staminaRefillGemCost(BASE_GEMS_PER_REFILL, refillsUsedToday, STAMINA_REFILL_DR)
      if (dayCost === null) throw new Error('REFILL_CAP_REACHED')
      // Read under the user's lock: two heroes at once can't both be the first.
      const offer = firstEverRefillCost(
        GEM_COSTS.STAMINA_REFILL_FIRST_EVER, dayCost, refillsUsedToday, await hasRefilledBefore(tx, user.id),
      )
      if (showedCost !== null && showedCost !== (offer ?? dayCost)) throw new Error('PRICE_CHANGED')
      const dynamicCost = offer ?? (showedCost === null
        ? staminaRefillGemCost(BASE_GEMS_PER_REFILL, 0, STAMINA_REFILL_DR) ?? dayCost
        : dayCost)
      required = dynamicCost
      if (!userRecord || userRecord.gems < dynamicCost) throw new Error('NOT_ENOUGH_GEMS')

      await tx.user.update({
        where: { id: user.id },
        data: { gems: { decrement: dynamicCost }, ...walletNote('stamina_refill', character_id) },
      })

      await tx.character.update({
        where: { id: character_id },
        data: {
          currentStamina: STAMINA.MAX,
          lastStaminaUpdate: now,
          staminaRefillsToday: refillsUsedToday + 1,
          staminaRefillsDate: now,
        },
      })

      return {
        staminaBefore: staminaResult.stamina,
        gemsRemaining: userRecord.gems - dynamicCost,
        refillIndex: refillsUsedToday + 1,
        cost: dynamicCost,
      }
    })

    return NextResponse.json({
      stamina: { before: result.staminaBefore, after: STAMINA.MAX, max: STAMINA.MAX },
      gems_spent: result.cost,
      gems_remaining: result.gemsRemaining,
      refill_index: result.refillIndex,
      daily_cap: STAMINA_REFILL_DR.DAILY_CAP,
    })
  } catch (error) {
    if (error instanceof Error) {
      if (error.message === 'NOT_FOUND') return NextResponse.json({ error: 'Character not found' }, { status: 404 })
      if (error.message === 'FORBIDDEN') return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
      if (error.message === 'STAMINA_FULL') return NextResponse.json({ error: 'Stamina is already full' }, { status: 400 })
      if (error.message === 'REFILL_CAP_REACHED') {
        return NextResponse.json(
          { error: 'Daily refill cap reached', cap: STAMINA_REFILL_DR.DAILY_CAP },
          { status: 429 },
        )
      }
      if (error.message === 'PRICE_CHANGED') {
        return NextResponse.json({ error: 'The price has changed. Look again.', code: 'PRICE_CHANGED' }, { status: 409 })
      }
      if (error.message === 'NOT_ENOUGH_GEMS') {
        return NextResponse.json({ error: 'Not enough gems', required }, { status: 400 })
      }
    }
    console.error('stamina refill error:', error)
    return NextResponse.json({ error: 'Failed to refill stamina' }, { status: 500 })
  }
}
