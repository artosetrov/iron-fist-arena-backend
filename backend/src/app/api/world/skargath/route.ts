/**
 * GET /api/world/skargath?character_id=…
 *
 * What the lair's lock shows this hero (lib/game/skargath/raid.ts).
 *
 * Response: { open, level, unlocked, bones: [little finger, ring, middle, forefinger, thumb], wins_left, owned, throne_open }
 *           `open: false` alone while the `skargath_raid` flag keeps the lair shut.
 *           `owned`: catalog ids of the Hide he has.
 *           `throne_open`: false while Nyxul keeps the thumb for Malachar (skargath/fingers.ts).
 */
import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { rateLimit } from '@/lib/rate-limit'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { isThroneOpen } from '@/lib/game/skargath/fingers'
import { RAID_FLAG, RAID_LEVEL, TEST_BONES_FLAG, bonesShown, ownedHide } from '@/lib/game/skargath/raid'

export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`skargath-lair:${user.id}`, 60, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    const [open, testBones] = await Promise.all([isFeatureOpen(RAID_FLAG, user.id), isFeatureOpen(TEST_BONES_FLAG, user.id)])
    if (!open) return NextResponse.json({ open: false })

    const hero = await prisma.character.findUnique({
      where: { id: characterId }, select: { userId: true, level: true, skargathHand: true },
    })
    if (!hero) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (hero.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    const hand = hero.skargathHand
    return NextResponse.json({
      open: true,
      level: RAID_LEVEL,
      unlocked: hero.level >= RAID_LEVEL,
      bones: bonesShown(hand, testBones),
      wins_left: hand?.winsLeft ?? 0,
      owned: [...(await ownedHide(prisma, characterId, user.id))],
      throne_open: await isThroneOpen(prisma),
    })
  } catch (error) {
    console.error('skargath lair error:', error)
    return NextResponse.json({ error: 'Something went wrong' }, { status: 500 })
  }
}
