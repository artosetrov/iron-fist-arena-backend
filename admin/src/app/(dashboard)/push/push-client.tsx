'use client'

import { useState } from 'react'
import { Card, CardContent } from '@/components/ui/card'
import { Button } from '@/components/ui/button'
import { Input } from '@/components/ui/input'
import { Label } from '@/components/ui/label'
import { Badge } from '@/components/ui/badge'
import { Textarea } from '@/components/ui/textarea'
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
  createCampaign, sendCampaign, deleteCampaign,
  listCampaigns, getPushStats,
} from '@/actions/push'
import {
  parsePushTargetType,
  readPushCampaignTargetFilter,
  type PushCampaignRecord,
} from '@/lib/push-campaigns'
import {
  Plus, Send, Trash2, Bell, Smartphone, CheckCircle, XCircle,
} from 'lucide-react'

type Stats = {
  totalTokens: number
  activeTokens: number
  iosTokens: number
  totalCampaigns: number
  sentCampaigns: number
  totalLogsSent: number
  totalLogsFailed: number
}

type CampaignForm = {
  title: string
  body: string
  targetType: 'broadcast' | 'segment' | 'user'
  route: string
  minLevel: string
  maxLevel: string
  class: string
  userIds: string
}

const EMPTY_FORM: CampaignForm = {
  title: '',
  body: '',
  targetType: 'broadcast',
  route: '',
  minLevel: '',
  maxLevel: '',
  class: '',
  userIds: '',
}

const statusColors: Record<string, string> = {
  draft: 'bg-gray-500/20 text-gray-400',
  sending: 'bg-yellow-500/20 text-yellow-400',
  sent: 'bg-green-500/20 text-green-400',
  failed: 'bg-red-500/20 text-red-400',
}

