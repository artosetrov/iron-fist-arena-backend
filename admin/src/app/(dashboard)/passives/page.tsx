import { prisma } from '@/lib/prisma'
import { PassivesClient } from './passives-client'
import { requireAdmin } from '@/lib/auth'

async function getPassiveData() {
  const [nodes, connections] = await Promise.all([
    prisma.passiveNode.findMany({
      orderBy: [{ tier: 'asc' }, { name: 'asc' }],
    }),
    prisma.passiveConnection.findMany({
      include: {
        fromNode: { select: { id: true, name: true, nodeKey: true } },
        toNode: { select: { id: true, name: true, nodeKey: true } },
      },
    }),
  ])
  return { nodes, connections }
}

export default async function PassivesPage() {
  await requireAdmin()
  const { nodes, connections } = await getPassiveData()
  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Таланты</h1>
        <p className="text-muted-foreground">
          Узлы дерева и связи между ними. Узлов: {nodes.length}, связей: {connections.length}.
        </p>
      </div>
      <PassivesClient
        nodes={JSON.parse(JSON.stringify(nodes))}
        connections={JSON.parse(JSON.stringify(connections))}
      />
    </div>
  )
}
