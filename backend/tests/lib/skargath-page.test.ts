import { readFileSync } from 'node:fs'
import { join } from 'node:path'
import { describe, expect, it } from 'vitest'

const page = readFileSync(join(__dirname, '../../../Hexbound/Hexbound/Resources/SkargathRaid/js/raid.js'), 'utf8')

// The words GLSL ES 1.00 keeps for itself and that read like plain names. One of
// them as a name (`cast`, 2026-12-28) and the shader does not compile: the page
// then falls back to a still picture and the dragon does not move.
const RESERVED = [
  'active', 'asm', 'cast', 'class', 'common', 'default', 'double', 'enum', 'extern', 'external', 'filter', 'fixed', 'flat', 'goto',
  'half', 'input', 'interface', 'long', 'namespace', 'noinline', 'output', 'packed', 'partition', 'public', 'short', 'sizeof',
  'static', 'superp', 'switch', 'template', 'this', 'typedef', 'union', 'unsigned', 'using', 'volatile',
]

describe("the dragon's shader", () => {
  it('names nothing with a word GLSL keeps for itself', () => {
    const shader = /const FS = `([\s\S]*?)`;/.exec(page)?.[1].replace(/\/\/.*$/gm, '')
    expect(shader).toBeTruthy()
    const words = new Set(shader!.match(/[A-Za-z_]\w*/g))
    expect(RESERVED.filter((w) => words.has(w))).toEqual([])
  })

  it('has every uniform the page sets', () => {
    const shader = /const FS = `([\s\S]*?)`;/.exec(page)![1]
    const set = [...page.matchAll(/uniform\df\(U\.(\w+)/g)].map((m) => m[1])
    expect(set.length).toBeGreaterThan(10)
    for (const name of set) expect(shader).toMatch(new RegExp(`uniform [^;]*\\b${name}\\b`))
  })
})
