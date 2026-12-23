'use client'

import { useMemo, useState } from 'react'
import { useRouter } from 'next/navigation'
import { toast } from 'sonner'
import { Input } from '@/components/ui/input'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Badge } from '@/components/ui/badge'
import {
  Dialog, DialogContent, DialogDescription, DialogFooter,
  DialogHeader, DialogTitle,
} from '@/components/ui/dialog'
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select'
import {
  Search, Trophy, Target, TrendingUp, Plus, Pencil,
  Trash2, Loader2, ToggleLeft, ToggleRight,
} from 'lucide-react'
import {
  createAchievementDefinition,
  updateAchievementDefinition,
  deleteAchievementDefinition,
} from '@/actions/achievement-definitions'
import {
  ACHIEVEMENT_CATEGORIES,
  ACHIEVEMENT_COSMETIC_REWARD_TYPES,
  ACHIEVEMENT_REWARD_TYPES,
  rewardTypeRequiresRewardId,
  type AchievementDefinitionRecord,
} from '@/lib/achievement-definitions'

// ---------------------------------------------------------------------------
// Types
// ---------------------------------------------------------------------------

type AchievementStat = {
  achievementKey: string
  totalCount: number
  completedCount: number
  completionRate: number
}

type OverallStats = {
  totalAchievements: number
  completedAchievements: number
  overallCompletionRate: number
}

type AchievementDef = AchievementDefinitionRecord & {
  createdAt: Date
  updatedAt: Date
}

type FormData = {
  key: string
  title: string
  description: string
  category: string
  target: string
  rewardType: string
  rewardAmount: string
  rewardId: string
  icon: string
  sortOrder: string
}

const EMPTY_FORM: FormData = {
  key: '', title: '', description: '', category: '',
  target: '1', rewardType: 'gold', rewardAmount: '100',
  rewardId: '', icon: '', sortOrder: '0',
}

const CATEGORIES = [...ACHIEVEMENT_CATEGORIES]
const REWARD_TYPES = [...ACHIEVEMENT_REWARD_TYPES]

const CATEGORY_COLORS: Record<string, string> = {
  pvp: 'bg-red-900/40 text-red-300 border-red-700/50',
  revenge: 'bg-orange-900/40 text-orange-300 border-orange-700/50',
  progression: 'bg-blue-900/40 text-blue-300 border-blue-700/50',
  prestige: 'bg-purple-900/40 text-purple-300 border-purple-700/50',
  equipment: 'bg-amber-900/40 text-amber-300 border-amber-700/50',
  dungeon: 'bg-emerald-900/40 text-emerald-300 border-emerald-700/50',
  economy: 'bg-yellow-900/40 text-yellow-300 border-yellow-700/50',
  minigame: 'bg-pink-900/40 text-pink-300 border-pink-700/50',
  ranking: 'bg-cyan-900/40 text-cyan-300 border-cyan-700/50',
  daily: 'bg-indigo-900/40 text-indigo-300 border-indigo-700/50',
}

// ---------------------------------------------------------------------------
// Component
// ---------------------------------------------------------------------------

