import { afterEach, describe, expect, it, vi } from 'vitest'

const { after } = vi.hoisted(() => ({ after: vi.fn() }))
vi.mock('next/server', () => ({ after }))

import { setAnalyticsBackend, track, trackClientEvents, type AnalyticsEvent } from '@/lib/analytics'

describe('analytics writes (audit 2026-12-23, M9)', () => {
  afterEach(() => after.mockReset())

  it('hands the write to after(), so the function outlives the response', async () => {
    const backend = { track: vi.fn(async () => {}), trackClient: vi.fn(async () => {}) }
    setAnalyticsBackend(backend)
    const event = { name: 'test' } as unknown as AnalyticsEvent

    track(event)
    trackClientEvents([])
    expect(after).toHaveBeenCalledTimes(2)
    expect(backend.track).not.toHaveBeenCalled()

    await Promise.all(after.mock.calls.map(([work]) => work()))
    expect(backend.track).toHaveBeenCalledWith(event)
    expect(backend.trackClient).toHaveBeenCalledWith([])
  })

  it('a failed write never reaches the caller', async () => {
    const error = vi.spyOn(console, 'error').mockImplementation(() => {})
    setAnalyticsBackend({ track: async () => { throw new Error('P1017') } })
    track({ name: 'test' } as unknown as AnalyticsEvent)
    await expect(after.mock.calls[0][0]()).resolves.toBeUndefined()
    expect(error).toHaveBeenCalled()
    error.mockRestore()
  })
})
