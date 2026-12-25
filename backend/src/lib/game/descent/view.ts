// =============================================================================
// descent/view.ts — the client-facing snapshot of a Descent run
//
// The full DescentState holds information the player must not see yet (the
// type behind a dark passage, a mimic, where the rune trap is, what a closed
// chest holds, nodes further than one row ahead). buildDescentView() is the
// only thing that leaves the server, and it strips all of that.
// =============================================================================

import {
  CHESTS, CUE_DARK, LIVING, CUE_FLED, DEPTHS, DEPTH_OPENINGS, DESCENT, FORK_LINES, MOBS, RELICS, TRAITS, TRAIT_SHORT, TYPE_NAME,
  type EventId, type NodeType, type RelicKey, type TraitKey,
} from './content'
import {
  currentRow, eventDef, eventScene, findNode, goldFor, guardianOf, has, hungerOf, isLivingDepth, nextIds, potionHeal,
  type BagEntry, type DescentState, type EventRoom, type Fx, type Line, type LootEntry, type MapNode, type RoundResult,
} from './engine'

export interface BagItemView {
  kind: 'item' | 'shard'
  name: string
  rarity: string
  itemType: string | null
  itemLevel: number | null
  imageKey: string | null
  imageUrl: string | null
  shardTier: string | null
  amount: number
}

export interface RelicView { key: RelicKey; name: string; desc: string; icon: string }

export interface LootView {
  kind: 'gold' | 'xp' | 'potion' | 'torch' | 'relic' | 'item'
  amount: number
  relic: RelicView | null
  item: BagItemView | null
}

export interface ForkOptionView {
  id: string
  lane: number
  side: 'Ahead' | 'Left' | 'Middle' | 'Right'
  known: boolean
  type: NodeType | null
  typeName: string | null
  cue: string
  fled: boolean
  revealed: boolean
  /** Living depths: what is behind the door, its price and what it pays. Null when dark or on an old depth. */
  door: DoorView | null
}

export interface DoorView {
  name: string
  cost: string
  gain: string
  /** iOS asset of the figure in the doorway. */
  art: string | null
}

export interface MapNodeView {
  id: string
  r: number
  lane: number
  next: string[]
  /** Null while the room is unknown (dark, or more than one row ahead). */
  type: NodeType | null
  visited: boolean
  cleared: boolean
  reachable: boolean
  current: boolean
}

export interface CombatView {
  key: string
  name: string
  art: string
  size: 'small' | 'big' | null
  kind: 'combat' | 'elite' | 'boss'
  level: number
  hp: number
  maxHp: number
  traits: Array<{ key: string; label: string; short: string }>
  windup: boolean
  enraged: boolean
  bg: string
  verdict: Line[]
  lastRound: RoundResult | null
  canFlee: boolean
}

export interface EventChoiceView {
  i: number
  label: string
  hint: string
  icon: string | null
  disabledReason: string | null
}

export interface DescentView {
  runId: string
  seq: number
  screen: DescentState['screen']
  depth: number
  depthKey: string
  depthName: string
  depthBlurb: string
  guardianName: string
  /** The guardian's key: iOS draws `rush2-boss-<key>` in the gate and on the intro. */
  guardianKey: string
  hero: {
    hp: number
    maxHp: number
    potions: number
    maxPotions: number
    torches: number
    maxTorches: number
    potionHeal: number
    dmgBonusPct: number
    cursedFights: number
  }
  /** Living rooms: how well the guardian is fed. Null on every other depth and run. */
  living: { hunger: number; maxHunger: number; twoRelicsAt: number } | null
  relics: RelicView[]
  bag: { gold: number; items: BagItemView[] }
  safe: { gold: number; items: BagItemView[] }
  xpEarned: number
  stats: { kills: number; rooms: number; chests: number }
  progress: { total: number; current: number; currentCleared: boolean }
  tale: string | null
  fork: { lead: string; isBossGate: boolean; options: ForkOptionView[] } | null
  combat: CombatView | null
  spoils: { bg: string; loot: LootView[] } | null
  chest: { tier: string; name: string; inspected: boolean; opened: boolean; loot: LootView[]; breathing: boolean | null; hit: 'mimic' | 'box' | null } | null
  event: {
    id: string
    scene: string
    text: string
    done: boolean
    resultText: string | null
    loot: LootView[]
    then: 'take_loot' | 'fight_now' | 'continue' | null
    choices: EventChoiceView[]
    runes: Array<{ i: number; state: 'unknown' | 'safe' | 'trap' }> | null
    /** A living room: choice 0 is one more step, 1 leaves with the pile, 2 (troll) holds still. */
    dare: { step: number; steps: number; pile: number; stir: boolean; costs: number[] } | null
  } | null
  camp: { done: boolean; choice: string | null; canStash: boolean; stashGold: number; stashItems: number } | null
  merchant: {
    wares: Array<{ i: number; kind: 'potion' | 'torch' | 'relic'; name: string; desc: string; icon: string; price: number; sold: boolean; available: boolean }>
  } | null
  relicChoice: { loot: LootView[]; choices: RelicView[]; picks: number } | null
  depthClear: {
    nextDepthName: string
    nextDepthKey: string
    nextGuardianName: string
    /** Asset key of the next guardian's face, for the "descend" medallion. */
    nextGuardianFace: string
    /** How much richer the next depth is, by its base gold (1 decimal). */
    goldMult: number
    bonusText: string
  } | null
  result: {
    outcome: NonNullable<DescentState['outcome']>
    keptGold: number
    keptItems: BagItemView[]
    lostGold: number
    lostItems: BagItemView[]
    xp: number
    depthReached: number
    rooms: number
    kills: number
  } | null
  map: { rows: MapNodeView[][]; startNext: string[] }
  fx: Fx[]
}

