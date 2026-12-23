'use client'

import { useState, useMemo } from 'react'
import { useRouter } from 'next/navigation'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Badge } from '@/components/ui/badge'
import {
  Dialog, DialogContent, DialogHeader, DialogTitle, DialogDescription,
} from '@/components/ui/dialog'
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select'
import { Plus, Search, Trash2, Pencil, Eye, Sword } from 'lucide-react'
import { ITEM_TYPES, RARITIES, RARITY_COLORS, type ItemFormData } from '@/lib/item-constants'
import { ItemPreviewModal } from './_components/item-preview-modal'

type Item = {
  id: string
  catalogId: string
  itemName: string
  itemType: string
  rarity: string
  itemLevel: number
  buyPrice: number
  sellPrice: number
  imageUrl: string | null
  imageKey: string | null
  // Borrowed-art flags from resolveImagesForItems (server side)
  imageBorrowed?: boolean
  imageBorrowedFromId?: string | null
  // Full data for preview
  baseStats: Record<string, number> | null
  specialEffect: string | null
  uniquePassive: string | null
  setName: string | null
  description: string | null
  classRestriction: string | null
  upgradeConfig: Record<string, unknown> | null
  dropChance: number | null
  itemClass: string | null
}

export function ItemsClient({ items }: { items: Item[] }) {
  const router = useRouter()
  const [search, setSearch] = useState('')
  const [filterType, setFilterType] = useState<string>('all')
  const [filterRarity, setFilterRarity] = useState<string>('all')
  const [deleteDialogOpen, setDeleteDialogOpen] = useState(false)
  const [deletingItem, setDeletingItem] = useState<Item | null>(null)
  const [previewItem, setPreviewItem] = useState<Item | null>(null)
  const [error, setError] = useState('')
  const [isDeleting, setIsDeleting] = useState(false)

  function itemToFormData(item: Item): ItemFormData {
    const cfg = (item.upgradeConfig ?? {}) as Record<string, unknown>
    // If the item image is borrowed, don't put it in form.imageUrl — we want
    // the preview card to render it via fallbackImageUrl with a "Borrowed" pill.
    const ownImageUrl = item.imageBorrowed ? '' : item.imageUrl ?? ''
    const ownImageKey = item.imageBorrowed ? item.catalogId : item.imageKey ?? item.catalogId
    return {
      catalogId: item.catalogId,
      itemName: item.itemName,
      itemType: item.itemType,
      itemClass: item.itemClass ?? '',
      rarity: item.rarity,
      itemLevel: item.itemLevel,
      classRestriction: item.classRestriction ?? 'none',
      setName: item.setName ?? '',
      stats: (item.baseStats ?? {}) as Record<string, number>,
      maxUpgradeLevel: (cfg.maxLevel as number) ?? 10,
      scalingType: (cfg.scalingType as string) ?? 'linear',
      upgradeScaling: ((cfg.perLevel as Record<string, number>) ?? {}),
      specialEffect: item.specialEffect ?? '',
      uniquePassive: item.uniquePassive ?? '',
      buyPrice: item.buyPrice,
      sellPrice: item.sellPrice,
      dropChance: item.dropChance ?? 0,
      imageUrl: ownImageUrl,
      imageKey: ownImageKey,
      imagePrompt: '',
      imageStyle: '',
      imageSize: '',
      description: item.description ?? '',
    }
  }

  const filtered = useMemo(() => {
    return items.filter((item) => {
      const matchesSearch = item.itemName.toLowerCase().includes(search.toLowerCase())
      const matchesType = filterType === 'all' || item.itemType === filterType
      const matchesRarity = filterRarity === 'all' || item.rarity === filterRarity
      return matchesSearch && matchesType && matchesRarity
    })
  }, [items, search, filterType, filterRarity])

  function openDelete(item: Item) {
    setDeletingItem(item)
    setDeleteDialogOpen(true)
  }

  async function handleDelete() {
    if (!deletingItem) return
    setIsDeleting(true)
    try {
      const res = await fetch(`/api/items?id=${deletingItem.id}`, { method: 'DELETE' })
      if (!res.ok) {
        const data = await res.json()
        setError(data.error || 'Не получилось удалить')
        return
      }
      setDeleteDialogOpen(false)
      setDeletingItem(null)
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
        <div className="rounded-md bg-destructive/10 border border-destructive/30 px-4 py-3 text-sm text-destructive mb-4">
          {error}
        </div>
      )}

      {/* Toolbar */}
      <div className="flex flex-wrap items-center gap-3">
        <div className="relative flex-1 min-w-[200px] max-w-sm">
          <Search className="absolute left-3 top-1/2 h-4 w-4 -translate-y-1/2 text-muted-foreground" />
          <Input
            placeholder="Найти вещь…"
            value={search}
            onChange={(e) => setSearch(e.target.value)}
            className="pl-9"
          />
        </div>
        <Select value={filterType} onValueChange={setFilterType}>
          <SelectTrigger className="w-[160px]">
            <SelectValue placeholder="Тип вещи" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Все типы</SelectItem>
            {ITEM_TYPES.map((t) => (
              <SelectItem key={t} value={t}>
                {t.charAt(0).toUpperCase() + t.slice(1)}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
        <Select value={filterRarity} onValueChange={setFilterRarity}>
          <SelectTrigger className="w-[160px]">
            <SelectValue placeholder="Редкость" />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Все редкости</SelectItem>
            {RARITIES.map((r) => (
              <SelectItem key={r} value={r}>
                {r.charAt(0).toUpperCase() + r.slice(1)}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
        <Button onClick={() => router.push('/items/new')}>
          <Plus className="mr-2 h-4 w-4" />
          Создать вещь
        </Button>
      </div>

      {/* Table */}
      <div className="rounded-lg border border-border">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-border bg-muted/50">
              <th className="px-4 py-3 text-left font-medium text-muted-foreground w-10"></th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Название</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Тип</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Редкость</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Уровень</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Цена покупки</th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">Цена продажи</th>
              <th className="px-4 py-3 text-right font-medium text-muted-foreground">Действия</th>
            </tr>
          </thead>
          <tbody>
            {filtered.length === 0 ? (
              <tr>
                <td colSpan={8} className="px-4 py-8 text-center text-muted-foreground">
                  Вещей не нашлось.
                </td>
              </tr>
            ) : (
              filtered.map((item) => (
                <tr
                  key={item.id}
                  className="border-b border-border hover:bg-muted/30 cursor-pointer transition-colors"
                  onClick={() => router.push(`/items/${item.id}/edit`)}
                >
                  <td className="px-4 py-2">
                    <div
                      className={`relative w-10 h-10 rounded-lg border-2 flex items-center justify-center overflow-hidden ${
                        item.imageUrl
                          ? item.imageBorrowed
                            ? 'border-dashed border-amber-500/60 bg-amber-500/5'
                            : 'border-green-600/40 bg-muted'
                          : 'border-dashed border-red-500/30 bg-red-500/5'
                      }`}
                      title={item.imageBorrowed ? 'Картинка чужая, своей нет' : undefined}
                    >
                      {item.imageUrl ? (
                        <>
                          {/* eslint-disable-next-line @next/next/no-img-element */}
                          <img
                            src={item.imageUrl}
                            alt=""
                            className={`w-full h-full object-cover ${item.imageBorrowed ? 'opacity-60' : ''}`}
                          />
                          {item.imageBorrowed && (
                            <span className="absolute bottom-0 left-0 right-0 bg-amber-500/90 text-[7px] font-bold text-center uppercase tracking-wider text-black leading-none py-[1px]">
                              Чужая картинка
                            </span>
                          )}
                        </>
                      ) : (
                        <Sword className="h-4 w-4 text-red-400/40" />
                      )}
                    </div>
                  </td>
                  <td className="px-4 py-3 font-medium">{item.itemName}</td>
                  <td className="px-4 py-3">
                    <Badge variant="secondary">{item.itemType}</Badge>
                  </td>
                  <td className="px-4 py-3">
                    <Badge className={RARITY_COLORS[item.rarity] ?? ''}>{item.rarity}</Badge>
                  </td>
                  <td className="px-4 py-3">{item.itemLevel}</td>
                  <td className="px-4 py-3">{item.buyPrice.toLocaleString('ru-RU')}</td>
                  <td className="px-4 py-3">{item.sellPrice.toLocaleString('ru-RU')}</td>
                  <td className="px-4 py-3 text-right">
                    <div className="flex items-center justify-end gap-1">
                      <Button
                        variant="ghost"
                        size="icon"
                        title="Как выглядит"
                        onClick={(e) => {
                          e.stopPropagation()
                          setPreviewItem(item)
                        }}
                      >
                        <Eye className="h-4 w-4" />
                      </Button>
                      <Button
                        variant="ghost"
                        size="icon"
                        onClick={(e) => {
                          e.stopPropagation()
                          router.push(`/items/${item.id}/edit`)
                        }} aria-label="Изменить">
                        <Pencil className="h-4 w-4" />
                      </Button>
                      <Button
                        variant="ghost"
                        size="icon"
                        onClick={(e) => {
                          e.stopPropagation()
                          openDelete(item)
                        }} aria-label="Удалить">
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
        Показано {filtered.length} из {items.length}
        {items.filter((i) => i.imageBorrowed).length > 0 && (
          <span className="ml-2 text-amber-500">
            &middot; {items.filter((i) => i.imageBorrowed).length} using borrowed art
          </span>
        )}
      </p>

      {/* Delete Confirmation Dialog */}
      <Dialog open={deleteDialogOpen} onOpenChange={setDeleteDialogOpen}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Удалить вещь</DialogTitle>
            <DialogDescription>
              Are you sure you want to delete &quot;{deletingItem?.itemName}&quot;? This action cannot be undone.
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

      {/* Item Preview Modal */}
      {previewItem && (
        <ItemPreviewModal
          form={itemToFormData(previewItem)}
          open={!!previewItem}
          onOpenChange={(open) => { if (!open) setPreviewItem(null) }}
          fallbackImageUrl={previewItem.imageBorrowed ? previewItem.imageUrl : null}
          fallbackImageKey={previewItem.imageBorrowed ? previewItem.imageKey : null}
        />
      )}
    </>
  )
}
