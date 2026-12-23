'use client'

import { useMemo, useState } from 'react'
import { Trash2, Plus, Wand2, Gift } from 'lucide-react'
import { toast } from 'sonner'
import { Button } from '@/components/ui/button'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Input } from '@/components/ui/input'
import {
  Select,
  SelectContent,
  SelectItem,
  SelectTrigger,
  SelectValue,
} from '@/components/ui/select'
import {
  Dialog,
  DialogContent,
  DialogDescription,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
} from '@/components/ui/dialog'
import { Badge } from '@/components/ui/badge'
import {
  bulkCreateBattlePassRewards,
  createBattlePassReward,
  deleteBattlePassReward,
  getBattlePassRewards,
  updateBattlePassReward,
} from '@/actions/battle-pass-rewards'
import {
  BATTLE_PASS_REWARD_TYPES,
  battlePassRewardTypeRequiresId,
  type BattlePassRewardRecord,
  type BattlePassRewardType,
  type SeasonRecord,
} from '@/lib/battle-pass-rewards'

type BattlePassReward = BattlePassRewardRecord
type Season = SeasonRecord

type EditingField = 'rewardType' | 'rewardAmount' | 'rewardId'

type EditingState = {
  rewardId: string
  field: EditingField
  value: string | number
}

function getErrorMessage(error: unknown): string {
  return error instanceof Error ? error.message : 'Запрос не прошёл'
}

function sortRewards(rewards: BattlePassReward[]): BattlePassReward[] {
  return [...rewards].sort((left, right) => {
    if (left.seasonId !== right.seasonId) {
      return left.seasonId.localeCompare(right.seasonId)
    }

    if (left.bpLevel !== right.bpLevel) {
      return left.bpLevel - right.bpLevel
    }

    return Number(left.isPremium) - Number(right.isPremium)
  })
}

function parseOptionalRewardId(value: string): string | undefined {
  const normalized = value.trim()
  return normalized.length > 0 ? normalized : undefined
}

function parseRewardTypeForIdRequirement(
  value: string
): BattlePassRewardType | null {
  if (BATTLE_PASS_REWARD_TYPES.includes(value as BattlePassRewardType)) {
    return value as BattlePassRewardType
  }

  return null
}

