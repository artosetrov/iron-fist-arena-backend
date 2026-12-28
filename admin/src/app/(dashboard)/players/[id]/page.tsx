import { redirect } from 'next/navigation'
import { requireAdmin } from '@/lib/auth'

/** Old links open the same player on the list page. */
export default async function PlayerPage({ params }: { params: Promise<{ id: string }> }) {
  await requireAdmin()
  const { id } = await params
  redirect(`/players?id=${encodeURIComponent(id)}`)
}
