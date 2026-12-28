// =============================================================================
// deed-duel.ts — a deed that is a fight: the Crossroads
// =============================================================================
//
// Art, 2026-12-26, on the Crossroads' own page with its own lanes: "there has
// to be a dice fight here, as in the arena; everywhere in the game the fights
// are only that fight". At the Crossroads another player's hero waits. In the
// game he is fought on the arena's dice board:
//
//   /world/deeds/start   opens the go as for any place (the stamina, whether
//                        the place still pays today), picks who waits and
//                        names him;
//   /pvp/match/start     with `deed_session_id` opens the duel against him,
//                        match type `deed`: both heroes as they are, with
//                        their runes and gear. One go, one fight;
//   /pvp/match/complete  settles the go with what the server saw. A win pays
//                        the place's gold and XP, once a day (ECONOMY_RULES R20).
//
// The rules, all of them here and in the `deed` branches of those routes:
//   - the price is the go's stamina and nothing else: no HP gate, no HP lost,
//     no wear, no free arena fight spent;
//   - nothing of the arena moves: no rating, record or streak, no revenge
//     entry, no quest or pass progress, no loot;
//   - no witnesses: the one who waited is never told. No mail, nothing in his
//     history or head-to-head, no paid defense used up;
//   - walking out loses the go and nothing more;
//   - while the `world_deeds` flag is shut the fight is fought for nothing.
//
// Your Outline (Art, 2026-12-28; `WorldDeed.walker`) is the other fight: the
// shade by the Shadow Realm that "will strike where you strike". Nobody else's
// hero but the caller's own copy: his numbers, gear, runes and dice. He has no
// row, so his id is OUTLINE_ID, the match keeps him in `opponentSnapshot` and
// its player2, winner and loser are null where a hero's id would stand.
//
// The dragon and the bosses for one or two heroes will get boards of their
// own (Art: "the next release"); every other fight is this one.

import type { Prisma, PrismaClient } from '@prisma/client'
import { excludeOwnCharacters } from './pvp-opponent'
import { DEED_GAME_TYPE, DEED_NOTCHES, parseDeedGo, worldDeed, type DeedGo, type WorldDeed } from './world-deeds'

/** `pvp_matches.match_type` of a deed's duel, and its kind in the app. */
export const DEED_MATCH_TYPE = 'deed'

/** Your Outline as an opponent. `npc_`: the app opens no profile of such a one. */
export const OUTLINE_ID = 'npc_outline'
export const OUTLINE_NAME = 'Your Outline'

/** The hero's own copy: himself in everything but the id, the name and the owner. */
export function outlineOf<T extends { id: string; userId: string; characterName: string }>(hero: T): T {
  return { ...hero, id: OUTLINE_ID, userId: OUTLINE_ID, characterName: OUTLINE_NAME }
}

/** Whether a stored match was fought against the hero's outline. */
export const isOutlineMatch = (snapshot: unknown): boolean =>
  typeof snapshot === 'object' && snapshot !== null && (snapshot as { kind?: unknown }).kind === 'outline'

/** How far from the hero's level the one who waits may stand: near first, then wider. */
export const DEED_RIVAL_BANDS: readonly number[] = [3, 8]

export const RIVAL_SELECT = {
  id: true, characterName: true, class: true, origin: true, level: true, avatar: true, maxHp: true, pvpRating: true,
} as const

export interface DeedRival {
  id: string
  characterName: string
  class: string
  origin: string
  level: number
  avatar: string | null
  maxHp: number
  pvpRating: number
}

type Reader = PrismaClient | Prisma.TransactionClient

function oneOf<T>(list: readonly T[], random: () => number): T {
  return list[Math.min(list.length - 1, Math.floor(random() * list.length))]
}

/**
 * The ones a notch puts at the Crossroads, out of those who may stand there:
 * from the weakest of them on the first to the best on the tenth. Weak and
 * strong are read as the game reads them everywhere: the level, then the rank
 * on the board, then the health.
 */
export function rivalsOfNotch<T extends { level: number; pvpRating: number; maxHp: number }>(near: readonly T[], notch: number): T[] {
  const line = [...near].sort((a, b) => a.level - b.level || a.pvpRating - b.pvpRating || a.maxHp - b.maxHp)
  const at = Math.round((line.length - 1) * (notch - 1) / (DEED_NOTCHES - 1))
  const reach = Math.floor(line.length / (DEED_NOTCHES * 2))
  return line.slice(Math.max(0, at - reach), at + reach + 1)
}

/**
 * Who waits for this hero: somebody else's hero near his level, never one of
 * the account's own. In a thin world, whoever stands nearest. Nobody at all
 * only when there is nobody else in the game.
 */
export async function pickDeedRival(
  db: Reader,
  hero: { id: string; userId: string; level: number },
  random: () => number = Math.random,
  notch?: number,
): Promise<DeedRival | null> {
  const pick = (list: readonly DeedRival[]) => oneOf(notch === undefined ? list : rivalsOfNotch(list, notch), random)
  const others = excludeOwnCharacters(hero.id, hero.userId)
  for (const band of DEED_RIVAL_BANDS) {
    const near = await db.character.findMany({
      where: { ...others, level: { gte: Math.max(1, hero.level - band), lte: hero.level + band } },
      select: RIVAL_SELECT,
      take: 60,
    })
    if (near.length > 0) return pick(near)
  }
  const anyone = await db.character.findMany({ where: others, select: RIVAL_SELECT, take: 200 })
  if (anyone.length === 0) return null
  const nearest = [...anyone]
    .sort((a, b) => Math.abs(a.level - hero.level) - Math.abs(b.level - hero.level))
    .slice(0, 5)
  return pick(nearest)
}

/** The one who waits, as the app is told of him before the fight opens. */
export function rivalView(rival: DeedRival) {
  return {
    id: rival.id,
    character_name: rival.characterName,
    class: rival.class,
    origin: rival.origin,
    level: rival.level,
    avatar: rival.avatar,
    max_hp: rival.maxHp,
  }
}

export type DuelGoCheck =
  | { ok: true; go: DeedGo; deed: WorldDeed }
  | { ok: false; status: number; error: string }

/**
 * A go the caller may spend on a duel against `opponentId`: his own, open, at
 * a place that is a fight, against the hero the server picked, and not fought
 * yet.
 */
export function checkDuelGo(
  row: { characterId: string; gameType: string; status: string; expiresAt: Date | null; secretData: unknown } | null,
  characterId: string,
  opponentId: string,
  now: Date,
): DuelGoCheck {
  const go = row && row.gameType === DEED_GAME_TYPE ? parseDeedGo(row.secretData) : null
  const deed = go ? worldDeed(go.deed) : undefined
  if (!row || row.characterId !== characterId || !go || !deed || deed.duel !== true) {
    return { ok: false, status: 409, error: 'Nobody waits for this hero' } // never a 404: see pvp-match-kind.ts
  }
  if (row.status !== 'pending' || (row.expiresAt !== null && row.expiresAt < now)) {
    return { ok: false, status: 409, error: 'He did not wait. Come to the place again.' }
  }
  if (go.match) return { ok: false, status: 409, error: 'This fight has been fought' }
  if (!go.rival || go.rival !== opponentId) {
    return { ok: false, status: 400, error: 'Another hero waits there' }
  }
  return { ok: true, go, deed }
}

/** The go a duel was opened on (`DeedGo.match`), if there is one. */
export function findDuelGo(tx: Reader, characterId: string, matchId: string) {
  return tx.minigameSession.findFirst({
    where: { characterId, gameType: DEED_GAME_TYPE, secretData: { path: ['match'], equals: matchId } },
  })
}
