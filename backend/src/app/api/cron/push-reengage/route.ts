import { NextRequest, NextResponse } from 'next/server'
import { prisma } from '@/lib/prisma'
import { getGameConfig } from '@/lib/game/config'
import { getStaminaConfig } from '@/lib/game/live-config'
import { sendPushToUsers } from '@/lib/push/send'
import {
  REENGAGE,
  REENGAGE_MESSAGES,
  pickReengageMessage,
  type ReengageKind,
} from '@/lib/push/reengage'

const HOUR_MS = 3_600_000
const MAX_USERS_PER_RUN = 500

/** Env vars the push transport reads (lib/push/send.ts). */
const PUSH_ENV_NAMES = ['APNS_AUTH_KEY', 'APNS_BUNDLE_ID', 'APNS_ENV', 'APNS_KEY_ID', 'APNS_TEAM_ID', 'NODE_ENV'] as const

/** Which of them are set, as booleans. Names only, never values. */
function pushEnvStatus(): string {
  return PUSH_ENV_NAMES.map((name) => `${name}=${Boolean(process.env[name])}`).join(' ')
}

/**
 * Hourly: one "come back" push for players who have been away about a day.
 * Does nothing until live-config `push.reengage_enabled` is true. The rules
 * are in lib/push/reengage.ts; this route only gathers the facts they need,
 * in three queries regardless of how many players there are.
 */
export async function GET(req: NextRequest) {
  const secret = process.env.CRON_SECRET
  const auth = req.headers.get('authorization')
  if (!secret || auth !== `Bearer ${secret}`) {
    // Booleans only, never the values: enough to tell "CRON_SECRET is not set
    // in this environment" from "the caller sent no or a wrong header".
    console.warn(
      `cron push-reengage: unauthorized (secretConfigured=${Boolean(secret)}, authHeaderPresent=${Boolean(auth)}) ${pushEnvStatus()}`,
    )
    return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  }

  try {
    const enabled = await getGameConfig<boolean>(REENGAGE.CONFIG_KEY, false)
    if (enabled !== true) {
      console.log('cron push-reengage: switched off (push.reengage_enabled is not true)')
      return NextResponse.json({ enabled: false, sent: 0 })
    }

    const now = new Date()
    const oldest = new Date(now.getTime() - REENGAGE.MAX_INACTIVE_DAYS * 24 * HOUR_MS)
    const stamina = await getStaminaConfig()

    const users = await prisma.user.findMany({
      where: { isBanned: false, pushTokens: { some: { isActive: true } } },
      select: {
        id: true,
        createdAt: true,
        characters: {
          select: {
            id: true,
            lastActiveAt: true,
            currentStamina: true,
            maxStamina: true,
            lastStaminaUpdate: true,
          },
        },
      },
      take: MAX_USERS_PER_RUN,
    })
    if (users.length === 0) {
      console.log('cron push-reengage: no account with an active push token')
      return NextResponse.json({ enabled: true, sent: 0, failed: 0, byKind: {} })
    }

    const userIds = users.map((u) => u.id)
    const characterIds = users.flatMap((u) => u.characters.map((c) => c.id))
    const bodies = Object.values(REENGAGE_MESSAGES).map((m) => m.body)
    const [readyCarts, logs] = await Promise.all([
      prisma.goldMineSession.findMany({
        where: { characterId: { in: characterIds }, collected: false, endsAt: { lte: now } },
        select: { characterId: true },
      }),
      prisma.pushLog.findMany({
        where: { userId: { in: userIds }, status: 'sent', body: { in: bodies }, createdAt: { gte: oldest } },
        select: { userId: true, createdAt: true },
      }),
    ])
    const charactersWithCart = new Set(readyCarts.map((s) => s.characterId))
    const pushTimesByUser = new Map<string, number[]>()
    for (const log of logs) {
      const times = pushTimesByUser.get(log.userId) ?? []
      times.push(log.createdAt.getTime())
      pushTimesByUser.set(log.userId, times)
    }

    const byKind: Record<ReengageKind, string[]> = { day_two: [], mine_ready: [], stamina_full: [] }
    for (const user of users) {
      const activity = user.characters.flatMap((c) => (c.lastActiveAt ? [c.lastActiveAt.getTime()] : []))
      if (activity.length === 0) continue
      const lastActive = Math.max(...activity)
      const pushesSince = (pushTimesByUser.get(user.id) ?? []).filter((t) => t > lastActive)
      const staminaFull = user.characters.some((c) => {
        if (!c.lastStaminaUpdate) return c.currentStamina >= c.maxStamina
        const intervals = Math.floor(
          (now.getTime() - c.lastStaminaUpdate.getTime()) / (stamina.REGEN_INTERVAL_MINUTES * 60_000),
        )
        return c.currentStamina + intervals * stamina.REGEN_RATE >= c.maxStamina
      })
      const kind = pickReengageMessage(
        {
          accountCreatedAt: user.createdAt,
          lastActiveAt: new Date(lastActive),
          staminaFull,
          mineReady: user.characters.some((c) => charactersWithCart.has(c.id)),
          pushesSinceActive: pushesSince.length,
          lastPushAt: pushesSince.length > 0 ? new Date(Math.max(...pushesSince)) : null,
        },
        now,
      )
      if (kind) byKind[kind].push(user.id)
    }

    let sent = 0
    let failed = 0
    const counts: Partial<Record<ReengageKind, number>> = {}
    for (const kind of Object.keys(byKind) as ReengageKind[]) {
      const ids = byKind[kind]
      if (ids.length === 0) continue
      const message = REENGAGE_MESSAGES[kind]
      const result = await sendPushToUsers(ids, {
        title: message.title,
        body: message.body,
        data: { kind: 'reengage', reason: kind },
      })
      sent += result.sent
      failed += result.failed
      counts[kind] = ids.length
    }

    // One line per run, counts only: the route is otherwise silent, and a
    // silent cron cannot be told from one that never ran.
    console.log(
      `cron push-reengage: accounts=${users.length} picked=${JSON.stringify(counts)} sent=${sent} failed=${failed} ${pushEnvStatus()}`,
    )
    return NextResponse.json({ enabled: true, sent, failed, byKind: counts })
  } catch (error) {
    console.error('cron push-reengage error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}
