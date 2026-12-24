# Feature: Onboarding

> Single-file map of every file that touches first-time character creation and the immediate cold-open flow before free play begins.

## One-liner

A new player watches the opening film, forges a hero in three steps (origin, class, name) and goes straight into the city.

## Status

- **Phase:** In production
- **Owner / last hands:** Artem

## Entry points

- **iOS screens:**
  - `Hexbound/Hexbound/Views/Auth/OnboardingDetailView.swift` — three-step creation wizard
  - `Hexbound/Hexbound/Views/Auth/ClassSelectionStepView.swift` — class pick
  - `Hexbound/Hexbound/Views/Auth/AppearanceStepView.swift` — origin/gender/skin pick
  - `Hexbound/Hexbound/Views/Auth/NameStepView.swift` — name entry + availability gate
  - `Hexbound/Hexbound/Views/Auth/IntroFilmView.swift` — the opening film "The Throw" (55 s, sound switch, Skip), over the forge before the first hero
  - `Hexbound/Hexbound/Views/Auth/HeroForgeOverlayView.swift` — root-mounted forging overlay that survives transition
- **Trigger:** first successful auth / guest start with no character yet
- **Player action:** watch or skip the film → pick origin and look → pick class → pick name → create hero

## Backend

### Routes

- `GET  /api/appearances`             — `backend/src/app/api/appearances/route.ts` — appearance skin catalog for creation
- `POST /api/characters/check-name`   — `backend/src/app/api/characters/check-name/route.ts` — name availability check
- `POST /api/characters`              — `backend/src/app/api/characters/route.ts` — create first character

### Business logic

- character creation validates class/origin/gender/name server-side and applies the canonical fallback default skin for the chosen origin+gender
- onboarding is intentionally thin on business logic: it is mostly a UX/state shell over character creation
- after creation the player enters the city; the guided tutorial starts there

### Prisma models touched

- `Character` — first character row is created here
- `AppearanceSkin` — catalog and default-skin resolution
- `User` — account row is ensured/upserted before first character create succeeds

## iOS

### Views

- `Hexbound/Hexbound/Views/Auth/OnboardingDetailView.swift` — the Forge Stage: step bar, the hero card, one panel per step (Origin → Class → Name)
- `Hexbound/Hexbound/Views/Auth/ForgeOriginPanel.swift`, `ForgeClassPanel.swift`, `ForgeNamePanel.swift` — the step panels
- `Hexbound/Hexbound/Views/Auth/ForgeHeroCard.swift` — the hero being forged on the gate deck's painted card (2026-12-17; replaced the round portrait)
- `Hexbound/Hexbound/Views/Auth/ForgeBackdrop.swift` — `ForgeBackdropView`: the origin's painted scene (`ForgeScenes/forge-scene-<origin>`) with code light, fog, particles, and the class layer around the card
- `Hexbound/Hexbound/Views/Auth/ForgeRaceCrowd.swift` — `ForgeRaceCrowdView`: on the Origin step, six heroes of the chosen race (three men, three women) around the card on three parallax layers; a tile tap or a swipe on the card changes the race and sweeps the layers (`ForgeRaceMove`)
- `Hexbound/Hexbound/Views/Auth/ForgeChronicler.swift` — `ForgeChroniclerDesk`: the Chronicler checks the name in his ledger (poses `npc-chronicler-check / -yes / -no`)
- `Hexbound/Hexbound/Views/Auth/CharacterSelectionView.swift` — the gate deck; its last card is the painted `GateForgeCard` (`forge-card-anvil`, forge light and hammer strikes in code)
- `Hexbound/Hexbound/Views/Auth/IntroFilmView.swift` — `intro-film.mp4`, played once per account on a phone (`IntroFilm.isSeen`, cleared on logout); captions when the sound is off; how it was made: `docs/08_prompts/INTRO_FILM.md`
- `Hexbound/Hexbound/Views/Auth/HeroForgeOverlayView.swift` — also holds `ForgeCeremonyView` (forging → reveal)

### ViewModel

- `Hexbound/Hexbound/Views/Auth/OnboardingViewModel.swift` — wizard state, skin fetch, name check debounce/cache, and create-character submit path

### Services / models

- creation uses typed request/response DTOs inside `OnboardingViewModel`
- resulting character is pushed into app/cache state and then handed to the next cold-open stage

### Cache

- `GameDataCache.currentCharacter` — first populated from successful create response
- `GameDataCache.appearanceSkins` / local skin fetch path — used to drive the appearance picker

## Admin

- no dedicated admin authoring surface; QA/admin can only reset downstream player state indirectly via player tools

## Docs

- `wiki/features/auth.md` — auth hosts and gates the onboarding entry
- `wiki/features/characters.md` — created character becomes the long-lived player entity
- `wiki/features/tutorial.md` — tutorial begins after onboarding completes

## Notable gotchas

- **Step order is fixed.** Origin (race, gender, look) → class → name; later steps depend on earlier picks. The backdrop follows the origin; the class layer appears from the class step on.
- **The Chronicler reads at least 0.7 s** (`OnboardingViewModel.minNameCheck`) before his verdict, even when the server answers at once; cached answers stay instant. Offered names (`nameSuggestions`) are the typed root with another ending, letters and digits only.
- **Forge art is rebuilt by a script.** `python3 scripts/forge-scenes/build.py <dir>` turns the approved generations into the `ForgeScenes` and `npc-chronicler-*` imagesets (job ids in the project doc `HERO_FORGE_PROTOTYPE_2026-12-17.md`).
- **Server owns the final fallback skin.** Client tries to pick a valid skin, but backend still chooses a canonical default if the submitted avatar is missing/invalid.
- **Name checks are advisory until create.** Availability is preflighted in UI, but the create route still re-checks uniqueness and can return conflict.
- **Hero forge overlay must live at app root.** Re-embedding it inside the onboarding screen breaks the cross-fade into the city.
- **Onboarding is not tutorial.** Character creation stops at first-hero forge; the scripted quest/fight flow is a separate feature that starts immediately after.

## Tests / fixtures

- creation and name-check behavior are covered by backend auth/character tests rather than a standalone onboarding test suite

## Related features

- [[auth]] — decides whether the player enters onboarding at all
- [[characters]] — resulting long-lived entity created here
- [[tutorial]] — scripted first-run flow that starts after onboarding
- [[session-summary]] — later launch-time reporting, not part of first-time onboarding
