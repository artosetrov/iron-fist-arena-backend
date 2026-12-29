import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { attributeTotals } from '@/lib/game/arena-odds'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import { shownHall } from '@/lib/game/hero-halls'
import { calculateCurrentHp } from '@/lib/game/hp-regen'
import { calculateCurrentStamina } from '@/lib/game/stamina'
import { xpToNextLevel } from '@/lib/game/balance'

/** Who the admin panel lets in (admin/src/lib/auth.ts checks it again itself). */
const STAFF = ['admin', 'moderator', 'developer']

/**
 * GET /api/site/heroes — the caller's own heroes for the page skargath.com/hero.
 *
 * Read only: it writes nothing, not even HP and stamina it regenerates for the
 * answer, and creates no account for a stranger. One of the two routes the site
 * may call with a token (`SITE_PATHS` in src/lib/cors.ts).
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    if (!(await rateLimit(`site-heroes:${user.id}`, 20, 60_000))) {
      return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
    }

    const [account, rows] = await Promise.all([
      prisma.user.findUnique({
        where: { id: user.id },
        select: { username: true, role: true, gold: true, gems: true },
      }),
      prisma.character.findMany({
        where: { userId: user.id },
        orderBy: [{ level: 'desc' }, { createdAt: 'asc' }],
        include: {
          equipment: {
            where: { isEquipped: true },
            select: {
              equippedSlot: true,
              upgradeLevel: true,
              item: {
                select: { itemName: true, itemType: true, rarity: true, itemLevel: true, imageKey: true, imageUrl: true },
              },
            },
          },
        },
      }),
    ])
    if (!account) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

    const heroes = await Promise.all(rows.map(async (c) => {
      const now = new Date()
      const [hp, stamina, fighter] = await Promise.all([
        calculateCurrentHp(c.currentHp, c.maxHp, c.lastHpUpdate ?? now),
        calculateCurrentStamina(c.currentStamina, c.maxStamina, c.lastStaminaUpdate ?? now),
        loadCombatCharacter(c.id),
      ])
      return {
        id: c.id,
        name: c.characterName,
        class: c.class,
        origin: c.origin,
        avatar: c.avatar,
        hall: shownHall(c.heroHall, c.level),
        level: c.level,
        prestige: c.prestigeLevel,
        xp: c.currentXp,
        xpNext: xpToNextLevel(c.level),
        hp: hp.hp,
        maxHp: c.maxHp,
        stamina: stamina.stamina,
        maxStamina: c.maxStamina,
        armor: c.armor,
        magicResist: c.magicResist,
        rating: c.pvpRating,
        wins: c.pvpWins,
        losses: c.pvpLosses,
        streak: c.pvpWinStreak,
        // With the worn gear and talents: what he fights with.
        attributes: attributeTotals(fighter),
        gear: c.equipment.map((e) => ({
          slot: e.equippedSlot,
          name: e.item.itemName,
          type: e.item.itemType,
          rarity: e.item.rarity,
          level: e.item.itemLevel,
          upgrade: e.upgradeLevel,
          imageKey: e.item.imageKey,
          imageUrl: e.item.imageUrl,
        })),
      }
    }))

    const res = NextResponse.json({
      account: {
        name: account.username,
        gold: account.gold,
        gems: account.gems,
        staff: STAFF.includes(account.role),
      },
      heroes,
    })
    res.headers.set('Cache-Control', 'private, no-store')
    return res
  } catch (error) {
    console.error('GET /api/site/heroes error:', error)
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 })
  }
}
