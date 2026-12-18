# Feature: Passive Tree

> Single-file map of every file that touches passive talents + active skills — node-based talent tree + active-skill slot binding (shared with [[interactive-combat]]).

## One-liner

Players allocate talent points into a node-based passive tree for permanent stat bonuses, and bind active skills to combat slots used in Interactive Combat.

## Status

- **Phase:** In production
- **Owner / last hands:** Artem

## Entry points

- **iOS screen:** `Hexbound/Hexbound/Views/Hero/HeroDetailView.swift` → Talents tab
- **iOS host:** `Hexbound/Hexbound/Views/Hero/Talents/TalentsTabView.swift`
- **Player action:** Hero screen → Talents tab → tap node → LEARN (stages) / STAGE PATH → APPLY; BUILD sheet → reset (free once a week)
- **2026-12-18 redesign:** forged tree (painted frames, lane banners, veins, path preview) — the tab no longer edits active slots or potions (dice fights don't read them); the active-slot routes stay for old clients

## Backend

### Routes

#### Passives
- `GET  /api/passives/tree`          — `backend/src/app/api/passives/tree/route.ts` — full tree catalog (nodes + connections)
- `GET  /api/passives/character`     — `backend/src/app/api/passives/character/route.ts` — this character's allocated nodes
- `POST /api/passives/unlock`        — `backend/src/app/api/passives/unlock/route.ts` — allocate a point to a node
- `POST /api/passives/respec`        — `backend/src/app/api/passives/respec/route.ts` — refund + reset all allocations

#### Active slots
- `GET  /api/passives/active-slots`         — `backend/src/app/api/passives/active-slots/route.ts` — list current slot bindings
- `POST /api/passives/active-slots`         — same file — slot change / persist
- `POST /api/passives/active-slots/batch`   — `backend/src/app/api/passives/active-slots/batch/route.ts` — bulk slot persist

#### Skills (active skill catalog + equip)
- `GET  /api/skills/character`       — `backend/src/app/api/skills/character/route.ts` — learned skills
- `POST /api/skills/learn`           — `backend/src/app/api/skills/learn/route.ts` — learn a skill (unlock for binding)
- `POST /api/skills/equip`           — `backend/src/app/api/skills/equip/route.ts` — equip to active slot
- `POST /api/skills/upgrade`         — `backend/src/app/api/skills/upgrade/route.ts` — level up a learned skill

### Business logic

- `backend/src/lib/game/passive-tree.ts` — node unlock rules, prerequisite walker, respec cost calc
- `backend/src/lib/game/active-slots.ts` — slot CRUD, validation, effect resolution (shared with [[interactive-combat]])
- `backend/src/lib/game/skills.ts` — skill catalog, upgrade rules

### Prisma models touched

- `PassiveNode` (line 1255) — tree catalog: id, class, effect, cost, position
- `PassiveConnection` (line 1291) — tree edges (prerequisite graph)
- `CharacterPassive` (line 1303) — per-character per-node allocation row
- `Skill` (line 1212) — skill catalog (id, effect, tier, class restriction)
- `CharacterActiveSlot` (line 1325) — per-character per-slot binding (exact-one-kind DB check constraint)

### DB constraints (important)

`character_active_slots_exactly_one_kind_chk` and partial indexes enforce that each slot binds exactly one kind of thing (skill OR passive, not both) — see schema comment around line 1320.

### Balance constants

- `backend/src/lib/game/balance.ts` → respec costs, per-level point grants

## iOS

### Views

- `Hexbound/Hexbound/Views/Hero/Talents/TalentsTabView.swift` — tab host (outside the hero ScrollView): points strip, tree scroll, card, staged dock, forged toast, sheets
- `Hexbound/Hexbound/Views/Hero/Talents/TalentTreeLayout.swift` — node kinds, lanes, positions, links, `TalentStat` value words
- `Hexbound/Hexbound/Views/Hero/Talents/TalentTreeCanvas.swift` — banners, links (groove / vein / staged / path / chain), nodes
- `Hexbound/Hexbound/Views/Hero/Talents/TalentNodeView.swift` — single node (painted frame, socket, pips, label, step badge)
- `Hexbound/Hexbound/Views/Hero/Talents/TalentDetailSheet.swift` — node card bottom panel (+ shared panel pieces, flow layout)
- `Hexbound/Hexbound/Views/Hero/Talents/TalentBuildSheet.swift` — YOUR BUILD sheet + HOW TALENTS WORK sheet
- `Hexbound/Hexbound/Views/Hero/Talents/TalentsSummaryCard.swift` — points strip (skill points, BUILD, ?)
- `Hexbound/Hexbound/Views/Components/ActiveSlotTile.swift` — slot primitive, now only used by Interactive Combat

### ViewModel

- `Hexbound/Hexbound/Views/Hero/Talents/PassiveTreeViewModel.swift` — tree state, staging, path to a locked node, commit, respec (free weekly)

### Services

- `Hexbound/Hexbound/Services/PassiveTreeService.swift` — tree / character / unlock / respec + active-slot persistence

### Cache

- `GameDataCache.passiveTree` — static tree catalog
- `GameDataCache.characterPassives` — allocated nodes (per character)
- `GameDataCache.activeSlots` — slot bindings

## Admin

- `admin/src/app/(dashboard)/passives/page.tsx` — passive-node and connection editor
- `admin/src/app/(dashboard)/passives/passives-client.tsx` — live node / connection CRUD surface
- `admin/src/app/(dashboard)/skills/page.tsx` — adjacent active-skill catalog editor

## Docs

- `docs/06_game_systems/COMBAT.md` — how passives/active skills affect combat
- `docs/06_game_systems/BALANCE_CONSTANTS.md` — respec cost + point grants
- `docs/02_product_and_features/ACTIVE_SKILL_PICKER_SPEC.md` — historical implementation snapshot for the original active-skill picker rollout, not the current live source-of-truth

## Notable gotchas

- **Prerequisite walk.** `PassiveConnection` is a directed graph — unlock must verify all required predecessors are already allocated. Bug = allocation past gated nodes.
- **Respec is scorched-earth.** Refunds all points, unbinds all active slots derived from passives. Gold/gem cost escalates per respec.
- **DB constraint ensures slot kind.** Active-slot row cannot hold skill+passive simultaneously — backend writers must choose one.
- **Server-authoritative effects.** Client NEVER simulates passive effects in combat — backend computes.
- **Active slot count is no longer the old generic “5-slot” plan.** The live shipped path is base 3 slots with an optional premium fourth slot unlock; treat broader slot-count planning notes in older docs as historical.
- **Do not conflate the two "4th slot" surfaces.** The Talents tab can unlock a premium 4th active-talent slot per character; the combat predict screen separately renders a locked consumable shell tile as future HUD reserve space. They share chrome via `ActiveSlotTile`, but they are not the same runtime capability.
- **Talents v2 ult polish tail is presentation-only.** The four new ult-granted action types (`stealth`, `aoe_damage`, `cooldown_reset`, `aoe_stun`) are already shipped through the passive-tree and active-slot runtime. The remaining follow-up is dedicated combat VFX/SFX for Vanish / Cataclysm / Rewind / Quake; current iOS combat uses bounded fallback assets in `CombatLogEvent.swift` and `InteractiveBattleViewModel.swift`.
- **Migration-before-deploy rule.** New nodes / connections added to schema → must apply migration via Supabase MCP BEFORE code deploy.

## Tests / fixtures

- No dedicated passive-tree backend test file is checked in today
- Adjacent active-slot / combat coverage lives in:
  - `backend/tests/api/pvp-prepare-bot-ticket.test.ts`
  - `backend/tests/api/pvp-resolve.test.ts`

## Related features

- [[interactive-combat]] — consumes active-slot bindings for round-by-round firing
- [[characters]] — allocation points come from leveling
- [[pvp-combat]] — passives modify all combat math
- [[prestige]] — prestige resets allocations
