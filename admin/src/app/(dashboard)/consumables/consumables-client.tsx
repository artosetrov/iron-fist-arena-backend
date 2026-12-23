'use client'

import { useState } from 'react'
import { useRouter } from 'next/navigation'
import { updateConfigsBatch } from '@/actions/config'
import { GAME_DEFAULTS } from '@/lib/balance-schema'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Card, CardContent, CardHeader, CardTitle, CardDescription } from '@/components/ui/card'
import { Badge } from '@/components/ui/badge'
import { Separator } from '@/components/ui/separator'
import { Save, FlaskConical, Heart, Zap, Coins, AlertTriangle } from 'lucide-react'

type ConsumableItem = {
  id: string
  catalogId: string
  itemName: string
  itemType: string
  rarity: string
  itemLevel: number
  buyPrice: number
  sellPrice: number
  specialEffect: string | null
  description: string | null
  imageUrl: string | null
}

type ConfigEntry = {
  key: string
  value: unknown
  description: string | null
}

// What the game uses when game_config has no override. Generated from backend code.
const POTIONS = ['stamina_potion_small', 'stamina_potion_medium', 'stamina_potion_large', 'health_potion_small', 'health_potion_medium', 'health_potion_large']
const fromCode = (prefix: string, keys: string[]) =>
  Object.fromEntries(keys.map((k) => [k, Number(GAME_DEFAULTS[`${prefix}.${k}`])])) as Record<string, number>
const BACKEND_DEFAULTS = {
  prices: fromCode('consumable.price', POTIONS),
  stamina_restore: fromCode('consumable.stamina_restore', POTIONS.filter((k) => k.startsWith('stamina'))),
  hp_restore_percent: fromCode('consumable.hp_restore_percent', POTIONS.filter((k) => k.startsWith('health'))),
}

const CONSUMABLE_LABELS: Record<string, string> = {
  stamina_potion_small: 'Small Stamina Potion',
  stamina_potion_medium: 'Medium Stamina Potion',
  stamina_potion_large: 'Large Stamina Potion',
  health_potion_small: 'Small Health Potion',
  health_potion_medium: 'Medium Health Potion',
  health_potion_large: 'Large Health Potion',
}

const RARITY_COLORS: Record<string, string> = {
  common: 'bg-zinc-600/20 text-zinc-400 border-zinc-600',
  uncommon: 'bg-green-600/20 text-green-400 border-green-600',
  rare: 'bg-blue-600/20 text-blue-400 border-blue-600',
}

