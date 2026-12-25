// =============================================================================
// dungeon-finds.ts — small things lost in the living dungeons (Art, 2026-12-25)
//
// One lies at each of the ten places, seen only by the light of the torch.
//
//   coins, purse   a little gold, again on every lap
//   gem            crystals, once per account (another hero finds a purse's gold)
//   note, journal  two pages by the people who died here, once per hero
//
// The server says what still lies where and gives it; the app only draws it.
// Where exactly a thing lies is `finds` in the world's own numbers
// (Resources/LivingWorlds/worlds/<id>.json).
// =============================================================================

import { GOLD_REWARDS, levelScaledReward } from './balance'

export type FindKind = 'coins' | 'purse' | 'gem' | 'note' | 'journal'
export interface FindPage { title: string; text: string }
export interface FindState { findsLap: number; findsEver: number }
export const FIND_SELECT = { findsLap: true, findsEver: true } as const
export const FIND_PLACES = 10

/** The order of the things, from place 1; every dungeon starts it somewhere else. */
const ORDER: FindKind[] = ['coins', 'note', 'coins', 'purse', 'coins', 'gem', 'coins', 'purse', 'coins', 'journal']

// Two pages of each doomed party. Never renumber `shift`: the marks of what was
// found are kept by place.
const DUNGEONS: Record<string, { shift: number; note: FindPage; journal: FindPage }> = {
  training_camp: {
    shift: 0,
    note: {
      title: 'A recruit’s letter',
      text: 'Mother, the food is good and the straw dummy is easy. They say I may fight a real one next week. Do not sell my bed yet.',
    },
    journal: {
      title: 'Roll of the ninth intake',
      text: 'Forty names. Thirty-one struck out in the same neat hand. Beside the last nine it says: “Too slow to strike out. Ask Bragg.”',
    },
  },
  desecrated_catacombs: {
    shift: 2,
    note: {
      title: 'Order of service',
      text: 'We read the rites at every grave. From the fourth one on, somebody below answered “amen”. Father Benedict says to read louder.',
    },
    journal: {
      title: 'The gravedigger’s book',
      text: 'King buried. King up. King buried, with stones. King up. He asked whose idea the stones were. I said it was the apprentice’s.',
    },
  },
  volcanic_forge: {
    shift: 4,
    note: {
      title: 'A carver’s tally',
      text: 'Twelve of us carve bone. Eleven say it is only bone. The twelfth counted the bones, then counted us, and went home early.',
    },
    journal: {
      title: 'Workbook, last page',
      text: 'Fault: brittle. Fault: brittle. Fault: screams when quenched. He looks at our hands now while we work. He says mine have a good grain.',
    },
  },
  fungal_grotto: {
    shift: 6,
    note: {
      title: 'A scratched piece of bark',
      text: 'The forest does not know our smell. Rill sneezed twice. We sleep in turns, and whoever wakes up has more moss on him.',
    },
    journal: {
      title: 'The shaman’s knots, read aloud',
      text: 'One knot for each of the pack. I untie one when somebody dies. Tonight I found a knot I did not tie. It is damp, and it is growing.',
    },
  },
  scorched_mines: {
    shift: 8,
    note: {
      title: 'A note for the day shift',
      text: 'Props bad on six. Canary dead on seven. No floor on eight. Do not send anyone after us. If you are reading this down here, well.',
    },
    journal: {
      title: 'The foreman’s shift book',
      text: 'Night shift: thirty down, none up. Night shift: thirty down, none up. I asked him when it ends. He wrote my name under tomorrow.',
    },
  },
  frozen_abyss: {
    shift: 3,
    note: {
      title: 'Page from the log of the Dawn',
      text: 'Found the first of our people. Standing, eyes open, label on the wrist. The label says “Winter, third shelf”. There are more shelves.',
    },
    journal: {
      title: 'The captain’s last entry',
      text: 'He offered me one of the forty if I sign for the rest. I asked which one. He said I should choose. That is when I took up the shield.',
    },
  },
  clockwork_citadel: {
    shift: 5,
    note: {
      title: 'Audit, item one',
      text: 'Asked the machine how many of us will leave. It answered at once. We have asked again, with the decimal point moved.',
    },
    journal: {
      title: 'Audit, final item',
      text: 'Auditors arrived: ten. Auditors counted at supper: nine, and one who ticks. We have agreed not to say which. I hear it when I hold my breath.',
    },
  },
  realm_of_light: {
    shift: 7,
    note: {
      title: 'A pilgrim’s prayer slip',
      text: 'Show me the truth. (Below, in another ink:) Enough. (Below, burnt into the paper:) No.',
    },
    journal: {
      title: 'The examiner’s notes',
      text: 'Question every pilgrim: what did you see? All forty gave the same answer. They said my name and asked whose hand it was. I have closed the inquiry.',
    },
  },
  shadow_realm: {
    shift: 9,
    note: {
      title: 'An unsigned page',
      text: 'If you find this, my name is written on the back.',
    },
    journal: {
      title: 'The back of the page',
      text: 'It was here. I pressed hard, so you can still feel the letters with a finger. Do not say them aloud. He collects them that way.',
    },
  },
  infernal_throne: {
    shift: 1,
    note: {
      title: 'A page torn off the arena board',
      text: 'First place, nine years running, nine different names. All nine went down these stairs. The tenth line is empty. The ink is still wet.',
    },
    journal: {
      title: 'Rowan’s last page',
      text: 'I left my lantern at the mouth of the path. I will not need it on the way back. If you came by its light, then it worked. Do better than I did.',
    },
  },
}

