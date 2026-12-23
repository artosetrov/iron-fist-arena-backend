'use client'

import { useState } from 'react'
import { Card, CardContent } from '@/components/ui/card'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Badge } from '@/components/ui/badge'
import { Textarea } from '@/components/ui/textarea'
import { Switch } from '@/components/ui/switch'
import {
  Table, TableHeader, TableRow, TableHead, TableBody, TableCell,
} from '@/components/ui/table'
import {
  Dialog, DialogContent, DialogHeader, DialogTitle, DialogFooter,
} from '@/components/ui/dialog'
import {
  Select, SelectContent, SelectItem, SelectTrigger, SelectValue,
} from '@/components/ui/select'
import {
  createShopOffer, updateShopOffer, toggleShopOffer,
  deleteShopOffer, listShopOffers, getOfferStats,
} from '@/actions/shop-offers'
import {
  normalizeOfferTags,
  type OfferContentItem,
  type ShopOfferRecord,
  type ShopOfferType,
} from '@/lib/shop-offers'
import {
  Plus, Trash2, Edit, Sprout, ShoppingBag, Package, Zap, Gift,
} from 'lucide-react'

type Stats = { total: number; active: number; totalPurchases: number; totalRevenue: number }

type OfferForm = {
  key: string
  title: string
  description: string
  offerType: ShopOfferType
  originalPrice: number
  salePrice: number
  currency: 'gold' | 'gems'
  discountPct: number
  maxPurchases: number
  minLevel: number
  maxLevel: number
  sortOrder: number
  imageKey: string
  tags: string
  isActive: boolean
  startsAt: string
  endsAt: string
}

const OFFER_TYPES: Array<{ value: ShopOfferType; label: string }> = [
  { value: 'bundle', label: 'Набор' },
  { value: 'daily_deal', label: 'Предложение дня' },
  { value: 'flash_sale', label: 'Быстрая распродажа' },
  { value: 'starter_pack', label: 'Starter Pack' },
  { value: 'level_up', label: 'За новый уровень' },
]

const CONTENT_TYPES = ['gold', 'gems', 'xp', 'consumable', 'item'] as const

const EMPTY_FORM: OfferForm = {
  key: '',
  title: '',
  description: '',
  offerType: 'bundle',
  originalPrice: 0,
  salePrice: 0,
  currency: 'gold',
  discountPct: 0,
  maxPurchases: 1,
  minLevel: 1,
  maxLevel: 999,
  sortOrder: 0,
  imageKey: '',
  tags: '',
  isActive: false,
  startsAt: '',
  endsAt: '',
}

const typeColors: Record<string, string> = {
  bundle: 'bg-blue-500/20 text-blue-400',
  daily_deal: 'bg-yellow-500/20 text-yellow-400',
  flash_sale: 'bg-red-500/20 text-red-400',
  starter_pack: 'bg-green-500/20 text-green-400',
  level_up: 'bg-purple-500/20 text-purple-400',
}

const typeIcons = {
  bundle: Package,
  flash_sale: Zap,
  starter_pack: Gift,
  daily_deal: ShoppingBag,
  level_up: Sprout,
} satisfies Partial<Record<ShopOfferType, typeof Package>>

