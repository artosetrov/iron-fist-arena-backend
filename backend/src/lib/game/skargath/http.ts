// The same door in front of every raid route: who asks, how often, and whether it is open to him.

import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { isFeatureOpen } from '../feature-flags'
import { RAID_ERRORS, RAID_FLAG } from './raid'

export async function raidPost(
  req: NextRequest,
  name: string,
  perMinute: number,
  run: (userId: string, characterId: string, body: Record<string, unknown>) => Promise<unknown>,
): Promise<NextResponse> {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`skargath-${name}:${user.id}`, perMinute, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  try {
    const body = ((await req.json().catch(() => null)) ?? {}) as Record<string, unknown>
    if (typeof body.character_id !== 'string' || !body.character_id) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }
    if (!(await isFeatureOpen(RAID_FLAG, user.id))) {
      return NextResponse.json({ error: 'The lair is not open yet', code: 'LAIR_CLOSED' }, { status: 403 })
    }
    return NextResponse.json(await run(user.id, body.character_id, body))
  } catch (error) {
    const known = error instanceof Error ? RAID_ERRORS[error.message] : undefined
    if (known) return NextResponse.json({ error: known[1], code: (error as Error).message }, { status: known[0] })
    console.error(`skargath ${name} error:`, error)
    return NextResponse.json({ error: 'Something went wrong' }, { status: 500 })
  }
}
