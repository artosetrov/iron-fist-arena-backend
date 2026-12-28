import Link from 'next/link'
import { getTablesSummary } from '@/actions/schema'
import { Card, CardHeader, CardTitle, CardContent } from '@/components/ui/card'
import { Badge } from '@/components/ui/badge'
import { Database, ArrowRight } from 'lucide-react'
import { requireAdmin } from '@/lib/auth'

export default async function TablesPage() {
  await requireAdmin()
  const tables = await getTablesSummary()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Таблицы базы</h1>
        <p className="text-muted-foreground">
          Прямой доступ к данным. Правка здесь сразу попадает в игру без проверок. Таблиц: {tables.length}.
        </p>
      </div>

      <div className="grid gap-4 md:grid-cols-2 lg:grid-cols-3">
        {tables.map((table) => (
          <Link
            key={table.table_name}
            href={`/tables/${table.table_name}`}
          >
            <Card className="group cursor-pointer transition-colors hover:border-primary/50">
              <CardHeader className="pb-3">
                <div className="flex items-center justify-between">
                  <div className="flex items-center gap-2">
                    <Database className="h-4 w-4 text-primary" />
                    <CardTitle className="text-sm font-medium">
                      {table.table_name}
                    </CardTitle>
                  </div>
                  <ArrowRight className="h-4 w-4 text-muted-foreground opacity-0 transition-opacity group-hover:opacity-100" />
                </div>
              </CardHeader>
              <CardContent>
                <div className="flex items-center gap-3">
                  <Badge variant="secondary">
                    {table.row_count.toLocaleString('ru-RU')} строк
                  </Badge>
                  <Badge variant="outline">
                    {table.column_count} столбцов
                  </Badge>
                </div>
              </CardContent>
            </Card>
          </Link>
        ))}
      </div>
    </div>
  )
}
