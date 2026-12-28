import { prisma } from '@/lib/prisma'
import { Badge } from '@/components/ui/badge'
import { Card, CardContent, CardHeader, CardTitle } from '@/components/ui/card'
import { Users, Swords, MessageSquare, ShieldAlert } from 'lucide-react'
import Link from 'next/link'
import { requireAdmin } from '@/lib/auth'

async function getSocialStats() {
  const now = new Date()
  const startOfDay = new Date(now.getFullYear(), now.getMonth(), now.getDate())

  const [
    totalFriendships,
    activeFriendships,
    blockedCount,
    totalMessages,
    messagesToday,
    totalChallenges,
    pendingChallenges,
    completedChallenges,
  ] = await Promise.all([
    prisma.friendship.count(),
    prisma.friendship.count({ where: { status: 'accepted' } }),
    prisma.friendship.count({ where: { status: 'blocked' } }),
    prisma.directMessage.count(),
    prisma.directMessage.count({ where: { createdAt: { gte: startOfDay } } }),
    prisma.challenge.count(),
    prisma.challenge.count({ where: { status: 'pending' } }),
    prisma.challenge.count({ where: { status: 'completed' } }),
  ])

  return {
    totalFriendships,
    activeFriendships,
    blockedCount,
    totalMessages,
    messagesToday,
    totalChallenges,
    pendingChallenges,
    completedChallenges,
  }
}

async function getRecentMessages() {
  return prisma.directMessage.findMany({
    orderBy: { createdAt: 'desc' },
    take: 50,
    select: {
      id: true,
      content: true,
      isQuick: true,
      quickId: true,
      isRead: true,
      createdAt: true,
      sender: { select: { id: true, characterName: true, user: { select: { id: true } } } },
      receiver: { select: { id: true, characterName: true, user: { select: { id: true } } } },
    },
  })
}

async function getRecentChallenges() {
  return prisma.challenge.findMany({
    orderBy: { createdAt: 'desc' },
    take: 50,
    select: {
      id: true,
      status: true,
      message: true,
      goldWager: true,
      createdAt: true,
      expiresAt: true,
      respondedAt: true,
      completedAt: true,
      matchId: true,
      challenger: { select: { id: true, characterName: true, user: { select: { id: true } } } },
      defender: { select: { id: true, characterName: true, user: { select: { id: true } } } },
    },
  })
}

async function getRecentFriendships() {
  return prisma.friendship.findMany({
    orderBy: { createdAt: 'desc' },
    take: 50,
    select: {
      id: true,
      status: true,
      createdAt: true,
      user: { select: { id: true, characterName: true, user: { select: { id: true } } } },
      friend: { select: { id: true, characterName: true, user: { select: { id: true } } } },
    },
  })
}

function formatDate(date: Date | string) {
  return new Date(date).toLocaleString('en-GB', {
    day: '2-digit', month: 'short',
    hour: '2-digit', minute: '2-digit',
  })
}

function statusBadge(status: string) {
  switch (status) {
    case 'pending': return <Badge variant="warning">Ждёт</Badge>
    case 'accepted': return <Badge variant="success">Принято</Badge>
    case 'declined': return <Badge variant="destructive">Отказ</Badge>
    case 'completed': return <Badge variant="success">Получили</Badge>
    case 'expired': return <Badge variant="secondary">Закончилось</Badge>
    case 'blocked': return <Badge variant="destructive">Заблокирован</Badge>
    default: return <Badge variant="secondary">{status}</Badge>
  }
}

function PlayerLink({ name, userId }: { name: string; userId?: string }) {
  if (userId) {
    return (
      <Link href={`/players/${userId}`} className="font-medium text-primary hover:underline">
        {name}
      </Link>
    )
  }
  return <span className="font-medium">{name}</span>
}

