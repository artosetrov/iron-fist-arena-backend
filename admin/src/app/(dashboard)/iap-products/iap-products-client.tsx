'use client'

import { useState } from 'react'
import { Badge } from '@/components/ui/badge'
import { Input } from '@/components/ui/input'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'

export interface IapProductRow {
  id: string
  gems: number
  gold: number
  premium: boolean
  monthlyGemCard: boolean
  price: number
  enabled: boolean
  items: { type: string; quantity: number }[] | null
  subscription: { monthlyGems?: number } | null
}

export function IapProductsClient({ products }: { products: IapProductRow[] }) {
  const [filter, setFilter] = useState('')
  const [hideDisabled, setHideDisabled] = useState(false)

  const filtered = products.filter((p) => {
    if (hideDisabled && !p.enabled) return false
    if (filter && !p.id.toLowerCase().includes(filter.toLowerCase())) return false
    return true
  })

  const enabledCount = products.filter((p) => p.enabled).length
  const disabledCount = products.length - enabledCount

  return (
    <div className="space-y-4">
      <div className="grid gap-3 grid-cols-3">
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-xs text-muted-foreground">Всего товаров</CardTitle></CardHeader>
          <CardContent className="text-2xl font-bold">{products.length}</CardContent>
        </Card>
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-xs text-muted-foreground">Включено</CardTitle></CardHeader>
          <CardContent className="text-2xl font-bold text-green-400">{enabledCount}</CardContent>
        </Card>
        <Card>
          <CardHeader className="pb-2"><CardTitle className="text-xs text-muted-foreground">Выключено, старые покупки живут</CardTitle></CardHeader>
          <CardContent className="text-2xl font-bold text-yellow-400">{disabledCount}</CardContent>
        </Card>
      </div>

      <div className="flex items-center gap-3">
        <Input
          type="search"
          placeholder="Найти товар…"
          value={filter}
          onChange={(e) => setFilter(e.target.value)}
          className="max-w-xs"
        />
        <label className="flex items-center gap-2 text-sm text-muted-foreground">
          <input
            type="checkbox"
            checked={hideDisabled}
            onChange={(e) => setHideDisabled(e.target.checked)}
          />
          Скрыть выключенные
        </label>
      </div>

      <div className="rounded-lg border border-border overflow-hidden">
        <table className="w-full text-sm">
          <thead className="bg-muted/50">
            <tr>
              <th className="text-left p-3 font-medium">Товар</th>
              <th className="text-right p-3 font-medium">Цена, $</th>
              <th className="text-right p-3 font-medium">Гемы</th>
              <th className="text-right p-3 font-medium">Золото</th>
              <th className="text-left p-3 font-medium">Метки</th>
              <th className="text-left p-3 font-medium">Ещё внутри</th>
              <th className="text-left p-3 font-medium">Статус</th>
            </tr>
          </thead>
          <tbody>
            {filtered.map((p) => (
              <tr key={p.id} className="border-t border-border">
                <td className="p-3 font-mono text-xs">{p.id}</td>
                <td className="p-3 text-right">${p.price.toFixed(2)}</td>
                <td className="p-3 text-right">{p.gems || '—'}</td>
                <td className="p-3 text-right">{p.gold || '—'}</td>
                <td className="p-3 space-x-1">
                  {p.premium && <Badge variant="secondary">премиум</Badge>}
                  {p.monthlyGemCard && <Badge variant="secondary">карта гемов</Badge>}
                  {p.subscription && <Badge variant="secondary">подписка</Badge>}
                </td>
                <td className="p-3 text-xs">
                  {p.items && p.items.length > 0
                    ? p.items.map((i) => `${i.quantity}× ${i.type}`).join(', ')
                    : '—'}
                </td>
                <td className="p-3">
                  {p.enabled ? (
                    <Badge className="bg-green-500/20 text-green-300">включён</Badge>
                  ) : (
                    <Badge className="bg-yellow-500/20 text-yellow-300">выключен</Badge>
                  )}
                </td>
              </tr>
            ))}
          </tbody>
        </table>
        {filtered.length === 0 && (
          <div className="p-8 text-center text-muted-foreground text-sm">
            Под фильтр ничего не подходит.
          </div>
        )}
      </div>

      <p className="text-sm text-muted-foreground">Только просмотр: состав и цена меняются в коде сервера и в App Store Connect вместе.</p>
    </div>
  )
}
