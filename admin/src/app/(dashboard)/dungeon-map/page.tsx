import { Metadata } from 'next'
import DungeonMapEditorClient from './dungeon-map-client'
import { requireAdmin } from '@/lib/auth'

export const metadata: Metadata = {
  title: 'Карта подземелий',
}

export default async function DungeonMapPage() {
  await requireAdmin()
  return <DungeonMapEditorClient />
}
