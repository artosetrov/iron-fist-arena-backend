import { redirect } from 'next/navigation'

/** Old links open the same player on the list page. */
export default async function PlayerPage({ params }: { params: Promise<{ id: string }> }) {
  const { id } = await params
  redirect(`/players?id=${encodeURIComponent(id)}`)
}
