import { after } from 'next/server'

/**
 * Runs `work` after the response has gone out: Next.js `after()`, which on
 * Vercel keeps the function alive with `waitUntil`. Use it for side effects
 * the response doesn't carry (quest progress, battle pass XP, achievements,
 * cache invalidation), so the player isn't kept waiting on them.
 *
 * `after()` throws outside a request scope (unit tests, scripts); the work
 * then starts right away instead, and `flushAfterResponse()` waits for it.
 * Errors are logged under `label` and never reach the caller, because the
 * response is already sent.
 */
export function afterResponse(label: string, work: () => Promise<unknown>): void {
  const run = async (): Promise<void> => {
    try {
      await work()
    } catch (error) {
      console.error(`after-response ${label}:`, error)
    }
  }
  try {
    after(run)
  } catch {
    const pending = run()
    outOfScope.add(pending)
    void pending.finally(() => outOfScope.delete(pending))
  }
}

const outOfScope = new Set<Promise<void>>()

/** Waits for work that `afterResponse` started outside a request scope. */
export async function flushAfterResponse(): Promise<void> {
  while (outOfScope.size > 0) {
    await Promise.all([...outOfScope])
  }
}
