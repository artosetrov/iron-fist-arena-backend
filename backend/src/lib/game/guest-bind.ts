// =============================================================================
// guest-bind.ts: the gift for binding a guest's hero, and the wall after it
// =============================================================================
//
// Art, 2026-12-27: a guest is paid once for binding the hero to an account;
// from level 5 the game does not go on without one, and then there is no gift.
//
// The wall is off until `guest_bind.wall_from_day` is set (YYYYMMDD, UTC). It
// must not stand before the app that knows how to show it is out: an older one
// can only answer a refused fight with a line of text.
//
// Guests who were here before that day get `guest_bind.grace_days` with the
// gift still on the table, whatever their level.

import { NextResponse } from 'next/server'
import type { Prisma } from '@prisma/client'
import { prisma } from '@/lib/prisma'
import { claimAccountOnce } from './account-once'
import { getGuestBindConfig } from './live-config'
import { walletNote } from '@/lib/wallet-ledger'

export type GuestBindConfig = Awaited<ReturnType<typeof getGuestBindConfig>>

const DAY_MS = 24 * 60 * 60 * 1000
export const GUEST_PROVIDER = 'anonymous'
/** The address guest-login makes up for a guest. Holding it is not being bound. */
export const GUEST_EMAIL_DOMAIN = '@guest.ironfist.local'
export const GUEST_BIND_REQUIRED = 'GUEST_BIND_REQUIRED'

/** 20270115 -> that day at 00:00 UTC; anything that is not a day -> null (no wall). */
export function wallDay(yyyymmdd: number): Date | null {
  if (!Number.isInteger(yyyymmdd)) return null
  const year = Math.floor(yyyymmdd / 10_000)
  const month = Math.floor(yyyymmdd / 100) % 100
  const day = yyyymmdd % 100
  const date = new Date(Date.UTC(year, month - 1, day))
  const isReal = year >= 2026 && date.getUTCMonth() === month - 1 && date.getUTCDate() === day
  return isReal ? date : null
}

interface GuestFacts {
  createdAt: Date
  /** The highest level among the account's heroes; 0 without any. */
  topLevel: number
}

export interface GuestWall {
  /** The level the game stops at for this guest today; null while there is no wall. */
  level: number | null
  /** An old guest's last moment before the wall; null for everyone else. */
  graceEndsAt: Date | null
  /** The wall stands and the guest has reached it. */
  closed: boolean
}

export function guestWall(guest: GuestFacts, config: GuestBindConfig, now: Date): GuestWall {
  const from = wallDay(config.WALL_FROM_DAY)
  if (!from) return { level: null, graceEndsAt: null, closed: false }
  // Set for a day ahead: nobody is told of a wall that is not there yet.
  if (now < from) return { level: null, graceEndsAt: null, closed: false }

  const graceEndsAt = new Date(from.getTime() + config.GRACE_DAYS * DAY_MS)
  if (guest.createdAt < from && now < graceEndsAt) return { level: null, graceEndsAt, closed: false }

  return { level: config.WALL_LEVEL, graceEndsAt: null, closed: guest.topLevel >= config.WALL_LEVEL }
}

export interface BindGift { gold: number; gems: number }

/** What the client needs to offer the gift or to put up the wall. */
export function guestBindOffer(guest: GuestFacts, config: GuestBindConfig, now: Date) {
  const wall = guestWall(guest, config, now)
  return {
    closed: wall.closed,
    wallLevel: wall.level,
    inviteLevel: config.INVITE_LEVEL,
    giftGold: wall.closed ? 0 : config.GIFT_GOLD,
    giftGems: wall.closed ? 0 : config.GIFT_GEMS,
    giftEndsAt: wall.graceEndsAt?.toISOString() ?? null,
  }
}

async function guestFacts(userId: string, createdAt: Date): Promise<GuestFacts> {
  const top = await prisma.character.aggregate({ where: { userId }, _max: { level: true } })
  return { createdAt, topLevel: top._max.level ?? 0 }
}

/** For /game/init. Null for an account that is not a guest's. */
export async function guestBindFor(
  user: { id: string; authProvider: string | null; createdAt: Date } | null,
  now: Date,
) {
  if (!user || user.authProvider !== GUEST_PROVIDER) return null
  const [config, facts] = await Promise.all([getGuestBindConfig(), guestFacts(user.id, user.createdAt)])
  return guestBindOffer(facts, config, now)
}

/**
 * The gift this guest would get for binding right now. Read it BEFORE the
 * transaction: it goes through the config cache.
 */
export async function giftForBinding(guest: { id: string; createdAt: Date }, now = new Date()): Promise<BindGift | null> {
  const [config, facts] = await Promise.all([getGuestBindConfig(), guestFacts(guest.id, guest.createdAt)])
  const gift = { gold: Math.max(0, config.GIFT_GOLD), gems: Math.max(0, config.GIFT_GEMS) }
  if (guestWall(facts, config, now).closed || (gift.gold === 0 && gift.gems === 0)) return null
  return gift
}

/** Pays the gift, once per account. Returns what was paid. */
export async function payBindGift(
  tx: Prisma.TransactionClient,
  userId: string,
  gift: BindGift | null,
): Promise<BindGift | null> {
  if (!gift || !(await claimAccountOnce(tx, userId, 'bindGift'))) return null
  await tx.user.update({
    where: { id: userId },
    data: { gold: { increment: gift.gold }, gems: { increment: gift.gems }, ...walletNote('bind_gift') },
  })
  return gift
}

/**
 * The wall at the start of anything that costs or pays: a fight, a dungeon, a
 * dig. Returns the answer to send, or null when the player may go on. What is
 * already under way is never stopped, only the next start.
 */
export async function refuseWalledGuest(userId: string, now = new Date()): Promise<NextResponse | null> {
  try {
    const config = await getGuestBindConfig()
    const from = wallDay(config.WALL_FROM_DAY)
    if (!from || now < from) return null

    const user = await prisma.user.findUnique({ where: { id: userId }, select: { authProvider: true, createdAt: true } })
    if (!user || user.authProvider !== GUEST_PROVIDER) return null
    if (!guestWall(await guestFacts(userId, user.createdAt), config, now).closed) return null
  } catch (error) {
    // A wall that cannot be read is no reason to close the game to everyone.
    console.error('guest wall check failed:', error)
    return null
  }

  return NextResponse.json(
    { error: 'Save your hero to go on: open Settings and press Save progress.', code: GUEST_BIND_REQUIRED },
    { status: 403 },
  )
}
