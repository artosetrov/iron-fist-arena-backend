'use client'

import { useState } from 'react'
import { useRouter } from 'next/navigation'
import {
  createConfigSnapshot,
  rollbackToSnapshot,
  deleteConfigSnapshot,
} from '@/actions/snapshots'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Textarea } from '@/components/ui/textarea'
import { Card, CardContent } from '@/components/ui/card'
import { Dialog, DialogContent, DialogHeader, DialogTitle, DialogTrigger } from '@/components/ui/dialog'
import { Table, TableBody, TableCell, TableHead, TableHeader, TableRow } from '@/components/ui/table'
import { Badge } from '@/components/ui/badge'
import { Save, Trash2, RotateCcw, Plus, AlertCircle, CheckCircle2 } from 'lucide-react'

type Snapshot = {
  id: string
  name: string
  description: string | null
  createdBy: string
  createdAt: string
  configCount: number
}

export function SnapshotsClient({ snapshots }: { snapshots: Snapshot[] }) {
  const router = useRouter()
  const [snapshotName, setSnapshotName] = useState('')
  const [snapshotDesc, setSnapshotDesc] = useState('')
  const [error, setError] = useState('')
  const [success, setSuccess] = useState('')
  const [isCreateDialogOpen, setIsCreateDialogOpen] = useState(false)
  const [rollbackConfirm, setRollbackConfirm] = useState<string | null>(null)
  const [deleteConfirm, setDeleteConfirm] = useState<string | null>(null)
  const [isCreating, setIsCreating] = useState(false)
  const [rollingBackId, setRollingBackId] = useState<string | null>(null)
  const [deletingId, setDeletingId] = useState<string | null>(null)

  async function handleCreateSnapshot() {
    if (!snapshotName.trim()) {
      setError('Снимку нужно название')
      return
    }

    setError('')
    setSuccess('')
    setIsCreating(true)
    try {
      await createConfigSnapshot(snapshotName, snapshotDesc || undefined)
      setSnapshotName('')
      setSnapshotDesc('')
      setIsCreateDialogOpen(false)
      setSuccess('Снимок сделан')
      router.refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Не получилось сохранить')
    } finally {
      setIsCreating(false)
    }
  }

  async function handleRollback(snapshotId: string, snapshotName: string) {
    setRollbackConfirm(null)
    setError('')
    setSuccess('')
    setRollingBackId(snapshotId)
    try {
      const result = await rollbackToSnapshot(snapshotId)
      setSuccess(`Вернули снимок «${snapshotName}», настроек: ${result.restoredCount}.`)
      router.refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Не получилось сохранить')
    } finally {
      setRollingBackId(null)
    }
  }

  async function handleDelete(snapshotId: string) {
    setDeleteConfirm(null)
    setError('')
    setSuccess('')
    setDeletingId(snapshotId)
    try {
      await deleteConfigSnapshot(snapshotId)
      setSuccess('Снимок удалён')
      router.refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Не получилось удалить')
    } finally {
      setDeletingId(null)
    }
  }

  const getShortDate = (isoString: string) => {
    const date = new Date(isoString)
    return date.toLocaleDateString('ru-RU') + ' ' + date.toLocaleTimeString([], { hour: '2-digit', minute: '2-digit' })
  }

  if (snapshots.length === 0) {
    return (
      <div className="space-y-4">
        {error && (
          <Card className="border-red-500 bg-red-50">
            <CardContent className="flex items-start gap-3 pt-6">
              <AlertCircle className="h-5 w-5 text-red-600 flex-shrink-0 mt-0.5" />
              <div className="text-sm text-red-800">{error}</div>
            </CardContent>
          </Card>
        )}

        <Card>
          <CardContent className="flex flex-col items-center justify-center py-12">
            <div className="text-center space-y-4">
              <p className="text-muted-foreground">Снимков пока нет.</p>
              <p className="text-sm text-muted-foreground">
                Сделай снимок перед большой правкой.
              </p>
              <Dialog open={isCreateDialogOpen} onOpenChange={setIsCreateDialogOpen}>
                <DialogTrigger asChild>
                  <Button>
                    <Plus className="mr-2 h-4 w-4" />
                    Сделать первый снимок
                  </Button>
                </DialogTrigger>
                <DialogContent>
                  <DialogHeader>
                    <DialogTitle>Новый снимок</DialogTitle>
                  </DialogHeader>
                  <div className="space-y-4 py-4">
                    <div>
                      <label className="text-sm font-medium mb-2 block">Название</label>
                      <Input
                        placeholder="например: перед релизом 1.0.7"
                        value={snapshotName}
                        onChange={(e) => setSnapshotName(e.target.value)}
                      />
                    </div>
                    <div>
                      <label className="text-sm font-medium mb-2 block">Описание, если нужно</label>
                      <Textarea
                        placeholder="Что в этом снимке…"
                        value={snapshotDesc}
                        onChange={(e) => setSnapshotDesc(e.target.value)}
                        className="min-h-20"
                      />
                    </div>
                    <div className="flex justify-end gap-2">
                      <Button variant="outline" onClick={() => setIsCreateDialogOpen(false)}>
                        Отмена
                      </Button>
                      <Button onClick={handleCreateSnapshot} disabled={isCreating}>
                        <Save className="mr-2 h-4 w-4" />
                        {isCreating ? 'Создаю…' : 'Сделать снимок'}
                      </Button>
                    </div>
                  </div>
                </DialogContent>
              </Dialog>
            </div>
          </CardContent>
        </Card>
      </div>
    )
  }

  return (
    <div className="space-y-4">
      {error && (
        <Card className="border-red-500 bg-red-50">
          <CardContent className="flex items-start gap-3 pt-6">
            <AlertCircle className="h-5 w-5 text-red-600 flex-shrink-0 mt-0.5" />
            <div className="text-sm text-red-800">{error}</div>
          </CardContent>
        </Card>
      )}

      {success && (
        <Card className="border-green-500 bg-green-50">
          <CardContent className="flex items-start gap-3 pt-6">
            <CheckCircle2 className="h-5 w-5 text-green-600 flex-shrink-0 mt-0.5" />
            <div className="text-sm text-green-800">{success}</div>
          </CardContent>
        </Card>
      )}

      <div className="flex justify-end">
        <Dialog open={isCreateDialogOpen} onOpenChange={setIsCreateDialogOpen}>
          <DialogTrigger asChild>
            <Button>
              <Plus className="mr-2 h-4 w-4" />
              Сделать снимок
            </Button>
          </DialogTrigger>
          <DialogContent>
            <DialogHeader>
              <DialogTitle>Новый снимок</DialogTitle>
            </DialogHeader>
            <div className="space-y-4 py-4">
              <div>
                <label className="text-sm font-medium mb-2 block">Название</label>
                <Input
                  placeholder="например: перед релизом 1.0.7"
                  value={snapshotName}
                  onChange={(e) => setSnapshotName(e.target.value)}
                />
              </div>
              <div>
                <label className="text-sm font-medium mb-2 block">Описание, если нужно</label>
                <Textarea
                  placeholder="Что в этом снимке…"
                  value={snapshotDesc}
                  onChange={(e) => setSnapshotDesc(e.target.value)}
                  className="min-h-20"
                />
              </div>
              <div className="flex justify-end gap-2">
                <Button variant="outline" onClick={() => setIsCreateDialogOpen(false)}>
                  Отмена
                </Button>
                <Button onClick={handleCreateSnapshot} disabled={isCreating}>
                  <Save className="mr-2 h-4 w-4" />
                  {isCreating ? 'Создаю…' : 'Сделать снимок'}
                </Button>
              </div>
            </div>
          </DialogContent>
        </Dialog>
      </div>

      <Card>
        <CardContent className="pt-6">
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Название</TableHead>
                <TableHead>Настроек</TableHead>
                <TableHead>Создано</TableHead>
                <TableHead>Описание</TableHead>
                <TableHead className="text-right">Действия</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {snapshots.map((snapshot) => (
                <TableRow key={snapshot.id}>
                  <TableCell className="font-medium">{snapshot.name}</TableCell>
                  <TableCell>
                    <Badge variant="secondary">настроек: {snapshot.configCount}</Badge>
                  </TableCell>
                  <TableCell className="text-sm text-muted-foreground">{getShortDate(snapshot.createdAt)}</TableCell>
                  <TableCell className="text-sm text-muted-foreground max-w-xs truncate">
                    {snapshot.description || 'Без описания'}
                  </TableCell>
                  <TableCell className="text-right">
                    <div className="flex justify-end gap-2">
                      <Dialog
                        open={rollbackConfirm === snapshot.id}
                        onOpenChange={(open) => setRollbackConfirm(open ? snapshot.id : null)}
                      >
                        <DialogTrigger asChild>
                          <Button variant="outline" size="sm" title="Вернуть этот снимок">
                            <RotateCcw className="h-4 w-4" />
                          </Button>
                        </DialogTrigger>
                        <DialogContent>
                          <DialogHeader>
                            <DialogTitle>Вернуть все настройки?</DialogTitle>
                          </DialogHeader>
                          <div className="py-4 space-y-4">
                            <p className="text-sm">
                              Вернём снимок <strong>{snapshot.name}</strong>?
                            </p>
                            <p className="text-sm text-muted-foreground">
                              Перед этим сохраним то, что стоит сейчас. Вернётся всё сразу, вместе с раскладкой города.
                            </p>
                            <div className="flex justify-end gap-2">
                              <Button
                                variant="outline"
                                onClick={() => setRollbackConfirm(null)}
                              >
                                Отмена
                              </Button>
                              <Button
                                variant="destructive"
                                onClick={() => handleRollback(snapshot.id, snapshot.name)}
                                disabled={rollingBackId === snapshot.id || deletingId !== null}
                              >
                                {rollingBackId === snapshot.id ? 'Возвращаю…' : 'Вернуть все настройки?'}
                              </Button>
                            </div>
                          </div>
                        </DialogContent>
                      </Dialog>

                      <Dialog
                        open={deleteConfirm === snapshot.id}
                        onOpenChange={(open) => setDeleteConfirm(open ? snapshot.id : null)}
                      >
                        <DialogTrigger asChild>
                          <Button variant="destructive" size="sm" title="Удалить этот снимок">
                            <Trash2 className="h-4 w-4" />
                          </Button>
                        </DialogTrigger>
                        <DialogContent>
                          <DialogHeader>
                            <DialogTitle>Удалить снимок</DialogTitle>
                          </DialogHeader>
                          <div className="py-4 space-y-4">
                            <p className="text-sm">
                              Удалить снимок <strong>{snapshot.name}</strong>?
                            </p>
                            <p className="text-sm text-muted-foreground">
                              Вернуть нельзя.
                            </p>
                            <div className="flex justify-end gap-2">
                              <Button
                                variant="outline"
                                onClick={() => setDeleteConfirm(null)}
                              >
                                Отмена
                              </Button>
                              <Button
                                variant="destructive"
                                onClick={() => handleDelete(snapshot.id)}
                                disabled={deletingId === snapshot.id || rollingBackId !== null}
                              >
                                {deletingId === snapshot.id ? 'Удаляю…' : 'Удалить снимок'}
                              </Button>
                            </div>
                          </div>
                        </DialogContent>
                      </Dialog>
                    </div>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </CardContent>
      </Card>
    </div>
  )
}