export function BattlePassClient({
  rewards: initialRewards,
  seasons,
}: {
  rewards: BattlePassReward[]
  seasons: Season[]
}) {
  const [rewards, setRewards] = useState<BattlePassReward[]>(
    sortRewards(initialRewards)
  )
  const [selectedSeasonId, setSelectedSeasonId] = useState<string>(
    seasons[0]?.id || ''
  )
  const [isAddOpen, setIsAddOpen] = useState(false)
  const [isBulkOpen, setIsBulkOpen] = useState(false)
  const [bulkMaxLevel, setBulkMaxLevel] = useState('50')
  const [editing, setEditing] = useState<EditingState | null>(null)
  const [isLoading, setIsLoading] = useState(false)

  const seasonRewards = useMemo(() => {
    return rewards.filter((reward) => reward.seasonId === selectedSeasonId)
  }, [rewards, selectedSeasonId])

  const selectedSeason = seasons.find((season) => season.id === selectedSeasonId)

  const rewardsByLevel = useMemo(() => {
    const map = new Map<number, { free?: BattlePassReward; premium?: BattlePassReward }>()

    for (const reward of seasonRewards) {
      if (!map.has(reward.bpLevel)) {
        map.set(reward.bpLevel, {})
      }

      const levelRewards = map.get(reward.bpLevel)
      if (!levelRewards) continue

      if (reward.isPremium) {
        levelRewards.premium = reward
      } else {
        levelRewards.free = reward
      }
    }

    return Array.from(map.entries())
      .sort((left, right) => left[0] - right[0])
      .map(([level, levelRewards]) => ({ level, ...levelRewards }))
  }, [seasonRewards])

  const refreshSeasonRewards = async (seasonId: string) => {
    const refreshed = await getBattlePassRewards(seasonId)
    setRewards((current) =>
      sortRewards([
        ...current.filter((reward) => reward.seasonId !== seasonId),
        ...(refreshed as BattlePassReward[]),
      ])
    )
  }

  const handleAddReward = async (data: {
    bpLevel: number
    isPremium: boolean
    rewardType: BattlePassRewardType
    rewardId?: string
    rewardAmount: number
  }) => {
    if (!selectedSeasonId) {
      toast.error('Сначала выбери сезон')
      return
    }

    setIsLoading(true)
    try {
      await createBattlePassReward({
        seasonId: selectedSeasonId,
        ...data,
      })
      await refreshSeasonRewards(selectedSeasonId)
      setIsAddOpen(false)
      toast.success('Награда создана')
    } catch (error) {
      toast.error(getErrorMessage(error))
    } finally {
      setIsLoading(false)
    }
  }

  const handleUpdateReward = async (
    rewardId: string,
    field: EditingField,
    value: string | number
  ) => {
    if (!selectedSeasonId) {
      toast.error('Сначала выбери сезон')
      return
    }

    setIsLoading(true)
    try {
      await updateBattlePassReward(rewardId, {
        ...(field === 'rewardType' && { rewardType: String(value) }),
        ...(field === 'rewardAmount' && { rewardAmount: Number(value) }),
        ...(field === 'rewardId' && { rewardId: String(value) }),
      })
      await refreshSeasonRewards(selectedSeasonId)
      setEditing(null)
      toast.success('Награда изменена')
    } catch (error) {
      toast.error(getErrorMessage(error))
    } finally {
      setIsLoading(false)
    }
  }

  const handleDeleteReward = async (rewardId: string) => {
    if (!confirm('Удалить эту награду?')) return
    if (!selectedSeasonId) {
      toast.error('Сначала выбери сезон')
      return
    }

    setIsLoading(true)
    try {
      await deleteBattlePassReward(rewardId)
      await refreshSeasonRewards(selectedSeasonId)
      toast.success('Награда удалена')
    } catch (error) {
      toast.error(getErrorMessage(error))
    } finally {
      setIsLoading(false)
    }
  }

  const handleBulkCreate = async () => {
    if (!selectedSeasonId) {
      toast.error('Сначала выбери сезон')
      return
    }

    const level = Number.parseInt(bulkMaxLevel, 10)
    if (!level || level < 1) {
      toast.error('Неверный уровень')
      return
    }

    setIsLoading(true)
    try {
      await bulkCreateBattlePassRewards(selectedSeasonId, level)
      await refreshSeasonRewards(selectedSeasonId)
      setIsBulkOpen(false)
      toast.success('Награды заполнены')
    } catch (error) {
      toast.error(getErrorMessage(error))
    } finally {
      setIsLoading(false)
    }
  }

  return (
    <div className="space-y-6">
      <Card>
        <CardContent className="pt-6">
          <div className="flex flex-wrap items-end gap-4">
            <div className="flex-1">
              <label className="text-sm font-medium text-muted-foreground">
                Сезон
              </label>
              <Select value={selectedSeasonId} onValueChange={setSelectedSeasonId}>
                <SelectTrigger>
                  <SelectValue />
                </SelectTrigger>
                <SelectContent>
                  {seasons.map((season) => (
                    <SelectItem key={season.id} value={season.id}>
                      {season.theme || `Сезон ${season.number}`}
                    </SelectItem>
                  ))}
                </SelectContent>
              </Select>
            </div>

            <Dialog open={isBulkOpen} onOpenChange={setIsBulkOpen}>
              <DialogTrigger asChild>
                <Button
                  variant="outline"
                  className="mt-6"
                  disabled={!selectedSeasonId}
                >
                  <Wand2 className="mr-2 h-4 w-4" />
                  Заполнить награды
                </Button>
              </DialogTrigger>
              <DialogContent>
                <DialogHeader>
                  <DialogTitle>Заполнить награды</DialogTitle>
                  <DialogDescription>
                    Создаст бесплатные и премиум-награды до указанного уровня. Те, что уже есть, не тронет.
                  </DialogDescription>
                </DialogHeader>
                <div className="space-y-4">
                  <div>
                    <label className="text-sm font-medium">До уровня</label>
                    <Input
                      type="number"
                      value={bulkMaxLevel}
                      onChange={(event) => setBulkMaxLevel(event.target.value)}
                      min="1"
                      max="500"
                    />
                  </div>
                  <Button
                    onClick={handleBulkCreate}
                    disabled={isLoading || !selectedSeasonId}
                    className="w-full"
                  >
                    Заполнить
                  </Button>
                </div>
              </DialogContent>
            </Dialog>

            <Dialog open={isAddOpen} onOpenChange={setIsAddOpen}>
              <DialogTrigger asChild>
                <Button className="mt-6" disabled={!selectedSeasonId}>
                  <Plus className="mr-2 h-4 w-4" />
                  Добавить награду
                </Button>
              </DialogTrigger>
              <DialogContent>
                <DialogHeader>
                  <DialogTitle>Добавить награду</DialogTitle>
                </DialogHeader>
                <AddRewardForm onSubmit={handleAddReward} isLoading={isLoading} />
              </DialogContent>
            </Dialog>
          </div>
        </CardContent>
      </Card>

      <Card>
        <CardHeader className="flex flex-row items-center justify-between pb-2">
          <CardTitle className="text-sm font-medium">
            {selectedSeason?.theme || `Сезон ${selectedSeason?.number}`} Награда
          </CardTitle>
          <Gift className="h-4 w-4 text-amber-400" />
        </CardHeader>
        <CardContent>
          <div className="text-2xl font-bold">{seasonRewards.length}</div>
          <p className="text-xs text-muted-foreground">
            уровней: {rewardsByLevel.length}
          </p>
        </CardContent>
      </Card>

      <div className="overflow-hidden rounded-lg border border-border">
        <table className="w-full text-sm">
          <thead>
            <tr className="border-b border-border bg-muted/50">
              <th className="w-20 px-4 py-3 text-left font-medium text-muted-foreground">
                Уровень
              </th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">
                Бесплатно
              </th>
              <th className="px-4 py-3 text-left font-medium text-muted-foreground">
                Премиум
              </th>
            </tr>
          </thead>
          <tbody>
            {rewardsByLevel.length === 0 ? (
              <tr>
                <td
                  colSpan={3}
                  className="px-4 py-8 text-center text-muted-foreground"
                >
                  Наград пока нет. Заполни все сразу или добавь по одной.
                </td>
              </tr>
            ) : (
              rewardsByLevel.map(({ level, free, premium }) => (
                <tr
                  key={`level-${level}`}
                  className="border-b border-border hover:bg-muted/50"
                >
                  <td className="px-4 py-3 font-medium">{level}</td>
                  <td className="px-4 py-3">
                    {free ? (
                      <RewardCell
                        reward={free}
                        editing={editing}
                        onEdit={setEditing}
                        onUpdate={handleUpdateReward}
                        onDelete={handleDeleteReward}
                        isLoading={isLoading}
                      />
                    ) : (
                      <span className="text-xs text-muted-foreground">—</span>
                    )}
                  </td>
                  <td className="px-4 py-3">
                    {premium ? (
                      <RewardCell
                        reward={premium}
                        editing={editing}
                        onEdit={setEditing}
                        onUpdate={handleUpdateReward}
                        onDelete={handleDeleteReward}
                        isLoading={isLoading}
                      />
                    ) : (
                      <span className="text-xs text-muted-foreground">—</span>
                    )}
                  </td>
                </tr>
              ))
            )}
          </tbody>
        </table>
      </div>
    </div>
  )
}

