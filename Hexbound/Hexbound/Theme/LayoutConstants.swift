import Foundation

enum LayoutConstants {

    // ╔══════════════════════════════════════════════════════════╗
    // ║  BASE SCALES — the only "real" values in the system     ║
    // ║  Everything below either IS a scale token or aliases    ║
    // ║  one. Never add a raw number — snap to scale.           ║
    // ╚══════════════════════════════════════════════════════════╝

    // MARK: - Spacing Scale (4px grid)

    static let space2XS: CGFloat = 2   // Micro gaps, inline icon offsets
    static let spaceXS: CGFloat = 4    // Badge padding, tight groups
    static let spaceSM: CGFloat = 8    // Card internal gaps, filter tag gaps
    static let spaceMS: CGFloat = 12   // Compact element padding, zone indicators
    static let spaceMD: CGFloat = 16   // Standard padding, section gaps
    static let spaceLG: CGFloat = 24   // Section separation
    static let spaceXL: CGFloat = 32   // Screen section breaks
    static let space2XL: CGFloat = 48  // Hero areas, dramatic spacing

    // MARK: - Radius Scale (4px grid)

    static let radiusXS: CGFloat = 3       // Micro: progress bars, tiny indicators
    static let radiusSM: CGFloat = 6       // Small: badges, stat bars, tag chips
    static let radiusMD: CGFloat = 8       // Medium: buttons, panels, pills, inputs
    static let radiusLG: CGFloat = 12      // Large: cards, widgets
    static let radiusXL: CGFloat = 16      // Extra-large: modals, featured cards
    static let radius2XL: CGFloat = 22     // Capsule-like: auth inputs, large CTAs

    // MARK: - Icon Size Scale

    static let iconXS: CGFloat = 12       // Micro icons (status dots, inline indicators)
    static let iconSM: CGFloat = 16       // Small icons (pill icons, badge icons)
    static let iconMD: CGFloat = 20       // Medium icons (list row icons, nav icons)
    static let iconLG: CGFloat = 24       // Large icons (action icons, toolbar)
    static let iconXL: CGFloat = 32       // Extra-large (empty state, fallback)
    static let icon2XL: CGFloat = 48      // Hero icons (empty state, celebration)
    static let icon3XL: CGFloat = 56      // Reward row icons (Victory rewards)

    // MARK: - Typography Sizes

    static let textHero: CGFloat = 64          // Level up number, celebration
    static let textCelebration: CGFloat = 44   // Level up subtitle, victory
    static let textCinematic: CGFloat = 40     // Full-screen ceremonies
    static let textScreen: CGFloat = 28        // Screen titles (Oswald)
    static let textSection: CGFloat = 22       // Sub-section headers (Oswald)
    static let textCard: CGFloat = 18          // Card headers (Oswald)
    static let textButton: CGFloat = 18        // Button text (Oswald)
    static let textBody: CGFloat = 16          // Body text (Inter)
    static let textLabel: CGFloat = 16         // Labels — minimum 16px rule
    static let textCaption: CGFloat = 16       // Captions — minimum 16px rule
    static let textBadge: CGFloat = 16         // Badges — minimum 16px rule

    // MARK: - Touch Targets (Apple HIG)

    static let touchMin: CGFloat = 48          // Minimum tappable area
    static let touchComfortable: CGFloat = 56  // Comfortable tappable area

    // ╔══════════════════════════════════════════════════════════╗
    // ║  SEMANTIC ALIASES — named references to base scales     ║
    // ║  Use these for readability; they all resolve to a       ║
    // ║  scale token above. Comment shows which one.            ║
    // ╚══════════════════════════════════════════════════════════╝

    // MARK: - Screen Layout

    static let screenPadding: CGFloat = spaceMD        // 16 — horizontal content inset
    static let screenTopGap: CGFloat = spaceMD         // 16 — gap below header
    static let safeAreaTop: CGFloat = 59               // iOS Dynamic Island (device-specific)
    static let safeAreaBottom: CGFloat = 34             // iOS Home indicator (device-specific)
    static let sectionGap: CGFloat = spaceMD           // 16 — main VStack spacing

    // MARK: - Buttons (semantic → scale)

