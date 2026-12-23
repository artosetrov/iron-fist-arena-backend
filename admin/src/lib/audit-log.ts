import type { Prisma } from '@prisma/client'
import { prisma } from './prisma'

/**
 * Records an admin action in admin_logs, where the Journal page reads it, and
 * mirrors it to the server console. Until 2026-12-23 it only wrote to the
 * console, so grants of gold and gems left no trace in the panel.
 *
 * Await it: a serverless function may stop before an un-awaited write lands.
 * It never throws, because the action it describes has already happened. Money
 * actions write their log row inside their own transaction instead.
 */
export async function auditLog(
  admin: { id: string; email?: string | null },
  action: string,
  target: string,
  details?: Record<string, unknown>
): Promise<void> {
  console.log(JSON.stringify({ level: 'audit', timestamp: new Date().toISOString(), adminId: admin.id, action, target, ...(details ? { details } : {}) }))
  try {
    await prisma.adminLog.create({
      data: { adminId: admin.id, action, target, details: (details ?? {}) as Prisma.InputJsonValue },
    })
  } catch (error) {
    console.error('[audit] failed to log:', action, target, error)
  }
}