function RewardCell({
  reward,
  editing,
  onEdit,
  onUpdate,
  onDelete,
  isLoading,
}: {
  reward: BattlePassReward
  editing: EditingState | null
  onEdit: (state: EditingState | null) => void
  onUpdate: (
    rewardId: string,
    field: EditingField,
    value: string | number
  ) => Promise<void>
  onDelete: (rewardId: string) => Promise<void>
  isLoading: boolean
}) {
  const isEditingType =
    editing?.rewardId === reward.id && editing.field === 'rewardType'
  const isEditingAmount =
    editing?.rewardId === reward.id && editing.field === 'rewardAmount'
  const isEditingRewardId =
    editing?.rewardId === reward.id && editing.field === 'rewardId'
  const rewardType = parseRewardTypeForIdRequirement(reward.rewardType)
  const rewardIdRequired = rewardType
    ? battlePassRewardTypeRequiresId(rewardType)
    : false

  return (
    <div className="space-y-2">
      <div className="flex flex-wrap items-center gap-2">
        {isEditingType ? (
          <Select
            value={String(editing.value)}
            onValueChange={(value) => {
              onEdit({
                rewardId: reward.id,
                field: 'rewardType',
                value,
              })
              void onUpdate(reward.id, 'rewardType', value)
            }}
          >
            <SelectTrigger className="h-7 w-[150px] text-xs">
              <SelectValue />
            </SelectTrigger>
            <SelectContent>
              {BATTLE_PASS_REWARD_TYPES.map((type) => (
                <SelectItem key={type} value={type}>
                  {type}
                </SelectItem>
              ))}
            </SelectContent>
          </Select>
        ) : (
          <Badge
            variant="outline"
            className="cursor-pointer hover:bg-muted"
            onClick={() =>
              onEdit({
                rewardId: reward.id,
                field: 'rewardType',
                value: reward.rewardType,
              })
            }
          >
            {reward.rewardType}
          </Badge>
        )}

        {isEditingAmount ? (
          <Input
            autoFocus
            type="number"
            value={editing.value}
            min="1"
            onChange={(event) =>
              onEdit({
                rewardId: reward.id,
                field: 'rewardAmount',
                value: Number.parseInt(event.target.value, 10) || 0,
              })
            }
            onBlur={() => {
              void onUpdate(reward.id, 'rewardAmount', editing.value)
            }}
            onKeyDown={(event) => {
              if (event.key === 'Enter') {
                void onUpdate(reward.id, 'rewardAmount', editing.value)
              } else if (event.key === 'Escape') {
                onEdit(null)
              }
            }}
            className="h-7 w-20 text-xs"
          />
        ) : (
          <button
            type="button"
            className="text-xs hover:underline"
            onClick={() =>
              onEdit({
                rewardId: reward.id,
                field: 'rewardAmount',
                value: reward.rewardAmount,
              })
            }
          >
            ×{reward.rewardAmount}
          </button>
        )}

        <Button
          variant="ghost"
          size="sm"
          onClick={() => void onDelete(reward.id)}
          disabled={isLoading}
          className="h-7 px-2" aria-label="Удалить">
          <Trash2 className="h-4 w-4 text-red-400" />
        </Button>
      </div>

      <div className="flex items-center gap-2 text-xs">
        <span className="text-muted-foreground">Ключ награды</span>
        {isEditingRewardId ? (
          <Input
            autoFocus
            value={String(editing.value)}
            onChange={(event) =>
              onEdit({
                rewardId: reward.id,
                field: 'rewardId',
                value: event.target.value,
              })
            }
            onBlur={() => {
              void onUpdate(reward.id, 'rewardId', String(editing.value))
            }}
            onKeyDown={(event) => {
              if (event.key === 'Enter') {
                void onUpdate(reward.id, 'rewardId', String(editing.value))
              } else if (event.key === 'Escape') {
                onEdit(null)
              }
            }}
            className="h-7 w-[180px] text-xs"
          />
        ) : (
          <button
            type="button"
            className={`truncate text-left ${
              rewardIdRequired && !reward.rewardId
                ? 'text-red-500 hover:underline'
                : 'text-muted-foreground hover:underline'
            }`}
            onClick={() =>
              onEdit({
                rewardId: reward.id,
                field: 'rewardId',
                value: reward.rewardId ?? '',
              })
            }
          >
            {reward.rewardId ?? (rewardIdRequired ? 'Укажи ключ награды' : 'Без ключа')}
          </button>
        )}
      </div>
    </div>
  )
}