export default async function SocialPage() {
  await requireAdmin()
  const [stats, messages, challenges, friendships] = await Promise.all([
    getSocialStats(),
    getRecentMessages(),
    getRecentChallenges(),
    getRecentFriendships(),
  ])

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Друзья и вызовы</h1>
        <p className="text-muted-foreground">Кто с кем дружит, переписывается и дерётся.</p>
      </div>

      {/* Stats Cards */}
      <div className="grid gap-4 sm:grid-cols-2 lg:grid-cols-4">
        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">Дружб</CardTitle>
            <Users className="h-4 w-4 text-blue-400" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{stats.activeFriendships}</div>
            <p className="text-xs text-muted-foreground">
              всего {stats.totalFriendships}, заблокировано {stats.blockedCount}
            </p>
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">Сообщений</CardTitle>
            <MessageSquare className="h-4 w-4 text-green-400" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{stats.totalMessages.toLocaleString('ru-RU')}</div>
            <p className="text-xs text-muted-foreground">
              сегодня {stats.messagesToday}
            </p>
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">Вызовов</CardTitle>
            <Swords className="h-4 w-4 text-amber-400" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{stats.totalChallenges}</div>
            <p className="text-xs text-muted-foreground">
              ждут {stats.pendingChallenges}, прошли {stats.completedChallenges}
            </p>
          </CardContent>
        </Card>

        <Card>
          <CardHeader className="flex flex-row items-center justify-between pb-2">
            <CardTitle className="text-sm font-medium text-muted-foreground">Заблокирован</CardTitle>
            <ShieldAlert className="h-4 w-4 text-red-400" />
          </CardHeader>
          <CardContent>
            <div className="text-2xl font-bold">{stats.blockedCount}</div>
            <p className="text-xs text-muted-foreground">заблокировали друг друга</p>
          </CardContent>
        </Card>
      </div>

      {/* Messages Table */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <MessageSquare className="h-5 w-5" />
            Последние 50 сообщений
          </CardTitle>
        </CardHeader>
        <CardContent className="p-0">
          <div className="rounded-b-lg overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-muted/50">
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">От</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Кому</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Текст</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Тип</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Прочитано</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Когда</th>
                </tr>
              </thead>
              <tbody>
                {messages.length === 0 ? (
                  <tr>
                    <td colSpan={6} className="px-4 py-8 text-center text-muted-foreground">Сообщений пока нет.</td>
                  </tr>
                ) : (
                  messages.map((msg) => (
                    <tr key={msg.id} className="border-b border-border hover:bg-muted/30 transition-colors">
                      <td className="px-4 py-3">
                        <PlayerLink name={msg.sender.characterName} userId={msg.sender.user?.id} />
                      </td>
                      <td className="px-4 py-3">
                        <PlayerLink name={msg.receiver.characterName} userId={msg.receiver.user?.id} />
                      </td>
                      <td className="px-4 py-3 max-w-[300px] truncate text-muted-foreground">
                        {msg.content}
                      </td>
                      <td className="px-4 py-3">
                        {msg.isQuick ? (
                          <Badge variant="secondary">{msg.quickId ?? 'quick'}</Badge>
                        ) : (
                          <Badge variant="outline">текст</Badge>
                        )}
                      </td>
                      <td className="px-4 py-3">
                        {msg.isRead ? (
                          <span className="text-green-400 text-xs">✓</span>
                        ) : (
                          <span className="text-amber-400 text-xs">не прочитано</span>
                        )}
                      </td>
                      <td className="px-4 py-3 text-xs text-muted-foreground whitespace-nowrap">
                        {formatDate(msg.createdAt)}
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>

      {/* Challenges Table */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <Swords className="h-5 w-5" />
            Последние 50 вызовов
          </CardTitle>
        </CardHeader>
        <CardContent className="p-0">
          <div className="rounded-b-lg overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-muted/50">
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Кто вызвал</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Кого</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Статус</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Сообщение</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Ставка</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Создано</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">До</th>
                </tr>
              </thead>
              <tbody>
                {challenges.length === 0 ? (
                  <tr>
                    <td colSpan={7} className="px-4 py-8 text-center text-muted-foreground">Вызовов пока не было.</td>
                  </tr>
                ) : (
                  challenges.map((ch) => (
                    <tr key={ch.id} className="border-b border-border hover:bg-muted/30 transition-colors">
                      <td className="px-4 py-3">
                        <PlayerLink name={ch.challenger.characterName} userId={ch.challenger.user?.id} />
                      </td>
                      <td className="px-4 py-3">
                        <PlayerLink name={ch.defender.characterName} userId={ch.defender.user?.id} />
                      </td>
                      <td className="px-4 py-3">
                        {statusBadge(ch.status)}
                      </td>
                      <td className="px-4 py-3 max-w-[200px] truncate text-xs text-muted-foreground">
                        {ch.message ?? '—'}
                      </td>
                      <td className="px-4 py-3 text-xs text-muted-foreground">
                        {ch.goldWager > 0 ? `${ch.goldWager}g` : '—'}
                      </td>
                      <td className="px-4 py-3 text-xs text-muted-foreground whitespace-nowrap">
                        {formatDate(ch.createdAt)}
                      </td>
                      <td className="px-4 py-3 text-xs text-muted-foreground whitespace-nowrap">
                        {ch.status === 'pending' ? formatDate(ch.expiresAt) : '—'}
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>

      {/* Friendships Table */}
      <Card>
        <CardHeader>
          <CardTitle className="flex items-center gap-2">
            <Users className="h-5 w-5" />
            Последние 50 дружб
          </CardTitle>
        </CardHeader>
        <CardContent className="p-0">
          <div className="rounded-b-lg overflow-hidden">
            <table className="w-full text-sm">
              <thead>
                <tr className="border-b border-border bg-muted/50">
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Первый</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Второй</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Статус</th>
                  <th className="px-4 py-3 text-left font-medium text-muted-foreground">Когда</th>
                </tr>
              </thead>
              <tbody>
                {friendships.length === 0 ? (
                  <tr>
                    <td colSpan={4} className="px-4 py-8 text-center text-muted-foreground">Друзей пока ни у кого нет.</td>
                  </tr>
                ) : (
                  friendships.map((f) => (
                    <tr key={f.id} className="border-b border-border hover:bg-muted/30 transition-colors">
                      <td className="px-4 py-3">
                        <PlayerLink name={f.user.characterName} userId={f.user.user?.id} />
                      </td>
                      <td className="px-4 py-3">
                        <PlayerLink name={f.friend.characterName} userId={f.friend.user?.id} />
                      </td>
                      <td className="px-4 py-3">
                        {statusBadge(f.status)}
                      </td>
                      <td className="px-4 py-3 text-xs text-muted-foreground whitespace-nowrap">
                        {formatDate(f.createdAt)}
                      </td>
                    </tr>
                  ))
                )}
              </tbody>
            </table>
          </div>
        </CardContent>
      </Card>
    </div>
  )
}
