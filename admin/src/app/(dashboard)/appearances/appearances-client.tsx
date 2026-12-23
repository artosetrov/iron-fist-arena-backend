'use client'

import { useRef, useState } from 'react'
import { useRouter } from 'next/navigation'
import { toast } from 'sonner'
import { createAppearance, updateAppearance, deleteAppearance } from '@/actions/appearances'
import { uploadAsset } from '@/actions/assets'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Badge } from '@/components/ui/badge'
import { Switch } from '@/components/ui/switch'
import { Card, CardContent } from '@/components/ui/card'
import {
  Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription,
} from '@/components/ui/dialog'
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select'
import { Plus, Pencil, Trash2, Upload, ImageIcon, Coins } from 'lucide-react'
import {
  APPEARANCE_GENDERS,
  APPEARANCE_ORIGINS,
  APPEARANCE_RARITIES,
} from '@/lib/appearance-skins'

type Skin = {
  id: string
  skinKey: string
  name: string
  origin: string
  gender: string
  rarity: string
  priceGold: number
  priceGems: number
  imageUrl: string | null
  imageKey: string | null
  isDefault: boolean
  sortOrder: number
  createdAt: string
}

const ORIGINS = [...APPEARANCE_ORIGINS]
const GENDERS = [...APPEARANCE_GENDERS]
const RARITIES = [...APPEARANCE_RARITIES]

const RARITY_COLORS: Record<string, string> = {
  common: 'bg-zinc-600/20 text-zinc-400 border-zinc-600',
  rare: 'bg-blue-600/20 text-blue-400 border-blue-600',
  epic: 'bg-purple-600/20 text-purple-400 border-purple-600',
  legendary: 'bg-orange-600/20 text-orange-400 border-orange-600',
}

const GENDER_COLORS: Record<string, string> = {
  male: 'bg-sky-600/20 text-sky-400 border-sky-600',
  female: 'bg-pink-600/20 text-pink-400 border-pink-600',
}

const ORIGIN_COLORS: Record<string, string> = {
  human: 'bg-amber-600/20 text-amber-400 border-amber-600',
  orc: 'bg-green-600/20 text-green-400 border-green-600',
  skeleton: 'bg-gray-600/20 text-gray-300 border-gray-500',
  demon: 'bg-red-600/20 text-red-400 border-red-600',
  dogfolk: 'bg-teal-600/20 text-teal-400 border-teal-600',
}

const emptyForm = {
  skinKey: '',
  name: '',
  origin: 'human' as string,
  gender: 'male' as string,
  rarity: 'common' as string,
  priceGold: 0,
  priceGems: 0,
  imageUrl: '' as string,
  isDefault: false,
  sortOrder: 0,
}

