# Hexbound — Screen Inventory (Source of Truth)

*Derived from iOS app code. Updated: 2026-04-20*

This page is a coded screen map of the iOS app. Use it together with `wiki/`, `AppRouter`, and the live screen files when validating current navigation or design coverage.

## Summary

**Coverage**: broad SwiftUI screen inventory across auth, hub, arena, combat, inventory, shop, dungeons, minigames, progression, social, settings, tutorial, and debug surfaces
**Architecture**: NavigationStack + AppRouter enum routing (28 routes, 3 bottom tabs: Hub, Arena, Hero)
**Pattern**: @MainActor @Observable ViewModels
**Figma Screens file**: [Hexbound-Design](https://www.figma.com/design/PalemJ36B97ZdC0cd8jzv4/Hexbound-Design) — treat the coverage notes below as a point-in-time snapshot, not a guaranteed live parity claim

---

## Auth Flow

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Welcome | `WelcomeView.swift`, `Views/Auth/Title/` | launch (intro + loader), first visit, guest back, account back, PLAY busy; sheet: ways, waiting for Apple / Google, email log in / new account, lost password, link sent; notices: offline, server, limit, signed out, banned, refused, taken, no hero | Title screen on the Metal scene (`TitleScene`), 2026-12-27. Also the cold-launch screen — there is no separate splash (`BootStage`, 2026-10-16) |
| Way in as a page | `AuthView.swift` | the title's sheet over the scene; a guest binds here, conflict with another hero | Opened from the gate and Settings. `LoginView.swift` holds only the kit's fields |
| Opening film | `IntroFilmView.swift` | playing, sound off (captions), skipped, failed to load (goes on) | "The Throw", 55 s, once before the first hero, sound switch and Skip (2026-12-23); replaced the comic `OnboardingCinematicView` |
| Character Creation | `OnboardingDetailView.swift` | name, class, origin, gender, appearance | New character setup (multi-step: NameStepView → ClassSelectionStepView → AppearanceStepView) |
| Email Confirmation | `EmailConfirmationView.swift` | waiting, confirmed, error | Email verification |
| Upgrade Guest | `UpgradeGuestView.swift` | default, loading, error | Guest → full account conversion |

## Hub / Home

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Hub | `HubView.swift` | default, loading | Main home: stamina bar, character card, city map, floating buttons |
| Hero Detail | `HeroDetailView.swift` | INVENTORY tab, STATUS tab, TALENTS tab, DICE tab, stat points banner | Character equipment (INVENTORY tab via `IntegratedCharacterCard`), Repair Equipment widget (mass repair all damaged equipped items), stats & stat allocation (STATUS tab), stance display |
| Talents tab | `TalentsTabView.swift` | tree, node card (talent / locked + path / rune / keystone / ultimate), staged dock, TALENTS FORGED toast, BUILD sheet, ? sheet, loading, load failed | Forged talent tree (2026-12-18): LEARN stages, APPLY forges; the tab owns the space under the tabs so the card and APPLY stay on screen |
| Living City | `City/LivingCityView.swift` | default, note, locked place, Reduce Motion | The hub's painted city: buildings, people, five weathers (2026-12-23) |
| City Building | `CityBuildingView.swift` | default | Individual building on city map (with `CityBuildingConfig`, `CityBuildingLabel`) |
| Stance Selector | `StanceSelectorDetailView.swift` | default | Combat stance (attack/defense zone) selection |

## Arena / PvP

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Arena | `ArenaDetailView.swift` | hero widget, compact rating summary, stance CTA, opponents/revenge/history tabs; loading, empty, list | PvP opponent selection |
| Arena Carousel | `ArenaCarouselView.swift` | default | Swipeable opponent carousel |
| Arena Comparison | `ArenaComparisonSheet.swift` | default | Stat comparison vs opponent |
| Opponent Card | `OpponentCardView.swift` | default, pressed, fighting | Opponent card with fight button |
| Arena Opponent Card | `ArenaOpponentCard.swift` | default | Arena-specific opponent card variant |

## Combat (+ VFX system)

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Combat | `CombatDetailView.swift` | intro, active, victory, defeat | Active combat with log and VFX |
| Combat Result | `CombatResultDetailView.swift` | win, loss | Victory/defeat summary with loot |
| Loot | `LootDetailView.swift` | default, empty | Item rewards display |
| VFX Overlay | `CombatVFXOverlay.swift` | — | Particle effects during combat |

### VFX Sub-system (`Views/Combat/VFX/`)
| File | Purpose |
|------|---------|
| `CombatVFXEffect.swift` | Effect type definitions |
| `CombatVFXManager.swift` | Effect queue & orchestration |
| `CombatVFXOverlay.swift` | Overlay rendering layer |
| `DamageHitEffects.swift` | Damage/hit visual effects |
| `DodgeMissBlock.swift` | Dodge, miss, block animations |
| `HealEffect.swift` | Heal animation |
| `StatusVFXEffects.swift` | Status effect visuals (poison, stun, etc.) |

## Inventory

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Inventory | `InventoryViewModel.swift` | equipment, consumables tabs; loading, empty, search | Item management |
| Item Detail | `ItemDetailSheet.swift` | inventory, shop, stash-withdraw, opponent-view; broken durability | Compact card (72px icon, inline rarity label, meta, class/level gate) + effect pills + flavor + stat chips + twin meters (Durability \| Upgrade) + contextual primary CTA + 3-up secondary row |

## Shop

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Shop | `ShopDetailView.swift` | equipment, consumables, premium tabs | Purchase items/consumables |
| Shop Offer Banner | `ShopOfferBannerView.swift` | default, active, expired | Limited-time offer banners (daily deal, flash sale) |
| Currency Purchase | `CurrencyPurchaseView.swift` | The Hoard (painted shelves) | Goblin shop: every IAP on a shelf, `Views/Shop/Hoard/` |
| Premium Purchase | `PremiumPurchaseView.swift` | default, no price, purchasing, failed, success | Monthly pass: gems, three bonuses, pinned buy button |

### Shop Sub-components
| File | Purpose |
|------|---------|
| `ItemCardView.swift` | Unified item card (shop/inventory/loot contexts) |

## Dungeons

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Open World | `OpenWorldView.swift` | arrival, dungeon card (open / closed / cleared), spot card, dragon card, whole world, mist lifting, error | Pick a dungeon on one painted land you drag in every direction; the dragon's cave in the corner opens his lair; City button |
| The Dragon's Lair | `DragonLairView.swift` | waking, fight loop, lore panel, Reduce Motion (still) | The last boss, coming soon: a picture and his lore, nothing to play |
| Skargath's lair (the raid) | `SkargathRaidView.swift` | curtain, grate, lock, circle, fight, spoils, burning hand, no word from the server | The raid with three shades, a page in `Resources/SkargathRaid`. Debug builds; the store build shows the row above |
| Dungeon Info | `DungeonInfoSheet.swift` | default | Dungeon details sheet (facts, boss lairs, loot; the lore opens in the Library) |
| Dungeon Room | `DungeonRoomDetailView.swift` | room, boss, loot | Room-by-room progression |
| Boss Detail | `BossDetailSheet.swift` | default | Boss stats, abilities, lore |
| Dungeon Victory | `DungeonVictoryView.swift` | default | Victory with loot display |
| Dungeon Defeat | `DungeonDefeatView.swift` | default | Defeat screen with retry option |
| Loot Preview | `LootPreviewSheet.swift` | default | Pre-battle loot preview sheet |

## Minigames

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Gold Mine | `GoldMineDetailView.swift` | idle, mining, ready, collecting | Passive gold generation |
| Shell Game | `ShellGameDetailView.swift` | betting, playing, result | 3-cup guessing game |
| Dungeon Rush — The Descent | `DescentDetailView.swift` | intro, depth card, fork, combat, spoils, chest, event, camp, merchant, relic, depth cleared, result; map + bag sheets | Fork-and-choice descent, 3 depths (v2, 2026-10-17; v1 `DungeonRushDetailView` unrouted) |
| Tavern | `TavernDetailView.swift` | default | Tavern activity hub |
| Tavern cellar | `FaceDoorCellarView.swift` | well, nest (`KnotNestView`) | Quest "The door with a face": the forty-second well, the Knot, its nest by torch |
| The door | `FaceDoorView.swift` | no jaw, jaw in hand, open | Stands in for the Descent's intro until the quest is done |
| Fortune Wheel | `FortuneWheelDetailView.swift` | betting, spinning, result | Fortune wheel minigame |

## Quests & Progression

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Library with Daily Quests | `DailyQuestsDetailView.swift` | room, book at "Today", paid board | The Library as a screen; the day's quests are a sheet of the quest book (`QuestTodayPage.swift`) |
| Daily Login | `DailyLoginDetailView.swift` | default, claiming | Streak reward calendar |
| Daily Login Popup | `DailyLoginPopupView.swift` | default, claiming, claimed | Auto-popup on login with streak animation |
| Achievements | `AchievementsDetailView.swift` | loading, list | Achievement list + claim |
| Achievement Card | `AchievementCardView.swift` | locked, in-progress, claimable, claimed | Individual achievement row |
| Battle Pass | `BattlePassDetailView.swift` | free, premium tracks | Seasonal reward tree (with `BPRewardNodeView` nodes) |
| Season Summary | `SeasonSummaryModalView.swift` | default | End-of-season stats recap |

## Leaderboard & Social

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Leaderboard | `LeaderboardDetailView.swift` | rating, level, gold tabs | Global rankings (with `LeaderboardRowView` rows) |
| Leaderboard Player Detail | `LeaderboardPlayerDetailSheet.swift` | default | Player profile sheet from leaderboard |
| Inbox | `InboxDetailView.swift` | loading, list, empty, detail | Mail messages (with `InboxRowView` rows) |
| Guild Hall | `GuildHallDetailView.swift` | default, loading | Social hub: allies, scrolls, duels |

## Settings & Profile

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Settings | `SettingsDetailView.swift` | Profile / Game / Sound / Graphics; language, friends, help, developer; log out and delete questions; guest; notifications blocked in iOS | The alchemical machine (2026-12-26) |
| Appearance Editor | `AppearanceEditorDetailView.swift` | default | Skin/avatar customization |
| Character Profile | `CharacterProfileView.swift`, `RivalStatus.swift` | HERO tab, STATUS tab, loading, load failed, own profile (no dock) | Another player on the hero screen's pieces: doll card with his hall, frame and gear; arena, stats against yours, derived; ally / message / challenge (2026-12-24) |
| Session Summary | `SessionSummaryView.swift` | default | End-of-session stats recap |

## Tutorial

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Tutorial | `TutorialView.swift` | step-by-step | Guided onboarding tutorial with NPC guide |

## Debug Only

| Screen | View File | States | Purpose |
|--------|-----------|--------|---------|
| Screen Catalog | `ScreenCatalogView.swift` | — | Nav to all screens (dev) |
| Design System Preview | `DesignSystemPreview.swift` | — | Color + component showcase |

---

## Reusable Components (`Views/Components/`)

| Component | File | Purpose |
|-----------|------|---------|
| `ActiveQuestBanner` | `ActiveQuestBanner.swift` | Quest type indicators in Hub |
| `AvatarImageView` | `AvatarImageView.swift` | Character avatar with async loading + caching |
| `BattleResultCardView` | `BattleResultCardView.swift` | Combat result summary card (win/loss/rewards) |
| `CurrencyDisplay` | `CurrencyDisplay.swift` | Gold/gems price or reward with icon |
| `GuestGateView` | `GuestGateView.swift` | Full-screen guest upgrade prompt |
| `GuestNudgeBanner` | `GuestNudgeBanner.swift` | Inline banner prompting guest → full account |
| `HPBarView` / `ForgedHPBar` | `HPBarView.swift` | Painted forged HP bars (hero / foe / boss / compact) with fight effects and `HPStatusBadges` |
| `ItemImageView` | `ItemImageView.swift` | Item icon with rarity-colored border |
| `LevelUpModalView` | `LevelUpModalView.swift` | Level-up celebration modal |
| `LoadingOverlay` | `LoadingOverlay.swift` | Fullscreen loading spinner |
| `OfflineBannerView` | `OfflineBannerView.swift` | Network status indicator banner |
| `ScreenLayout` | `ScreenLayout.swift` | Standard screen wrapper (also contains `HubLogoButton`) |
| `SkeletonViews` | `SkeletonViews.swift` | Loading placeholder cards |
| `StaminaBarView` | `StaminaBarView.swift` | Stamina bar with recovery timer |
| `TabSwitcher` | `TabSwitcher.swift` | Multi-tab segment selector |
| `ToastOverlayView` | `ToastOverlayView.swift` | Holds the notification ribbon at the root (`HeraldRibbonView`, drops from under the header; 8 `ToastType`s) |
| `CurrencyFlightOverlay` | `CurrencyFlightOverlay.swift` | Coins flying to and from the wallet, "+75", "NEED 320 MORE" (root overlay) |
| `HeroPurse`, `MedallionCounter` | `WalletCounter.swift` | What the hero has: the header's gold and gems counters on screens without the header |
| `VictoryParticlesView` | `VictoryParticlesView.swift` | Particle confetti for victory screens |

### Theme-Level Components (`Theme/CardStyles.swift`)

| Component | Purpose |
|-----------|---------|
| `panelCard()` | View modifier — styled card with padding/border/shadow |
| `GoldDivider()` | Ornamental gold separator line |

### Embedded Components (not separate files)

| Component | Location | Purpose |
|-----------|----------|---------|
| `FloatingActionIcon` | `HubView.swift` | Round floating button with badge (shop, mail, etc.) |
| `HubLogoButton` | `ScreenLayout.swift` | Custom logo navigation button |
| `HubCharacterCard` | `HubCharacterCard.swift` | Hub character summary card |
| `ItemCardView` | `ItemCardView.swift` | Unified item card (inventory/shop/loot) |
| `NPCGuideWidget` | `NPCGuideWidget.swift` | A coach with one button in the one NPC bubble (`NPCSpeech.swift`, 2026-12-27) + mini button |
| `IntegratedCharacterCard` | `IntegratedCharacterCard.swift` | Shared hero/opponent equipment grid with portrait |
| `UnifiedHeroWidget` | `UnifiedHeroWidget.swift` | Compact hero HP/XP/Stamina widget |
| `PvPStatsWidget` | `PvPStatsWidget.swift` | Arena stats summary widget |
| `InlineFeedback` | `InlineFeedback.swift` | Floating text, flash border, checkmark feedback |
| `WidgetPill` | `WidgetPill.swift` | Hub navigation pills |
| `CardLevelBadge` | `CardLevelBadge.swift` | Level badge overlay on cards |
| `GlassStatPill` | `GlassStatPill.swift` | Glass morphism stat indicator |
| `ClassTagView` | `ClassTagView.swift` | Character class tag badge |
| `StatPointsBadge` | `StatPointsBadge.swift` | Available stat points indicator |
| `OrnamentalTitle` | `OrnamentalTitle.swift` | Screen/section title with ornaments |
| `EventBannerView` | `EventBannerView.swift` | Limited-time event banner |
| `LowHPPotionBanner` | `LowHPPotionBanner.swift` | Low HP warning with potion CTA |
| `SessionExpiredModalView` | `SessionExpiredModalView.swift` | Session timeout modal |

---

## Figma Screen Coverage (Snapshot Gap Analysis)

*Updated: 2026-04-20*

The lists below are useful as a design-gap working snapshot, but they should be revalidated against the current Figma file and live app navigation before they are treated as release truth.

**Screens mapped in the Figma Screens file at the time of this snapshot:** Hub, Arena, Hero Detail, Dungeon Select, Dungeon Room, Dungeon Victory, Tavern, Gold Mine, Dungeon Rush, Combat Active, Combat Result Victory/Defeat, Shop, Inventory, Inventory Empty, Daily Quests, Daily Quests Empty, Daily Login, Achievements, Battle Pass, Leaderboard, Leaderboard Player Detail, Leaderboard Loading, Character Creation, Character Profile, Appearance Editor, Stance Selector, Fortune Wheel, Shell Game, Top Bar, Item Detail Sheet, Dungeon Info Sheet, Level Up Modal, Guest Gate, Session Expired, Arena Comparison, Currency Purchase, Rank Up Ceremony, Welcome, Login, Register, Email Confirmation, Upgrade Guest, Arena Loading, Shop Loading, Server Error.

**Screens still called out as missing from the Figma Screens file in this snapshot:**

| Priority | Screen | Swift File | Notes |
|----------|--------|-----------|-------|
| P0 | Guild Hall | `GuildHallDetailView.swift` | New feature, needs full design |
| P0 | Tutorial | `TutorialView.swift` | Onboarding flow, critical for new users |
| P0 | Settings | `SettingsDetailView.swift` | Standard screen, straightforward |
| P0 | Inbox Detail | `InboxDetailView.swift` | Mail system UI |
| P1 | Session Summary | `SessionSummaryView.swift` | End-of-session recap |
| P1 | Loot (Combat) | `LootDetailView.swift` | Post-combat reward display |
| P1 | Open World | `OpenWorldView.swift` | Dungeon selection |
| P1 | Dungeon Defeat | `DungeonDefeatView.swift` | Defeat + retry screen |
| P1 | Premium Purchase | `PremiumPurchaseView.swift` | IAP cosmetics store |
| P1 | Boss Detail | `BossDetailSheet.swift` | Boss info sheet |
| P1 | Loot Preview | `LootPreviewSheet.swift` | Pre-battle loot preview |
| P2 | Living City | `City/LivingCityView.swift` | The hub's painted city (interactive) |
| P2 | Daily Login Popup | `DailyLoginPopupView.swift` | Auto-popup variant |
| P2 | Season Summary | `SeasonSummaryModalView.swift` | End-of-season modal |
