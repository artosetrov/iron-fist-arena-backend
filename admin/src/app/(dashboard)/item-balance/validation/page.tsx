import { getAdminUser } from '@/lib/auth'
import { redirect } from 'next/navigation'
import { ValidationClient } from './validation-client'

export default async function ValidationPage() {
  const admin = await getAdminUser()
  if (!admin) redirect('/login')

  return (
    <div className="space-y-6">
      <div>
        <h1 className="text-2xl font-bold tracking-tight">Проверка вещей</h1>
        <p className="text-muted-foreground">
          Слишком сильные, слабые и сломанные вещи.
        </p>
      </div>
      <ValidationClient />
    </div>
  )
}
