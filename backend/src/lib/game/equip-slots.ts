// =============================================================================
// equip-slots.ts — which slot a piece of gear goes to
//
// Twelve kinds of gear, eleven slots: a necklace hangs where an amulet does, an
// accessory and a second weapon go to the off-hand a relic takes, a ring has
// two fingers. Equipping (api/inventory/equip) and loot (loot.ts) read the same
// table: until 2026-12-29 loot weighed a drop against worn gear of its own
// kind, so a hero in a necklace had "no amulet" and every drop could be one.
// =============================================================================

import type { EquippedSlot, ItemType } from '@prisma/client'

/** The slots a kind of gear can take, the first choice first. */
export const ITEM_TYPE_TO_SLOTS: Partial<Record<ItemType, EquippedSlot[]>> = {
  weapon:    ['weapon', 'relic'],     // main hand primary, off-hand secondary (dual wield)
  helmet:    ['helmet'],
  chest:     ['chest'],
  gloves:    ['gloves'],
  legs:      ['legs'],
  boots:     ['boots'],
  accessory: ['relic'],               // goes to off-hand (relic) slot
  amulet:    ['amulet'],
  necklace:  ['amulet'],              // shares amulet slot
  belt:      ['belt'],
  relic:     ['relic'],               // off-hand slot
  ring:      ['ring', 'ring2'],       // dual ring slots
}

/**
 * The worn pieces a found one is weighed against. A weapon against the main
 * hand alone: an empty off-hand (every two-handed hero has one) must not make
 * any dagger welcome.
 */
export function rivalSlots(itemType: string): readonly string[] {
  if (itemType === 'weapon') return ['weapon']
  return ITEM_TYPE_TO_SLOTS[itemType as ItemType] ?? [itemType]
}
