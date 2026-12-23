'use client'

import { useState } from 'react'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Badge } from '@/components/ui/badge'
import {
  Dialog,
  DialogContent,
  DialogHeader,
  DialogTitle,
  DialogTrigger,
  DialogFooter,
} from '@/components/ui/dialog'
import {
  AlertDialog,
  AlertDialogAction,
  AlertDialogCancel,
  AlertDialogContent,
  AlertDialogDescription,
  AlertDialogTitle,
} from '@/components/ui/alert-dialog'
import {
  Table,
  TableBody,
  TableCell,
  TableHead,
  TableHeader,
  TableRow,
} from '@/components/ui/table'
import {
  createQuestDefinition,
  updateQuestDefinition,
  deleteQuestDefinition,
} from '@/actions/quest-definitions'
import { useToast } from '@/hooks/use-toast'
import type { QuestDefinitionRecord } from '@/lib/quest-definitions'

interface QuestsClientProps {
  initialQuests: QuestDefinitionRecord[]
}

export function QuestsClient({ initialQuests }: QuestsClientProps) {
  const [quests, setQuests] = useState(initialQuests)
  const [isOpen, setIsOpen] = useState(false)
  const [editingId, setEditingId] = useState<string | null>(null)
  const [deleteId, setDeleteId] = useState<string | null>(null)
  const [isLoading, setIsLoading] = useState(false)
  const { toast } = useToast()

  const [formData, setFormData] = useState({
    questType: '',
    title: '',
    description: '',
    icon: '',
    minTarget: 1,
    maxTarget: 5,
    rewardGold: 0,
    rewardXp: 0,
    rewardGems: 0,
  })

  const handleOpenDialog = (quest?: QuestDefinitionRecord) => {
    if (quest) {
      setFormData({
        questType: quest.questType,
        title: quest.title,
        description: quest.description,
        icon: quest.icon,
        minTarget: quest.minTarget,
        maxTarget: quest.maxTarget,
        rewardGold: quest.rewardGold,
        rewardXp: quest.rewardXp,
        rewardGems: quest.rewardGems,
      })
      setEditingId(quest.id)
    } else {
      setFormData({
        questType: '',
        title: '',
        description: '',
        icon: '',
        minTarget: 1,
        maxTarget: 5,
        rewardGold: 0,
        rewardXp: 0,
        rewardGems: 0,
      })
      setEditingId(null)
    }
    setIsOpen(true)
  }

  const getErrorMessage = (error: unknown) =>
    error instanceof Error ? error.message : 'Запрос не прошёл'

  const sortQuests = (items: QuestDefinitionRecord[]) =>
    [...items].sort((left, right) => left.questType.localeCompare(right.questType))

  const parseWholeNumberInput = (value: string) => {
    const parsed = Number.parseInt(value, 10)
    return Number.isInteger(parsed) ? parsed : 0
  }

  const handleSave = async () => {
    if (!formData.questType || !formData.title || !formData.description) {
      toast({ title: 'Ошибка', description: 'Нужны тип, название и описание', variant: 'destructive' })
      return
    }

    setIsLoading(true)
    try {
      if (editingId) {
        const updated = await updateQuestDefinition(editingId, {
          title: formData.title,
          description: formData.description,
          icon: formData.icon,
          minTarget: formData.minTarget,
          maxTarget: formData.maxTarget,
          rewardGold: formData.rewardGold,
          rewardXp: formData.rewardXp,
          rewardGems: formData.rewardGems,
        })
        setQuests((current) =>
          sortQuests(current.map((quest) => (quest.id === editingId ? updated : quest)))
        )
        toast({ title: 'Готово', description: 'Задание изменено' })
      } else {
        const created = await createQuestDefinition({
          questType: formData.questType,
          title: formData.title,
          description: formData.description,
          icon: formData.icon,
          minTarget: formData.minTarget,
          maxTarget: formData.maxTarget,
          rewardGold: formData.rewardGold,
          rewardXp: formData.rewardXp,
          rewardGems: formData.rewardGems,
        })
        setQuests((current) => sortQuests([...current, created]))
        toast({ title: 'Готово', description: 'Задание создано' })
      }
      setIsOpen(false)
    } catch (error) {
      toast({ title: 'Ошибка', description: getErrorMessage(error), variant: 'destructive' })
    } finally {
      setIsLoading(false)
    }
  }

  const handleDelete = async () => {
    if (!deleteId) return
    setIsLoading(true)
    try {
      await deleteQuestDefinition(deleteId)
      setQuests((current) => current.filter((quest) => quest.id !== deleteId))
      toast({ title: 'Готово', description: 'Задание удалено' })
      setDeleteId(null)
    } catch (error) {
      toast({ title: 'Ошибка', description: getErrorMessage(error), variant: 'destructive' })
    } finally {
      setIsLoading(false)
    }
  }

  const handleToggleActive = async (quest: QuestDefinitionRecord) => {
    setIsLoading(true)
    try {
      const updated = await updateQuestDefinition(quest.id, {
        active: !quest.active,
      })
      setQuests((current) =>
        sortQuests(current.map((item) => (item.id === quest.id ? updated : item)))
      )
      toast({
        title: 'Готово',
        description: updated.active ? 'Задание включено' : 'Задание выключено',
      })
    } catch (error) {
      toast({ title: 'Ошибка', description: getErrorMessage(error), variant: 'destructive' })
    } finally {
      setIsLoading(false)
    }
  }

  return (
    <div className="space-y-4">
      <div className="flex gap-2">
        <Dialog open={isOpen} onOpenChange={setIsOpen}>
          <DialogTrigger asChild>
            <Button onClick={() => handleOpenDialog()}>Добавить задание</Button>
          </DialogTrigger>
          <DialogContent>
            <DialogHeader>
              <DialogTitle>{editingId ? 'Изменить задание' : 'Создать задание'}</DialogTitle>
            </DialogHeader>
            <div className="space-y-4">
              <div>
                <Label>Тип задания</Label>
                <Input
                  disabled={!!editingId}
                  value={formData.questType}
                  onChange={(e) => setFormData({ ...formData, questType: e.target.value })}
                  placeholder="например pvp_wins"
                />
              </div>
              <div>
                <Label>Название</Label>
                <Input
                  value={formData.title}
                  onChange={(e) => setFormData({ ...formData, title: e.target.value })}
                  placeholder="например Warrior"
                />
              </div>
              <div>
                <Label>Описание</Label>
                <Input
                  value={formData.description}
                  onChange={(e) => setFormData({ ...formData, description: e.target.value })}
                  placeholder="например Win PvP battles"
                />
              </div>
              <div>
                <Label>Иконка</Label>
                <Input
                  value={formData.icon}
                  onChange={(e) => setFormData({ ...formData, icon: e.target.value })}
                  placeholder="e.g. ⚔️"
                />
              </div>
              <div className="grid grid-cols-2 gap-4">
                <div>
                  <Label>Цель от</Label>
                  <Input
                    type="number"
                    value={formData.minTarget}
                    min="1"
                    onChange={(e) =>
                      setFormData({
                        ...formData,
                        minTarget: parseWholeNumberInput(e.target.value),
                      })
                    }
                  />
                </div>
                <div>
                  <Label>Цель до</Label>
                  <Input
                    type="number"
                    value={formData.maxTarget}
                    min="1"
                    onChange={(e) =>
                      setFormData({
                        ...formData,
                        maxTarget: parseWholeNumberInput(e.target.value),
                      })
                    }
                  />
                </div>
              </div>
              <div className="grid grid-cols-3 gap-3">
                <div>
                  <Label>Золото</Label>
                  <Input
                    type="number"
                    value={formData.rewardGold}
                    min="0"
                    onChange={(e) =>
                      setFormData({
                        ...formData,
                        rewardGold: parseWholeNumberInput(e.target.value),
                      })
                    }
                  />
                </div>
                <div>
                  <Label>Опыт</Label>
                  <Input
                    type="number"
                    value={formData.rewardXp}
                    min="0"
                    onChange={(e) =>
                      setFormData({
                        ...formData,
                        rewardXp: parseWholeNumberInput(e.target.value),
                      })
                    }
                  />
                </div>
                <div>
                  <Label>Гемы</Label>
                  <Input
                    type="number"
                    value={formData.rewardGems}
                    min="0"
                    onChange={(e) =>
                      setFormData({
                        ...formData,
                        rewardGems: parseWholeNumberInput(e.target.value),
                      })
                    }
                  />
                </div>
              </div>
            </div>
            <DialogFooter>
              <Button variant="outline" onClick={() => setIsOpen(false)}>Отмена</Button>
              <Button onClick={handleSave} disabled={isLoading}>{isLoading ? 'Сохраняю…' : 'Сохранить'}</Button>
            </DialogFooter>
          </DialogContent>
        </Dialog>
      </div>

      <Card>
        <CardHeader>
          <CardTitle>Задания ({quests.length})</CardTitle>
        </CardHeader>
        <CardContent>
          <Table>
            <TableHeader>
              <TableRow>
                <TableHead>Тип</TableHead>
                <TableHead>Название</TableHead>
                <TableHead>Иконка</TableHead>
                <TableHead>Цель</TableHead>
                <TableHead>Золото</TableHead>
                <TableHead>Опыт</TableHead>
                <TableHead>Гемы</TableHead>
                <TableHead>Статус</TableHead>
                <TableHead>Действия</TableHead>
              </TableRow>
            </TableHeader>
            <TableBody>
              {quests.map((quest) => (
                <TableRow key={quest.id}>
                  <TableCell className="font-mono text-sm">{quest.questType}</TableCell>
                  <TableCell>{quest.title}</TableCell>
                  <TableCell>{quest.icon}</TableCell>
                  <TableCell className="text-sm">{quest.minTarget}-{quest.maxTarget}</TableCell>
                  <TableCell className="text-sm">{quest.rewardGold}</TableCell>
                  <TableCell className="text-sm">{quest.rewardXp}</TableCell>
                  <TableCell className="text-sm">{quest.rewardGems}</TableCell>
                  <TableCell>
                    <Badge variant={quest.active ? 'default' : 'secondary'}>
                      {quest.active ? 'Включено' : 'Выключено'}
                    </Badge>
                  </TableCell>
                  <TableCell className="space-x-2">
                    <Button
                      variant="secondary"
                      size="sm"
                      onClick={() => handleToggleActive(quest)}
                      disabled={isLoading}
                    >
                      {quest.active ? 'Выключить' : 'Включить'}
                    </Button>
                    <Button
                      variant="outline"
                      size="sm"
                      onClick={() => handleOpenDialog(quest)}
                    >
                      Изменить
                    </Button>
                    <Button
                      variant="destructive"
                      size="sm"
                      onClick={() => setDeleteId(quest.id)}
                    >
                      Удалить
                    </Button>
                  </TableCell>
                </TableRow>
              ))}
            </TableBody>
          </Table>
        </CardContent>
      </Card>

      <AlertDialog open={!!deleteId} onOpenChange={(open) => !open && setDeleteId(null)}>
        <AlertDialogContent>
          <AlertDialogTitle>Удалить задание</AlertDialogTitle>
          <AlertDialogDescription>
            Точно? Вернуть нельзя.
          </AlertDialogDescription>
          <AlertDialogCancel>Отмена</AlertDialogCancel>
          <AlertDialogAction onClick={handleDelete} disabled={isLoading}>
            {isLoading ? 'Удаляю…' : 'Удалить'}
          </AlertDialogAction>
        </AlertDialogContent>
      </AlertDialog>
    </div>
  )
}
