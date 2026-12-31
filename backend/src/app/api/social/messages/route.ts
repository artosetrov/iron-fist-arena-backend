import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { BOT_TAKES_NO_LETTERS, guildHero, isBotAccount, OWNER_KIND } from '@/lib/game/arena-bots'
import { prisma } from '@/lib/prisma'
import { containsBlockedWords } from '@/lib/moderation'
import { isBlockedPair } from '@/lib/game/blocks'
import { threadFights } from '@/lib/game/thread-fights'
import type { DirectMessage } from '@prisma/client'

const MAX_MESSAGES_PER_DAY = 50
const MESSAGE_RATE_LIMIT_SECONDS = 3
const MESSAGE_EXPIRY_DAYS = 30
const MAX_CONTENT_LENGTH = 200

const QUICK_MESSAGES: Record<string, string> = {
  gg: 'Good game!',
  rematch: 'Rematch?',
  thanks: 'Thanks!',
  nice_fight: 'Nice fight!',
  well_played: 'Well played!',
  haha: 'Haha!',
  wow: 'Wow!',
  oops: 'Oops!',
}

type MessagesBody = {
  target_id?: string
  content?: string
  quick_id?: string
  sender_id?: string
}

type Sender = { id: string; userId: string }

type ConversationEntry = {
  otherCharacterId: string
  lastMessage: Pick<DirectMessage, 'content' | 'createdAt' | 'isRead' | 'senderId'>
  unreadCount: number
}

function isMessagesError(error: unknown, code: string): boolean {
  return error instanceof Error && error.message === code
}

async function createDirectMessageWithGuards(args: {
  senderId: string
  receiverId: string
  content: string
  isQuick: boolean
  quickId?: string
}) {
  const { senderId, receiverId, content, isQuick, quickId } = args
  const now = new Date()
  const todayStart = new Date()
  todayStart.setUTCHours(0, 0, 0, 0)

  return prisma.$transaction(async (tx) => {
    await tx.$queryRawUnsafe<Array<{ id: string }>>(
      'SELECT id FROM characters WHERE id = $1 FOR UPDATE',
      senderId,
    )

    const [sentToday, lastMessage] = await Promise.all([
      tx.directMessage.count({
        where: {
          senderId,
          createdAt: { gte: todayStart },
        },
      }),
      tx.directMessage.findFirst({
        where: { senderId },
        orderBy: { createdAt: 'desc' },
      }),
    ])

    if (sentToday >= MAX_MESSAGES_PER_DAY) {
      throw new Error('DAILY_LIMIT_REACHED')
    }

    if (lastMessage) {
      const secondsSinceLastMessage = (now.getTime() - lastMessage.createdAt.getTime()) / 1000
      if (secondsSinceLastMessage < MESSAGE_RATE_LIMIT_SECONDS) {
        throw new Error('MESSAGE_RATE_LIMITED')
      }
    }

    const expiresAt = new Date(now.getTime() + MESSAGE_EXPIRY_DAYS * 24 * 60 * 60 * 1000)

    return tx.directMessage.create({
      data: {
        senderId,
        receiverId,
        content,
        isQuick,
        quickId: quickId ?? null,
        expiresAt,
      },
    })
  })
}

/**
 * GET /api/social/messages?character_id=xxx
 * Returns conversations list grouped by the other character.
 * Each conversation includes: other character info, last message, unread count
 * Sorted by unread first, then by most recent message.
 *
 * GET /api/social/messages?character_id=xxx&with=yyy
 * One thread: the last 50 letters, oldest first, and `fights`, the finished
 * fights between the two as the reader sees them (lib/game/thread-fights.ts).
 */
