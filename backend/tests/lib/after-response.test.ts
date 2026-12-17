import { describe, expect, it, vi } from 'vitest'

const afterMock = vi.hoisted(() => vi.fn())

vi.mock('next/server', async (importOriginal) => {
  const actual = await importOriginal<typeof import('next/server')>()
  return { ...actual, after: afterMock }
})

import { afterResponse, flushAfterResponse } from '@/lib/after-response'

describe('afterResponse', () => {
  it('hands the work to Next after() inside a request', async () => {
    let task: (() => Promise<void>) | undefined
    afterMock.mockImplementation((fn: () => Promise<void>) => { task = fn })
    const work = vi.fn().mockResolvedValue(undefined)

    afterResponse('quests', work)

    expect(afterMock).toHaveBeenCalledTimes(1)
    expect(work).not.toHaveBeenCalled()
    await task!()
    expect(work).toHaveBeenCalledTimes(1)
  })

  it('runs right away outside a request scope', async () => {
    afterMock.mockImplementation(() => {
      throw new Error('`after` was called outside a request scope')
    })
    const work = vi.fn().mockResolvedValue(undefined)

    afterResponse('quests', work)
    await flushAfterResponse()

    expect(work).toHaveBeenCalledTimes(1)
  })

  it('logs a failure instead of throwing', async () => {
    afterMock.mockImplementation(() => {
      throw new Error('`after` was called outside a request scope')
    })
    const errorSpy = vi.spyOn(console, 'error').mockImplementation(() => {})

    afterResponse('achievements', () => Promise.reject(new Error('db down')))
    await flushAfterResponse()

    expect(errorSpy).toHaveBeenCalledWith('after-response achievements:', expect.any(Error))
  })
})