    static let buttonHeightLG: CGFloat = touchComfortable  // 56 — Primary CTA
    static let buttonHeightMD: CGFloat = touchComfortable   // 56 — Unified: all full-width buttons same height as Primary
    static let buttonHeightSM: CGFloat = 36                // Tertiary, filter tags
    static let buttonPaddingH: CGFloat = spaceLG           // 24 — horizontal padding inside buttons
    static let buttonRadius: CGFloat = radiusMD            // 8
    static let buttonRadiusLG: CGFloat = 14                // Fight / boss card buttons (between radiusLG and radiusXL)

    // MARK: - Cards (semantic → scale)

    static let cardPadding: CGFloat = spaceMD              // 16
    static let cardRadius: CGFloat = radiusLG              // 12
    static let panelRadius: CGFloat = radiusMD             // 8
    static let modalRadius: CGFloat = radiusXL             // 16

    // MARK: - Inputs

    static let inputHeight: CGFloat = 52                   // Between touchMin and touchComfortable
    static let inputRadius: CGFloat = radiusMD             // 8

    // MARK: - Navigation

    static let bottomNavHeight: CGFloat = 64
    static let navButtonHeight: CGFloat = 72
    static let tabSwitcherPaddingV: CGFloat = spaceSM      // 8

    // MARK: - Grid Layouts

    static let inventoryCols = 4
    static let inventoryGap: CGFloat = spaceSM             // 8
    /// Between rows of painted slots (the bag, the stash): an epic's horns or a
    /// legendary's wings rise above a cell and a level tab hangs below one — the
    /// row gap holds both, so no frame is ever covered by its neighbour.
    static let inventoryRowGap: CGFloat = spaceMS          // 12
    static let shopCols = 4
    static let shopGap: CGFloat = spaceSM                  // 8 — unified with inventory
    /// Canonical size for a single item-card tile in any fixed-width context
    /// (modals, preview rows, quest reward cells, BP nodes, loot tiles).
    /// Matches the rendered grid size for inventory/shop/stash on iPhone SE,
    /// keeps visual rhythm consistent across all contexts.
    static let itemCardSize: CGFloat = 80
    static let equipmentCols = 3
    static let equipmentGap: CGFloat = spaceMS             // 12
    static let classGridCols = 2
    static let classGridGap: CGFloat = spaceMS             // 12
    static let navGridCols = 2
    static let navGridGap: CGFloat = spaceMS               // 12

    // MARK: - Avatar Rings (Hub character card)

    static let avatarInnerSize: CGFloat = 64               // Avatar image inside XP ring

    // MARK: - Banner

    static let bannerPadding: CGFloat = 14                 // Off-grid: compact exception

    // ╔══════════════════════════════════════════════════════════╗
    // ║  COMPONENT TOKENS — used in ≥2 files, justified by     ║
    // ║  needing a value that doesn't exist in base scale.      ║
    // ╚══════════════════════════════════════════════════════════╝

    // MARK: - Hero Integrated Card

    static let heroSlotGap: CGFloat = spaceMS              // 12
    static let heroSlotRadius: CGFloat = radiusLG          // 12 — same as cardRadius
    static let heroBarHeight: CGFloat = 28                 // HP bar with text inside (unique)
    static let heroBarXpHeight: CGFloat = 24               // XP bar with text inside (unique)
    static let heroBarRadius: CGFloat = radiusXS + 1       // 4 — micro bar radius
    static let heroBarFont: CGFloat = 13                   // Text inside bars (unique, readability)
    static let heroPortraitNameFont: CGFloat = spaceMD     // 16 — name overlay on portrait
    // The hero in his portrait frame (2026-12-18). The window is the frame's opening the figure stands in.
    static let heroFrameWindow: CGFloat = 0.70             // window width ÷ the portrait cell's width
    static let heroFrameWindowAspect: CGFloat = 1.14       // every frame's window: height ÷ width
    static let heroFrameHeadroom: CGFloat = 0.36           // room above the window for the crest, ÷ window width
    static let heroFrameSeal: CGFloat = 0.34               // the level seal ÷ window width
    static let heroFrameStud: CGFloat = 0.27               // the class stud ÷ window width
    static let heroFrameRibbonOverlap: CGFloat = 12        // how far the name ribbon climbs onto the frame's foot
    static let heroFrameXpBar: CGFloat = 14                // the XP bar under the class line

    // MARK: - Notifications (2026-12-18)
    static let heraldRibbonTop: CGFloat = 48               // the ribbon hangs just under a 44 pt header
    static let heraldRibbonMaxWidth: CGFloat = 430         // and never grows wider than a phone