function AddRewardForm({
  onSubmit,
  isLoading,
}: {
  onSubmit: (data: {
    bpLevel: number
    isPremium: boolean
    rewardType: BattlePassRewardType
    rewardId?: string
    rewardAmount: number
  }) => Promise<void>
  isLoading: boolean
}) {
  const [level, setLevel] = useState('1')
  const [isPremium, setIsPremium] = useState(false)
  const [rewardType, setRewardType] = useState<BattlePassRewardType>('gold')
  const [rewardId, setRewardId] = useState('')
  const [amount, setAmount] = useState('100')
  const requiresRewardId = battlePassRewardTypeRequiresId(rewardType)

  const handleSubmit = async (event: React.FormEvent) => {
    event.preventDefault()
    const numLevel = Number.parseInt(level, 10)
    const numAmount = Number.parseInt(amount, 10)

    if (!numLevel || numAmount < 1) {
      toast.error('Проверь поля')
      return
    }

    await onSubmit({
      bpLevel: numLevel,
      isPremium,
      rewardType,
      rewardId: parseOptionalRewardId(rewardId),
      rewardAmount: numAmount,
    })
  }

  return (
    <form onSubmit={handleSubmit} className="space-y-4">
      <div>
        <label className="text-sm font-medium">Уровень</label>
        <Input
          type="number"
          value={level}
          onChange={(event) => setLevel(event.target.value)}
          min="1"
          max="500"
        />
      </div>

      <div>
        <label className="text-sm font-medium">Дорожка</label>
        <Select
          value={isPremium ? 'premium' : 'free'}
          onValueChange={(value) => setIsPremium(value === 'premium')}
        >
          <SelectTrigger>
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            <SelectItem value="free">Бесплатная</SelectItem>
            <SelectItem value="premium">Премиум</SelectItem>
          </SelectContent>
        </Select>
      </div>

      <div>
        <label className="text-sm font-medium">Что дают</label>
        <Select
          value={rewardType}
          onValueChange={(value) => {
            setRewardType(value as BattlePassRewardType)
            if (
              !battlePassRewardTypeRequiresId(value as BattlePassRewardType)
            ) {
              setRewardId('')
            }
          }}
        >
          <SelectTrigger>
            <SelectValue />
          </SelectTrigger>
          <SelectContent>
            {BATTLE_PASS_REWARD_TYPES.map((type) => (
              <SelectItem key={type} value={type}>
                {type}
              </SelectItem>
            ))}
          </SelectContent>
        </Select>
      </div>

      <div>
        <label className="text-sm font-medium">Ключ награды</label>
        <Input
          value={rewardId}
          onChange={(event) => setRewardId(event.target.value)}
          placeholder={
            requiresRewardId
              ? 'Для этой награды обязателен'
              : 'Для этой награды не обязателен'
          }
        />
      </div>

      <div>
        <label className="text-sm font-medium">Сколько</label>
        <Input
          type="number"
          value={amount}
          onChange={(event) => setAmount(event.target.value)}
          min="1"
        />
      </div>

      <Button type="submit" disabled={isLoading} className="w-full">
        Создать награду
      </Button>
    </form>
  )
}
