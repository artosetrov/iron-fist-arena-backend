import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { BOT_TAKES_NO_ALLIES, guildHero, isBotAccount, OWNER_KIND } from '@/lib/game/arena-bots'
import { prisma } from '@/lib/prisma'
import { isBlockedPair } from '@/lib/game/blocks'

const MAX_FRIENDS = 50
const MAX_REQUESTS_PER_DAY = 20

/**
 * GET /api/social/friends?character_id=xxx
 * Returns friends list + pending requests for the character.
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    if (!characterId) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    const character = await prisma.character.findUnique({
      where: { id: characterId },
      select: { id: true, userId: true },
    })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    // Fetch all friendships involving this character
    const [sent, received] = await Promise.all([
      prisma.friendship.findMany({
        where: { userId: characterId, status: { in: ['accepted', 'pending'] } },
        include: {
          friend: {
            select: {
              id: true, characterName: true, class: true, origin: true,
              level: true, pvpRating: true, avatar: true, lastActiveAt: true, ...OWNER_KIND,
            },
          },
        },
        orderBy: { updatedAt: 'desc' },
      }),
      prisma.friendship.findMany({
        where: { friendId: characterId, status: { in: ['accepted', 'pending'] } },
        include: {
          user: {
            select: {
              id: true, characterName: true, class: true, origin: true,
              level: true, pvpRating: true, avatar: true, lastActiveAt: true, ...OWNER_KIND,
            },
          },
        },
        orderBy: { updatedAt: 'desc' },
      }),
    ])

    const sentFriendships = sent.flatMap((friendship) => {
      const friend = guildHero(friendship.friend)
      return friend ? [{ ...friendship, friend }] : []
    })
    const receivedFriendships = received.flatMap((friendship) => {
      const user = guildHero(friendship.user)
      return user ? [{ ...friendship, user }] : []
    })

    // Build friends list (accepted from both directions)
    const friends = [
      ...sentFriendships
        .filter((friendship) => friendship.status === 'accepted')
        .map((friendship) => ({ ...friendship.friend, friendshipId: friendship.id })),
      ...receivedFriendships
        .filter((friendship) => friendship.status === 'accepted')
        .map((friendship) => ({ ...friendship.user, friendshipId: friendship.id })),
    ]

    // Pending requests RECEIVED (others sent to me)
    const incomingRequests = receivedFriendships
      .filter((friendship) => friendship.status === 'pending')
      .map((friendship) => ({
        friendshipId: friendship.id,
        ...friendship.user,
        requestedAt: friendship.createdAt,
      }))

    // Pending requests SENT (I sent to others)
    const outgoingRequests = sentFriendships
      .filter((friendship) => friendship.status === 'pending')
      .map((friendship) => ({
        friendshipId: friendship.id,
        ...friendship.friend,
        requestedAt: friendship.createdAt,
      }))

    // Blocked users
    const blocked = await prisma.friendship.findMany({
      where: { userId: characterId, status: 'blocked' },
      include: {
        friend: {
          select: { id: true, characterName: true, class: true, level: true },
        },
      },
    })

    return NextResponse.json({
      friends,
      incomingRequests,
      outgoingRequests,
      blockedUsers: blocked.map((friendship) => ({ friendshipId: friendship.id, ...friendship.friend })),
      count: friends.length,
      maxFriends: MAX_FRIENDS,
    })
  } catch (error) {
    console.error('GET /api/social/friends error:', error)
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 })
  }
}

/**
 * POST /api/social/friends
 * Actions: request, accept, decline, remove, block, unblock
 * Body: { character_id, target_id, action }
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const body = await req.json()
    const { character_id, target_id, action } = body as {
      character_id: string
      target_id: string
      action: 'request' | 'accept' | 'decline' | 'remove' | 'block' | 'unblock'
    }

    if (!character_id || !target_id || !action) {
      return NextResponse.json({ error: 'character_id, target_id, and action are required' }, { status: 400 })
    }
    if (character_id === target_id) {
      return NextResponse.json({ error: 'Cannot target yourself' }, { status: 400 })
    }

    // Verify ownership
    const character = await prisma.character.findUnique({
      where: { id: character_id },
      select: { id: true, userId: true },
    })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    // Verify target exists
    const target = await prisma.character.findUnique({
      where: { id: target_id },
      select: { id: true, characterName: true, userId: true, ...OWNER_KIND },
    })
    if (!target) return NextResponse.json({ error: 'Target not found' }, { status: 404 })

    switch (action) {
      case 'request':
        if (isBotAccount(target.user)) {
          return NextResponse.json({ error: BOT_TAKES_NO_ALLIES }, { status: 403 })
        }
        if (await isBlockedPair(prisma, character, target)) {
          return NextResponse.json({ error: 'Cannot send request' }, { status: 403 })
        }
        return await handleRequest(character_id, target_id)
      case 'accept':
        return await handleAccept(character_id, target_id)
      case 'decline':
        return await handleDecline(character_id, target_id)
      case 'remove':
        return await handleRemove(character_id, target_id)
      case 'block':
        return await handleBlock(character_id, target_id)
      case 'unblock':
        return await handleUnblock(character_id, target_id)
      default:
        return NextResponse.json({ error: 'Invalid action' }, { status: 400 })
    }
  } catch (error) {
    console.error('POST /api/social/friends error:', error)
    return NextResponse.json({ error: 'Internal server error' }, { status: 500 })
  }
}

// ──── Action Handlers ────

async function handleRequest(userId: string, friendId: string) {
  // Check if already friends or pending
  const existing = await prisma.friendship.findFirst({
    where: {
      OR: [
        { userId, friendId },
        { userId: friendId, friendId: userId },
      ],
      status: { in: ['accepted', 'pending'] },
    },
  })
  if (existing) {
    return NextResponse.json({ error: 'Already friends or request pending' }, { status: 409 })
  }

  // Check friend limit
  const friendCount = await prisma.friendship.count({
    where: {
      OR: [{ userId }, { friendId: userId }],
      status: 'accepted',
    },
  })
  if (friendCount >= MAX_FRIENDS) {
    return NextResponse.json({ error: 'Friend list full' }, { status: 400 })
  }

  // Check daily request limit
  const todayStart = new Date()
  todayStart.setHours(0, 0, 0, 0)
  const requestsToday = await prisma.friendship.count({
    where: {
      userId,
      status: 'pending',
      createdAt: { gte: todayStart },
    },
  })
  if (requestsToday >= MAX_REQUESTS_PER_DAY) {
    return NextResponse.json({ error: 'Too many requests today' }, { status: 429 })
  }

  // Note: cooldown after decline is not enforced — decline deletes the record,
  // so there's no state to check. Daily limit (20/day) provides sufficient anti-abuse.

  // Delete old declined entry if exists, then create new
  await prisma.friendship.deleteMany({
    where: {
      OR: [
        { userId, friendId },
        { userId: friendId, friendId: userId },
      ],
      status: { notIn: ['accepted', 'blocked'] },
    },
  })

  const friendship = await prisma.friendship.create({
    data: { userId, friendId, status: 'pending' },
  })

  return NextResponse.json({ friendship, message: 'Request sent' })
}

async function handleAccept(characterId: string, requesterId: string) {
  // Find the pending request FROM requester TO me
  const request = await prisma.friendship.findUnique({
    where: { userId_friendId: { userId: requesterId, friendId: characterId } },
  })
  if (!request || request.status !== 'pending') {
    return NextResponse.json({ error: 'No pending request found' }, { status: 404 })
  }

  // Check friend limit for both
  const [myCount, theirCount] = await Promise.all([
    prisma.friendship.count({
      where: { OR: [{ userId: characterId }, { friendId: characterId }], status: 'accepted' },
    }),
    prisma.friendship.count({
      where: { OR: [{ userId: requesterId }, { friendId: requesterId }], status: 'accepted' },
    }),
  ])
  if (myCount >= MAX_FRIENDS) {
    return NextResponse.json({ error: 'Your friend list is full' }, { status: 400 })
  }
  if (theirCount >= MAX_FRIENDS) {
    return NextResponse.json({ error: 'Their friend list is full' }, { status: 400 })
  }

  const updated = await prisma.friendship.update({
    where: { id: request.id },
    data: { status: 'accepted' },
  })

  return NextResponse.json({ friendship: updated, message: 'Friend added' })
}

async function handleDecline(characterId: string, requesterId: string) {
  const request = await prisma.friendship.findUnique({
    where: { userId_friendId: { userId: requesterId, friendId: characterId } },
  })
  if (!request || request.status !== 'pending') {
    return NextResponse.json({ error: 'No pending request found' }, { status: 404 })
  }

  await prisma.friendship.delete({ where: { id: request.id } })
  return NextResponse.json({ message: 'Request declined' })
}

async function handleRemove(characterId: string, friendId: string) {
  const deleted = await prisma.friendship.deleteMany({
    where: {
      OR: [
        { userId: characterId, friendId, status: 'accepted' },
        { userId: friendId, friendId: characterId, status: 'accepted' },
        // A request of his own that nobody has answered: he may take it back.
        { userId: characterId, friendId, status: 'pending' },
      ],
    },
  })
  if (deleted.count === 0) {
    return NextResponse.json({ error: 'Not friends' }, { status: 404 })
  }
  return NextResponse.json({ message: 'Friend removed' })
}

async function handleBlock(characterId: string, targetId: string) {
  await prisma.$transaction([
    // Whatever was between them goes, except his own block of me: that one is his to lift.
    prisma.friendship.deleteMany({
      where: { userId: targetId, friendId: characterId, status: { not: 'blocked' } },
    }),
    prisma.friendship.upsert({
      where: { userId_friendId: { userId: characterId, friendId: targetId } },
      create: { userId: characterId, friendId: targetId, status: 'blocked' },
      update: { status: 'blocked' },
    }),
  ])

  return NextResponse.json({ message: 'User blocked' })
}

async function handleUnblock(characterId: string, targetId: string) {
  const deleted = await prisma.friendship.deleteMany({
    where: { userId: characterId, friendId: targetId, status: 'blocked' },
  })
  if (deleted.count === 0) {
    return NextResponse.json({ error: 'Not blocked' }, { status: 404 })
  }
  return NextResponse.json({ message: 'User unblocked' })
}