export function AppearancesClient({ skins }: { skins: Skin[] }) {
  const router = useRouter()
  const [dialogOpen, setDialogOpen] = useState(false)
  const [deleteDialogOpen, setDeleteDialogOpen] = useState(false)
  const [editingSkin, setEditingSkin] = useState<Skin | null>(null)
  const [deletingSkin, setDeletingSkin] = useState<Skin | null>(null)
  const [form, setForm] = useState(emptyForm)
  const [error, setError] = useState('')
  const [uploading, setUploading] = useState(false)
  const [submitting, setSubmitting] = useState(false)
  const [deleting, setDeleting] = useState(false)
  const fileInputRef = useRef<HTMLInputElement>(null)
  const [filterOrigin, setFilterOrigin] = useState<string>('all')
  const [filterGender, setFilterGender] = useState<string>('all')

  const getErrorMessage = (error: unknown) =>
    error instanceof Error ? error.message : 'Запрос не прошёл'

  const parseWholeNumberInput = (value: string) => {
    const parsed = Number.parseInt(value, 10)
    return Number.isInteger(parsed) ? parsed : 0
  }

  const filteredSkins = skins.filter((s) => {
    if (filterOrigin !== 'all' && s.origin !== filterOrigin) return false
    if (filterGender !== 'all' && s.gender !== filterGender) return false
    return true
  })

  // Group skins by origin for sectioned display
  const skinsByOrigin = ORIGINS.reduce((acc, origin) => {
    const group = filteredSkins.filter((s) => s.origin === origin)
    if (group.length > 0) acc.push({ origin, skins: group })
    return acc
  }, [] as { origin: string; skins: Skin[] }[])

  function openCreate() {
    setEditingSkin(null)
    setForm(emptyForm)
    setError('')
    setDialogOpen(true)
  }

  function openEdit(skin: Skin) {
    setEditingSkin(skin)
    setForm({
      skinKey: skin.skinKey,
      name: skin.name,
      origin: skin.origin,
      gender: skin.gender,
      rarity: skin.rarity,
      priceGold: skin.priceGold,
      priceGems: skin.priceGems,
      imageUrl: skin.imageUrl || '',
      isDefault: skin.isDefault,
      sortOrder: skin.sortOrder,
    })
    setError('')
    setDialogOpen(true)
  }

  async function handleImageUpload(fileList: FileList | null) {
    if (!fileList || fileList.length === 0) return
    const file = fileList[0]

    if (!file.type.startsWith('image/')) {
      setError('Можно загружать только картинки')
      return
    }

    setUploading(true)
    try {
      const key = form.skinKey || `skin_${Date.now()}`
      const ext = file.name.split('.').pop() || 'png'
      const uploadPath = `appearances/${key}.${ext}`
      const formData = new FormData()
      formData.append('file', file)
      const result = await uploadAsset('assets', uploadPath, formData)
      setForm((prev) => ({ ...prev, imageUrl: result.publicUrl }))
      toast.success('Картинка загружена')
    } catch (err) {
      const message = getErrorMessage(err)
      setError(message)
      toast.error(message)
    } finally {
      setUploading(false)
    }
  }

  async function handleSubmit(e: React.FormEvent) {
    e.preventDefault()
    setError('')

    if (!form.skinKey.trim()) {
      setError('Нужен ключ скина')
      return
    }
    if (!form.name.trim()) {
      setError('Нужно имя')
      return
    }

    setSubmitting(true)
    try {
      const payload = {
        skinKey: form.skinKey.trim(),
        name: form.name.trim(),
        origin: form.origin,
        gender: form.gender,
        rarity: form.rarity,
        priceGold: form.isDefault ? 0 : form.priceGold,
        priceGems: form.isDefault ? 0 : form.priceGems,
        imageUrl: form.imageUrl || null,
        imageKey: form.skinKey.trim() || null,
        isDefault: form.isDefault,
        sortOrder: form.sortOrder,
      }

      if (editingSkin) {
        await updateAppearance(editingSkin.id, payload)
      } else {
        await createAppearance(payload)
      }
      setDialogOpen(false)
      toast.success(editingSkin ? 'Скин изменён' : 'Скин создан')
      router.refresh()
    } catch (err) {
      const message = getErrorMessage(err)
      setError(message)
      toast.error(message)
    } finally {
      setSubmitting(false)
    }
  }

  async function handleDelete() {
    if (!deletingSkin) return
    setDeleting(true)
    try {
      await deleteAppearance(deletingSkin.id)
      setDeleteDialogOpen(false)
      setDeletingSkin(null)
      toast.success('Скин удалён')
      router.refresh()
    } catch (err) {
      const message = getErrorMessage(err)
      setError(message)
      toast.error(message)
    } finally {
      setDeleting(false)
    }
  }

  function capitalize(s: string) {
    return s.charAt(0).toUpperCase() + s.slice(1)
  }

  return (
    <>
      {/* Toolbar */}
      <div className="flex flex-wrap items-center justify-between gap-3">
        <div className="flex flex-wrap items-center gap-2">
          <Select value={filterOrigin} onValueChange={setFilterOrigin}>
            <SelectTrigger className="w-36">
              <SelectValue placeholder="Раса" />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="all">Все расы</SelectItem>
              {ORIGINS.map((o) => (
                <SelectItem key={o} value={o}>{capitalize(o)}</SelectItem>
              ))}
            </SelectContent>
          </Select>
          <Select value={filterGender} onValueChange={setFilterGender}>
            <SelectTrigger className="w-32">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              <SelectItem value="all">Все</SelectItem>
              <SelectItem value="male">Мужчина</SelectItem>
              <SelectItem value="female">Женщина</SelectItem>
            </SelectContent>
          </Select>
          <span className="text-sm text-muted-foreground">
            {filteredSkins.length} skin(s)
          </span>
        </div>
        <Button onClick={openCreate}>
          <Plus className="mr-2 h-4 w-4" />
          Добавить скин
        </Button>
      </div>

      {/* Grouped Grid */}
      {filteredSkins.length === 0 ? (
        <div className="rounded-lg border border-border p-8 text-center text-muted-foreground">
          <ImageIcon className="mx-auto h-12 w-12 mb-4 opacity-50" />
          <p>Под фильтр ничего не подходит.</p>
        </div>
      ) : (
        <div className="space-y-8">
          {skinsByOrigin.map(({ origin, skins: group }) => (
            <div key={origin}>
              <div className="flex items-center gap-2 mb-3">
                <Badge className={`${ORIGIN_COLORS[origin] ?? ''} text-xs`}>
                  {capitalize(origin)}
                </Badge>
                <span className="text-xs text-muted-foreground">{group.length} skins</span>
              </div>
              <div className="grid gap-3 grid-cols-2 sm:grid-cols-4 md:grid-cols-4 lg:grid-cols-8">
                {group.map((skin) => (
                  <Card
                    key={skin.id}
                    className="overflow-hidden hover:border-primary/50 transition-colors"
                  >
                    <div className="aspect-square bg-muted flex items-center justify-center overflow-hidden relative">
                      {skin.imageUrl ? (
                        // eslint-disable-next-line @next/next/no-img-element
                        <img
                          src={skin.imageUrl}
                          key={skin.imageUrl}
                          alt={skin.name}
                          className="w-full h-full object-cover"
                          loading="lazy"
                        />
                      ) : (
                        <ImageIcon className="h-10 w-10 text-muted-foreground opacity-30" />
                      )}
                      {skin.isDefault && (
                        <Badge className="absolute top-0.5 right-0.5 bg-green-600/80 text-white text-[8px] px-1 py-0">
                          ОСН
                        </Badge>
                      )}
                    </div>
                    <CardContent className="p-2 space-y-1">
                      <p className="text-xs font-medium truncate">{skin.name}</p>
                      <div className="flex gap-0.5 flex-wrap">
                        <Badge className={`text-[9px] px-1 py-0 ${GENDER_COLORS[skin.gender] ?? ''}`}>
                          {skin.gender === 'male' ? '♂' : '♀'}
                        </Badge>
                        <Badge className={`text-[9px] px-1 py-0 ${RARITY_COLORS[skin.rarity] ?? ''}`}>
                          {skin.rarity}
                        </Badge>
                      </div>
                      {(skin.priceGold > 0 || skin.priceGems > 0) && (
                        <div className="flex items-center gap-1.5 text-[10px] text-muted-foreground">
                          {skin.priceGold > 0 && (
                            <span className="flex items-center gap-0.5">
                              <Coins className="h-2.5 w-2.5 text-yellow-500" />
                              {skin.priceGold}
                            </span>
                          )}
                          {skin.priceGems > 0 && (
                            <span className="flex items-center gap-0.5">
                              <span className="text-cyan-400">&#9670;</span>
                              {skin.priceGems}
                            </span>
                          )}
                        </div>
                      )}
                      <div className="flex justify-end gap-0.5">
                        <Button variant="ghost" size="icon" className="h-6 w-6" onClick={() => openEdit(skin)} aria-label="Изменить">
                          <Pencil className="h-3 w-3" />
                        </Button>
                        <Button
                          variant="ghost"
                          size="icon"
                          className="h-6 w-6"
                          onClick={() => {
                            setDeletingSkin(skin)
                            setDeleteDialogOpen(true)
                          }} aria-label="Удалить">
                          <Trash2 className="h-3 w-3 text-destructive" />
                        </Button>
                      </div>
                    </CardContent>
                  </Card>
                ))}
              </div>
            </div>
          ))}
        </div>
      )}

      {/* Create / Edit Dialog */}
      <Dialog open={dialogOpen} onOpenChange={setDialogOpen}>
        <DialogContent className="max-w-lg max-h-[90vh] overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{editingSkin ? 'Изменить скин' : 'Добавить скин'}</DialogTitle>
            <DialogDescription>
              {editingSkin ? 'Что игрок увидит в выборе внешности.' : 'Новая внешность героя.'}
            </DialogDescription>
          </DialogHeader>
          <form onSubmit={handleSubmit} className="space-y-4">
            {error && (
              <div className="rounded-md bg-destructive/10 border border-destructive/30 px-4 py-3 text-sm text-destructive">
                {error}
              </div>
            )}

            <div className="grid grid-cols-2 gap-4">
              <div className="space-y-2">
                <Label htmlFor="skinKey">Ключ скина</Label>
                <Input
                  id="skinKey"
                  value={form.skinKey}
                  onChange={(e) => setForm({ ...form, skinKey: e.target.value })}
                  placeholder="например human_m_knight"
                  required
                />
              </div>
              <div className="space-y-2">
                <Label htmlFor="name">Имя в игре</Label>
                <Input
                  id="name"
                  value={form.name}
                  onChange={(e) => setForm({ ...form, name: e.target.value })}
                  placeholder="Knight"
                  required
                />
              </div>
            </div>

            <div className="grid grid-cols-3 gap-4">
              <div className="space-y-2">
                <Label>Раса</Label>
                <Select value={form.origin} onValueChange={(v) => setForm({ ...form, origin: v })}>
                  <SelectTrigger>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {ORIGINS.map((o) => (
                      <SelectItem key={o} value={o}>{capitalize(o)}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="space-y-2">
                <Label>Пол</Label>
                <Select value={form.gender} onValueChange={(v) => setForm({ ...form, gender: v })}>
                  <SelectTrigger>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {GENDERS.map((g) => (
                      <SelectItem key={g} value={g}>{capitalize(g)}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
              <div className="space-y-2">
                <Label>Редкость</Label>
                <Select value={form.rarity} onValueChange={(v) => setForm({ ...form, rarity: v })}>
                  <SelectTrigger>
                    <SelectValue />
                  </SelectTrigger>
                  <SelectContent>
                    {RARITIES.map((r) => (
                      <SelectItem key={r} value={r}>{capitalize(r)}</SelectItem>
                    ))}
                  </SelectContent>
                </Select>
              </div>
            </div>

            <div className="grid grid-cols-3 gap-4">
              <div className="space-y-2">
                <Label htmlFor="priceGold">Золото</Label>
                <Input
                  id="priceGold"
                  type="number"
                  min={0}
                  value={form.priceGold}
                  disabled={form.isDefault}
                  onChange={(e) =>
                    setForm({ ...form, priceGold: parseWholeNumberInput(e.target.value) })
                  }
                />
              </div>
              <div className="space-y-2">
                <Label htmlFor="priceGems">Гемы</Label>
                <Input
                  id="priceGems"
                  type="number"
                  min={0}
                  value={form.priceGems}
                  disabled={form.isDefault}
                  onChange={(e) =>
                    setForm({ ...form, priceGems: parseWholeNumberInput(e.target.value) })
                  }
                />
              </div>
              <div className="space-y-2">
                <Label htmlFor="sortOrder">Порядок</Label>
                <Input
                  id="sortOrder"
                  type="number"
                  value={form.sortOrder}
                  onChange={(e) =>
                    setForm({ ...form, sortOrder: parseWholeNumberInput(e.target.value) })
                  }
                />
              </div>
            </div>

            <div className="flex items-center gap-3">
              <Switch
                checked={form.isDefault}
                onCheckedChange={(v) =>
                  setForm((prev) => ({
                    ...prev,
                    isDefault: v,
                    ...(v ? { priceGold: 0, priceGems: 0 } : {}),
                  }))
                }
              />
              <Label>Основной скин: бесплатный для новых героев этой расы и пола</Label>
            </div>

            <p className="text-xs text-muted-foreground">
              Основной скин у пары «раса и пол» может быть только один. Новый заменит старый.
            </p>

            {/* Image Upload */}
            <div className="space-y-2">
              <Label>Картинка</Label>
              {form.imageUrl ? (
                <div className="space-y-2">
                  <div className="rounded-lg border border-border overflow-hidden bg-muted">
                    {/* eslint-disable-next-line @next/next/no-img-element */}
                    <img
                      src={form.imageUrl}
                      key={form.imageUrl}
                      alt="Как выглядит"
                      className="w-full max-h-48 object-contain"
                    />
                  </div>
                  <div className="flex gap-2">
                    <Input
                      value={form.imageUrl}
                      onChange={(e) => setForm({ ...form, imageUrl: e.target.value })}
                      placeholder="Адрес картинки"
                      className="font-mono text-xs"
                    />
                    <Button
                      type="button"
                      variant="outline"
                      size="sm"
                      onClick={() => fileInputRef.current?.click()}
                      disabled={uploading}
                    >
                      {uploading ? 'Загружаю…' : 'Заменить'}
                    </Button>
                  </div>
                </div>
              ) : (
                <div
                  className="border-2 border-dashed border-border rounded-lg p-6 text-center cursor-pointer hover:border-primary/50 transition-colors"
                  onClick={() => fileInputRef.current?.click()}
                  onDrop={(e) => {
                    e.preventDefault()
                    handleImageUpload(e.dataTransfer.files)
                  }}
                  onDragOver={(e) => e.preventDefault()}
                >
                  <Upload className="mx-auto h-6 w-6 text-muted-foreground mb-1" />
                  <p className="text-sm text-muted-foreground">
                    {uploading ? 'Загружаю…' : 'Нажми или перетащи картинку'}
                  </p>
                </div>
              )}
              <input
                ref={fileInputRef}
                type="file"
                accept="image/*"
                className="hidden"
                onChange={(e) => handleImageUpload(e.target.files)}
              />
            </div>

            <div className="flex justify-end gap-3 pt-2">
              <Button type="button" variant="outline" onClick={() => setDialogOpen(false)}>
                Отмена
              </Button>
              <Button type="submit" disabled={submitting || uploading}>
                {submitting ? 'Saving...' : editingSkin ? 'Сохранить скин' : 'Создать скин'}
              </Button>
            </div>
          </form>
        </DialogContent>
      </Dialog>

      {/* Delete Confirmation */}
      <Dialog open={deleteDialogOpen} onOpenChange={setDeleteDialogOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Удалить скин</DialogTitle>
            <DialogDescription>
              Are you sure you want to delete &quot;{deletingSkin?.name}&quot;? This action cannot be undone.
            </DialogDescription>
          </DialogHeader>
          <div className="flex justify-end gap-3 pt-2">
            <Button variant="outline" onClick={() => setDeleteDialogOpen(false)}>Отмена</Button>
            <Button variant="destructive" onClick={handleDelete} disabled={deleting}>
              {deleting ? 'Удаляю…' : 'Удалить'}
            </Button>
          </div>
        </DialogContent>
      </Dialog>
    </>
  )
}
