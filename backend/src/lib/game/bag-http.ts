// The same door in front of every route of the bag's grid: who asks, how often,
// and whether the grid is open to him.

import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { rateLimit } from '@/lib/rate-limit'
import { BAG_ERRORS, BAG_FLAG } from './bag'
import { isFeatureOpen } from './feature-flags'

export async function bagPost(
  req: NextRequest,
  name: string,
  perMinute: number,
  run: (userId: string, characterId: string, body: Record<string, unknown>) => Promise<unknown>,
): Promise<NextResponse> {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })
  if (!(await rateLimit(`bag-${name}:${user.id}`, perMinute, 60_000))) {
    return NextResponse.json({ error: 'Too many requests' }, { status: 429 })
  }
  try {
    const body = ((await req.json().catch(() => null)) ?? {}) as Record<string, unknown>
    if (typeof body.character_id !== 'string' || !body.character_id) {
      return NextResponse.json({ error: 'character_id is required' }, { status: 400 })
    }
    // Read before the route opens its transaction: nothing reads a flag inside one.
    if (!(await isFeatureOpen(BAG_FLAG, user.id))) {
      return NextResponse.json({ error: 'The bag has no grid yet', code: 'BAG_CLOSED' }, { status: 403 })
    }
    return NextResponse.json(await run(user.id, body.character_id, body))
  } catch (error) {
    const known = error instanceof Error ? BAG_ERRORS[error.message] : undefined
    if (known) return NextResponse.json({ error: known[1], code: (error as Error).message }, { status: known[0] })
    console.error(`bag ${name} error:`, error)
    return NextResponse.json({ error: 'Something went wrong' }, { status: 500 })
  }
}

/** Every route of the grid runs in one of these. */
export const BAG_TX = { maxWait: 5_000, timeout: 10_000 } as const
