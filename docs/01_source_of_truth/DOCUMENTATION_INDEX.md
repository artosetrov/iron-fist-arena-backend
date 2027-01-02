# Hexbound — Documentation Index (Master Reference)

*Master index of active project documentation. For live file-by-file repo status, current audit progress, and feature/runtime maps, also use `wiki/index.md`, `wiki/log.md`, and `wiki/audit/audit-index.md`. Last updated: 2026-04-19*

---

## About This Index

This file is the canonical entry point for finding documentation on the Hexbound project. All active docs are listed with brief descriptions and locations. Legacy docs are archived in `docs/11_archive/`.

---

## Category 1: Source of Truth

These files define the current project state and structure.

| Document | Location | Purpose |
|----------|----------|---------|
| **Project Overview** | `docs/01_source_of_truth/PROJECT_OVERVIEW.md` | Project architecture, stack, game systems, schema surface, and major runtime areas |
| **Documentation Index** | `docs/01_source_of_truth/DOCUMENTATION_INDEX.md` | This file — master reference guide |
| **Cleanup Report** | `docs/01_source_of_truth/CLEANUP_REPORT.md` | Historical 2026-03-19 documentation cleanup audit and restructuring report |

---

## Category 2: Product & Features

Game design, systems overview, economy, and feature specs.

| Document | Location | Purpose |
|----------|----------|---------|
| **Game Systems** | `docs/02_product_and_features/GAME_SYSTEMS.md` | PvP combat, dungeons, skills, passives, equipment, daily systems, battle pass, achievements, leaderboards, mail, cosmetics |
| **Economy & Monetization** | `docs/02_product_and_features/ECONOMY.md` | Currency types (gold, gems, arena tokens), pricing, IAP tiers, shop rotation, gold sinks/faucets, daily gem card, prestige costs |
| **World & Lore** | `docs/02_product_and_features/WORLD_AND_LORE.md` | Setting (The Hex), origins/races lore, class archetypes, key locations, tone guide for writing, narrative approach |
| **Audio Design** | `docs/02_product_and_features/AUDIO_DESIGN.md` | Music vision, SFX list (combat/UI/dungeon), haptic feedback, technical requirements, asset sourcing strategy |

---

## Category 3: Backend & API

API endpoint reference, business logic, formulas, and server architecture.

| Document | Location | Purpose |
|----------|----------|---------|
| **API Reference** | `docs/03_backend_and_api/API_REFERENCE.md` | All REST endpoints (auth, characters, PvP, dungeons, economy, admin), request/response schemas |

---

## Category 4: Database

Schema, models, migrations, and data management.

| Document | Location | Purpose |
|----------|----------|---------|
| **Schema Reference** | `docs/04_database/SCHEMA_REFERENCE.md` | Prisma schema reference: models, enums, relationships, indexes, field descriptions |
| **Migrations** | `docs/04_database/MIGRATIONS.md` | Migration workflow, how to add/modify tables, rollback procedures, testing migrations locally |

---

## Category 5: Admin Panel

Admin capabilities, live configuration, and management tools.

| Document | Location | Purpose |
|----------|----------|---------|
| **Admin Capabilities** | `docs/05_admin_panel/ADMIN_CAPABILITIES.md` | Admin surface reference: player management, content CRUD, economy controls, feature flags, live config, stats/economy/IAP review, and settings/role management |

---

## Category 6: Game Systems

Deep dives into specific game mechanics, formulas, and balance constants.

