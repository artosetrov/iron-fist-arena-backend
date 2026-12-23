'use server'

import type { Prisma } from '@prisma/client'
import { revalidatePath } from 'next/cache'
import { prisma } from '@/lib/prisma'
import { getAdminUser, canModifyConfig } from '@/lib/auth'
import { callBackendAdminJson } from '@/lib/backend-admin'
import {
  BALANCE_KEYS, BALANCE_PARAMS, GAME_DEFAULTS, PARAM_BY_ID, crossCheck, liveNumber, readPath, writePath,
} from '@/lib/balance-schema'

/** One edited number: what the operator saw and what they want instead. */
export interface BalanceEdit { id: string; from: number; to: number }
export type BalanceResult = { ok: true } | { ok: false; error: string }

const PUBLISH = 'batch_update_balance'
const REVERT = 'revert_balance'

export interface BalanceVersion {
  id: string
  at: string
  who: string
  reason: string
  changes: { title: string; from: number; to: number }[]
  revert: boolean
  canRevert: boolean
}

/** Rows of game_config the panel can edit. A missing key means the game runs on the code value. */
async function loadRows(): Promise<Record<string, unknown>> {
  const rows = await prisma.gameConfig.findMany({ where: { key: { in: BALANCE_KEYS } }, select: { key: true, value: true } })
  return Object.fromEntries(rows.map((r) => [r.key, r.value]))
}

const numbersFrom = (rows: Record<string, unknown>) => Object.fromEntries(BALANCE_PARAMS.map((p) => [p.id, liveNumber(p, rows)]))

type VersionDetails = { reason?: string; changes?: { id: string; from: number; to: number }[]; before?: Record<string, unknown>; after?: Record<string, unknown> }

export async function getBalanceState(): Promise<{ values: Record<string, number>; versions: BalanceVersion[]; canEdit: boolean }> {
  const admin = await getAdminUser()
  if (!admin) throw new Error('Unauthorized')

  const [rows, logs] = await Promise.all([
    loadRows(),
    prisma.adminLog.findMany({ where: { action: { in: [PUBLISH, REVERT] } }, orderBy: { createdAt: 'desc' }, take: 15 }),
  ])
  const people = await prisma.user.findMany({ where: { id: { in: [...new Set(logs.map((l) => l.adminId))] } }, select: { id: true, username: true, email: true } })
  const names = new Map(people.map((p) => [p.id, p.username || p.email || 'Админ']))

  return {
    values: numbersFrom(rows),
    // Only the backend `admin` role may write config; a developer would get a 403.
    canEdit: admin.role === 'admin',
    versions: logs.map((log) => {
      const d = (log.details ?? {}) as VersionDetails
      return {
        id: log.id,
        at: log.createdAt.toISOString(),
        who: names.get(log.adminId) ?? 'Админ',
        reason: d.reason ?? '',
        revert: log.action === REVERT,
        canRevert: !!d.before,
        changes: (d.changes ?? []).map((c) => ({ title: PARAM_BY_ID.get(c.id)?.title ?? c.id, from: c.from, to: c.to })),
      }
    }),
  }
}

/** Writes whole config values; `undefined` removes the row so the code value applies again. */
async function writeValues(next: Record<string, unknown>, existing: Record<string, unknown>) {
  const updates = Object.entries(next).filter(([, v]) => v !== undefined).map(([key, value]) => ({ key, value, category: key.split('.')[0] }))
  if (updates.length > 0) {
    await callBackendAdminJson('/api/admin/config', { method: 'POST', body: JSON.stringify({ updates }) })
  }
  for (const [key, value] of Object.entries(next)) {
    if (value === undefined && key in existing) {
      await callBackendAdminJson(`/api/admin/config?key=${encodeURIComponent(key)}`, { method: 'DELETE' })
    }
  }
}

function explain(error: unknown): BalanceResult {
  const text = error instanceof Error ? error.message : ''
  if (text === 'Forbidden') return { ok: false, error: 'Менять баланс может только роль admin.' }
  return { ok: false, error: `Сервер игры не принял изменения${text ? `: ${text}` : '.'}` }
}

/**
 * Errors are RETURNED, not thrown: a production build replaces the message of
 * anything thrown out of a server action with an opaque digest.
 */
