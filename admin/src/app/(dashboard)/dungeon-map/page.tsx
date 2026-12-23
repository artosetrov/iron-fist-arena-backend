import { Metadata } from 'next'
import DungeonMapEditorClient from './dungeon-map-client'

export const metadata: Metadata = {
  title: 'Карта подземелий',
}

export default function DungeonMapPage() {
  return <DungeonMapEditorClient />
}
