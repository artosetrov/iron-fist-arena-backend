import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { getActiveGuildChallenge, createWeeklyChallenge } from '@/lib/game/guild-challenge'

/**
 * GET /api/guild-challenge
 * Returns the current active guild challenge with progress.
 * If no active challenge exists and ?create=true (admin), creates one.
 */
export async function GET(req: NextRequest) {
  try {
    const user = await getAuthUser(req)
    if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

    let challenge = await getActiveGuildChallenge(prisma)

    // Auto-create if none exists (first request bootstraps)
    if (!challenge) {
      await createWeeklyChallenge(prisma)
      challenge = await getActiveGuildChallenge(prisma)
    }

    if (!challenge) {
      return NextResponse.json({ challenge: null })
    }

    const now = new Date()
    const totalSeconds = (challenge.endAt.getTime() - challenge.startAt.getTime()) / 1000
    const remainingSeconds = Math.max(0, (challenge.endAt.getTime() - now.getTime()) / 1000)
    const progressPercent = challenge.goalTarget > 0
      ? Math.min(100, Math.round((challenge.currentProgress / challenge.goalTarget) * 100))
      : 0

    return NextResponse.json({
      challenge: {
        id: challenge.id,
        title: challenge.title,
        description: challenge.description,
        goalType: challenge.goalType,
        goalTarget: challenge.goalTarget,
        currentProgress: challenge.currentProgress,
        progressPercent,
        goldReward: challenge.goldReward,
        gemReward: challenge.gemReward,
        completed: challenge.completed,
        claimed: challenge.claimed,
        startAt: challenge.startAt.toISOString(),
        endAt: challenge.endAt.toISOString(),
        remainingSeconds: Math.floor(remainingSeconds),
        totalSeconds: Math.floor(totalSeconds),
      },
    })
  } catch (error) {
    console.error('guild-challenge GET error:', error)
    return NextResponse.json({ error: 'Internal error' }, { status: 500 })
  }
}

/**
 * POST /api/guild-challenge: RETIRED 2026-12-28.
 *
 * Paid a finished challenge to the one who asked for it. Nothing here knows who
 * took part, so when the guild challenges come to the app they need a claim of
 * their own: a share for each who did, once per account.
 */
export async function POST() {
  return NextResponse.json({ error: 'Guild challenges are not open yet.', code: 'GONE' }, { status: 410 })
}
