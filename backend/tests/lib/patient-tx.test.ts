import { describe, expect, it, vi } from 'vitest'
import { patientTx } from '@/lib/patient-tx'

const failure = (code: string) => Object.assign(new Error(code), { code })
const dbWith = (run: ReturnType<typeof vi.fn>) => ({ $transaction: run }) as unknown as Parameters<typeof patientTx>[0]

describe('patientTx', () => {
  it('waits longer than the default five seconds', async () => {
    const run = vi.fn().mockResolvedValue('done')
    await expect(patientTx(dbWith(run), async () => 'done')).resolves.toBe('done')
    expect(run.mock.calls[0][1].timeout).toBeGreaterThan(5_000)
  })

  it('runs once more when the transaction expired: nothing was committed', async () => {
    const run = vi.fn().mockRejectedValueOnce(failure('P2028')).mockResolvedValue('done')
    await expect(patientTx(dbWith(run), async () => 'done')).resolves.toBe('done')
    expect(run).toHaveBeenCalledTimes(2)
  })

  it('gives up after the second expiry', async () => {
    const run = vi.fn().mockRejectedValue(failure('P2028'))
    await expect(patientTx(dbWith(run), async () => 'done')).rejects.toMatchObject({ code: 'P2028' })
    expect(run).toHaveBeenCalledTimes(2)
  })

  it('does not repeat after a dropped connection: the commit may have landed', async () => {
    const run = vi.fn().mockRejectedValue(failure('P1017'))
    await expect(patientTx(dbWith(run), async () => 'done')).rejects.toMatchObject({ code: 'P1017' })
    expect(run).toHaveBeenCalledTimes(1)
  })
})