export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')
    const withCharacterId = req.nextUrl.searchParams.get('with')

    if (!characterId) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }

    // Verify character ownership
    const character = await prisma.character.findUnique({
      where: { id: characterId },
      select: { id: true, userId: true },
    })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    // Thread view: messages between two specific characters
    if (withCharacterId) {
      const otherChar = await prisma.character.findUnique({
        where: { id: withCharacterId },
        select: { id: true },
      })
      if (!otherChar) return NextResponse.json({ error: 'Other character not found' }, { status: 404 })

      // Fetch last 50 messages in thread, ordered DESC, and the fights the
      // two had: the app lays them between the letters by their time.
      const [messages, fights] = await Promise.all([
        prisma.directMessage.findMany({
          where: {
            OR: [
              { senderId: characterId, receiverId: withCharacterId },
              { senderId: withCharacterId, receiverId: characterId },
            ],
          },
          select: {
            id: true,
            senderId: true,
            content: true,
            isQuick: true,
            quickId: true,
            isRead: true,
            createdAt: true,
          },
          orderBy: { createdAt: 'desc' },
          take: 50,
        }),
        threadFights(prisma, characterId, withCharacterId),
      ])

      // Mark all unread messages FROM withCharacterId as read
      await prisma.directMessage.updateMany({
        where: {
          senderId: withCharacterId,
          receiverId: characterId,
          isRead: false,
        },
        data: { isRead: true },
      })

      // Reverse to ascending order for response
      return NextResponse.json({
        messages: messages.reverse(),
        fights,
      })
    }

    // Conversations list view: group by other character
    const allMessages = await prisma.directMessage.findMany({
      where: {
        OR: [
          { senderId: characterId },
          { receiverId: characterId },
        ],
      },
      orderBy: { createdAt: 'desc' },
    })

    // Group by conversation partner (the "other" character)
    const conversationMap = new Map<string, ConversationEntry>()

    for (const msg of allMessages) {
      const otherCharId = msg.senderId === characterId ? msg.receiverId : msg.senderId
      if (!conversationMap.has(otherCharId)) {
        conversationMap.set(otherCharId, {
          otherCharacterId: otherCharId,
          lastMessage: msg,
          unreadCount: 0,
        })
      }
      const conv = conversationMap.get(otherCharId)
      if (!conv) continue
      if (!conv.lastMessage) {
        conv.lastMessage = msg
      }
      if (msg.receiverId === characterId && !msg.isRead) {
        conv.unreadCount += 1
      }
    }

    const conversations = Array.from(conversationMap.values())

    // Batch-load all character details in one query (fix N+1)
    const otherCharIds = conversations.map((c) => c.otherCharacterId)
    const otherChars = otherCharIds.length > 0
      ? await prisma.character.findMany({
          where: { id: { in: otherCharIds } },
          select: {
            id: true,
            characterName: true,
            class: true,
            level: true,
            pvpRating: true,
            avatar: true,
            ...OWNER_KIND,
          },
        })
      : []
    const charMap = new Map(otherChars.map((c) => [c.id, guildHero(c)]))

    const conversationDetails = conversations
      .filter((conv) => charMap.get(conv.otherCharacterId) !== null)
      .map((conv) => ({
        ...conv,
        otherCharacter: charMap.get(conv.otherCharacterId) ?? null,
      }))

    // Sort: unread first, then by most recent message
    conversationDetails.sort((a, b) => {
      if (a.unreadCount > 0 && b.unreadCount === 0) return -1
      if (a.unreadCount === 0 && b.unreadCount > 0) return 1
      return b.lastMessage.createdAt.getTime() - a.lastMessage.createdAt.getTime()
    })

    return NextResponse.json({
      conversations: conversationDetails.map((conv) => ({
        otherCharacter: conv.otherCharacter,
        lastMessage: {
          content: conv.lastMessage.content,
          createdAt: conv.lastMessage.createdAt,
          isRead: conv.lastMessage.isRead,
          senderId: conv.lastMessage.senderId,
        },
        unreadCount: conv.unreadCount,
      })),
    })
  } catch (error) {
    console.error('GET /api/social/messages error:', error)
    return NextResponse.json({ error: 'Failed to fetch messages' }, { status: 500 })
  }
}

/**
 * POST /api/social/messages
 * Actions: send, send_quick, mark_read
 */
export async function POST(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const body = await req.json()
    const { character_id, action } = body

    if (!character_id || !action) {
      return NextResponse.json({ error: 'character_id and action are required' }, { status: 400 })
    }

    // Verify character ownership
    const character = await prisma.character.findUnique({
      where: { id: character_id },
      select: { id: true, userId: true },
    })
    if (!character) return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    if (character.userId !== user.id) return NextResponse.json({ error: 'Forbidden' }, { status: 403 })

    switch (action) {
      case 'send':
        return await handleSend(character, body)
      case 'send_quick':
        return await handleSendQuick(character, body)
      case 'mark_read':
        return await handleMarkRead(character_id, body)
      default:
        return NextResponse.json({ error: `Unknown action: ${action}` }, { status: 400 })
    }
  } catch (error) {
    console.error('POST /api/social/messages error:', error)
    return NextResponse.json({ error: 'Failed to process message' }, { status: 500 })
  }
}