export function relicView(k: RelicKey): RelicView {
  return { key: k, name: RELICS[k].name, desc: RELICS[k].desc, icon: `rush2-relic-${k}` }
}

export function bagItemView(e: BagEntry): BagItemView {
  if (e.kind === 'shard') {
    const name = `${e.tier.charAt(0).toUpperCase()}${e.tier.slice(1)} Shard`
    return { kind: 'shard', name, rarity: e.tier, itemType: null, itemLevel: null, imageKey: null, imageUrl: null, shardTier: e.tier, amount: e.amount }
  }
  return {
    kind: 'item', name: e.name, rarity: e.rarity, itemType: e.itemType, itemLevel: e.itemLevel,
    imageKey: e.imageKey, imageUrl: e.imageUrl, shardTier: null, amount: 1,
  }
}

function lootView(list: LootEntry[]): LootView[] {
  const out: LootView[] = []
  for (const l of list) {
    switch (l.kind) {
      case 'gold': out.push({ kind: 'gold', amount: l.n, relic: null, item: null }); break
      case 'xp': out.push({ kind: 'xp', amount: l.n, relic: null, item: null }); break
      case 'potion': out.push({ kind: 'potion', amount: l.n, relic: null, item: null }); break
      case 'torch': out.push({ kind: 'torch', amount: l.n, relic: null, item: null }); break
      case 'relic': out.push({ kind: 'relic', amount: 1, relic: relicView(l.k), item: null }); break
      case 'bag': out.push({ kind: 'item', amount: 1, relic: null, item: bagItemView(l.entry) }); break
      case 'pending_item': break
    }
  }
  return out
}

function sideName(i: number, n: number): ForkOptionView['side'] {
  if (n === 1) return 'Ahead'
  if (n === 2) return i === 0 ? 'Left' : 'Right'
  return (['Left', 'Middle', 'Right'] as const)[i] ?? 'Ahead'
}

function nodeKnownOnMap(s: DescentState, n: MapNode, reachable: Set<string>, curR: number): boolean {
  if (n.type === 'boss' || n.visited) return true
  if (n.dark) return false
  if (reachable.has(n.id)) return true
  if (n.type === 'camp' || n.type === 'merchant') return true
  return n.r <= curR + 1
}

const EVENT_DOORS: Record<EventId, Pick<DoorView, 'name' | 'cost' | 'gain'>> = {
  altar: { name: 'A thirsty altar', cost: 'Your blood', gain: 'Up to a relic' },
  cache: { name: 'A hole in the wall', cost: 'Maybe a finger', gain: 'The deeper, the more' },
  troll: { name: 'A sleeping troll', cost: '', gain: 'As much as you dare' },
  explorer: { name: 'A voice in the dark', cost: 'A potion, or a curse', gain: 'Gold, or his map' },
  fountain: { name: 'Running water', cost: 'Nothing', gain: 'Health or a flask' },
  bridge: { name: 'A rotten bridge', cost: 'A fall', gain: 'A lost satchel' },
  angel: { name: 'A weeping angel', cost: 'A prayer', gain: 'Strength or vigor' },
  runes: { name: 'Three runes', cost: 'One is a trap', gain: 'One is a vault' },
}

