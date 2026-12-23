'use client'

import { useState } from 'react'
import { useRouter } from 'next/navigation'
import { Badge } from '@/components/ui/badge'
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '@/components/ui/card'
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select'
import { Database, CheckCircle, XCircle, Shield } from 'lucide-react'
import { formatDate } from '@/lib/utils'

type AdminUser = {
  id: string
  email: string | null
  username: string | null
  role: string
  lastLogin: string | null
  createdAt: string
}

export function SettingsClient({
  adminUsers,
  configCount,
  dbConnected,
  currentAdminId,
}: {
  adminUsers: AdminUser[]
  configCount: number
  dbConnected: boolean
  currentAdminId: string
}) {
  const router = useRouter()
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [updatingUserId, setUpdatingUserId] = useState<string | null>(null)

  async function handleRoleChange(userId: string, newRole: string) {
    setMessage('')
    setError('')
    setUpdatingUserId(userId)
    try {
      const res = await fetch('/api/settings/role', {
        method: 'PUT',
        headers: { 'Content-Type': 'application/json' },
        body: JSON.stringify({ userId, role: newRole }),
      })
      if (!res.ok) {
        const data = await res.json()
        setError(data.error || 'Не получилось сохранить')
        return
      }
      setMessage('Роль изменена')
      router.refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Не получилось сохранить')
    } finally {
      setUpdatingUserId(null)
    }
  }

  return (
    <>
      {error && (
        <div className="rounded-md bg-destructive/10 border border-destructive/30 px-4 py-3 text-sm text-destructive">
          {error}
        </div>
      )}
      {message && (
        <div className="rounded-md bg-green-600/10 border border-green-600/30 px-4 py-3 text-sm text-green-400">
          {message}
        </div>
      )}

      {/* Server Info */}
      <Card>
        <CardHeader>
          <div className="flex items-center gap-2">
            <Database className="h-5 w-5 text-muted-foreground" />
            <CardTitle>Сервер</CardTitle>
          </div>
          <CardDescription>Связь с базой и размер настроек.</CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <div className="grid grid-cols-1 sm:grid-cols-3 gap-4">
            <div className="rounded-lg border border-border p-4">
              <p className="text-xs text-muted-foreground mb-1">База</p>
              <div className="flex items-center gap-2">
                {dbConnected ? (
                  <>
                    <CheckCircle className="h-4 w-4 text-green-400" />
                    <span className="text-sm font-medium text-green-400">На связи</span>
                  </>
                ) : (
                  <>
                    <XCircle className="h-4 w-4 text-destructive" />
                    <span className="text-sm font-medium text-destructive">Нет связи</span>
                  </>
                )}
              </div>
            </div>
            <div className="rounded-lg border border-border p-4">
              <p className="text-xs text-muted-foreground mb-1">Настроек в базе</p>
              <p className="text-sm font-medium">{configCount}</p>
            </div>
            <div className="rounded-lg border border-border p-4">
              <p className="text-xs text-muted-foreground mb-1">Доступ к панели</p>
              <p className="text-sm font-medium">{adminUsers.length}</p>
            </div>
          </div>
        </CardContent>
      </Card>

      {/* Admin Role Management */}
      <Card>
        <CardHeader>
          <div className="flex items-center gap-2">
            <Shield className="h-5 w-5 text-muted-foreground" />
            <CardTitle>Доступ к панели</CardTitle>
          </div>
          <CardDescription>
            Зайти могут роли admin, developer и moderator. Баланс и вход меняет только admin.
          </CardDescription>
        </CardHeader>
        <CardContent>
          {adminUsers.length === 0 ? (
            <p className="text-sm text-muted-foreground">Никого нет.</p>
          ) : (
            <div className="rounded-lg border border-border">
              <table className="w-full text-sm">
                <thead>
                  <tr className="border-b border-border bg-muted/50">
                    <th className="px-4 py-3 text-left font-medium text-muted-foreground">Кто</th>
                    <th className="px-4 py-3 text-left font-medium text-muted-foreground">Почта</th>
                    <th className="px-4 py-3 text-left font-medium text-muted-foreground">Роль</th>
                    <th className="px-4 py-3 text-left font-medium text-muted-foreground">Был</th>
                    <th className="px-4 py-3 text-left font-medium text-muted-foreground">С нами с</th>
                  </tr>
                </thead>
                <tbody>
                  {adminUsers.map((user) => (
                    <tr key={user.id} className="border-b border-border">
                      <td className="px-4 py-3 font-medium">
                        {user.username || '---'}
                        {user.id === currentAdminId && (
                          <Badge variant="secondary" className="ml-2 text-xs">Ты</Badge>
                        )}
                      </td>
                      <td className="px-4 py-3 text-muted-foreground">{user.email || '---'}</td>
                      <td className="px-4 py-3">
                        {user.id === currentAdminId ? (
                          <Badge>{user.role}</Badge>
                        ) : (
                          <Select
                            value={user.role}
                            onValueChange={(v) => handleRoleChange(user.id, v)}
                            disabled={updatingUserId === user.id}
                          >
                            <SelectTrigger className="w-[140px] h-8">
                              <SelectValue />
                            </SelectTrigger>
                            <SelectContent>
                              <SelectItem value="admin">admin</SelectItem>
                              <SelectItem value="moderator">moderator</SelectItem>
                              <SelectItem value="developer">developer</SelectItem>
                              <SelectItem value="player">player, без доступа</SelectItem>
                            </SelectContent>
                          </Select>
                        )}
                      </td>
                      <td className="px-4 py-3 text-muted-foreground text-xs">
                        {user.lastLogin ? formatDate(user.lastLogin) : 'никогда'}
                      </td>
                      <td className="px-4 py-3 text-muted-foreground text-xs">
                        {formatDate(user.createdAt)}
                      </td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          )}
        </CardContent>
      </Card>
    </>
  )
}