export function PushClient({
  initialCampaigns,
  stats: initialStats,
}: {
  initialCampaigns: PushCampaignRecord[]
  stats: Stats
}) {
  const [campaigns, setCampaigns] = useState<PushCampaignRecord[]>(initialCampaigns)
  const [stats, setStats] = useState<Stats>(initialStats)
  const [showCreate, setShowCreate] = useState(false)
  const [confirmSend, setConfirmSend] = useState<string | null>(null)
  const [deleteId, setDeleteId] = useState<string | null>(null)
  const [loading, setLoading] = useState(false)
  const [form, setForm] = useState<CampaignForm>(EMPTY_FORM)

  const refresh = async () => {
    const [nextCampaigns, nextStats] = await Promise.all([listCampaigns(), getPushStats()])
    setCampaigns(JSON.parse(JSON.stringify(nextCampaigns)))
    setStats(nextStats)
  }

  const handleCreate = async () => {
    setLoading(true)
    try {
      const targetType = parsePushTargetType(form.targetType)
      const targetFilter = targetType === 'broadcast'
        ? undefined
        : targetType === 'user'
          ? { userIds: form.userIds }
          : {
            minLevel: form.minLevel,
            maxLevel: form.maxLevel,
            class: form.class,
          }

      const data = form.route ? { route: form.route } : undefined

      await createCampaign({
        title: form.title,
        body: form.body,
        data,
        targetType,
        targetFilter,
      })

      setShowCreate(false)
      setForm(EMPTY_FORM)
      await refresh()
    } finally {
      setLoading(false)
    }
  }

  const handleSend = async () => {
    if (!confirmSend) return

    setLoading(true)
    try {
      await sendCampaign(confirmSend)
      setConfirmSend(null)
      await refresh()
    } finally {
      setLoading(false)
    }
  }

  const handleDelete = async () => {
    if (!deleteId) return

    await deleteCampaign(deleteId)
    setDeleteId(null)
    await refresh()
  }

  const fmtDate = (value: string | Date | null) => {
    if (!value) return '—'

    return new Date(value).toLocaleString('en-GB', {
      day: '2-digit',
      month: 'short',
      year: 'numeric',
      hour: '2-digit',
      minute: '2-digit',
    })
  }

  const describeTarget = (campaign: PushCampaignRecord) => {
    const targetType = parsePushTargetType(campaign.targetType)
    const filter = readPushCampaignTargetFilter(targetType, campaign.targetFilter)

    if (targetType === 'broadcast') return 'broadcast'
    if (targetType === 'user') return `${filter?.userIds?.length ?? 0} игроков`

    const parts = [
      filter?.class ? `class=${filter.class}` : null,
      filter?.minLevel !== undefined ? `min=${filter.minLevel}` : null,
      filter?.maxLevel !== undefined ? `max=${filter.maxLevel}` : null,
    ].filter(Boolean)

    return parts.length > 0 ? parts.join(', ') : 'segment'
  }

  return (
    <div className="space-y-6">
      <div className="flex items-center justify-between">
        <div>
          <h1 className="text-2xl font-bold">Push</h1>
          <p className="text-muted-foreground">Сообщения на телефон.</p>
        </div>
        <Button onClick={() => setShowCreate(true)}>
          <Plus className="mr-1 h-4 w-4" /> Новое сообщение
        </Button>
      </div>

      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <Card><CardContent className="pt-4">
          <div className="flex items-center justify-between">
            <p className="text-sm text-muted-foreground">Телефонов на связи</p>
            <Smartphone className="h-4 w-4 text-blue-400" />
          </div>
          <p className="text-2xl font-bold">{stats.activeTokens}</p>
          <p className="text-xs text-muted-foreground">{stats.iosTokens} iOS из {stats.totalTokens}</p>
        </CardContent></Card>
        <Card><CardContent className="pt-4">
          <div className="flex items-center justify-between">
            <p className="text-sm text-muted-foreground">Рассылок</p>
            <Bell className="h-4 w-4 text-purple-400" />
          </div>
          <p className="text-2xl font-bold">{stats.totalCampaigns}</p>
          <p className="text-xs text-muted-foreground">ушло {stats.sentCampaigns}</p>
        </CardContent></Card>
        <Card><CardContent className="pt-4">
          <div className="flex items-center justify-between">
            <p className="text-sm text-muted-foreground">Отправлено</p>
            <CheckCircle className="h-4 w-4 text-green-400" />
          </div>
          <p className="text-2xl font-bold text-green-400">{stats.totalLogsSent}</p>
        </CardContent></Card>
        <Card><CardContent className="pt-4">
          <div className="flex items-center justify-between">
            <p className="text-sm text-muted-foreground">Не дошло</p>
            <XCircle className="h-4 w-4 text-red-400" />
          </div>
          <p className="text-2xl font-bold text-red-400">{stats.totalLogsFailed}</p>
        </CardContent></Card>
      </div>

      <Card>
        <Table>
          <TableHeader>
            <TableRow>
              <TableHead>Рассылка</TableHead>
              <TableHead>Цель</TableHead>
              <TableHead>Статус</TableHead>
              <TableHead>Отправлено</TableHead>
              <TableHead>Создано</TableHead>
              <TableHead>Отправлено</TableHead>
              <TableHead>Действия</TableHead>
            </TableRow>
          </TableHeader>
          <TableBody>
            {campaigns.map((campaign) => (
              <TableRow key={campaign.id}>
                <TableCell>
                  <div>
                    <span className="font-medium">{campaign.title}</span>
                    <br />
                    <span className="line-clamp-1 text-xs text-muted-foreground">{campaign.body}</span>
                  </div>
                </TableCell>
                <TableCell>
                  <div className="space-y-1">
                    <Badge variant="outline" className="capitalize">{campaign.targetType}</Badge>
                    <div className="text-xs text-muted-foreground">{describeTarget(campaign)}</div>
                  </div>
                </TableCell>
                <TableCell>
                  <Badge className={statusColors[campaign.status] ?? ''}>{campaign.status}</Badge>
                </TableCell>
                <TableCell>
                  {campaign.sentCount > 0 ? (
                    <span>
                      {campaign.sentCount}{' '}
                      <span className="text-xs text-muted-foreground">({campaign.failCount} failed)</span>
                    </span>
                  ) : '—'}
                </TableCell>
                <TableCell className="text-xs">{fmtDate(campaign.createdAt)}</TableCell>
                <TableCell className="text-xs">{fmtDate(campaign.sentAt)}</TableCell>
                <TableCell>
                  <div className="flex gap-1">
                    {campaign.status === 'draft' && (
                      <Button size="sm" variant="ghost" onClick={() => setConfirmSend(campaign.id)} aria-label="Отправить">
                        <Send className="h-4 w-4 text-green-400" />
                      </Button>
                    )}
                    <Button size="sm" variant="ghost" onClick={() => setDeleteId(campaign.id)} aria-label="Удалить">
                      <Trash2 className="h-4 w-4 text-red-400" />
                    </Button>
                  </div>
                </TableCell>
              </TableRow>
            ))}
            {campaigns.length === 0 && (
              <TableRow>
                <TableCell colSpan={7} className="py-8 text-center text-muted-foreground">
                  Рассылок ещё не было.
                </TableCell>
              </TableRow>
            )}
          </TableBody>
        </Table>
      </Card>

      <Dialog open={showCreate} onOpenChange={setShowCreate}>
        <DialogContent className="max-w-lg">
          <DialogHeader>
            <DialogTitle>Новая рассылка</DialogTitle>
          </DialogHeader>
          <div className="space-y-4">
            <div>
              <Label>Название</Label>
              <Input value={form.title} onChange={(event) => setForm({ ...form, title: event.target.value })} placeholder="Daily rewards await!" />
            </div>
            <div>
              <Label>Текст</Label>
              <Textarea value={form.body} onChange={(event) => setForm({ ...form, body: event.target.value })} rows={3} placeholder="Your daily login bonus is ready. Claim it before midnight!" />
            </div>
            <div>
              <Label>Цель</Label>
              <Select value={form.targetType} onValueChange={(value: CampaignForm['targetType']) => setForm({ ...form, targetType: value })}>
                <SelectTrigger><SelectValue /></SelectTrigger>
                <SelectContent>
                  <SelectItem value="broadcast">Всем</SelectItem>
                  <SelectItem value="segment">По уровню и классу</SelectItem>
                  <SelectItem value="user">Выбранным игрокам</SelectItem>
                </SelectContent>
              </Select>
            </div>
            {form.targetType === 'segment' && (
              <div className="grid grid-cols-3 gap-3">
                <div>
                  <Label>С уровня</Label>
                  <Input type="number" value={form.minLevel} onChange={(event) => setForm({ ...form, minLevel: event.target.value })} />
                </div>
                <div>
                  <Label>До уровня</Label>
                  <Input type="number" value={form.maxLevel} onChange={(event) => setForm({ ...form, maxLevel: event.target.value })} />
                </div>
                <div>
                  <Label>Класс</Label>
                  <Select value={form.class || 'any'} onValueChange={(value) => setForm({ ...form, class: value === 'any' ? '' : value })}>
                    <SelectTrigger><SelectValue /></SelectTrigger>
                    <SelectContent>
                      <SelectItem value="any">Любой</SelectItem>
                      <SelectItem value="warrior">Воин</SelectItem>
                      <SelectItem value="rogue">Разбойник</SelectItem>
                      <SelectItem value="mage">Маг</SelectItem>
                      <SelectItem value="tank">Танк</SelectItem>
                    </SelectContent>
                  </Select>
                </div>
              </div>
            )}
            {form.targetType === 'user' && (
              <div>
                <Label>ID игроков через запятую</Label>
                <Input value={form.userIds} onChange={(event) => setForm({ ...form, userIds: event.target.value })} placeholder="uuid1, uuid2" />
              </div>
            )}
            <div>
              <Label>Какой экран открыть</Label>
              <Input value={form.route} onChange={(event) => setForm({ ...form, route: event.target.value })} placeholder="inbox, shop, guild-hall" />
            </div>
          </div>
          <DialogFooter>
            <Button variant="outline" onClick={() => setShowCreate(false)}>Отмена</Button>
            <Button onClick={handleCreate} disabled={loading || !form.title || !form.body}>
              Сохранить черновик
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(confirmSend)} onOpenChange={() => setConfirmSend(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Отправить рассылку?</DialogTitle>
          </DialogHeader>
          <p className="text-muted-foreground">
            Сообщение уйдёт на все подходящие телефоны. Отозвать нельзя.
          </p>
          <DialogFooter>
            <Button variant="outline" onClick={() => setConfirmSend(null)}>Отмена</Button>
            <Button onClick={handleSend} disabled={loading}>
              <Send className="mr-1 h-4 w-4" /> Отправить
            </Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>

      <Dialog open={Boolean(deleteId)} onOpenChange={() => setDeleteId(null)}>
        <DialogContent>
          <DialogHeader>
            <DialogTitle>Удалить рассылку?</DialogTitle>
          </DialogHeader>
          <p className="text-muted-foreground">Запись о рассылке исчезнет.</p>
          <DialogFooter>
            <Button variant="outline" onClick={() => setDeleteId(null)}>Отмена</Button>
            <Button variant="destructive" onClick={handleDelete}>Удалить</Button>
          </DialogFooter>
        </DialogContent>
      </Dialog>
    </div>
  )
}
