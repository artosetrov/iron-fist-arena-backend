// =============================================================================
// worn-look.ts — what a fighter is seen fighting with (Art, 2026-12-29): the weapon
// he strikes with and the piece that covers each zone. Pictures only: what the gear
// does in a fight is loadFightGear's and loadCombatCharacter's.
// =============================================================================
import type { PrismaClient } from '@prisma/client'

export interface WornRow {
  equippedSlot: string | null
  upgradeLevel: number
  item: { itemType: string; itemName: string; rarity: string; itemLevel: number; imageKey: string | null; imageUrl: string | null }
}

export interface WornPiece { name: string; rarity: string; image_key: string | null; image_url: string | null }

/** A null piece = nothing worn there. */
export interface WornLook { weapon: WornPiece | null; head: WornPiece | null; chest: WornPiece | null; legs: WornPiece | null }

const RARITIES = ['common', 'uncommon', 'rare', 'epic', 'legendary']

/** Rarity first, then the item's level, then its upgrades. */
function better(a: WornRow, b: WornRow): number {
  return RARITIES.indexOf(b.item.rarity) - RARITIES.indexOf(a.item.rarity)
    || b.item.itemLevel - a.item.itemLevel
    || b.upgradeLevel - a.upgradeLevel
}

function piece(row: WornRow | undefined): WornPiece | null {
  if (!row) return null
  return { name: row.item.itemName, rarity: row.item.rarity, image_key: row.item.imageKey, image_url: row.item.imageUrl }
}

/** With two weapons in hand the better one is shown; legs are the leg armour, else the boots. */
export function wornLook(rows: WornRow[]): WornLook {
  const of = (type: string) => rows.filter((r) => r.item.itemType === type).sort(better)[0]
  return { weapon: piece(of('weapon')), head: piece(of('helmet')), chest: piece(of('chest')), legs: piece(of('legs') ?? of('boots')) }
}

/** Broken pieces do nothing in a fight, so they are not shown either. Null when it could not be read. */
export async function loadWornLook(db: PrismaClient, characterId: string): Promise<WornLook | null> {
  try {
    return wornLook(await db.equipmentInventory.findMany({
      where: { characterId, isEquipped: true, durability: { gt: 0 }, item: { itemType: { in: ['weapon', 'helmet', 'chest', 'legs', 'boots'] } } },
      select: {
        equippedSlot: true, upgradeLevel: true,
        item: { select: { itemType: true, itemName: true, rarity: true, itemLevel: true, imageKey: true, imageUrl: true } },
      },
    }))
  } catch (error) {
    // A picture is never worth a fight.
    console.error('worn look:', error)
    return null
  }
}
