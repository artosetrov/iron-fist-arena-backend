'use client'

import { useState } from 'react'
import { useRouter } from 'next/navigation'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Badge } from '@/components/ui/badge'
import {
  Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription,
} from '@/components/ui/dialog'
import { Plus, Search, Trash2, Pencil, Castle } from 'lucide-react'

type DungeonSummary = {
  id: string
  slug: string
  name: string
  levelReq: number
  difficulty: string
  dungeonType: string
  energyCost: number
  isActive: boolean
  sortOrder: number
  goldReward: number
  xpReward: number
  bosses: { id: string; name: string; floorNumber: number }[]
  _count: { waves: number; drops: number }
}

const DIFFICULTY_COLORS: Record<string, string> = {
  easy: 'bg-green-600/20 text-green-400 border-green-600',
  normal: 'bg-blue-600/20 text-blue-400 border-blue-600',
  hard: 'bg-orange-600/20 text-orange-400 border-orange-600',
  nightmare: 'bg-red-600/20 text-red-400 border-red-600',
}

const TYPE_COLORS: Record<string, string> = {
  story: 'bg-purple-600/20 text-purple-400 border-purple-600',
  side: 'bg-zinc-600/20 text-zinc-400 border-zinc-600',
  event: 'bg-yellow-600/20 text-yellow-400 border-yellow-600',
  endgame: 'bg-red-600/20 text-red-400 border-red-600',
}

