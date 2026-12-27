// The Brood sets as the app shows them: the item card, the set's page, the book.
// Everything here is read off brood-sets.ts and world-beasts.ts; no numbers of its own.

import {
  BROOD_ITEMS, BROOD_SETS, TIER_GUARD, TIER_STRIKE, setPowerFor, type BroodClass, type BroodSet,
} from './brood-sets'
import { WORLD_BEASTS, beastUnlockLevel } from './world-beasts'

const pct = (v: number) => Math.round(v * 100)
const sentence = (s: string) => s.charAt(0).toUpperCase() + s.slice(1)

function piecesOf(set: BroodSet, cls: string) {
  // The Hide has a weapon per class: the hero sees his own.
  return BROOD_ITEMS.filter((i) => i.set === set.key && (i.slot !== 'weapon' || i.cls === cls))
}

/** The sets this class can wear, by rank; `owned` = catalog ids in his bag, on him or in the chest. */
export function setBook(cls: string, level: number, owned: ReadonlySet<string>, worn: readonly string[]) {
  const wornSet = new Set(worn)
  return BROOD_SETS.filter((s) => s.cls === null || s.cls === (cls as BroodClass)).map((s) => {
    const pieces = piecesOf(s, cls)
    const mine = pieces.filter((p) => wornSet.has(p.catalogId))
    const power = setPowerFor(mine.map((p) => p.catalogId))
    return {
      key: s.key,
      name: s.name,
      tier: s.tier,
      class_restriction: s.cls,
      level: s.level,
      unlocked: level >= s.level,
      strike: pct(TIER_STRIKE[s.tier]),
      guard: pct(TIER_GUARD[s.tier]),
      five: sentence(s.five),
      kindred: s.kindred,
      full: power?.effect === s.key,
      pieces: pieces.map((p) => ({
        catalog_id: p.catalogId, slot: p.slot, name: p.name, image_key: p.imageKey,
        owned: owned.has(p.catalogId) || wornSet.has(p.catalogId),
      })),
      beasts: WORLD_BEASTS.filter((b) => b.tier === s.tier).map((b) => ({
        id: b.id, name: b.name, spot: b.spot, holds: b.holds, drop_chance: b.dropChance,
        level: beastUnlockLevel(b), unlocked: level >= beastUnlockLevel(b),
      })),
    }
  })
}