export function ConsumablesClient({
  items,
  configs,
}: {
  items: ConsumableItem[]
  configs: ConfigEntry[]
}) {
  const router = useRouter()
  const [message, setMessage] = useState('')
  const [error, setError] = useState('')
  const [isSaving, setIsSaving] = useState(false)

  // Build config map
  const configMap = new Map(configs.map((c) => [c.key, c.value]))

  // State for editable values
  const [prices, setPrices] = useState<Record<string, number>>(() => {
    const p: Record<string, number> = {}
    for (const key of Object.keys(BACKEND_DEFAULTS.prices)) {
      const cfgKey = `consumable.price.${key}`
      p[key] = (configMap.get(cfgKey) as number) ?? BACKEND_DEFAULTS.prices[key]
    }
    return p
  })

  const [staminaRestore, setStaminaRestore] = useState<Record<string, number>>(() => {
    const s: Record<string, number> = {}
    for (const key of Object.keys(BACKEND_DEFAULTS.stamina_restore)) {
      const cfgKey = `consumable.stamina_restore.${key}`
      s[key] = (configMap.get(cfgKey) as number) ?? BACKEND_DEFAULTS.stamina_restore[key]
    }
    return s
  })

  const [hpRestore, setHpRestore] = useState<Record<string, number>>(() => {
    const h: Record<string, number> = {}
    for (const key of Object.keys(BACKEND_DEFAULTS.hp_restore_percent)) {
      const cfgKey = `consumable.hp_restore_percent.${key}`
      h[key] = (configMap.get(cfgKey) as number) ?? BACKEND_DEFAULTS.hp_restore_percent[key]
    }
    return h
  })

  async function handleSaveAll() {
    setError('')
    setMessage('')
    setIsSaving(true)
    try {
      const updates: { key: string; value: number }[] = []

      for (const [consumableKey, price] of Object.entries(prices)) {
        updates.push({ key: `consumable.price.${consumableKey}`, value: price })
      }
      for (const [consumableKey, amount] of Object.entries(staminaRestore)) {
        updates.push({ key: `consumable.stamina_restore.${consumableKey}`, value: amount })
      }
      for (const [consumableKey, percent] of Object.entries(hpRestore)) {
        updates.push({ key: `consumable.hp_restore_percent.${consumableKey}`, value: percent })
      }

      await updateConfigsBatch(updates)

      setMessage('Сохранено. Игра подхватит за пять минут.')
      router.refresh()
    } catch (err) {
      setError(err instanceof Error ? err.message : 'Не получилось сохранить')
    } finally {
      setIsSaving(false)
    }
  }

  return (
    <div className="space-y-6">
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

      <div className="rounded-md bg-amber-600/10 border border-amber-600/30 px-4 py-3 text-sm text-amber-400 flex items-start gap-2">
        <AlertTriangle className="h-4 w-4 shrink-0 mt-0.5" />
        <div>
          <strong>Важно:</strong> Магазин и зелья уже читают эти ключи из{' '} базы. Если ключа там нет, ниже стоит число из кода.
        </div>
      </div>

      {/* Consumable Items in Catalog */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <FlaskConical className="h-5 w-5" />
            Зелья в каталоге
          </CardTitle>
          <CardDescription>
            Сами зелья правятся в разделе «Вещи».
          </CardDescription>
        </CardHeader>
        <CardContent>
          <div className="rounded-lg border border-border">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-muted/50">
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Название</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Ключ в каталоге</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Редкость</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Эффект</th>
                  <th className="px-4 py-3 text-right font-medium text-muted-foreground">Цена покупки</th>
                  <th className="px-4 py-3 text-right font-medium text-muted-foreground">Цена продажи</th>
                </tr>
              </thead>
              <tbody>
                {items.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="px-4 py-8 text-center text-muted-foreground">
                      Зелий в каталоге нет. Создать можно в разделе «Вещи».
                    </td>
                  </tr>
                ) : (
                  items.map((item) => (
                    <tr key={item.id} className="border-b border-border hover:bg-muted/30">
                      <td className="px-4 py-3 font-medium">{item.itemName}</td>
                      <td className="px-4 py-3 font-mono text-xs text-muted-foreground">{item.catalogId}</td>
                      <td className="px-4 py-3">
                        <Badge className={RARITY_COLORS[item.rarity] ?? ''}>{item.rarity}</Badge>
                      </td>
                      <td className="px-4 py-3 text-muted-foreground">{item.specialEffect ?? '—'}</td>
                      <td className="px-4 py-3 text-right">{item.buyPrice.toLocaleString('ru-RU')} зол.</td>
                      <td className="px-4 py-3 text-right">{item.sellPrice.toLocaleString('ru-RU')} зол.</td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>

      {/* Stamina Potions Config */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <Zap className="h-5 w-5 text-yellow-400" />
            Зелья стамины
          </CardTitle>
          <CardDescription>Цена и сила. 999 наливает полную полоску.</CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <div className="rounded-lg border border-border">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-muted/50">
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Зелье</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">
                    <div className="flex items-center gap-1"><Coins className="h-3 w-3" /> Цена, золото</div>
                  </th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">
                    <div className="flex items-center gap-1"><Zap className="h-3 w-3" /> Даёт стамины</div>
                  </th>
                </tr>
              </thead>
              <tbody>
                {Object.keys(BACKEND_DEFAULTS.stamina_restore).map((key) => (
                  <tr key={key} className="border-b border-border">
                    <td className="px-4 py-3 font-medium">{CONSUMABLE_LABELS[key]}</td>
                    <td className="px-4 py-3">
                      <Input
                        type="number"
                        min={0}
                        value={prices[key] ?? 0}
                        onChange={(e) => setPrices((p) => ({ ...p, [key]: Number(e.target.value) }))}
                        className="w-28 font-mono text-xs"
                      />
                    </td>
                    <td className="px-4 py-3">
                      <Input
                        type="number"
                        min={0}
                        value={staminaRestore[key] ?? 0}
                        onChange={(e) => setStaminaRestore((s) => ({ ...s, [key]: Number(e.target.value) }))}
                        className="w-28 font-mono text-xs"
                      />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>

      {/* Health Potions Config */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <Heart className="h-5 w-5 text-red-400" />
            Зелья здоровья
          </CardTitle>
          <CardDescription>Цена и сила. 100 лечит полностью.</CardDescription>
        </CardHeader>
        <CardContent className="space-y-4">
          <div className="rounded-lg border border-border">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-muted/50">
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Зелье</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">
                    <div className="flex items-center gap-1"><Coins className="h-3 w-3" /> Цена, золото</div>
                  </th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">
                    <div className="flex items-center gap-1"><Heart className="h-3 w-3" /> Лечит, %</div>
                  </th>
                </tr>
              </thead>
              <tbody>
                {Object.keys(BACKEND_DEFAULTS.hp_restore_percent).map((key) => (
                  <tr key={key} className="border-b border-border">
                    <td className="px-4 py-3 font-medium">{CONSUMABLE_LABELS[key]}</td>
                    <td className="px-4 py-3">
                      <Input
                        type="number"
                        min={0}
                        value={prices[key] ?? 0}
                        onChange={(e) => setPrices((p) => ({ ...p, [key]: Number(e.target.value) }))}
                        className="w-28 font-mono text-xs"
                      />
                    </td>
                    <td className="px-4 py-3">
                      <Input
                        type="number"
                        min={0}
                        max={100}
                        value={hpRestore[key] ?? 0}
                        onChange={(e) => setHpRestore((h) => ({ ...h, [key]: Number(e.target.value) }))}
                        className="w-28 font-mono text-xs"
                      />
                    </td>
                  </tr>
                ))}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>

      <Separator />

      <div className="flex justify-end">
        <Button onClick={handleSaveAll} disabled={isSaving} size="lg">
          <Save className="mr-2 h-4 w-4" />
          {isSaving ? 'Сохраняю…' : 'Сохранить зелья'}
        </Button>
      </div>
    </div>
  )
}