export function AchievementsClient({
  stats,
  overall,
  definitions: initialDefs,
}: {
  stats: AchievementStat[]
  overall: OverallStats
  definitions: AchievementDef[]
}) {
  const router = useRouter()
  const [search, setSearch] = useState('')
  const [categoryFilter, setCategoryFilter] = useState('all')
  const [tab, setTab] = useState<'definitions' | 'stats'>('definitions')

  // Dialog state
  const [dialogOpen, setDialogOpen] = useState(false)
  const [deleteDialogOpen, setDeleteDialogOpen] = useState(false)
  const [editingDef, setEditingDef] = useState<AchievementDef | null>(null)
  const [deletingDef, setDeletingDef] = useState<AchievementDef | null>(null)
  const [form, setForm] = useState<FormData>(EMPTY_FORM)
  const [saving, setSaving] = useState(false)

  // ---- helpers ----

  const refresh = () => router.refresh()
  const getErrorMessage = (error: unknown) =>
    error instanceof Error ? error.message : 'Запрос не прошёл'

  const parseWholeNumber = (value: string) => {
    const parsed = Number.parseInt(value, 10)
    return Number.isInteger(parsed) ? parsed : 0
  }

  const updateField = (field: keyof FormData, value: string) =>
    setForm((f) => ({ ...f, [field]: value }))

  const cosmeticRewardSelected = rewardTypeRequiresRewardId(
    form.rewardType as (typeof ACHIEVEMENT_REWARD_TYPES)[number]
  )

  const openCreate = () => {
    setEditingDef(null)
    setForm(EMPTY_FORM)
    setDialogOpen(true)
  }

  const openEdit = (def: AchievementDef) => {
    setEditingDef(def)
    setForm({
      key: def.key,
      title: def.title,
      description: def.description,
      category: def.category,
      target: String(def.target),
      rewardType: def.rewardType,
      rewardAmount: String(def.rewardAmount),
      rewardId: def.rewardId ?? '',
      icon: def.icon ?? '',
      sortOrder: String(def.sortOrder),
    })
    setDialogOpen(true)
  }

  const openDelete = (def: AchievementDef) => {
    setDeletingDef(def)
    setDeleteDialogOpen(true)
  }

  const handleSave = async () => {
    setSaving(true)
    try {
      if (editingDef) {
        await updateAchievementDefinition(editingDef.id, {
          title: form.title,
          description: form.description,
          category: form.category,
          target: parseWholeNumber(form.target),
          rewardType: form.rewardType,
          rewardAmount: parseWholeNumber(form.rewardAmount),
          rewardId: form.rewardId || null,
          icon: form.icon || null,
          sortOrder: parseWholeNumber(form.sortOrder),
        })
      } else {
        await createAchievementDefinition({
          key: form.key,
          title: form.title,
          description: form.description,
          category: form.category,
          target: parseWholeNumber(form.target),
          rewardType: form.rewardType,
          rewardAmount: parseWholeNumber(form.rewardAmount),
          rewardId: form.rewardId || null,
          icon: form.icon || undefined,
          sortOrder: parseWholeNumber(form.sortOrder),
        })
      }
      setDialogOpen(false)
      toast.success(editingDef ? 'Достижение изменено' : 'Достижение создано')
      refresh()
    } catch (error) {
      toast.error(getErrorMessage(error))
    } finally {
      setSaving(false)
    }
  }

  const handleDelete = async () => {
    if (!deletingDef) return
    setSaving(true)
    try {
      await deleteAchievementDefinition(deletingDef.id)
      setDeleteDialogOpen(false)
      setDeletingDef(null)
      toast.success('Достижение удалено')
      refresh()
    } catch (error) {
      toast.error(getErrorMessage(error))
    } finally {
      setSaving(false)
    }
  }

  const handleToggleActive = async (def: AchievementDef) => {
    try {
      await updateAchievementDefinition(def.id, { active: !def.active })
      toast.success(def.active ? 'Достижение выключено' : 'Достижение включено')
      refresh()
    } catch (error) {
      toast.error(getErrorMessage(error))
    }
  }

  // ---- filtered lists ----

  const filteredDefs = useMemo(() => {
    let list = initialDefs
    if (categoryFilter !== 'all') {
      list = list.filter((d) => d.category === categoryFilter)
    }
    if (search) {
      const q = search.toLowerCase()
      list = list.filter(
        (d) =>
          d.key.toLowerCase().includes(q) ||
          d.title.toLowerCase().includes(q) ||
          d.description.toLowerCase().includes(q)
      )
    }
    return list
  }, [initialDefs, categoryFilter, search])

  const filteredStats = useMemo(() => {
    if (!search) return stats
    return stats.filter((s) =>
      s.achievementKey.toLowerCase().includes(search.toLowerCase())
    )
  }, [stats, search])

  const uniqueKeys = stats.length

  // ---- render ----

  return (
    <>
      {/* Summary Cards */}
      <div className="grid gap-4 sm:grid-cols-3">
        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">
              Список
            </CardTitle>
            <Trophy className="h-4 w-4 text-amber-400" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{initialDefs.length}</div>
            <p className="text-xs text-muted-foreground">
              {initialDefs.filter((d) => d.active).length} включено, {initialDefs.filter((d) => !d.active).length} выключено
            </p>
          </CardContent>
        </Card>
        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">
              Всего получено
            </CardTitle>
            <Target className="h-4 w-4 text-green-400" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{overall.completedAchievements.toLocaleString('ru-RU')}</div>
            <p className="text-xs text-muted-foreground">из {overall.totalAchievements.toLocaleString('ru-RU')}</p>
          </CardContent>
        </Card>
        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">
              Доля получивших
            </CardTitle>
            <TrendingUp className="h-4 w-4 text-purple-400" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{overall.overallCompletionRate}%</div>
            <p className="text-xs text-muted-foreground">среди всех игроков</p>
          </CardContent>
        </Card>
      </div>

      {/* Tabs */}
      <div className="flex items-center gap-4 border-b border-border pb-2">
        <button
          onClick={() => setTab('definitions')}
          className={`pb-2 text-sm font-medium transition-colors ${
            tab === 'definitions'
              ? 'border-b-2 border-primary text-foreground'
              : 'text-muted-foreground hover:text-foreground'
          }`}
        >
          Список ({initialDefs.length})
        </button>
        <button
          onClick={() => setTab('stats')}
          className={`pb-2 text-sm font-medium transition-colors ${
            tab === 'stats'
              ? 'border-b-2 border-primary text-foreground'
              : 'text-muted-foreground hover:text-foreground'
          }`}
        >
          Кто получил ({uniqueKeys})
        </button>
      </div>

      {/* Toolbar */}
      <div className="flex flex-wrap items-center gap-3">
        <div className="relative flex-1 min-w-[200px] max-w-sm">
          <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            placeholder="Найти достижение…"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="pl-9"
          />
        </div>

        {tab === 'definitions' && (
          <Select value={categoryFilter} onValueChange={setCategoryFilter}>
            <SelectTrigger className="w-[160px]">
              <SelectValue placeholder="Категория" />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="all">Все категории</SelectItem>
              {CATEGORIES.map((c) => (
                <SelectItem key={c} value={c}>
                  {c.charAt(0).toUpperCase() + c.slice(1)}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        )}

        {tab === 'definitions' && (
          <div className="flex items-center gap-2 ml-auto">
            <Button size="sm" onClick={openCreate}>
              <Plus className="h-4 w-4 mr-1" /> Добавить достижение
            </Button>
          </div>
        )}
      </div>

      {/* DEFINITIONS TAB */}
      {tab === 'definitions' && (
        <>
          <div className="rounded-lg border border-border">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-muted/50">
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Ключ</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Название</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Категория</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Цель</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Награда</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Статус</th>
                  <th className="px-4 py-3 text-right font-medium text-muted-foreground">Действия</th>
                </tr>
              </thead>
              <tbody>
                {filteredDefs.length === 0 ? (
                  <tr>
                    <td colSpan={7} className="px-4 py-8 text-center text-muted-foreground">
                      {initialDefs.length === 0
                        ? 'В базе достижений нет, игра берёт список из кода.'
                        : 'Ничего не нашлось.'}
                    </td>
                  </tr>
                ) : (
                  filteredDefs.map((def) => (
                    <tr key={def.id} className="border-b border-border hover:bg-muted/30 transition-colors">
                      <td className="px-4 py-3 font-mono text-xs">{def.key}</td>
                      <td className="px-4 py-3 font-medium">{def.title}</td>
                      <td className="px-4 py-3">
                        <Badge variant="outline" className={CATEGORY_COLORS[def.category] ?? ''}>
                          {def.category}
                        </Badge>
                      </td>
                      <td className="px-4 py-3 font-mono">{def.target.toLocaleString('ru-RU')}</td>
                      <td className="px-4 py-3">
                        <span className="font-medium">{def.rewardAmount}</span>{' '}
                        <span className="text-muted-foreground">{def.rewardType}</span>
                        {def.rewardId && (
                          <div className="mt-1 font-mono text-[11px] text-muted-foreground">
                            {def.rewardId}
                          </div>
                        )}
                      </td>
                      <td className="px-4 py-3">
                        <button
                          onClick={() => handleToggleActive(def)}
                          className="flex items-center gap-1 text-xs"
                          title={def.active ? 'Нажми, чтобы выключить' : 'Нажми, чтобы включить'}
                        >
                          {def.active ? (
                            <><ToggleRight className="h-4 w-4 text-green-400" /> <span className="text-green-400">Включено</span></>
                          ) : (
                            <><ToggleLeft className="h-4 w-4 text-muted-foreground" /> <span className="text-muted-foreground">Выключено</span></>
                          )}
                        </button>
                      </td>
                      <td className="px-4 py-3 text-right">
                        <div className="flex items-center justify-end gap-1">
                          <Button variant="ghost" size="sm" onClick={() => openEdit(def)} aria-label="Изменить">
                            <Pencil className="h-3.5 w-3.5" />
                          </Button>
                          <Button variant="ghost" size="sm" onClick={() => openDelete(def)} className="text-red-400 hover:text-red-300" aria-label="Удалить">
                            <Trash2 className="h-3.5 w-3.5" />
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
            Показано {filteredDefs.length} из {initialDefs.length}
          </p>
        </>
      )}

      {/* STATS TAB */}
      {tab === 'stats' && (
        <>
          <div className="rounded-lg border border-border">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-muted/50">
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Ключ достижения</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Идут к цели</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Получили</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Получили, %</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Прогресс</th>
                </tr>
              </thead>
              <tbody>
                {filteredStats.length === 0 ? (
                  <tr>
                    <td colSpan={5} className="px-4 py-8 text-center text-muted-foreground">
                      Пока никто не продвинулся.
                    </td>
                  </tr>
                ) : (
                  filteredStats.map((stat) => (
                    <tr key={stat.achievementKey} className="border-b border-border hover:bg-muted/30 transition-colors">
                      <td className="px-4 py-3 font-mono text-sm">{stat.achievementKey}</td>
                      <td className="px-4 py-3">{stat.totalCount.toLocaleString('ru-RU')}</td>
                      <td className="px-4 py-3">{stat.completedCount.toLocaleString('ru-RU')}</td>
                      <td className="px-4 py-3 font-medium">
                        <span className={
                          stat.completionRate >= 75 ? 'text-green-400' :
                          stat.completionRate >= 50 ? 'text-amber-400' :
                          stat.completionRate >= 25 ? 'text-orange-400' :
                          'text-red-400'
                        }>
                          {stat.completionRate}%
                        </span>
                      </td>
                      <td className="px-4 py-3">
                        <div className="flex items-center gap-2">
                          <div className="h-2 flex-1 max-w-[120px] rounded-full bg-muted overflow-hidden">
                            <div
                              className="h-full rounded-full bg-primary transition-all"
                              style={{ width: `${stat.completionRate}%` }}
                            />
                          </div>
                        </div>
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
          <p className="text-sm text-muted-foreground">
            Показано {filteredStats.length} из {stats.length}
          </p>
        </>
      )}

      {/* CREATE / EDIT DIALOG */}
      <Dialog open={dialogOpen} onOpenChange={setDialogOpen}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>{editingDef ? 'Изменить достижение' : 'Новое достижение'}</DialogTitle>
            <DialogDescription>
              {editingDef
                ? `Правим ${editingDef.key}`
                : 'Что нужно сделать и что за это дадут.'}
            </DialogDescription>
          </DialogHeader>

          <div className="grid gap-4 py-2">
            {!editingDef && (
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Ключ</label>
                <Input
                  placeholder="например pvp_wins_200"
                  value={form.key}
                  onChange={(e) => updateField('key', e.target.value)}
                />
                <p className="text-xs text-muted-foreground">Уникальное имя латиницей через подчёркивание. Потом не поменять.</p>
              </div>
            )}

            <div className="grid grid-cols-2 gap-4">
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Название</label>
                <Input
                  placeholder="Win 200 PvP Battles"
                  value={form.title}
                  onChange={(e) => updateField('title', e.target.value)}
                />
              </div>
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Категория</label>
                <Select value={form.category} onValueChange={(v) => updateField('category', v)}>
                  <SelectTrigger>
                    <SelectValue placeholder="Выбери…" />
                  </SelectTrigger>
                  <SelectContent>
                    {CATEGORIES.map((c) => (
                      <SelectItem key={c} value={c}>
                        {c.charAt(0).toUpperCase() + c.slice(1)}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
            </div>

            <div className="grid gap-1.5">
              <label className="text-sm font-medium">Описание</label>
              <Input
                placeholder="Win 200 PvP battles"
                value={form.description}
                onChange={(e) => updateField('description', e.target.value)}
              />
            </div>

            <div className="grid grid-cols-3 gap-4">
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Цель</label>
                <Input
                  type="number"
                  value={form.target}
                  min="1"
                  onChange={(e) => updateField('target', e.target.value)}
                />
              </div>
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Что дают</label>
                <Select value={form.rewardType} onValueChange={(v) => updateField('rewardType', v)}>
                  <SelectTrigger>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {REWARD_TYPES.map((t) => (
                      <SelectItem key={t} value={t}>
                        {t.charAt(0).toUpperCase() + t.slice(1)}
                      </SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Сколько</label>
                <Input
                  type="number"
                  value={form.rewardAmount}
                  min="1"
                  onChange={(e) => updateField('rewardAmount', e.target.value)}
                />
              </div>
            </div>

            {cosmeticRewardSelected && (
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Ключ награды</label>
                <Input
                  placeholder={ACHIEVEMENT_COSMETIC_REWARD_TYPES.includes(form.rewardType as 'title' | 'frame')
                    ? `e.g. ${form.rewardType === 'title' ? 'chosen' : 'ornate_gold'}`
                    : 'reward identifier'}
                  value={form.rewardId}
                  onChange={(e) => updateField('rewardId', e.target.value)}
                />
                <p className="text-xs text-muted-foreground">
                  Для титула или рамки укажи ключ из каталога.
                </p>
              </div>
            )}

            <div className="grid grid-cols-2 gap-4">
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Иконка</label>
                <Input
                  placeholder="имя иконки"
                  value={form.icon}
                  onChange={(e) => updateField('icon', e.target.value)}
                />
              </div>
              <div className="grid gap-1.5">
                <label className="text-sm font-medium">Порядок</label>
                <Input
                  type="number"
                  value={form.sortOrder}
                  min="0"
                  onChange={(e) => updateField('sortOrder', e.target.value)}
                />
              </div>
            </div>

            <p className="text-xs text-muted-foreground">
              Игра умеет выдавать золото, гемы, опыт, титулы и рамки.
            </p>
          </div>

          <DialogFooter>
            <Button variant="outline" onClick={() => setDialogOpen(false)} disabled={saving}>
              Отмена
            </Button>
            <Button
              onClick={handleSave}
              disabled={saving || !form.title || !form.category || !form.target || (cosmeticRewardSelected && !form.rewardId.trim())}
            >
              {saving && <Loader2 className="h-4 w-4 mr-1 animate-spin" />}
              {editingDef ? 'Сохранить' : 'Создать'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      {/* DELETE DIALOG */}
      <Dialog open={deleteDialogOpen} onOpenChange={setDeleteDialogOpen}>
        <DialogContent className="max-w-sm">
          <DialogHeader>
            <DialogTitle>Удалить достижение</DialogTitle>
            <DialogDescription>
              Точно удалить <strong>{deletingDef?.key}</strong>? Вернуть нельзя. Прогресс игроков останется, но новый считаться не будет.
            </DialogDescription>
          </DialogHeader>
          <DialogFooter>
            <Button variant="outline" onClick={() => setDeleteDialogOpen(false)} disabled={saving}>
              Отмена
            </Button>
            <Button variant="destructive" onClick={handleDelete} disabled={saving}>
              {saving && <Loader2 className="h-4 w-4 mr-1 animate-spin" />}
              Удалить
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </>
  )
}
