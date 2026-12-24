import { readFileSync, readdirSync } from 'node:fs'
import { join } from 'node:path'
import ts from 'typescript'
import { describe, expect, it } from 'vitest'

/**
 * A promise a route starts and doesn't wait for is frozen with the function
 * once the response leaves (Vercel), so its write is lost or fails with P1017.
 * Such work goes through `afterResponse`. This finds statements that start a
 * known write, or a Promise.all, and drop the promise.
 */
const WRITES = /^(create|update|increment|award|apply|degrade|recalculate|invalidate|grant|roll|sync|notify|send)[A-Z]/
const PRISMA = /^(prisma|tx)\.\w+\.(create|createMany|update|updateMany|upsert|delete|deleteMany)$/

function files(dir: string): string[] {
  return readdirSync(dir, { withFileTypes: true }).flatMap((e) =>
    e.isDirectory() ? files(join(dir, e.name)) : e.name.endsWith('.ts') ? [join(dir, e.name)] : [])
}

function floating(path: string): string[] {
  const src = ts.createSourceFile(path, readFileSync(path, 'utf8'), ts.ScriptTarget.Latest, true)
  const found: string[] = []
  const visit = (node: ts.Node): void => {
    if (ts.isExpressionStatement(node)) {
      let e: ts.Expression = node.expression
      let handled = false
      if (ts.isVoidExpression(e)) { e = e.expression; handled = true }
      while (ts.isCallExpression(e) && ts.isPropertyAccessExpression(e.expression)
        && ['catch', 'then', 'finally'].includes(e.expression.name.text)) {
        e = e.expression.expression
        handled = true
      }
      if (ts.isCallExpression(e)) {
        const callee = e.expression.getText(src)
        const drops = PRISMA.test(callee) || /^Promise\.(all|allSettled)$/.test(callee)
          || (handled && WRITES.test(callee))
        if (drops) found.push(`${path}:${src.getLineAndCharacterOfPosition(node.getStart(src)).line + 1} ${callee}`)
      }
    }
    ts.forEachChild(node, visit)
  }
  visit(src)
  return found
}

describe('work a route starts', () => {
  it('is awaited or goes through afterResponse', () => {
    const root = join(__dirname, '../../src')
    expect([...files(join(root, 'app/api')), ...files(join(root, 'lib'))].flatMap(floating)).toEqual([])
  })
})