    // MARK: - Card Portrait System (unified aspect ratio — all portrait cards)

    /// Aspect ratio for all portrait cards (Arena, Boss, Hero selection).
    /// height = width × cardAspectRatio
    /// Changed from 1.4 → 1.55 per Card Audit v4 (2026-04-10)
    static let cardAspectRatio: CGFloat = 1.55

    /// LVL badge size for portrait cards (Arena, Hero) — 38pt circle
    static let cardLvlBadgeSize: CGFloat = 38

    // MARK: - Arena Opponent Card

    static let arenaCardRadius: CGFloat = radiusXL         // 16
    static let arenaCardPadding: CGFloat = 14              // Off-grid: visual density
    static let arenaCardGap: CGFloat = spaceMD             // 16
    static let arenaNameFont: CGFloat = spaceMD            // 16 — strong player name
    static let arenaDifficultyFont: CGFloat = 11           // Difficulty badge (unique, small)
    static let arenaGlowRadius: CGFloat = radiusLG         // 12 — animated border glow

    // MARK: - Pill System (WidgetPill)

    static let pillHeight: CGFloat = touchMin - 4          // 44 — Apple HIG touch target
    static let pillRadius: CGFloat = radiusLG              // 12
    static let pillPaddingH: CGFloat = spaceMD             // 16
    static let pillIconSize: CGFloat = iconSM              // 16
    static let pillGap: CGFloat = spaceSM                  // 8
    static let pillFont: CGFloat = 14                      // Comfortable reading (unique)
    static let pillCountFont: CGFloat = 12                 // Count badge font (unique)
    static let pillSpacing: CGFloat = spaceSM              // 8 — gap between pills

    // MARK: - Unified Hero Widget

    static let widgetPadding: CGFloat = spaceMS            // 12 — vertical padding
    static let widgetPaddingH: CGFloat = spaceMD           // 16 — horizontal padding
    static let widgetRadius: CGFloat = radiusLG            // 12 — card radius
    static let widgetMinHeight: CGFloat = 80               // Unique: min height (10×8 grid)
    static let widgetGap: CGFloat = spaceMS                // 12 — gap between columns
    static let widgetRowGap: CGFloat = spaceXS             // 4 — gap between rows
    static let widgetAvatarFullSize: CGFloat = 72          // Full-height avatar (unique)
    static let widgetXpRingInset: CGFloat = spaceXS        // 4 — SVG offset from avatar edge
    static let widgetLevelBadgeFont: CGFloat = 11          // Matches textBadge design token
    static let widgetBarHeight: CGFloat = 26               // HP/Stamina bars with text (unique)
    static let widgetBarRadius: CGFloat = radiusSM         // 6
    static let widgetBarFont: CGFloat = 13                 // Text inside bars (same as heroBarFont)
    static let widgetAvatarRadius: CGFloat = radiusMD      // 8 — rounded square corners
    static let widgetXpRingWidth: CGFloat = 3              // Stroke width for XP border (unique)

    // MARK: - Hub Hero Medallion (2026-12-16)

    static let medallionSize: CGFloat = 88                 // Medallion diameter (unique)
    static let medallionRingWidth: CGFloat = 6             // XP ring stroke
    static let medallionShieldWidth: CGFloat = 44          // Level shield under the medallion
    static let medallionShieldHeight: CGFloat = 30
    static let medallionShieldOverhang: CGFloat = 14       // How far the shield hangs below the ring
    static let medallionPipSize: CGFloat = 26              // Stat points dot (min width/height)
    static let medallionPlaceWidth: CGFloat = 80            // "City" / "Map" under the medallion on the hero's screen
    static let medallionPlaceHeight: CGFloat = 28
    static let medallionChipHeight: CGFloat = 30           // Gold / gems / stamina chips (smoke plates)
    static let medallionChipIcon: CGFloat = 32             // Taller than the plate on purpose
    static let medallionChipIconOverhang: CGFloat = 11     // How far the icon hangs past the plate's left end
    static let medallionChipTrailing: CGFloat = 11         // From the number to the plate's right end
    static let medallionChipAloneWidth: CGFloat = 104
    static let medallionChipMinWidth: CGFloat = 60         // Two plate heights: caps and a middle, never the square plate
    /// Hub: the shade under the status bar and the hero's plate.
    static let hubSceneFade: CGFloat = 190