| Document | Location | Purpose |
|----------|----------|---------|
| **Combat System** | `docs/06_game_systems/COMBAT.md` | Turn-based PvP combat flow, attack/defense calculations, crit/dodge, status effects, seeded RNG for reproducibility |
| **Combat v2 Design (draft)** | `docs/06_game_systems/COMBAT_V2_DESIGN.md` | Proposal: zone matrix as a real mind game, ghost/bot zone policies, boss scripts (telegraph/phases/enrage), /pvp/strike contract additions; numbers from `scripts/zone_matrix_sim.py` |
| **Dice & Runes (draft)** | `docs/06_game_systems/DICE_RUNES_DESIGN.md` | Dice combat build layer: 2 dice × 6 faces, runes socketed into faces, unlocked in the talent tree (keystones → path runes, ultimates → great runes, +4 lesser rune nodes per class), profile Dice tab, data model and API |
| **Live duels** | `docs/06_game_systems/LIVE_DUELS.md` | A challenge or a friend's duel fought by both players when the rival is in the game: the call on the hub, the hall where the rival is awaited and both say Ready, hidden changes and FIGHT from both sides, the shadow for whoever is gone, the clocks, routes and files, what is not checked |
| **3D dice throw** | `docs/06_game_systems/DICE_3D_THROW.md` | 3D dice table (RealityKit): hold · shake · flick, server face via cube-symmetry correction, baked throws (`scripts/dice-throws`), defender's table (`dice_table`), files and QA checklist |
| **Boss curve, real gear** | `docs/06_game_systems/BOSS_CURVE_REAL_GEAR_2026-12-29.md` | What heroes wear at each level (the game's own progression simulator), why every boss fell in 100% of auto fights, the new HP and damage of all bosses and beasts, before/now tables at 10,000 fights a cell, what is left |
| **A monster above the hero** | `docs/06_game_systems/LEVEL_GAP_2026-12-29.md` | The level rule for dungeon bosses and world beasts (5% a level past the first, 50% at most), where it applies, the ladder from 10 under to 10 above, what the app is told |
| **Courage** | `docs/06_game_systems/COURAGE_2026-12-29.md` | The weaker hero who calls out a stronger one: the rule, where it applies, what it gives by skill and by gear, what was tried and dropped, how to open it |
| **Arena Bots** | `docs/06_game_systems/ARENA_BOTS.md` | The 150 made rivals: heroes of their level by a player's rules, how strong and how measured, the plan, applying it and rolling it back, the chance on the card |
| **Balance Constants** | `docs/06_game_systems/BALANCE_CONSTANTS.md` | All tunable game constants (damage base multipliers, XP thresholds, stat scaling, cooldown durations, stamina costs) |
| **Item Lore** | `docs/06_game_systems/ITEM_LORE.md` | The story of every item: source texts, links, what the player sees and when, the fallen hundred, the hidden word |
| **Progression & Leveling** | `docs/06_game_systems/PROGRESSION.md` | Level progression curve (XP per level), stat point allocation, skill unlock levels, prestige system, passive tree tier costs |

---

## Category 7: UI/UX

Design system, screen inventory, and user experience audits.

| Document | Location | Purpose |
|----------|----------|---------|
| **Design System** | `docs/07_ui_ux/DESIGN_SYSTEM.md` | DarkFantasyTheme token reference (colors, fonts, spacing), ButtonStyles (all variants), LayoutConstants, component library overview |
| **Figma Design System** | [Hexbound-DS (Figma)](https://www.figma.com/design/uDjXIz7CdJxcEOI5jCBcjY/Hexbound-DS) | Linked Figma design-system file with variables, styles, components, and iOS-oriented token naming |
| **Screen Inventory** | `docs/07_ui_ux/SCREEN_INVENTORY.md` | iOS screen inventory: names, purposes, states, wireframes, and navigation flows |
| **UX Audit (v2)** | `docs/07_ui_ux/UX_AUDIT.md` | Current UX assessment: strengths, issues with impact/priority, recommendations per screen, 3-second rule compliance |
| **Asset Consistency Audit** | `docs/07_ui_ux/ASSET_CONSISTENCY_AUDIT.md` | Full pipeline audit: Figma → xcassets → code → runtime. Pixelation root causes, scale variants, orphaned assets, fix plan |

---

## Category 8: Prompts & Assets

Art style guides and AI generation prompts for consistent asset creation.

| Document | Location | Purpose |
|----------|----------|---------|
| **Art Style Guide** | `docs/08_prompts/ART_STYLE_GUIDE.md` | Canonical art reference: pen & ink illustration, muted earth tones + 1-2 saturated accents, D&D Monster Manual style, NOT digital painting |
| **Asset Prompts** | `docs/08_prompts/ASSET_PROMPTS_INDEX.md` | Consolidated AI image generation prompts for all assets: heroes, bosses, items, UI icons, backgrounds (follows art style guide) |

---

## Category 9: Rules & Guidelines

Development rules, design principles, and implementation standards.

| Document | Location | Purpose |
|----------|----------|---------|
| **Development Rules** | `docs/09_rules_and_guidelines/DEVELOPMENT_RULES.md` | Canonical rules for coding: Xcode project file management, design system token usage, Swift concurrency (@MainActor), admin panel strict null checks, TypeScript best practices |
| **UI/UX Design Principles** | `docs/09_rules_and_guidelines/UI_UX_PRINCIPLES.md` | Product design rules: 3-second rule, one goal per screen, no dead ends, short sessions, monetization as acceleration, mobile UX minimums, game systems checklist, server-authoritative rule |

---

## Category 10: Operations & DevOps

Deployment, testing, CI/CD, and handoff procedures.

| Document | Location | Purpose |
|----------|----------|---------|
| **Deploy Guide** | `docs/10_operations/DEPLOY.md` | Full deploy flow: backend (Vercel auto), admin (subtree), iOS (Fastlane), rollback |
| **Git Workflow** | `docs/10_operations/GIT_WORKFLOW.md` | Branch strategy, remotes, subtree push, tagging |
| **Database Migrations** | `docs/10_operations/DATABASE_MIGRATIONS.md` | Prisma migration flow, schema sync, production safety |
| **iOS Release** | `docs/10_operations/RELEASE_IOS.md` | Fastlane setup, TestFlight upload, versioning, env config |
| **Git & Deploy Audit** | `docs/10_operations/GIT_AND_DEPLOY_AUDIT.md` | Current deploy-risk map, release assumptions, and operational source-of-truth notes |
| **TestFlight Guide** | `docs/10_operations/TESTFLIGHT_GUIDE.md` | Detailed App Store Connect + TestFlight setup |
| **UI PR Checklist** | `docs/10_operations/UI_PR_CHECKLIST.md` | Code review checklist for UI/UX PRs |
| **Figma Handoff** | `docs/10_operations/FIGMA_HANDOFF.md` | Design → code workflow: Figma conventions |
| **Figma Screen Inventory** | `docs/10_operations/FIGMA_SCREEN_INVENTORY.md` | Figma screen-to-source mapping |
| **Performance** | `docs/10_operations/PERFORMANCE.md` | How speed is measured: the server bench (`Server speed` workflow), `[perf]` and `[net]` lines in the app, what the numbers were on 2026-12-29 |
| **Progress Log** | `docs/10_operations/PROGRESS_LOG.md` | Historical engineering notebook from the original repo audit |

---

## Category 11: Archive

Superseded, legacy, or reference-only documents.

| Document | Location | Purpose |
|----------|----------|---------|
| **(All legacy docs)** | `docs/11_archive/` | Old versions of live docs, deprecated APIs, removed features, historical decisions |

---

## Quick Reference by Role

### For Backend Developers
1. Start with: **PROJECT_OVERVIEW.md** (tech stack, Prisma models)
2. Then read: **API_REFERENCE.md** (endpoints, schemas)
3. Reference: **BALANCE_CONSTANTS.md** (formulas), **SCHEMA_REFERENCE.md** (models), **BALANCE_CONSTANTS.md** (tuning)
4. Implement: Follow **DEVELOPMENT_RULES.md** (strict null checks, TypeScript)

### For Admin Panel Developers
1. Start with: **PROJECT_OVERVIEW.md** (tech stack and current admin/runtime overview)
2. Then read: **ADMIN_CAPABILITIES.md** (what each live page actually does)
3. Reference: **API_REFERENCE.md** for backend-owned routes and `wiki/features/*` for feature-specific runtime boundaries
4. Implement: Follow **DEVELOPMENT_RULES.md** (strict null checks, TypeScript, form validation)

### For iOS/SwiftUI Developers
1. Start with: **PROJECT_OVERVIEW.md** (tech stack and major iOS/runtime surface overview)
2. Then read: **SCREEN_INVENTORY.md** (all screens, states, navigation)
3. Reference: **DESIGN_SYSTEM.md** (tokens, buttons, spacing)
4. Implement: Follow **DEVELOPMENT_RULES.md** (Xcode project file, @MainActor, design system usage)
5. Design: **ART_STYLE_GUIDE.md**, **ASSET_PROMPTS_INDEX.md** (for imagery)

### For Game Designers / PMs
1. Start with: **PROJECT_OVERVIEW.md** (game systems summary)
2. Then read: **GAME_SYSTEMS.md** (detailed system descriptions)
3. Reference: **ECONOMY.md** (pricing, monetization), **BALANCE_CONSTANTS.md** (tuning parameters)
4. Analyze: **UX_AUDIT.md** (current state, improvement areas)

### For QA / Testers
1. Start with: **PROJECT_OVERVIEW.md** (overview)
2. Then read: **GAME_SYSTEMS.md** (mechanics to test)
3. Reference: **BALANCE_CONSTANTS.md** (expected values), **TESTFLIGHT_GUIDE.md** (how to get builds)
4. Use: **UI_PR_CHECKLIST.md** (testing criteria)

### For Admins / Operations
1. Start with: **PROJECT_OVERVIEW.md** (deployment/runtime overview)
2. Then read: **ADMIN_CAPABILITIES.md** (what the live dashboard can do today)
3. Reference: **DEPLOY.md**, **DATABASE_MIGRATIONS.md**, and **API_REFERENCE.md** for backend-owned operational steps
4. Use: **TESTFLIGHT_GUIDE.md** (iOS deployment)

---

## Search by Topic

### PvP Combat
- **PROJECT_OVERVIEW.md** — PvP system overview
- **GAME_SYSTEMS.md** — Combat mechanics detail
- **COMBAT.md** — Turn-by-turn flow, formulas
- **BALANCE_CONSTANTS.md** — Damage multipliers, crit rates

### Dungeons
- **PROJECT_OVERVIEW.md** — Dungeon system overview
- **GAME_SYSTEMS.md** — Difficulty, boss encounters, loot
- **BALANCE_CONSTANTS.md** — Boss HP, drop rates

### Skills & Passives
- **GAME_SYSTEMS.md** — Skill system, passive tree
- **BALANCE_CONSTANTS.md** — Damage scaling, cooldowns
- **PROGRESSION.md** — Skill unlock levels

### Equipment & Inventory
- **GAME_SYSTEMS.md** — Equipment system
- **BALANCE_CONSTANTS.md** — Item stat ranges
- **API_REFERENCE.md** — Equipment endpoints

### Economy (Gold, Gems, IAP)
- **ECONOMY.md** — Currency types, pricing, monetization
- **GAME_SYSTEMS.md** — Gold sinks/faucets, daily gem card
- **ADMIN_CAPABILITIES.md** — Economy review, offers, loot, live config, and IAP products surfaces
- **BALANCE_CONSTANTS.md** — Gold/gem reward formulas

### Cosmetics & Appearance
- **GAME_SYSTEMS.md** — Cosmetic types, pricing
- **ECONOMY.md** — Cosmetic pricing, IAP bundles

### Battle Pass & Seasons
- **GAME_SYSTEMS.md** — Battle pass mechanics
- **ECONOMY.md** — Pricing, premium tier benefits
- **ADMIN_CAPABILITIES.md** — Battle pass rewards and season-window admin surfaces

### Daily Systems (Quests, Login, Training)
- **GAME_SYSTEMS.md** — Daily quest types, daily login, training ground
- **BALANCE_CONSTANTS.md** — Quest XP/gold rewards

### Achievements
- **GAME_SYSTEMS.md** — Achievement system
- **ADMIN_CAPABILITIES.md** — Achievement definition and aggregate-stats surfaces

### Admin Panel
- **PROJECT_OVERVIEW.md** — admin surface overview
- **ADMIN_CAPABILITIES.md** — Detailed live page descriptions and capability boundaries

### Design System (iOS)
- **DESIGN_SYSTEM.md** — DarkFantasyTheme, ButtonStyles, LayoutConstants
- **DEVELOPMENT_RULES.md** — Design system usage rules

### iOS Screens & Navigation
- **SCREEN_INVENTORY.md** — live screen inventory and states
- **UX_AUDIT.md** — Current UX, issues, recommendations

### Push Notifications
- **GAME_SYSTEMS.md** — Push system overview
- **ADMIN_CAPABILITIES.md** — Push campaign sender and send-result review surface
- **API_REFERENCE.md** — Push endpoints

### Leaderboards
- **GAME_SYSTEMS.md** — Leaderboard system
- **API_REFERENCE.md** — Leaderboard endpoints

### Mail/Inbox
- **GAME_SYSTEMS.md** — Mail system
- **ADMIN_CAPABILITIES.md** — Mail composition and reward attachment surface

### World, Lore & Audio
- **WORLD_AND_LORE.md** — Setting, origins, classes, tone, locations, narrative approach
- **AUDIO_DESIGN.md** — Music, SFX, haptics, technical requirements

### Art & Asset Generation
- **ART_STYLE_GUIDE.md** — Art style rules
- **ASSET_PROMPTS_INDEX.md** — AI generation prompts

### Development Standards
- **DEVELOPMENT_RULES.md** — All coding/project rules
- **UI_UX_PRINCIPLES.md** — Product design rules

---

## Common Workflow Checklist

### "I need to add a new feature"
1. [ ] Read **PROJECT_OVERVIEW.md** to understand architecture
2. [ ] Check **GAME_SYSTEMS.md** for related mechanics
3. [ ] Read **BALANCE_CONSTANTS.md** for relevant formulas
4. [ ] Design screens using **DESIGN_SYSTEM.md** tokens
5. [ ] Follow **DEVELOPMENT_RULES.md** for implementation
6. [ ] Test against **BALANCE_CONSTANTS.md** expected values
7. [ ] Run **UI_PR_CHECKLIST.md** before submission

### "I need to balance a game constant"
1. [ ] Read **BALANCE_CONSTANTS.md** to find the value
2. [ ] Use **ADMIN_CAPABILITIES.md** to confirm whether the value is live-config-backed in admin
3. [ ] Check **BALANCE_CONSTANTS.md** for impact analysis
4. [ ] Edit via the live admin/config surface only if that constant is actually admin-backed; otherwise change the code/config source of truth
5. [ ] Test impact in staging

### "I'm adding a new item/skill/boss"
1. [ ] Review **PROJECT_OVERVIEW.md** schema (Item, Skill, DungeonBoss models)
2. [ ] Check **BALANCE_CONSTANTS.md** for stat ranges
3. [ ] Use **ADMIN_CAPABILITIES.md** to confirm whether creation happens in admin or in code/config
4. [ ] Update **ASSET_PROMPTS_INDEX.md** if adding art
5. [ ] Test in game

### "I need to design a new screen"
1. [ ] Read **UI_UX_PRINCIPLES.md** (3-second rule, one goal, no dead ends)
2. [ ] Check **SCREEN_INVENTORY.md** for similar screens
3. [ ] Use **DESIGN_SYSTEM.md** tokens (DarkFantasyTheme, ButtonStyles, LayoutConstants)
4. [ ] Follow **DEVELOPMENT_RULES.md** for iOS implementation
5. [ ] Run **UI_PR_CHECKLIST.md** before submission

### "I'm submitting an iOS build"
1. [ ] Follow **TESTFLIGHT_GUIDE.md** build process
2. [ ] Check **UI_PR_CHECKLIST.md** for quality gates
3. [ ] Verify design system compliance (**DESIGN_SYSTEM.md**)
4. [ ] Test all **SCREEN_INVENTORY.md** states

---

## NEW: Modular Documentation System (2026-03-26)

The documentation has been reorganized into a modular system. Key new files:

### Navigation Layer

| Document | Location | Purpose |
|----------|----------|---------|
| **Project Index** | `docs/PROJECT_INDEX.md` | Top-level `docs/` navigator; pair it with `wiki/index.md` for current audit reality |
| **Source of Truth** | `docs/SOURCE_OF_TRUTH.md` | Top-level source routing matrix; pair it with audited `wiki/` pages for current repo status |
| **Agent Loading Guide** | `docs/AGENT_LOADING_GUIDE.md` | Task-based doc loading guide for agents; not a replacement for current audit state |
| **Migration Plan** | `docs/MIGRATION_PLAN.md` | How the docs were reorganized, what's next |

### Modular Rules (`docs/rules/`)

| Rule File | Domain |
|-----------|--------|
| `rules-swift.md` | iOS / SwiftUI code |
| `rules-backend.md` | Backend / TypeScript |
| `rules-ui-design.md` | UI design system |
| `rules-combat-pvp.md` | Combat, PvP, Arena |
| `rules-economy.md` | Economy, Shop, IAP |
| `rules-admin.md` | Admin panel |
| `rules-db.md` | Database, Prisma |
| `rules-deploy.md` | Git, Deploy, CI/CD |
| `rules-audio.md` | Sound, Music, Haptics |
| `rules-art.md` | Art assets, Image gen |

All rules are mirrored to `.cursor/rules/*.mdc` for Cursor AI auto-loading.

### Feature Docs (`docs/features/`)

Per-feature documentation with overview, key files, API, UI states:
- `features/arena/ARENA_OVERVIEW.md` — PvP Arena, matchmaking, ELO, ranked battles
- `features/guild-hall/GUILD_HALL_OVERVIEW.md` — Secondary Guild Hall overview; live source-of-truth is `wiki/features/social.md`
- `features/shop/SHOP_OVERVIEW.md` — Item shop, offers, TOCTOU prevention
- `features/dungeons/DUNGEONS_OVERVIEW.md` — PvE dungeons, Dungeon Rush, difficulties
- `features/battle-pass/BATTLE_PASS_OVERVIEW.md` — Seasonal Battle Pass, free+premium tiers
- `features/daily-systems/DAILY_SYSTEMS_OVERVIEW.md` — Daily Login + Daily Quests
- `features/achievements/ACHIEVEMENTS_OVERVIEW.md` — 3 categories, 18 achievements, tracking
- `features/inventory/INVENTORY_OVERVIEW.md` — Items, equipment, slots, ItemCardView
- `features/combat/COMBAT_OVERVIEW.md` — Turn-based combat engine, VFX, damage system
- `features/gold-mine/GOLD_MINE_OVERVIEW.md` — Idle gold production, slots, boost
- `features/minigames/MINIGAMES_OVERVIEW.md` — Shell Game, Fortune Wheel
- `features/social/SOCIAL_OVERVIEW.md` — Secondary social overview; live source-of-truth is `wiki/features/social.md`

### Templates (`docs/templates/`)

| Template | Use for |
|----------|---------|
| `TEMPLATE_FEATURE.md` | New feature documentation |
| `TEMPLATE_SCREEN.md` | New screen documentation |
| `TEMPLATE_API_MODULE.md` | New API module documentation |
| `TEMPLATE_RULE.md` | New rule file |

### Skill: Doc Keeper

`.claude/skills/doc-keeper/SKILL.md` — Audit, create, and navigate documentation. Trigger: "doc keeper", "doc audit", "обнови документацию".

---

## Document Metadata

| Attribute | Value |
|-----------|-------|
| **Total Active Docs** | Use this index plus the wiki inventory for current counts |
| **Total Archive Docs** | [See `docs/11_archive/`] |
| **Last Full Sync** | 2026-04-16 |
| **Created By** | Engineering Team |
| **Maintained By** | Doc Keeper skill (`.claude/skills/doc-keeper/`) |

---

## How to Update This Index

1. **Add a new doc**: Create it in the appropriate folder (feature → `docs/features/`, rule → `docs/rules/`)
2. **Use templates**: Copy from `docs/templates/` for consistent formatting
3. **Update PROJECT_INDEX.md**: Add link if it's a new category/domain
4. **Update this file**: Add row to the relevant category table
5. **Mirror rules**: If adding a rule, copy to `.cursor/rules/` as `.mdc`
6. **Run doc-keeper audit**: Periodically verify freshness and completeness
7. **Commit** with message: "docs: add/update [doc name]"

---

*End of Index.*