export function DungeonsClient({ dungeons }: { dungeons: DungeonSummary[] }) {
  const router = useRouter()
  const [search, setSearch] = useState('')
  const [deleteDialogOpen, setDeleteDialogOpen] = useState(false)
  const [deletingDungeon, setDeletingDungeon] = useState<DungeonSummary | null>(null)
  const [error, setError] = useState('')
  const [isCreating, setIsCreating] = useState(false)
  const [isDeleting, setIsDeleting] = useState(false)

  const filtered = dungeons.filter((d) =>
    d.name.toLowerCase().includes(search.toLowerCase()) ||
    d.slug.toLowerCase().includes(search.toLowerCase())
  )

  function handleCreate() {
    void (async () => {
      setError('')
      setIsCreating(true)
      try {
        const res = await fetch('/api/dungeons', {
          method: 'POST',
          headers: { 'Content-Type': 'application/json' },
          body: JSON.stringify({ name: 'New Dungeon', slug: `dungeon_${Date.now()}` }),
        })
        if (!res.ok) {
          const data = await res.json()
          setError(data.error || 'Не получилось сохранить')
          return
        }
        const dungeon = await res.json()
        router.push(`/dungeons/${dungeon.id}`)
      } catch (err) {
        setError(err instanceof Error ? err.message : 'Не получилось сохранить')
      } finally {
        setIsCreating(false)
      }
    })()
  }

  function openDelete(d: DungeonSummary) {
    setDeletingDungeon(d)
    setDeleteDialogOpen(true)
  }

  async function handleDelete() {
    if (!deletingDungeon) return
    setIsDeleting(true)
    try {
      const res = await fetch(`/api/dungeons/${deletingDungeon.id}`, { method: 'DELETE' })
      if (!res.ok) {
        const data = await res.json()
        setError(data.error || 'Не получилось удалить')
        return
      }
      setDeleteDialogOpen(false)
      setDeletingDungeon(null)
      router.refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Не получилось удалить')
    } finally {
      setIsDeleting(false)
    }
  }

  return (
    <>
      {error && (
        <div className="rounded-md bg-destructive/10 border border-destructive/30 px-4 py-3 text-sm text-destructive">
          {error}
          <button className="ml-2 underline" onClick={() => setError('')}>Закрыть</button>
        </div>
      )}

      <div className="flex flex-wrap items-center gap-3">
        <div className="relative flex-1 min-w-[200px] max-w-sm">
          <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            placeholder="Найти подземелье…"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="pl-9"
          />
        </div>
        <Button onClick={handleCreate} disabled={isCreating}>
          <Plus className="mr-2 h-4 w-4" />
          {isCreating ? 'Создаю…' : 'Новое подземелье'}
        </Button>
      </div>

      <div className="rounded-lg border border-border">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-border bg-muted/50">
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Подземелье</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Ключ</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">С уровня</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Сложность</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Тип</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Боссы</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Статус</th>
              <th className="px-4 py-3 text-right font-medium text-muted-foreground">Действия</th>
            </tr>
          </thead>
          <tbody>
            {filtered.length === 0 ? (
              <tr>
                <td colSpan={8} className="px-4 py-12 text-center text-muted-foreground">
                  <Castle className="mx-auto mb-3 h-8 w-8 opacity-40" />
                  <p>Подземелий не нашлось.</p>
                  <p className="text-xs mt-1">Создай первое.</p>
                </td>
              </tr>
            ) : (
              filtered.map((d) => (
                <tr
                  key={d.id}
                  className="border-b border-border hover:bg-muted/30 cursor-pointer transition-colors"
                  onClick={() => router.push(`/dungeons/${d.id}`)}
                >
                  <td className="px-4 py-3 font-medium">{d.name}</td>
                  <td className="px-4 py-3 text-muted-foreground font-mono text-xs">{d.slug}</td>
                  <td className="px-4 py-3">{d.levelReq}</td>
                  <td className="px-4 py-3">
                    <Badge className={DIFFICULTY_COLORS[d.difficulty] ?? ''}>
                      {d.difficulty}
                    </Badge>
                  </td>
                  <td className="px-4 py-3">
                    <Badge className={TYPE_COLORS[d.dungeonType] ?? ''}>
                      {d.dungeonType}
                    </Badge>
                  </td>
                  <td className="px-4 py-3">
                    {d.bosses.length > 0
                      ? `${d.bosses.length} (${d.bosses[d.bosses.length - 1]?.name})`
                      : '0'}
                  </td>
                  <td className="px-4 py-3">
                    <Badge className={d.isActive
                      ? 'bg-green-600/20 text-green-400 border-green-600'
                      : 'bg-zinc-600/20 text-zinc-400 border-zinc-600'
                    }>
                      {d.isActive ? 'Включено' : 'Скрыто'}
                    </Badge>
                  </td>
                  <td className="px-4 py-3 text-right">
                    <div className="flex items-center justify-end gap-1">
                      <Button
                        variant="ghost"
                        size="icon"
                        onClick={(e) => { e.stopPropagation(); router.push(`/dungeons/${d.id}`) }} aria-label="Изменить">
                        <Pencil className="h-4 w-4" />
                      </Button>
                      <Button
                        variant="ghost"
                        size="icon"
                        onClick={(e) => { e.stopPropagation(); openDelete(d) }} aria-label="Удалить">
                        <Trash2 className="h-4 w-4 text-destructive" />
                      </Button>
                    </div>
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>

      <p className="text-sm text-muted-foreground">
        Показано {filtered.length} из {dungeons.length}
      </p>

      <Dialog open={deleteDialogOpen} onOpenChange={setDeleteDialogOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Удалить подземелье</DialogTitle>
            <DialogDescription>
              Are you sure you want to delete &quot;{deletingDungeon?.name}&quot;?
              Вместе с ним исчезнут боссы, умения и добыча. Вернуть нельзя.
            </DialogDescription>
          </DialogHeader>
          <div className="flex justify-end gap-3 pt-2">
            <Button variant="outline" onClick={() => setDeleteDialogOpen(false)} disabled={isDeleting}>
              Отмена
            </Button>
            <Button variant="destructive" onClick={handleDelete} disabled={isDeleting}>
              {isDeleting ? 'Удаляю…' : 'Удалить'}
            </Button>
          </div>
        </DialogContent>
      </Dialog>
    </>
  )
}