    // MARK: - NPC Guide Widget

    static let npcAvatarSize: CGFloat = 256                // Full NPC portrait (Figma: NPC Avatar size-[256px])
    static let npcAvatarOffset: CGFloat = -140             // Shift avatar up (Figma: VStack mb-[-40px] → ZStack equivalent)
    static let npcBarHeight: CGFloat = 90                  // Fixed speech bar height (unique)
    static let npcBarRadius: CGFloat = radiusLG            // 12
    static let npcBarPaddingH: CGFloat = spaceMD           // 16
    static let npcBarPaddingV: CGFloat = spaceMS           // 12
    static let npcOuterPadding: CGFloat = spaceMD          // 16

    // The NPCs' bubble (2026-12-27), `.npcBubble(...)`
    static let npcBubblePadH: CGFloat = 20                 // Inside the panel's rail and its gold hairline
    static let npcBubblePad: CGFloat = 18                  // Top and bottom
    static let npcBubblePadNamed: CGFloat = 26             // Under the name, over the step rivets
    static let npcBubbleTail = CGSize(width: 44, height: 28)
    static let npcBubbleTailOut: CGFloat = 20              // The rest of the tail lies over the rail
    static let npcNamePlateHeight: CGFloat = 34            // Half of it above the bubble

    // A hero's shout in the duel (2026-12-30), `HeroCryBubble`: the same panel, small
    static let cryPadH: CGFloat = 15
    static let cryPadV: CGFloat = 12
    static let cryRow: CGFloat = 21                        // From a row of 16 pt capitals to the next
    static let cryRise: CGFloat = 15                       // From the top of the words' room to the first row's foot
    static let cryTail: CGFloat = 0.78                     // As a share of an NPC's
    static let cryDrop: CGFloat = 7                        // A word comes down from here
    static let cryStain: CGFloat = 50                      // The blow's blood on the panel's corner
    static let cryStainCrit: CGFloat = 66
    // How far everything shakes at his loudest, from end to end
    static let cryShake: CGFloat = 5.5                     // The bubble
    static let cryShakeWord: CGFloat = 2.4                 // Each word in it
    static let cryShakeFace: CGFloat = 4                   // His portrait, and how far he throws himself
    static let cryLunge: CGFloat = 4

    // (Legacy merchant aliases removed — migrated to npc*/touchComfortable tokens)

    // MARK: - Package Cards (Currency Purchase)

    static let packageCardMinHeight: CGFloat = 96          // Unique: visual weight
    static let packageAmountFont: CGFloat = textSection     // 22
    static let packageBestValueAmountFont: CGFloat = 26    // Unique: best value emphasis

    // MARK: - Gold Mine (Mine Slot Cards, Shaft Picker, Mini-Game)

    static let mineThumbnailSize: CGFloat = 52              // Mine slot thumbnail in card header
    static let mineShaftThumbSM: CGFloat = 56               // Active shaft banner thumb
    static let mineShaftThumbMD: CGFloat = 64               // Shaft picker row thumb
    static let mineShaftThumbLG: CGFloat = 140              // Shaft cleared celebration thumb
    static let mineProgressHeight: CGFloat = 10             // Mining / shaft progress bar height (matches XPBarView.compact) — used for both collapsed and expanded mine cards
    static let mineCapBarHeight: CGFloat = 8                // Mini-game cap meter bar height
    static let mineResultIconSize: CGFloat = iconMD         // 20 — result row icon
    static let mineLoaderHeight: CGFloat = 34               // Spinner height in action slot

    // MARK: - Layout Insets (safe area + navigation offsets)

    static let barInternalPadding: CGFloat = 1             // Pixel-precise internal padding for progress bars
    static let editorBottomInset: CGFloat = 140            // Clearance above bottom toolbar in editor views
    static let combatVsTopInset: CGFloat = 90              // VS label positioning in combat view
    static let authBottomInset: CGFloat = 60               // Bottom padding in auth screens
    static let bannerTopInset: CGFloat = 94                // Status bar (50) + nav bar (44) for overlays
    static let cinematicPaddingH: CGFloat = 40             // Horizontal padding for cinematic ceremonies
}

