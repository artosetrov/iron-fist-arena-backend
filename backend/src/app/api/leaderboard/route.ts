import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { cacheGet, cacheSet } from '@/lib/cache'
import { rateLimit } from '@/lib/rate-limit'
// W3.D5 — BAL-05 ladder: 8 tiers × 3 divisions + Master + GM + Challenger
import { tierFromRating } from '@/lib/game/tier'
import { getPvpLadderRanges } from '@/lib/game/live-config'
import { RANKED_ACCOUNTS, RANKED_HEROES } from '@/lib/game/test-heroes'
import { isBotAccount, OWNER_KIND } from '@/lib/game/arena-bots'
import { shownHall } from '@/lib/game/hero-halls'
import { wearableFrame } from '@/lib/game/portrait-frames'

const LEADERBOARD_CACHE_TTL = 60 * 1000 // 60 seconds

export async function GET(req: NextRequest) {
  try {
    const ip = req.headers.get('x-forwarded-for')?.split(',')[0].trim() || 'unknown'
    if (!(await rateLimit(`leaderboard:${ip}`, 30, 60_000))) {
      return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
    }

    const limitParam = req.nextUrl.searchParams.get('limit')
    const limit = Math.min(Math.max(parseInt(limitParam || '100', 10) || 100, 1), 500)

    // Check cache first — leaderboard is the same for all users
    const cacheKey = `leaderboard:${limit}`
    const cached = await cacheGet<object>(cacheKey)
    if (cached) return NextResponse.json(cached)

    const baseSelect = { id: true, characterName: true, class: true, pvpRating: true, level: true, avatar: true, heroHall: true, portraitFrame: true, ...OWNER_KIND }

    // Tier floors are live-configurable (admin balance panel → `pvp_ranks.*`),
    // so the ladder is resolved per request rather than read off the frozen
    // table. It joins the parallel block: on a config-cache miss it is another
    // round trip, and there is no reason to serialize it ahead of the queries.
    const [ladder, byRating, byLevel, byGold] = await Promise.all([
      getPvpLadderRanges(),
      prisma.character.findMany({ where: RANKED_HEROES, select: baseSelect, orderBy: { pvpRating: 'desc' }, take: limit }),
      prisma.character.findMany({ where: RANKED_HEROES, select: baseSelect, orderBy: { level: 'desc' }, take: limit }),
      prisma.user.findMany({ where: RANKED_ACCOUNTS, select: { id: true, gold: true }, orderBy: { gold: 'desc' }, take: limit }),
    ])

    // Fetch character data for gold leaderboard (we have user IDs)
    const goldUserIds = byGold.map(u => u.id)
    const goldCharacters = await prisma.character.findMany({
      where: { userId: { in: goldUserIds } },
      // W3.D5 — include pvpRating so we can surface the TierBadge on the gold list too.
      select: { id: true, characterName: true, class: true, avatar: true, level: true, userId: true, pvpRating: true, heroHall: true, portraitFrame: true, ...OWNER_KIND },
    })

    // W3.D5 — BAL-05: resolve tier server-side using rating + leaderboard rank
    // so iOS can render a TierBadge without duplicating the ladder math.
    // Challenger is a top-N cutoff by absolute rank, so we must know the rank
    // before resolving the tier — that's why this runs inside `mapEntry`.
    const mapEntry = (c: typeof byRating[0] & { gold?: number }, i: number, valueKey: 'pvpRating' | 'level') => {
      const rank = i + 1
      // Tier is computed from actual pvpRating (not from the `value` slot, which
      // might be `level` for the level leaderboard). This keeps the badge
      // semantically stable across all sort orders.
      const info = tierFromRating(c.pvpRating, valueKey === 'pvpRating' ? rank : undefined, ladder)
      return {
        characterId: c.id,
        characterName: c.characterName,
        class: c.class,
        avatar: c.avatar,
        // What he wears is for everyone to see: his room and his frame.
        heroHall: shownHall(c.heroHall, c.level),
        portraitFrame: wearableFrame(c.portraitFrame),
        isBot: isBotAccount(c.user),
        level: c.level,
        value: c[valueKey as keyof typeof c],
        rank,
        tierKey: info.tier,
        division: info.division,
        tierLabel: info.label,
      }
    }

    const mapGoldEntry = (user: typeof byGold[0], char: typeof goldCharacters[0] | undefined, i: number) => {
      // Gold list: tier reflects the character's actual PvP rating, not their
      // rank within the gold list (so Challenger is never awarded here — it
      // would be misleading: that's the rating list's job).
      const info = char ? tierFromRating(char.pvpRating, undefined, ladder) : null
      return {
        characterId: char?.id || '',
        characterName: char?.characterName || `User ${user.id.slice(0, 8)}`,
        class: char?.class || 'unknown',
        avatar: char?.avatar || 'default',
        heroHall: char ? shownHall(char.heroHall, char.level) : null,
        portraitFrame: wearableFrame(char?.portraitFrame),
        isBot: isBotAccount(char?.user),
        level: char?.level || 0,
        value: user.gold,
        rank: i + 1,
        tierKey: info?.tier ?? null,
        division: info?.division ?? null,
        tierLabel: info?.label ?? null,
      }
    }

    const result = {
      rating: byRating.map((c, i) => mapEntry(c, i, 'pvpRating')),
      level: byLevel.map((c, i) => mapEntry(c, i, 'level')),
      gold: byGold.map((u, i) => {
        const char = goldCharacters.find(c => c.userId === u.id)
        return mapGoldEntry(u, char, i)
      }),
    }

    await cacheSet(cacheKey, result, LEADERBOARD_CACHE_TTL)
    return NextResponse.json(result)
  } catch (error) {
    console.error('leaderboard error:', error)
    return NextResponse.json({ error: 'Failed to fetch leaderboard' }, { status: 500 })
  }
}