/** The price and the prize are on the door itself. Never says whether a chest breathes. */
function doorView(s: DescentState, n: MapNode): DoorView | null {
  if (!isLivingDepth(s) || n.dark) return null
  const D = DEPTHS[s.depth]
  switch (n.type) {
    case 'combat': {
      const m = MOBS[n.mob ?? D.mobs[0]]
      return { name: n.mob ? m.name : 'Something feeds', cost: 'A fight', gain: `About ${goldFor(s, D.gold)} gold`, art: n.mob ? m.art : null }
    }
    case 'elite': return { name: MOBS[D.elite].name, cost: 'A hard fight', gain: `About ${goldFor(s, D.gold * 1.8)} gold`, art: MOBS[D.elite].art }
    case 'boss': return { name: MOBS[guardianOf(s, s.depth)].name, cost: 'The guardian', gain: 'A relic, and the way down', art: null }
    case 'treasure': return { name: 'A chest', cost: 'Is it breathing?', gain: `Gold ×${LIVING.HIT_RIGHT} if you guess`, art: 'rush2-chest-iron-closed' }
    case 'camp': return { name: 'A campfire', cost: 'Nothing', gain: 'Rest, sharpen or stash', art: null }
    case 'merchant': return { name: 'A merchant', cost: 'Your gold', gain: 'Potions and relics', art: null }
    case 'event': {
      if (!n.event) return { name: 'Something waits', cost: 'Who knows', gain: 'Who knows', art: null }
      const d = EVENT_DOORS[n.event]
      return { ...d, cost: n.event === 'troll' ? `−${Math.round(s.maxHp * LIVING.TROLL_HIT)} HP if he wakes` : d.cost, art: null }
    }
  }
}

function forkView(s: DescentState): DescentView['fork'] {
  const opts = nextIds(s)
    .map((id) => findNode(s, id))
    .filter((n): n is MapNode => !!n)
    .sort((a, b) => a.lane - b.lane)
  const isBossGate = opts.length === 1 && opts[0].type === 'boss'
  const lead = s.at === 'S'
    ? `${DEPTH_OPENINGS[s.depth] ?? ''} ${FORK_LINES[opts.length] ?? ''}`.trim()
    : isBossGate ? 'The tunnels join at a great sealed gate.' : FORK_LINES[opts.length] ?? ''
  return {
    lead,
    isBossGate,
    options: opts.map((n, i) => {
      const known = !n.dark
      return {
        id: n.id,
        lane: n.lane,
        side: sideName(i, opts.length),
        known,
        type: known ? n.type : null,
        typeName: known ? TYPE_NAME[n.type] : null,
        cue: n.fled ? CUE_FLED : known ? n.cue : CUE_DARK,
        fled: n.fled,
        revealed: s.revealed === n.id,
        door: doorView(s, n),
      }
    }),
  }
}

function eventView(s: DescentState, r: EventRoom): NonNullable<DescentView['event']> {
  const def = eventDef(r)
  return {
    id: r.id,
    scene: eventScene(r.id),
    text: def.text,
    done: r.done,
    resultText: r.text,
    loot: lootView(r.loot),
    then: r.then,
    choices: r.done ? [] : def.choices.map((ch, i) => ({
      i,
      label: ch.label,
      hint: ch.hint(s, r),
      icon: ch.icon,
      disabledReason: ch.req ? ch.req(s, r) : null,
    })),
    runes: r.id === 'runes' && !r.done
      ? [0, 1, 2].map((i) => ({ i, state: !r.studied ? 'unknown' as const : i === r.trap ? 'trap' as const : 'safe' as const }))
      : null,
    dare: r.dare && !r.done ? {
      ...r.dare,
      steps: r.id === 'altar' ? LIVING.ALTAR_COST.length : r.id === 'cache' ? LIVING.HOLE.length : LIVING.TROLL_MAX,
      costs: r.id === 'altar' ? LIVING.ALTAR_COST.map((x) => Math.round(s.maxHp * x)) : [],
    } : null,
  }
}

/** 0.12 → 12 */
function pct(share: number): number {
  return Math.round(share * 100)
}