async function handleSend(sender: Sender, body: MessagesBody) {
  const senderId = sender.id
  const { target_id, content } = body

  if (!target_id) {
    return NextResponse.json({ error: 'target_id is required' }, { status: 400 })
  }
  if (!content) {
    return NextResponse.json({ error: 'content is required' }, { status: 400 })
  }
  if (senderId === target_id) {
    return NextResponse.json({ error: 'Cannot message yourself' }, { status: 400 })
  }

  // Validate content length
  if (content.length > MAX_CONTENT_LENGTH) {
    return NextResponse.json(
      { error: `Content exceeds ${MAX_CONTENT_LENGTH} characters` },
      { status: 400 }
    )
  }
  // UGC filter (App Store 1.2). Quick messages are presets and skip this.
  if (containsBlockedWords(content)) {
    return NextResponse.json(
      { error: 'Your message contains words that are not allowed.' },
      { status: 400 }
    )
  }

  // Verify target exists
  const target = await prisma.character.findUnique({
    where: { id: target_id },
    select: { id: true, characterName: true, userId: true, ...OWNER_KIND },
  })
  if (!target) {
    return NextResponse.json({ error: 'Target not found' }, { status: 404 })
  }
  if (isBotAccount(target.user)) {
    return NextResponse.json({ error: BOT_TAKES_NO_LETTERS }, { status: 403 })
  }

  if (await isBlockedPair(prisma, sender, target)) {
    return NextResponse.json({ error: 'Cannot send message to this player' }, { status: 403 })
  }

  let message: DirectMessage
  try {
    message = await createDirectMessageWithGuards({
      senderId,
      receiverId: target_id,
      content,
      isQuick: false,
    })
  } catch (error) {
    if (isMessagesError(error, 'DAILY_LIMIT_REACHED')) {
      return NextResponse.json(
        { error: `Daily message limit reached (${MAX_MESSAGES_PER_DAY})` },
        { status: 429 }
      )
    }
    if (isMessagesError(error, 'MESSAGE_RATE_LIMITED')) {
      return NextResponse.json(
        { error: `Rate limited. Wait ${MESSAGE_RATE_LIMIT_SECONDS} seconds between messages` },
        { status: 429 }
      )
    }
    throw error
  }

  return NextResponse.json({
    message: {
      id: message.id,
      content: message.content,
      createdAt: message.createdAt,
    },
  })
}

async function handleSendQuick(sender: Sender, body: MessagesBody) {
  const senderId = sender.id
  const { target_id, quick_id } = body

  if (!target_id) {
    return NextResponse.json({ error: 'target_id is required' }, { status: 400 })
  }
  if (!quick_id) {
    return NextResponse.json({ error: 'quick_id is required' }, { status: 400 })
  }
  if (senderId === target_id) {
    return NextResponse.json({ error: 'Cannot message yourself' }, { status: 400 })
  }

  // Validate quick_id
  if (!QUICK_MESSAGES[quick_id]) {
    return NextResponse.json(
      { error: `Unknown quick_id: ${quick_id}. Valid: ${Object.keys(QUICK_MESSAGES).join(', ')}` },
      { status: 400 }
    )
  }

  // Verify target exists
  const target = await prisma.character.findUnique({
    where: { id: target_id },
    select: { id: true, characterName: true, userId: true, ...OWNER_KIND },
  })
  if (!target) {
    return NextResponse.json({ error: 'Target not found' }, { status: 404 })
  }
  if (isBotAccount(target.user)) {
    return NextResponse.json({ error: BOT_TAKES_NO_LETTERS }, { status: 403 })
  }

  if (await isBlockedPair(prisma, sender, target)) {
    return NextResponse.json({ error: 'Cannot send message to this player' }, { status: 403 })
  }

  const content = QUICK_MESSAGES[quick_id]
  let message: DirectMessage
  try {
    message = await createDirectMessageWithGuards({
      senderId,
      receiverId: target_id,
      content,
      isQuick: true,
      quickId: quick_id,
    })
  } catch (error) {
    if (isMessagesError(error, 'DAILY_LIMIT_REACHED')) {
      return NextResponse.json(
        { error: `Daily message limit reached (${MAX_MESSAGES_PER_DAY})` },
        { status: 429 }
      )
    }
    if (isMessagesError(error, 'MESSAGE_RATE_LIMITED')) {
      return NextResponse.json(
        { error: `Rate limited. Wait ${MESSAGE_RATE_LIMIT_SECONDS} seconds between messages` },
        { status: 429 }
      )
    }
    throw error
  }

  return NextResponse.json({
    message: {
      id: message.id,
      content: message.content,
      quickId: quick_id,
      createdAt: message.createdAt,
    },
  })
}

async function handleMarkRead(characterId: string, body: MessagesBody) {
  const { sender_id } = body

  if (!sender_id) {
    return NextResponse.json({ error: 'sender_id is required' }, { status: 400 })
  }

  // Mark all messages from sender_id to characterId as read
  const result = await prisma.directMessage.updateMany({
    where: {
      senderId: sender_id,
      receiverId: characterId,
      isRead: false,
    },
    data: { isRead: true },
  })

  return NextResponse.json({
    markedCount: result.count,
    message: 'Messages marked as read',
  })
}
