/**
 * The automatic "come back" push must stay quiet: these pin who gets a
 * message, which one, and when the system gives up.
 */
import { describe, expect, it } from 'vitest'
import { pickReengageMessage, type ReengageCandidate } from '@/lib/push/reengage'

const NOW = new Date('2026-12-20T12:00:00Z')
const hoursAgo = (hours: number) => new Date(NOW.getTime() - hours * 3_600_000)
const veteran: ReengageCandidate = {
  accountCreatedAt: hoursAgo(24 * 30),
  lastActiveAt: hoursAgo(21),
  staminaFull: true,
  mineReady: false,
  pushesSinceActive: 0,
  lastPushAt: null,
}

describe('pickReengageMessage', () => {
  it('stays silent until the player has been away most of a day', () => {
    expect(pickReengageMessage({ ...veteran, lastActiveAt: hoursAgo(19) }, NOW)).toBeNull()
    expect(pickReengageMessage({ ...veteran, lastActiveAt: hoursAgo(20) }, NOW)).toBe('stamina_full')
  })

  it('greets a new account with the day-two tribute, once', () => {
    const newcomer = { ...veteran, accountCreatedAt: hoursAgo(22) }
    expect(pickReengageMessage(newcomer, NOW)).toBe('day_two')
    expect(
      pickReengageMessage({ ...newcomer, lastActiveAt: hoursAgo(46), pushesSinceActive: 1, lastPushAt: hoursAgo(24) }, NOW),
    ).toBe('stamina_full')
  })

  it('prefers a full mine cart to full stamina', () => {
    expect(pickReengageMessage({ ...veteran, mineReady: true }, NOW)).toBe('mine_ready')
  })

  it('sends nothing when nothing is waiting', () => {
    expect(pickReengageMessage({ ...veteran, staminaFull: false }, NOW)).toBeNull()
  })

  it('waits a day between pushes', () => {
    const pushed = { ...veteran, lastActiveAt: hoursAgo(50), pushesSinceActive: 1 }
    expect(pickReengageMessage({ ...pushed, lastPushAt: hoursAgo(22) }, NOW)).toBeNull()
    expect(pickReengageMessage({ ...pushed, lastPushAt: hoursAgo(23) }, NOW)).toBe('stamina_full')
  })

  it('stops after three unanswered pushes', () => {
    expect(
      pickReengageMessage({ ...veteran, lastActiveAt: hoursAgo(100), pushesSinceActive: 3, lastPushAt: hoursAgo(30) }, NOW),
    ).toBeNull()
  })

  it('leaves a player alone after a week away', () => {
    expect(pickReengageMessage({ ...veteran, lastActiveAt: hoursAgo(24 * 7 + 1) }, NOW)).toBeNull()
  })
})