function taleFor(s: DescentState, fork: DescentView['fork']): string | null {
  const D = DEPTHS[s.depth]
  switch (s.screen) {
    case 'depthCard': {
      // The guardian is named on the scene, under the depth's title.
      const bonus = s.depth > 0 && has(s, 'lantern') ? ' Your lantern flares: **+1 torch**.' : ''
      return `${D.blurb}${bonus}`
    }
    case 'fork': return fork?.lead ?? null
    case 'spoils': return s.room?.t === 'spoils' ? s.room.text : null
    case 'chest': {
      if (s.room?.t !== 'chest') return null
      const r = s.room
      if (r.hit === 'mimic') return 'Triple. It had been eating well.'
      if (r.hit === 'box') return 'Just a box. Half of it rolled into the cracks.'
      if (r.opened) {
        return r.tier === 'gold' ? 'The lid swings up and gold light floods the room.'
          : r.tier === 'iron' ? 'The lock gives with a clank. The box is full.'
            : 'The lid falls open. Gold spills over the edge.'
      }
      if (r.inspected && r.mimic) return 'Spit runs down the lock. Iron does not drool.'
      if (r.inspected) return 'The light shows plain wood and iron. No teeth. It is just a chest.'
      return r.tier === 'gold' ? 'A gilded coffer, far too fine for a place like this. Lions glare from the lock.'
        : r.tier === 'iron' ? 'An iron-bound strongbox, wrapped in chains. Someone wanted this kept shut.'
          : 'An old oak chest sits alone in the room, too clean for this place.'
    }
    case 'event': {
      if (s.room?.t !== 'event') return null
      return s.room.done ? s.room.text : eventDef(s.room).text
    }
    case 'camp': {
      if (s.room?.t !== 'camp') return null
      return s.room.done ? s.room.text : 'A ring of stones, still warm. You can do one thing before the fire dies.'
    }
    case 'merchant':
      return `"Coin from your bag, friend. You won't need it if you're dead." You have **${s.bag.gold}** gold.`
    case 'relic': return s.room?.t === 'relic' ? s.room.text : null
    case 'depthClear':
      return `His death warms your blood: {++${pct(DESCENT.GUARDIAN_DMG_BONUS)}% damage+} for the run. You catch your breath.`
    default: return null
  }
}