export async function publishBalance(edits: BalanceEdit[], reason: string): Promise<BalanceResult> {
  const admin = await getAdminUser()
  if (!admin) return { ok: false, error: 'Сессия закончилась, войди заново.' }
  if (!canModifyConfig(admin.role)) return { ok: false, error: 'Менять баланс может только роль admin.' }
  if (!Array.isArray(edits) || edits.length === 0) return { ok: false, error: 'Нечего публиковать.' }
  const why = String(reason ?? '').trim().slice(0, 500)
  if (!why) return { ok: false, error: 'Напиши, зачем меняем.' }

  const rows = await loadRows()
  const current = numbersFrom(rows)
  const next: Record<string, unknown> = {}

  for (const edit of edits) {
    const p = PARAM_BY_ID.get(edit.id)
    if (!p) return { ok: false, error: `Неизвестная настройка: ${edit.id}` }
    if (typeof edit.to !== 'number' || !Number.isFinite(edit.to)) return { ok: false, error: `${p.title}: нужно число.` }
    if (edit.to < p.min || edit.to > p.max) return { ok: false, error: `${p.title}: можно от ${p.min} до ${p.max}.` }
    if (current[p.id] !== edit.from) {
      return { ok: false, error: `${p.title}: пока ты правил, число уже стало ${current[p.id]}. Обнови страницу.` }
    }
    const root = next[p.key] ?? rows[p.key]
    // A row may hold only part of a JSON value; the rest lives in code.
    const usable = root !== undefined && (p.path.length === 0 || readPath(root, p.path) !== undefined) ? root : GAME_DEFAULTS[p.key]
    next[p.key] = writePath(usable, p.path, edit.to)
  }

  const problem = crossCheck((id) => edits.find((e) => e.id === id)?.to ?? current[id])
  if (problem) return { ok: false, error: problem }

  try {
    await writeValues(next, rows)
  } catch (error) {
    return explain(error)
  }
  await saveVersion(admin.id, PUBLISH, why, edits, Object.keys(next), rows, next)
  revalidatePath('/balance')
  return { ok: true }
}

async function saveVersion(adminId: string, action: string, reason: string, changes: BalanceEdit[], keys: string[], before: Record<string, unknown>, after: Record<string, unknown>) {
  const pick = (from: Record<string, unknown>) => Object.fromEntries(keys.map((k) => [k, from[k] ?? null]))
  try {
    await prisma.adminLog.create({
      data: { adminId, action, target: `${changes.length}`, details: { reason, changes, before: pick(before), after: pick(after) } as unknown as Prisma.InputJsonValue },
    })
  } catch (error) {
    console.error('[balance] version not logged', error)
  }
}

/** Puts back the values that stood before one publication. Touches only that publication's keys. */
export async function revertBalance(logId: string): Promise<BalanceResult> {
  const admin = await getAdminUser()
  if (!admin) return { ok: false, error: 'Сессия закончилась, войди заново.' }
  if (!canModifyConfig(admin.role)) return { ok: false, error: 'Менять баланс может только роль admin.' }

  const log = await prisma.adminLog.findUnique({ where: { id: String(logId) } })
  const before = ((log?.details ?? {}) as VersionDetails).before
  if (!log || ![PUBLISH, REVERT].includes(log.action) || !before) return { ok: false, error: 'У этой записи нет прежних чисел.' }

  const keys = Object.keys(before).filter((k) => BALANCE_KEYS.includes(k))
  const rows = await loadRows()
  const next: Record<string, unknown> = Object.fromEntries(keys.map((k) => [k, before[k] ?? undefined]))
  const restored = { ...rows, ...next }
  for (const k of keys) if (next[k] === undefined) delete restored[k]

  const current = numbersFrom(rows)
  const target = numbersFrom(restored)
  const changes = BALANCE_PARAMS.filter((p) => current[p.id] !== target[p.id]).map((p) => ({ id: p.id, from: current[p.id], to: target[p.id] }))
  if (changes.length === 0) return { ok: false, error: 'Эти числа уже стоят в игре.' }
  const problem = crossCheck((id) => target[id])
  if (problem) return { ok: false, error: problem }

  try {
    await writeValues(next, rows)
  } catch (error) {
    return explain(error)
  }
  await saveVersion(admin.id, REVERT, 'Возврат к прежним числам', changes, keys, rows, next)
  revalidatePath('/balance')
  return { ok: true }
}
