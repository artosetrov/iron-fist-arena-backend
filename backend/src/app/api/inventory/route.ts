import { NextRequest, NextResponse } from 'next/server'
import { getAuthUser } from '@/lib/auth'
import { prisma } from '@/lib/prisma'
import { BAG_FLAG } from '@/lib/game/bag'
import { isFeatureOpen } from '@/lib/game/feature-flags'
import { buildInventoryResponse } from '@/lib/game/inventory-response'

export async function GET(req: NextRequest) {
  const user = await getAuthUser(req)
  if (!user) return NextResponse.json({ error: 'Unauthorized' }, { status: 401 })

  try {
    const characterId = req.nextUrl.searchParams.get('character_id')

    if (!characterId) {
      return NextResponse.json(
        { error: 'character_id is required' },
        { status: 400 }
      )
    }

    const character = await prisma.character.findUnique({
      where: { id: characterId },
      select: { userId: true },
    })

    if (!character) {
      return NextResponse.json({ error: 'Character not found' }, { status: 404 })
    }

    if (character.userId !== user.id) {
      return NextResponse.json({ error: 'Forbidden' }, { status: 403 })
    }

    // The bag as a grid. The flag opened for this user and an app that says it
    // draws one (`grid=1`): the hero comes onto the grid. The flag shut: he is
    // taken off it. The flag open but an app that did not ask (an older build
    // on a second phone): he stays where he is and gets the list it always got.
    // A flag that could not be read moves nobody: the bag is answered as it stands.
    const open = await isFeatureOpen(BAG_FLAG, user.id).catch((error) => {
      console.error('bag flag read:', error)
      return null
    })
    const asked = req.nextUrl.searchParams.get('grid') === '1'
    const wantGrid = open === null ? undefined : !open ? false : asked ? true : undefined

    return NextResponse.json(await buildInventoryResponse(characterId, wantGrid))
  } catch (error) {
    console.error('get inventory error:', error)
    return NextResponse.json(
      { error: 'Failed to fetch inventory' },
      { status: 500 }
    )
  }
}
