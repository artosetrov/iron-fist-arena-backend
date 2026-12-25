import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'
import { DUNGEON_LAPS, levelScaledReward } from '@/lib/game/balance'
import { FIND_DUNGEONS, findAt, findGold, findPage, findsLeft, isFound, markFound } from '@/lib/game/dungeon-finds'
import { crystalMark, findMark } from '@/lib/game/account-once'
import { wakePrice } from '@/lib/game/dungeon-laps'

const PLACES = [1, 2, 3, 4, 5, 6, 7, 8, 9, 10]

describe('what lies hidden in a dungeon', () => {
  it.each(FIND_DUNGEONS)('%s: ten things, two pages, one crystal, and a spot for each in the app', (id) => {
    const things = findsLeft(id, null)
    const count = (kind: string) => things.filter((t) => t === kind).length
    expect([count('coins'), count('purse'), count('gem'), count('note'), count('journal')]).toEqual([5, 2, 1, 1, 1])
    for (const kind of ['note', 'journal'] as const) {
      const page = findPage(id, kind)!
      expect(page.title.length).toBeLessThan(40)
      expect(page.text.length).toBeLessThan(200)
    }
    const world = join(__dirname, '../../../Hexbound/Hexbound/Resources/LivingWorlds/worlds', `${id}.json`)
    const spots = JSON.parse(readFileSync(world, 'utf8')).finds
    expect(spots).toHaveLength(11)
    PLACES.forEach((p) => expect(spots[p]).toEqual([expect.any(Number), expect.any(Number)]))
  })

  it('knows nothing of another dungeon or place', () => {
    expect(findAt('nowhere', 1)).toBeNull()
    for (const place of [0, 11, 1.5, '1' as unknown as number]) expect(findAt('training_camp', place)).toBeNull()
  })

  it('gold comes back with the next lap, crystals and pages do not', () => {
    const all = PLACES.reduce((s, p) => markFound(s, findAt('training_camp', p)!, p), { findsLap: 0, findsEver: 0 })
    expect(findsLeft('training_camp', all).every((t) => t === null)).toBe(true)
    const next = findsLeft('training_camp', { ...all, findsLap: 0 })
    expect(next.filter(Boolean)).toHaveLength(7)
    expect(next).not.toContain('gem')
    expect(isFound(all, 'coins', 1)).toBe(true)
  })

  it.each([1, 10, 30, 50])('a repeated lap’s finds are under a tenth of what waking costs, level %i', (level) => {
    const gold = 5 * findGold('coins', { level, lap: 2 }, DUNGEON_LAPS) + 2 * findGold('purse', { level, lap: 2 }, DUNGEON_LAPS)
    expect(gold).toBeGreaterThan(0)
    expect(gold / wakePrice(level, DUNGEON_LAPS).gold).toBeLessThan(0.1)
    expect(gold).toBeLessThan(levelScaledReward(150, level))
  })

  it('its account marks touch nobody else’s', () => {
    const marks = FIND_DUNGEONS.flatMap((id) => PLACES.flatMap((p) => [findMark(id, p), crystalMark(id, p)]))
    expect(new Set(marks).size).toBe(marks.length)
  })
})
