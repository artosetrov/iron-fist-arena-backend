import { getAllConfigs } from '@/actions/config'
import { getAdminUser } from '@/lib/auth'
import { redirect } from 'next/navigation'
import { ConfigClient } from './config-client'

export default async function ConfigPage() {
  const admin = await getAdminUser()
  if (!admin) redirect('/login')

  const configs = await getAllConfigs()

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Все ключи</h1>
        <p className="text-muted-foreground">
          Сырые настройки из базы. Для обычных правок удобнее страница «Числа игры»: там есть проверка, сравнение и возврат. Ключей: {configs.length}.
        </p>
      </div>
      <ConfigClient configs={JSON.parse(JSON.stringify(configs))} />
    </div>
  )
}
