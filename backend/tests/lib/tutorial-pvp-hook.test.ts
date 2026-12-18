/**
 * Every route that settles a PvP win must advance the tutorial's
 * "win 3 arena fights" step. For two months only /pvp/resolve did, so in
 * dice PvP, the live mode, the step could not complete (2026-12-18).
 * A source check: it fails when a PvP route drops the call.
 */
import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'

const PVP_WIN_ROUTES = [
  'pvp/match/complete/route.ts',
  'pvp/resolve/route.ts',
  'pvp/fight/route.ts',
  'pvp/revenge/[id]/route.ts',
]

describe('tutorial win_3_pvp wiring', () => {
  it.each(PVP_WIN_ROUTES)('%s advances the quest on a win', (route) => {
    const source = readFileSync(join(__dirname, '../../src/app/api', route), 'utf8')
    expect(source).toMatch(/updateTutorialQuestProgress\(\s*prisma,\s*attacker\.id,\s*'win_3_pvp'/)
  })
})