const bit = (place: number) => 1 << (place - 1)
const isForGood = (kind: FindKind) => kind === 'gem' || kind === 'note' || kind === 'journal'

export function findAt(dungeonId: string, place: number): FindKind | null {
  const dungeon = DUNGEONS[dungeonId]
  if (!dungeon || !Number.isInteger(place) || place < 1 || place > FIND_PLACES) return null
  return ORDER[(place - 1 + dungeon.shift) % ORDER.length]
}

export function findPage(dungeonId: string, kind: FindKind): FindPage | null {
  return kind === 'note' || kind === 'journal' ? (DUNGEONS[dungeonId]?.[kind] ?? null) : null
}

export function isFound(state: FindState | null, kind: FindKind, place: number): boolean {
  return !!state && ((isForGood(kind) ? state.findsEver : state.findsLap) & bit(place)) !== 0
}

/** The marks after this thing is taken. */
export function markFound(state: FindState | null, kind: FindKind, place: number): FindState {
  const { findsLap, findsEver } = state ?? { findsLap: 0, findsEver: 0 }
  return isForGood(kind) ? { findsLap, findsEver: findsEver | bit(place) } : { findsLap: findsLap | bit(place), findsEver }
}

/** What still lies at places 1…10; null where nothing does. */
export function findsLeft(dungeonId: string, state: FindState | null): Array<FindKind | null> {
  return Array.from({ length: FIND_PLACES }, (_, i) => {
    const kind = findAt(dungeonId, i + 1)
    return kind && !isFound(state, kind, i + 1) ? kind : null
  })
}

export const FIND_DUNGEONS = Object.keys(DUNGEONS)

/** Gold of a find, in parts of an arena win at the hero's level; less from the second lap on. */
export function findGold(
  kind: 'coins' | 'purse',
  hero: { level: number; lap: number },
  laps: { FIND_COINS: number; FIND_PURSE: number; REPEAT_GOLD: number },
  winBase: number = GOLD_REWARDS.PVP_WIN_BASE,
): number {
  const wins = (kind === 'coins' ? laps.FIND_COINS : laps.FIND_PURSE) * (hero.lap > 1 ? laps.REPEAT_GOLD : 1)
  return wins > 0 ? Math.max(1, Math.round(levelScaledReward(winBase, hero.level) * wins)) : 0
}
