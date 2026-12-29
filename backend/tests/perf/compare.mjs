// Puts two bench results side by side: node compare.mjs <before.json> <after.json> [title]
import fs from 'node:fs'

const [beforePath, afterPath, title = 'Server speed'] = process.argv.slice(2)
const read = (p) => (p && fs.existsSync(p) ? JSON.parse(fs.readFileSync(p, 'utf8')).rows : [])
const before = new Map(read(beforePath).map((r) => [r.name, r]))
const after = read(afterPath)

const ms = (v) => (v === undefined ? '–' : v.toFixed(1))
const change = (a, b) => (a && b ? `${(((b - a) / a) * 100).toFixed(0)}%` : '–')

const lines = [
  `### ${title}`,
  '',
  '| Route | Status | Queries before → after | Median ms before → after | Change | p95 ms before → after | Cold ms before → after |',
  '|---|---|---|---|---|---|---|',
]
for (const a of after) {
  const b = before.get(a.name)
  lines.push(`| ${a.name} | ${a.status} | ${b?.queries ?? '–'} → ${a.queries} | ${ms(b?.medianMs)} → ${ms(a.medianMs)} | ${change(b?.medianMs, a.medianMs)} | ${ms(b?.p95Ms)} → ${ms(a.p95Ms)} | ${ms(b?.coldMs)} → ${ms(a.coldMs)} |`)
}
const sum = (rows, key) => rows.filter((r) => r.status < 400).reduce((t, r) => t + r[key], 0)
const both = after.filter((a) => before.has(a.name) && a.status < 400)
if (both.length > 0) {
  const b = both.map((a) => before.get(a.name))
  lines.push(`| **All ${both.length} that answer** |  | ${sum(b, 'queries')} → ${sum(both, 'queries')} | ${ms(sum(b, 'medianMs'))} → ${ms(sum(both, 'medianMs'))} | ${change(sum(b, 'medianMs'), sum(both, 'medianMs'))} |  |  |`)
}
console.log(lines.join('\n'))
