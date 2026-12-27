import { readFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'
import { WALLET_REASONS, walletNote } from '@/lib/wallet-ledger'

const root = join(__dirname, '../..')
const sources = (readdirSync(join(root, 'src'), { recursive: true }) as string[])
  .filter((f) => f.endsWith('.ts'))
  .map((f) => ({ file: f, text: readFileSync(join(root, 'src', f), 'utf8') }))

/** Text of every `.user.update(...)`-like call, matched by brackets. */
function userWrites(text: string): string[] {
  const calls: string[] = []
  for (const m of text.matchAll(/\.user\.(update|updateMany|upsert)\(/g)) {
    let depth = 0
    let i = m.index! + m[0].length - 1
    for (; i < text.length; i += 1) {
      if ('({['.includes(text[i])) depth += 1
      if (')}]'.includes(text[i]) && (depth -= 1) === 0) break
    }
    calls.push(text.slice(m.index!, i + 1))
  }
  return calls
}

describe('wallet ledger', () => {
  it('every update that moves gold or gems says why', () => {
    const writes = sources.flatMap(({ file, text }) => userWrites(text).map((call) => ({ file, call })))
    // `currencyUpdate` / `userUpdate` are the objects built above the call.
    const moving = writes.filter(({ call }) => /\bgold: \{? ?|\bgems: \{? ?|currencyUpdate|userUpdate/.test(call.replace(/select: \{[^}]*\}/g, '')))
    expect(moving.length).toBeGreaterThan(60)
    expect(moving.filter(({ call }) => !call.includes('walletNote(')).map(({ file }) => file)).toEqual([])
  })

  it('nobody moves the wallet with raw SQL', () => {
    const raw = sources.filter(({ text }) => /UPDATE\s+"?users"?\s+SET[^`]*\b(gold|gems)\b/i.test(text))
    expect(raw.map(({ file }) => file)).toEqual([])
  })

  it('the panel has a name for every reason', () => {
    const names = readFileSync(join(root, '../admin/src/lib/wallet-reasons.ts'), 'utf8')
    expect(WALLET_REASONS.filter((r) => !new RegExp(`^  ${r}: `, 'm').test(names))).toEqual([])
  })

  it('a note without a hero clears the hero', () => {
    expect(walletNote('iap')).toEqual({ walletReason: 'iap', walletCharacterId: null })
  })
})
