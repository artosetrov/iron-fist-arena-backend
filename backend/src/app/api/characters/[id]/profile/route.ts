import { isBotAccount, OWNER_KIND } from '@/lib/game/arena-bots'
import { arenaOdds, attributeTotals } from '@/lib/game/arena-odds'
import { courageRule } from '@/lib/game/courage'
import { loadCombatCharacter } from '@/lib/game/combat-loader'
import { diceNestByKey } from '@/lib/game/dice-nests'
import { shownHall } from '@/lib/game/hero-halls'
import { wearableFrame } from '@/lib/game/portrait-frames'
import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { calculateCurrentHp } from '@/lib/game/hp-regen'
import { rateLimit } from '@/lib/rate-limit'

export async function GET(
  req: NextRequest,
  { params }: { params: Promise<{ id: string }> }
) {
  try {
    const ip = req.headers.get('x-forwarded-for')?.split(',')[0].trim() || 'unknown'
    if (!(await rateLimit(`profile:${ip}`, 60, 60_000))) {
      return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
    }

    const { id } = await params

    const raw = await prisma.character.findUnique({
      where: { id },
      include: {
        ...OWNER_KIND,
        equipment: {
          where: { isEquipped: true },
          include: {
            item: {
              select: {
                id: true,
                catalogId: true,
                itemName: true,
                itemType: true,
                rarity: true,
                itemLevel: true,
                baseStats: true,
                specialEffect: true,
                uniquePassive: true,
                setName: true,
                imageUrl: true,
                imageKey: true,
                classRestriction: true,
                description: true,
              },
            },
          },
        },
      },
    })

    if (!raw) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    // Compute current HP with regen (public — no stamina exposed)
    const hpResult = await calculateCurrentHp(
      raw.currentHp,
      raw.maxHp,
      raw.lastHpUpdate ?? new Date()
    )

    // Map equipped items to a flat array
    const equipment = raw.equipment.map((eq) => ({
      id: eq.id,
      itemName: eq.item.itemName,
      itemType: eq.item.itemType,
      rarity: eq.item.rarity,
      itemLevel: eq.item.itemLevel,
      upgradeLevel: eq.upgradeLevel,
      equippedSlot: eq.equippedSlot,
      baseStats: eq.item.baseStats,
      rolledStats: eq.rolledStats,
      specialEffect: eq.item.specialEffect,
      uniquePassive: eq.item.uniquePassive,
      setName: eq.item.setName,
      imageUrl: eq.item.imageUrl,
      imageKey: eq.item.imageKey,
      durability: eq.durability,
      maxDurability: eq.maxDurability,
    }))

    // Whose hero is looking: the page opens on the comparison of the two.
    const versus = req.nextUrl.searchParams.get('versus')
    const odds = versus && versus !== id
      ? await Promise.all([
          loadCombatCharacter(versus), loadCombatCharacter(id),
          prisma.character.findUnique({ where: { id: versus }, select: { userId: true } }).then((owner) => owner && courageRule(owner.userId)),
        ]).then(async ([me, him, brave]) => ({
          ...(await arenaOdds(me, him, brave)),
          // Both whole, or the page sets his attack with gear beside his strength without it.
          yours: attributeTotals(me),
          his: attributeTotals(him),
        })).catch(() => null)
      : null

    const profile = {
      id: raw.id,
      characterName: raw.characterName,
      isBot: isBotAccount(raw.user),
      class: raw.class,
      origin: raw.origin,
      gender: raw.gender,
      avatar: raw.avatar,
      level: raw.level,
      // The room his card shows (by level, or the one he wears).
      heroHall: shownHall(raw.heroHall, raw.level),
      portraitFrame: wearableFrame(raw.portraitFrame),
      // The nest he laid round his dice, by name; null = his hall's.
      diceNestName: diceNestByKey(raw.diceNest ?? '')?.name ?? null,
      prestigeLevel: raw.prestigeLevel,
      // HP
      currentHp: hpResult.hp,
      maxHp: raw.maxHp,
      // PvP
      pvpRating: raw.pvpRating,
      pvpWins: raw.pvpWins,
      pvpLosses: raw.pvpLosses,
      pvpWinStreak: raw.pvpWinStreak,
      // Base stats
      str: raw.str,
      agi: raw.agi,
      vit: raw.vit,
      end: raw.end,
      int: raw.int,
      wis: raw.wis,
      luk: raw.luk,
      cha: raw.cha,
      // Derived
      armor: raw.armor,
      magicResist: raw.magicResist,
      // Stance is deliberately NOT returned. This endpoint is unauthenticated
      // and the persisted stance decides every async fight: with both
      // fighters' zones fixed for the whole match, a player who reads the
      // opponent's stance here and sets the counter wins ~87% of the time at
      // identical gear (2026-10-14 audit). No client screen rendered it; iOS
      // decodes it as optional.
      // Equipment
      equipment,
      ...(odds ? { odds } : {}),
    }

    return NextResponse.json({ profile })
  } catch (error) {
    console.error('public profile error:', error)
    return NextResponse.json(
      { error: 'Failed to fetch profile' },
      { status: 500 }
    )
  }
}
