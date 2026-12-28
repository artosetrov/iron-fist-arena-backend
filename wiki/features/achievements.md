# Feature: Achievements

> Single-file map of every file that touches the Achievements system — 3-category, 18-entry persistent goal list with claimable rewards.

## One-liner

Players earn achievements across PvP / Progression / Ranking categories; progress accrues automatically from gameplay events and rewards are claimed on completion as currency or cosmetic grants.

## Status

- **Phase:** In production
- **Owner / last hands:** Artem

## Entry points

- **iOS screen:** `Hexbound/Hexbound/Views/Achievements/AchievementsDetailView.swift` (3-tab layout: PvP / Progress / Ranking)
- **Hub building:** `building-achievements` — Achievements pavilion on city hub
- **Player action:** Hub → Achievements building → browse by category → tap to claim

## Backend

### Routes

- `GET  /api/achievements`               — `backend/src/app/api/achievements/route.ts` — list achievements with progress + claim state, preferring active definition `title` / `description`
- `POST /api/achievements/claim`         — `backend/src/app/api/achievements/claim/route.ts` — batch claim completed entries
- `POST /api/achievements/[key]/claim`   — `backend/src/app/api/achievements/[key]/claim/route.ts` — claim single achievement by key
- `GET  /api/admin/achievements`         — `backend/src/app/api/admin/achievements/route.ts` — admin view / tuning
- Cross-cutting hooks: `backend/src/app/api/pvp/match/complete/route.ts`, `/api/prestige/route.ts`, `/api/game/init/route.ts`, `/api/characters/[id]/route.ts` — fire `updateMultipleAchievements()` on relevant events

### Business logic

- `backend/src/lib/game/achievement-catalog.ts` — canonical 18-achievement catalog fallback plus live definition text/reward normalization
- `backend/src/lib/game/achievements.ts` — `updateMultipleAchievements()` with `absolute: true` semantics for ratings/levels/streaks
- `backend/src/lib/game/achievement-claims.ts` — reward granting on claim, including cosmetic `title/frame` ownership

### Prisma models touched

- `Achievement` (line 932) — per-character per-key progress row, `@@unique([characterId, achievementKey])`
- `AchievementDefinition` (line 1084) — admin-tunable definitions table (parallel to catalog for live tuning)
- `Character` back-relation → `achievements`

### Balance constants

- Targets + rewards embedded in `achievement-catalog.ts` (not in `balance.ts`)

## iOS

### Views

- `Hexbound/Hexbound/Views/Achievements/AchievementsDetailView.swift` — main screen, 3 tabs `["PvP", "Progress", "Ranking"]` → `["pvp", "progression", "ranking"]`
- `Hexbound/Hexbound/Views/Achievements/AchievementCardView.swift` — card row with progress bar + claim CTA (4 rarity variants in Figma DS)

### ViewModel

- `Hexbound/Hexbound/Views/Achievements/AchievementsViewModel.swift` — state: list, category tab, pending claims

### Model

- `Hexbound/Hexbound/Models/Achievement.swift` — decoding model, matches backend response

### Services

- `Hexbound/Hexbound/Services/AchievementService.swift` — list + claim API wrapper, cache updater

### Cache

- `GameDataCache.achievements` — cached list, invalidated on claim

## Admin

- `admin/src/app/(dashboard)/achievements/page.tsx` — achievements admin route
- `admin/src/app/(dashboard)/achievements/achievements-client.tsx` — definition editor (title, target, reward, category, and cosmetic `rewardId` for title/frame rewards)
- `admin/src/actions/achievement-definitions.ts` — server actions
- `admin/src/lib/achievement-definitions.ts` — shared logic

## Docs

- `docs/02_product_and_features/GAME_SYSTEMS.md` — high-level achievement/progression overview
- `wiki/systems/achievements.md` — legacy wiki entry
- `CLAUDE.md` → "Achievement System (CRITICAL)" section — canonical rules

## Notable gotchas

- **Tracking coverage is mandatory.** Adding a catalog entry without a corresponding `updateMultipleAchievements()` call = achievement stuck at 0/N forever. No fire-on-signup logic.
- **`absolute: true` semantics.** Streaks/ratings/levels that can DECREASE must use `absolute: true`; otherwise decrement is silently dropped.
- **Category → tab mapping.** iOS tab order `["PvP", "Progress", "Ranking"]` maps to backend categories `["pvp", "progression", "ranking"]`. Mismatched enum = empty tab.
- **Dual catalog source.** `achievement-catalog.ts` (code-first fallback, deploy-gated) AND `achievement_definitions` table (admin-tunable/live text) exist in parallel — keep them aligned manually.
- **Cosmetic claim payloads carry identifiers.** `title/frame` achievement rewards now return `reward.id` plus route-level `reward_title` / `reward_frame` so clients can present the exact cosmetic grant without inventing local lookup keys.
- **pvp/match/complete vs pvp/resolve hooks.** Both fire tracking; `resolve` answers only while dice combat is off (`lib/game/old-fights.ts`).

## Tests / fixtures

- `backend/tests/lib/achievement-catalog.test.ts` — catalog shape + reward validity
- `backend/tests/api/achievement-list.test.ts` — player-facing list uses admin-authored definition text when present
- `backend/tests/lib/achievement-claims.test.ts` + `backend/tests/api/achievement-claim.test.ts` — cosmetic claim runtime and route serialization for `title/frame`

## Related features

- [[pvp-combat]] — most achievement events fire from PvP endpoints
- [[shop]] — claim rewards include gold / gems
- [[quests]] — sibling goal system with per-period resets
