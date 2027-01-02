import { describe, expect, it } from 'vitest'
import { ONLINE_MS, rivalEye } from '@/lib/game/arena-bots'

const now = Date.UTC(2026, 11, 29, 18)
const ago = (ms: number) => new Date(now - ms)
const living = { user: { authProvider: 'email' } }

describe('the eye over a rival', () => {
  it('is a bot\'s whatever his times say', () => {
    expect(rivalEye({ user: { authProvider: 'bot' }, lastPlayed: ago(0) }, now)).toEqual({ isBot: true, isOnline: null })
  })
  it('is open for a quarter of an hour after either sign of life', () => {
    expect(rivalEye({ ...living, lastActiveAt: ago(ONLINE_MS - 1) }, now).isOnline).toBe(true)
    expect(rivalEye({ ...living, lastActiveAt: ago(ONLINE_MS * 9), lastPlayed: ago(1000) }, now).isOnline).toBe(true)
  })
  it('is shut after that, and for one never seen', () => {
    expect(rivalEye({ ...living, lastActiveAt: ago(ONLINE_MS) }, now).isOnline).toBe(false)
    expect(rivalEye(living, now).isOnline).toBe(false)
  })
})
