import { vi } from 'vitest'

export interface Mark { userId: string; milestoneLevel: number; claimedAt: Date }

interface Where {
  userId: string
  milestoneLevel?: number | { in?: number[]; lt?: number; lte?: number; gt?: number; gte?: number }
  claimedAt?: { lt?: Date; gte?: Date }
}

function meets(row: Mark, where: Where): boolean {
  const level = where.milestoneLevel
  const n = row.milestoneLevel
  return row.userId === where.userId
    && (typeof level !== 'number' || n === level)
    && (typeof level !== 'object' || (
      (!level.in || level.in.includes(n)) && (level.lt === undefined || n < level.lt) && (level.lte === undefined || n <= level.lte)
      && (level.gt === undefined || n > level.gt) && (level.gte === undefined || n >= level.gte)))
    && (!where.claimedAt?.lt || row.claimedAt < where.claimedAt.lt)
    && (!where.claimedAt?.gte || row.claimedAt >= where.claimedAt.gte)
}

/** `milestone_claims` in memory, answering as Postgres does: what account-once.ts and account-day.ts ask of it. */
export function markTable(rows: Mark[] = []) {
  return {
    rows,
    createMany: vi.fn(async ({ data }: { data: Array<Omit<Mark, 'claimedAt'> & { claimedAt?: Date }>; skipDuplicates?: boolean }) => {
      const fresh = data.filter((d) => !rows.some((r) => r.userId === d.userId && r.milestoneLevel === d.milestoneLevel))
      rows.push(...fresh.map((d) => ({ userId: d.userId, milestoneLevel: d.milestoneLevel, claimedAt: d.claimedAt ?? new Date() })))
      return { count: fresh.length }
    }),
    updateMany: vi.fn(async ({ where, data }: { where: Where; data: { claimedAt: Date } }) => {
      const hit = rows.filter((r) => meets(r, where))
      for (const r of hit) r.claimedAt = data.claimedAt
      return { count: hit.length }
    }),
    findMany: vi.fn(async ({ where }: { where: Where }) => rows.filter((r) => meets(r, where)).map((r) => ({ ...r }))),
    count: vi.fn(async ({ where }: { where: Where }) => rows.filter((r) => meets(r, where)).length),
    findUnique: vi.fn(async ({ where }: { where: { userId_milestoneLevel: { userId: string; milestoneLevel: number } } }) => {
      const key = where.userId_milestoneLevel
      return rows.find((r) => r.userId === key.userId && r.milestoneLevel === key.milestoneLevel) ?? null
    }),
  }
}