export function OffersClient({
  initialOffers,
  stats: initialStats,
}: {
  initialOffers: ShopOfferRecord[]
  stats: Stats
}) {
  const [offers, setOffers] = useState<ShopOfferRecord[]>(initialOffers)
  const [stats, setStats] = useState<Stats>(initialStats)
  const [search, setSearch] = useState('')
  const [typeFilter, setTypeFilter] = useState('all')
  const [showDialog, setShowDialog] = useState(false)
  const [editId, setEditId] = useState<string | null>(null)
  const [deleteId, setDeleteId] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)
  const [form, setForm] = useState<OfferForm>(EMPTY_FORM)
  const [contents, setContents] = useState<OfferContentItem[]>([])

  const refresh = async () => {
    const [nextOffers, nextStats] = await Promise.all([listShopOffers(), getOfferStats()])
    setOffers(JSON.parse(JSON.stringify(nextOffers)))
    setStats(nextStats)
  }

  const openCreate = () => {
    setEditId(null)
    setForm(EMPTY_FORM)
    setContents([{ type: 'gold', quantity: 100 }])
    setShowDialog(true)
  }

  const openEdit = (offer: ShopOfferRecord) => {
    setEditId(offer.id)
    setForm({
      key: offer.key,
      title: offer.title,
      description: offer.description ?? '',
      offerType: offer.offerType as ShopOfferType,
      originalPrice: offer.originalPrice,
      salePrice: offer.salePrice,
      currency: offer.currency === 'gems' ? 'gems' : 'gold',
      discountPct: offer.discountPct,
      maxPurchases: offer.maxPurchases,
      minLevel: offer.minLevel,
      maxLevel: offer.maxLevel,
      sortOrder: offer.sortOrder,
      imageKey: offer.imageKey ?? '',
      tags: offer.tags.join(', '),
      isActive: offer.isActive,
      startsAt: offer.startsAt ? offer.startsAt.slice(0, 16) : '',
      endsAt: offer.endsAt ? offer.endsAt.slice(0, 16) : '',
    })
    setContents(offer.contents ?? [])
    setShowDialog(true)
  }

  const handleSave = async () => {
    setLoading(true)
    try {
      const payload = {
        key: form.key,
        title: form.title,
        description: form.description || undefined,
        offerType: form.offerType,
        contents,
        originalPrice: form.originalPrice,
        salePrice: form.salePrice,
        currency: form.currency,
        discountPct: form.discountPct,
        maxPurchases: form.maxPurchases,
        minLevel: form.minLevel,
        maxLevel: form.maxLevel,
        sortOrder: form.sortOrder,
        imageKey: form.imageKey || undefined,
        tags: normalizeOfferTags(form.tags),
        isActive: form.isActive,
        startsAt: form.startsAt || null,
        endsAt: form.endsAt || null,
      }

      if (editId) {
        await updateShopOffer({ id: editId, ...payload })
      } else {
        await createShopOffer(payload)
      }

      setShowDialog(false)
      await refresh()
    } finally {
      setLoading(false)
    }
  }

  const handleToggle = async (id: string) => {
    await toggleShopOffer(id)
    await refresh()
  }

  const handleDelete = async () => {
    if (!deleteId) return
    await deleteShopOffer(deleteId)
    setDeleteId(null)
    await refresh()
  }

  const addContent = () => setContents([...contents, { type: 'gold', quantity: 100 }])
  const removeContent = (index: number) => setContents(contents.filter((_, currentIndex) => currentIndex !== index))
  const updateContent = <K extends keyof OfferContentItem>(index: number, field: K, value: OfferContentItem[K]) => {
    setContents((current) => current.map((item, currentIndex) => (
      currentIndex === index ? { ...item, [field]: value } : item
    )))
  }

  const filtered = offers.filter((offer) => {
    if (typeFilter !== 'all' && offer.offerType !== typeFilter) return false
    if (search) {
      const query = search.toLowerCase()
      return offer.key.toLowerCase().includes(query) || offer.title.toLowerCase().includes(query)
    }
    return true
  })

  const formatDate = (value: string | null) => {
    if (!value) return '—'
    return new Date(value).toLocaleDateString('ru-RU', { month: 'short', day: 'numeric', year: 'numeric' })
  }

  return (
    <div className="space-y-6">
      <div className="flex flex-wrap items-center justify-between gap-3">
        <h1 className="text-2xl font-bold">Акции</h1>
        <div className="flex gap-2">
          <Button onClick={openCreate}>
            <Plus className="mr-1 h-4 w-4" /> Новая акция
          </Button>
        </div>
      </div>

      <div className="grid grid-cols-4 gap-4">
        <Card><CardContent className="pt-4">
          <p className="text-sm text-muted-foreground">Всего акций</p>
          <p className="text-2xl font-bold">{stats.total}</p>
        </CardContent></Card>
        <Card><CardContent className="pt-4">
          <p className="text-sm text-muted-foreground">Включено</p>
          <p className="text-2xl font-bold text-green-400">{stats.active}</p>
        </CardContent></Card>
        <Card><CardContent className="pt-4">
          <p className="text-sm text-muted-foreground">Покупок</p>
          <p className="text-2xl font-bold">{stats.totalPurchases}</p>
        </CardContent></Card>
        <Card><CardContent className="pt-4">
          <p className="text-sm text-muted-foreground">Потрачено</p>
          <p className="text-2xl font-bold">{stats.totalRevenue.toLocaleString('ru-RU')}</p>
        </CardContent></Card>
      </div>

      <div className="flex gap-3">
        <Input
          placeholder="Найти акцию…"
          value={search}
          onChange={(event) => setSearch(event.target.value)}
          className="max-w-xs"
        />
        <Select value={typeFilter} onValueChange={setTypeFilter}>
          <SelectTrigger className="w-40"><SelectValue /></SelectTrigger>
          <SelectContent>
            <SelectItem value="all">Все типы</SelectItem>
            {OFFER_TYPES.map((option) => (
              <SelectItem key={option.value} value={option.value}>{option.label}</SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>

      <Card>
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>Акция</TableHead>
              <TableHead>Тип</TableHead>
              <TableHead>Цена</TableHead>
              <TableHead>Скидка</TableHead>
              <TableHead>Покупки</TableHead>
              <TableHead>Уровни</TableHead>
              <TableHead>Сроки</TableHead>
              <TableHead>Включено</TableHead>
              <TableHead>Действия</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {filtered.map((offer) => {
              const icon = typeIcons[offer.offerType as ShopOfferType] ?? Package
              const Icon = icon
              return (
                <TableRow key={offer.id}>
                  <TableCell>
                    <div>
                      <span className="font-medium">{offer.title}</span>
                      <br />
                      <span className="font-mono text-xs text-muted-foreground">{offer.key}</span>
                    </div>
                  </TableCell>
                  <TableCell>
                    <Badge className={typeColors[offer.offerType] ?? 'bg-gray-500/20 text-gray-400'}>
                      <Icon className="mr-1 h-3 w-3" />
                      {offer.offerType}
                    </Badge>
                  </TableCell>
                  <TableCell>
                    <div>
                      <span className="text-xs text-muted-foreground line-through">{offer.originalPrice}</span>{' '}
                      <span className="font-bold">{offer.salePrice}</span>{' '}
                      <span className="text-xs">{offer.currency === 'gems' ? '💎' : '💰'}</span>
                    </div>
                  </TableCell>
                  <TableCell>
                    {offer.discountPct > 0 && (
                      <Badge variant="destructive">-{offer.discountPct}%</Badge>
                    )}
                  </TableCell>
                  <TableCell>
                    {offer._count.purchases}
                    {offer.maxPurchases > 0 && (
                      <span className="text-xs text-muted-foreground">/{offer.maxPurchases}</span>
                    )}
                  </TableCell>
                  <TableCell className="text-xs">{offer.minLevel}–{offer.maxLevel}</TableCell>
                  <TableCell className="text-xs">
                    {formatDate(offer.startsAt)} → {formatDate(offer.endsAt)}
                  </TableCell>
                  <TableCell>
                    <Switch checked={offer.isActive} onCheckedChange={() => handleToggle(offer.id)} />
                  </TableCell>
                  <TableCell>
                    <div className="flex gap-1">
                      <Button size="sm" variant="ghost" onClick={() => openEdit(offer)} aria-label="Изменить">
                        <Edit className="h-4 w-4" />
                      </Button>
                      <Button size="sm" variant="ghost" onClick={() => setDeleteId(offer.id)} aria-label="Удалить">
                        <Trash2 className="h-4 w-4 text-red-400" />
                      </Button>
                    </div>
                  </TableCell>
                </TableRow>
              )
            })}
            {filtered.length === 0 && (
              <TableRow>
                <TableCell colSpan={9} className="py-8 text-center text-muted-foreground">
                  Акций пока нет.
                </TableCell>
              </TableRow>
            )}
          </TableBody>
        </Table>
      </Card>

      <Dialog open={showDialog} onOpenChange={setShowDialog}>
        <DialogContent className="max-h-[90vh] max-w-2xl overflow-y-auto">
          <DialogHeader>
            <DialogTitle>{editId ? 'Изменить акцию' : 'Создать акцию'}</DialogTitle>
          </DialogHeader>

          <div className="grid grid-cols-2 gap-4">
            <div>
              <Label>Ключ</Label>
              <Input value={form.key} onChange={(event) => setForm({ ...form, key: event.target.value })} placeholder="starter_pack" />
            </div>
            <div>
              <Label>Название</Label>
              <Input value={form.title} onChange={(event) => setForm({ ...form, title: event.target.value })} placeholder="Starter Pack" />
            </div>
            <div className="col-span-2">
              <Label>Описание</Label>
              <Textarea value={form.description} onChange={(event) => setForm({ ...form, description: event.target.value })} rows={2} />
            </div>
            <div>
              <Label>Тип акции</Label>
              <Select value={form.offerType} onValueChange={(value: ShopOfferType) => setForm({ ...form, offerType: value })}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  {OFFER_TYPES.map((option) => (
                    <SelectItem key={option.value} value={option.value}>{option.label}</SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Валюта</Label>
              <Select value={form.currency} onValueChange={(value: OfferForm['currency']) => setForm({ ...form, currency: value })}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="gold">Золото</SelectItem>
                  <SelectItem value="gems">Гемы</SelectItem>
                </SelectContent>
              </Select>
            </div>
            <div>
              <Label>Цена до скидки</Label>
              <Input type="number" value={form.originalPrice} onChange={(event) => setForm({ ...form, originalPrice: Number(event.target.value) })} />
            </div>
            <div>
              <Label>Цена</Label>
              <Input type="number" value={form.salePrice} onChange={(event) => setForm({ ...form, salePrice: Number(event.target.value) })} />
            </div>
            <div>
              <Label>Скидка, %</Label>
              <Input type="number" value={form.discountPct} onChange={(event) => setForm({ ...form, discountPct: Number(event.target.value) })} min={0} max={100} />
            </div>
            <div>
              <Label>Max Purchases (0=unlimited)</Label>
              <Input type="number" value={form.maxPurchases} onChange={(event) => setForm({ ...form, maxPurchases: Number(event.target.value) })} min={0} />
            </div>
            <div>
              <Label>С уровня</Label>
              <Input type="number" value={form.minLevel} onChange={(event) => setForm({ ...form, minLevel: Number(event.target.value) })} min={1} />
            </div>
            <div>
              <Label>До уровня</Label>
              <Input type="number" value={form.maxLevel} onChange={(event) => setForm({ ...form, maxLevel: Number(event.target.value) })} min={1} />
            </div>
            <div>
              <Label>Порядок</Label>
              <Input type="number" value={form.sortOrder} onChange={(event) => setForm({ ...form, sortOrder: Number(event.target.value) })} />
            </div>
            <div>
              <Label>Метки через запятую</Label>
              <Input value={form.tags} onChange={(event) => setForm({ ...form, tags: event.target.value })} placeholder="featured, new_player" />
            </div>
            <div>
              <Label>Начало</Label>
              <Input type="datetime-local" value={form.startsAt} onChange={(event) => setForm({ ...form, startsAt: event.target.value })} />
            </div>
            <div>
              <Label>Конец</Label>
              <Input type="datetime-local" value={form.endsAt} onChange={(event) => setForm({ ...form, endsAt: event.target.value })} />
            </div>
          </div>

          <div className="mt-4">
            <div className="mb-2 flex items-center justify-between">
              <Label className="text-base font-semibold">Что внутри</Label>
              <Button size="sm" variant="outline" onClick={addContent}>
                <Plus className="mr-1 h-3 w-3" /> Добавить
              </Button>
            </div>
            <div className="space-y-2">
              {contents.map((item, index) => (
                <div key={index} className="flex items-center gap-2">
                  <Select value={item.type} onValueChange={(value: OfferContentItem['type']) => updateContent(index, 'type', value)}>
                    <SelectTrigger className="w-32"><SelectValue /></SelectTrigger>
                    <SelectContent>
                      {CONTENT_TYPES.map((type) => (
                        <SelectItem key={type} value={type}>{type}</SelectItem>
                      ))}
                    </SelectContent>
                  </Select>
                  {(item.type === 'consumable' || item.type === 'item') && (
                    <Input
                      value={item.id ?? ''}
                      onChange={(event) => updateContent(index, 'id', event.target.value)}
                      placeholder="consumable_type или item_id"
                      className="flex-1"
                    />
                  )}
                  <Input
                    type="number"
                    value={item.quantity}
                    onChange={(event) => updateContent(index, 'quantity', Number(event.target.value))}
                    className="w-24"
                    min={1}
                  />
                  <Button size="sm" variant="ghost" onClick={() => removeContent(index)} aria-label="Удалить">
                    <Trash2 className="h-3 w-3" />
                  </Button>
                </div>
              ))}
            </div>
          </div>

          <DialogFooter>
            <Button variant="outline" onClick={() => setShowDialog(false)}>Отмена</Button>
            <Button onClick={handleSave} disabled={loading || !form.key || !form.title || contents.length === 0}>
              {editId ? 'Сохранить' : 'Создать'}
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(deleteId)} onOpenChange={() => setDeleteId(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Удалить акцию?</DialogTitle>
          </DialogHeader>
          <p className="text-muted-foreground">
            Акция исчезнет вместе с историей покупок. Вернуть нельзя.
          </p>
          <DialogFooter>
            <Button variant="outline" onClick={() => setDeleteId(null)}>Отмена</Button>
            <Button variant="destructive" onClick={handleDelete}>Удалить</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  )
}