// MARK: - Item cards (2026-12-18)
//
// `ItemModalCard`: the painted frames are drawn for a 370 pt wide card.
extension LayoutConstants {
    static let itemCardMaxWidth: CGFloat = 370
    static let itemCardMaxHeight: CGFloat = 640
    /// The card face runs this far under the frame's rails.
    static let itemCardFaceInset: CGFloat = 13
    /// Content inset from the card's edges: a rail (26) and a gap.
    static let itemCardContentInset: CGFloat = 36
    /// The art starts below the tallest crest.
    static let itemCardCrestClear: CGFloat = 64
    /// The item card's own art starts here; the text under it takes what it needs
    /// and the art gets the rest, between the two bounds.
    static let itemCardArtTop: CGFloat = 54
    static let itemCardStageArtMin: CGFloat = 92
    static let itemCardStageArtMax: CGFloat = 230
    /// A potion's picture is 128 px: larger than this it falls apart.
    static let itemCardPotionArtMax: CGFloat = 140
    /// The marks beside the art (what it is to you, its tale): one size, one height.
    static let itemCardMark: CGFloat = 54
    static let itemCardMarkInset: CGFloat = 30
    static let itemCardMarkTop: CGFloat = 58
    /// The level's seal and the cross hang on the card's two top corners.
    static let itemCardSeal: CGFloat = 46
    /// Small plates under the gold button; the short ones are for a small phone.
    static let itemCardPlateWidth: CGFloat = 118
    static let itemCardPlateHeight: CGFloat = 80
    static let itemCardPlateHeightSmall: CGFloat = 58
    static let itemCardTagHeight: CGFloat = 28
    /// The arcane circle on the card face sits this share of the texture's
    /// width below its top edge.
    static let itemCardFaceCircle: CGFloat = 0.3868

    // MARK: Hero card face (2026-12-18)
    /// The face reaches this share of the card's width under the frame on each side.
    static let heroFaceBleed: CGFloat = 0.02
    /// Portrait width as a share of the window's width: the bust fills the
    /// window's height and stands on its bottom edge; heads stay inside.
    static let heroFacePortraitScale: CGFloat = 1.46
    /// The skins keep ~3% of empty space under the bust: pushed below the edge.
    static let heroFacePortraitDrop: CGFloat = 0.03
    /// Share of the face covered by the dark scrim under the name.
    static let heroFaceScrimShare: CGFloat = 0.52
    /// The win-chance ring: share of the card's width, never smaller than the
    /// minimum (so "95%" stays at 16 pt or more), and its stroke.
    static let heroFaceOddsShare: CGFloat = 0.21
    static let heroFaceOddsMin: CGFloat = 46
    static let heroFaceOddsLine: CGFloat = 3.5

    // MARK: Appearance stage (2026-12-23)
    /// The bare hero's square ÷ the screen's width: the shoulders run off the sides.
    static let appearanceHeroScale: CGFloat = 1.144
    /// The widest a frame gets on the stage, as a share of the screen's width.
    static let appearanceFrameShare: CGFloat = 0.8
    /// Height ÷ width of the painted rooms (1170 × 2080).
    static let appearanceRoomAspect: CGFloat = 16.0 / 9.0
    /// The name plate over the hero's chest: a tag, the name, the two buttons.
    static let appearancePlate: CGFloat = 84
    /// A slot of the strip.
    static let appearanceSlot: CGFloat = 104
    /// How far the next look slides in, and the swipe that calls it.
    static let appearanceSlide: CGFloat = 60
    static let appearanceSwipe: CGFloat = 40

    // MARK: Hero stage (2026-12-27): the big hero behind the slots
    /// His square ÷ the screen's width: the face fits between the two columns.
    static let heroStageScale: CGFloat = 1.045
    /// How far his square starts above the slots, as a share of its side.
    static let heroStageRise: CGFloat = 0.227
    /// How far the room starts above the slots, as a share of the screen's width.
    static let heroStageRoomRise: CGFloat = 0.515
    static let heroStageNameRow: CGFloat = 36
    static let heroStageSeal: CGFloat = 36
    /// The circles down the right edge of the city and the open world.
    static let hudCircle: CGFloat = 54
    static let hudCircleIcon: CGFloat = 38
    static let hudCircleBook: CGFloat = 44
    static let hudCircleStud: CGFloat = 24
    static let heroFilterBar: CGFloat = 44

    // MARK: You against a rival (`VersusBar`): number, bar, name, bar, number
    static let versusBarHeight: CGFloat = 18
    static let versusLabelWidth: CGFloat = 112
    static let versusNumberWidth: CGFloat = 38
}