export function buildDescentView(runId: string, s: DescentState, fx: Fx[] = []): DescentView {
  const D = DEPTHS[s.depth]
  const next = DEPTHS[s.depth + 1]
  const curR = currentRow(s)
  const reachable = new Set(s.screen === 'result' ? [] : nextIds(s))
  const fork = s.screen === 'fork' ? forkView(s) : null
  const total = s.map.rows.length
  const cur = findNode(s, s.at)

  const combat: CombatView | null = s.combat ? {
    key: s.combat.key,
    name: s.combat.name,
    art: s.combat.art,
    size: MOBS[s.combat.key].size ?? null,
    kind: s.combat.kind,
    level: s.combat.level,
    hp: s.combat.hp,
    maxHp: s.combat.maxHp,
    traits: s.combat.traits.map((t) => ({
      key: t,
      label: TRAITS[t as TraitKey] ?? t,
      short: TRAIT_SHORT[t as TraitKey] ?? TRAITS[t as TraitKey] ?? t,
    })),
    windup: s.combat.windup,
    enraged: s.combat.enraged,
    bg: s.combat.bg,
    verdict: s.combat.verdict,
    lastRound: s.combat.lastRound,
    canFlee: s.combat.kind !== 'boss',
  } : null

  const r = s.room
  return {
    runId,
    seq: s.seq,
    screen: s.screen,
    depth: s.depth,
    depthKey: D.key,
    depthName: D.name,
    depthBlurb: D.blurb,
    guardianName: MOBS[guardianOf(s, s.depth)].name,
    guardianKey: guardianOf(s, s.depth),
    hero: {
      hp: s.hp,
      maxHp: s.maxHp,
      potions: s.potions,
      maxPotions: DESCENT.MAX_POTIONS,
      torches: s.torches,
      maxTorches: DESCENT.MAX_TORCHES,
      potionHeal: potionHeal(s),
      dmgBonusPct: Math.round((s.dmgMult - 1) * 100),
      cursedFights: s.curse,
    },
    living: isLivingDepth(s) ? { hunger: hungerOf(s), maxHunger: LIVING.MAX_HUNGER, twoRelicsAt: LIVING.HUNGER_TWO_RELICS } : null,
    relics: s.relics.map(relicView),
    bag: { gold: s.bag.gold, items: s.bag.items.map(bagItemView) },
    safe: { gold: s.safe.gold, items: s.safe.items.map(bagItemView) },
    xpEarned: s.xp,
    stats: { ...s.stats },
    progress: { total, current: curR, currentCleared: !!cur?.cleared },
    tale: taleFor(s, fork),
    fork,
    combat,
    spoils: r?.t === 'spoils' ? { bg: r.bg, loot: lootView(r.loot) } : null,
    chest: r?.t === 'chest' ? {
      tier: r.tier, name: CHESTS[r.tier].name, inspected: r.inspected, opened: r.opened,
      loot: r.opened ? lootView(r.loot) : [],
      // Only the light tells: until then the client knows no more than the player.
      breathing: r.inspected && isLivingDepth(s) ? r.mimic : null,
      hit: r.hit ?? null,
    } : null,
    event: r?.t === 'event' ? eventView(s, r) : null,
    camp: r?.t === 'camp' ? {
      done: r.done, choice: r.k, canStash: s.bag.gold > 0 || s.bag.items.length > 0,
      stashGold: s.bag.gold, stashItems: s.bag.items.length,
    } : null,
    merchant: r?.t === 'merchant' ? {
      wares: r.wares.map((w, i) => {
        if (w.t === 'potion') {
          return {
            i, kind: 'potion' as const, name: 'Health potion',
            desc: `Heals ${has(s, 'alchemist') ? 50 : 35}% HP. Up to ${DESCENT.MAX_POTIONS} on your belt.`,
            icon: 'rush2-icon-potion', price: w.price, sold: w.sold,
            available: !w.sold && s.potions < DESCENT.MAX_POTIONS && s.bag.gold >= w.price,
          }
        }
        if (w.t === 'torch') {
          return {
            i, kind: 'torch' as const, name: 'Torch', desc: 'Light one dark passage or inspect a chest.',
            icon: 'rush2-icon-torch', price: w.price, sold: w.sold,
            available: !w.sold && s.torches < DESCENT.MAX_TORCHES && s.bag.gold >= w.price,
          }
        }
        const k = w.k as RelicKey
        return {
          i, kind: 'relic' as const, name: RELICS[k].name, desc: RELICS[k].desc,
          icon: `rush2-relic-${k}`, price: w.price, sold: w.sold,
          available: !w.sold && !has(s, k) && s.bag.gold >= w.price,
        }
      }),
    } : null,
    relicChoice: r?.t === 'relic' ? { loot: lootView(r.loot), choices: r.choices.map(relicView), picks: r.picks ?? 1 } : null,
    depthClear: s.screen === 'depthClear' && next ? {
      nextDepthName: next.name,
      nextDepthKey: next.key,
      nextGuardianName: MOBS[guardianOf(s, s.depth + 1)].name,
      nextGuardianFace: `rush2-face-${guardianOf(s, s.depth + 1)}`,
      goldMult: Math.round((next.gold / D.gold) * 10) / 10,
      bonusText: `+${pct(DESCENT.GUARDIAN_DMG_BONUS)}% damage, ${pct(DESCENT.GUARDIAN_HEAL)}% HP restored`,
    } : null,
    result: s.screen === 'result' && s.outcome ? {
      outcome: s.outcome,
      keptGold: s.safe.gold + s.bag.gold,
      keptItems: [...s.safe.items, ...s.bag.items].map(bagItemView),
      lostGold: s.loss?.gold ?? 0,
      lostItems: (s.loss?.items ?? []).map(bagItemView),
      xp: s.xp,
      depthReached: s.depth + 1,
      rooms: s.stats.rooms,
      kills: s.stats.kills,
    } : null,
    map: {
      startNext: s.map.startNext,
      rows: s.map.rows.map((row) => row.map((n) => ({
        id: n.id,
        r: n.r,
        lane: n.lane,
        next: n.next,
        type: nodeKnownOnMap(s, n, reachable, curR) ? n.type : null,
        visited: n.visited,
        cleared: n.cleared,
        reachable: reachable.has(n.id),
        current: n.id === s.at,
      }))),
    },
    fx,
  }
}
