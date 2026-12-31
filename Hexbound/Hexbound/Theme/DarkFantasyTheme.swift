import SwiftUI

enum DarkFantasyTheme {

    // ╔══════════════════════════════════════════════════════════╗
    // ║  CORE PALETTE — unique hex values. Every color in the   ║
    // ║  system is either defined here or aliases one of these. ║
    // ╚══════════════════════════════════════════════════════════╝

    // MARK: - Background & Surface Colors

    static let bgAbyss = Color(hex: 0x08080C)       // Deepest black — behind modals
    static let bgPrimary = Color(hex: 0x0D0D12)     // Main screen background
    static let bgSecondary = Color(hex: 0x1A1A2E)   // Panel backgrounds, cards
    static let bgTertiary = Color(hex: 0x16213E)    // Card interiors, form fields
    static let bgElevated = Color(hex: 0x1E2240)    // Active cards, selected items
    static let bgDisabled = Color(hex: 0x333340)    // Disabled button background
    static let bgSecondaryPressed = Color(hex: 0x18182B) // Pressed state of bgSecondary
    static let bgTertiaryPressed = Color(hex: 0x151F3A)  // Pressed state of bgTertiary
    static let bgModal = Color.black.opacity(0.95)   // Modal overlay — near-black backdrop
    static let bgBackdrop = Color.black.opacity(0.85) // Heavy backdrop for sheets
    static let bgBackdropLight = Color.black.opacity(0.7) // Lighter backdrop for popups
    static let bgScrim = Color.black.opacity(0.5)   // Semi-transparent scrim fill

    // MARK: - Gold Accent System

    static let gold = Color(hex: 0xD4A537)           // Primary CTA, gold buttons
    static let goldBright = Color(hex: 0xFFD700)     // Highlighted text, important values
    static let goldDim = Color(hex: 0x8B6914)        // Disabled gold, inactive
    static let goldGlow = Color(hex: 0xF39C12).opacity(0.4) // Orange glow for shadows

    // MARK: - Feedback Colors

    static let danger = Color(hex: 0xE63946)          // Danger, defeat, HP critical
    static let dangerGlow = danger.opacity(0.25)
    static let success = Color(hex: 0x2ECC71)         // Victory, HP high, heal
    static let successGlow = success.opacity(0.25)
    static let info = Color(hex: 0x3498DB)            // Info, links, mana
    static let cyan = Color(hex: 0x00D4FF)            // Enchanted/premium accents
    static let purple = Color(hex: 0x9B59B6)          // XP, magic, epic
    static let stamina = Color(hex: 0xE67E22)         // Orange stamina
    static let contrabandAccent = Color(hex: 0xC44569) // Dark crimson — contraband/black market

    // Semantic aliases
    static let healFlash = success

    // MARK: - Text Colors

    static let textPrimary = Color(hex: 0xF5F5F5)     // Main readable text (WCAG AAA)
    static let textSecondary = Color(hex: 0xA0A0B0)   // Subtitles, labels (WCAG AA)
    static let textTertiary = Color(hex: 0x6B6B80)    // Hints, placeholders
    static let textTertiaryAA = Color(hex: 0x8A8AA0)  // WCAG AA compliant tertiary (≥4.5:1)
    static let textDisabled = Color(hex: 0x555566)     // Disabled states
    static let textGold = goldBright                   // Currency, highlighted values (= 0xFFD700)
    static let textOnGold = Color(hex: 0x1A1A2E)      // Dark text ON gold backgrounds
    static let textDanger = Color(hex: 0xFF6B6B)       // Error messages
    static let textSuccess = Color(hex: 0x5DECA5)      // Positive changes, buffs
    static let textWarning = Color(hex: 0xFFA502)      // Warning/amber status text
    static let textStatusGood = Color(hex: 0x7BED9F)   // "Battle Ready" status
    static let textDimLabel = Color(hex: 0x4A4A6A)     // Dim labels (arena, loadout)
    static let textBossDesc = Color(hex: 0x8A8AAA)     // Boss description text
    static let textLocked = Color(hex: 0x3A3A5A)       // Locked button text

    // MARK: - Border & Frame Colors

    static let borderSubtle = Color(hex: 0x2A2A3E)    // Panel borders, dividers
    static let borderMedium = Color(hex: 0x3A3A50)    // Metallic highlight
    static let borderStrong = Color(hex: 0x4A4A60)    // Active element borders
    static let borderGold = gold                       // Selected items, active tabs
    static let borderOrnament = Color(hex: 0xB8860B)   // Ornamental engravings

    // MARK: - Rarity Colors

    static let rarityCommon = Color(hex: 0x999999)
    static let rarityUncommon = Color(hex: 0x4DCC4D)
    static let rarityRare = Color(hex: 0x4D80FF)
    static let rarityEpic = Color(hex: 0xA64DE6)
    static let rarityLegendary = Color(hex: 0xFFBF1A)

    static let rarityCommonGlow = rarityCommon.opacity(0.13)
    static let rarityUncommonGlow = rarityUncommon.opacity(0.19)
    static let rarityRareGlow = rarityRare.opacity(0.25)
    static let rarityEpicGlow = rarityEpic.opacity(0.31)
    static let rarityLegendaryGlow = rarityLegendary.opacity(0.38)

    // MARK: - Stat Colors (Unified Gold Palette)

    static let statBoosted = goldBright                // Bright gold — stats above base (= 0xFFD700)
    static let statBase = goldDim                      // Dim gold — base-level stats (= 0x8B6914)
    static let statBarFill = gold                      // Standard bar fill (= 0xD4A537)

    // MARK: - Class Colors

    static let classWarrior = Color(hex: 0xE68C33)  // Ember Orange
    static let classRogue = Color(hex: 0x4DD958)     // Venom Green
    static let classMage = Color(hex: 0x6680FF)      // Arcane Blue
    static let classTank = Color(hex: 0x9999B2)      // Iron Gray

    // MARK: - Rank Colors

    static let rankBronze = Color(hex: 0xB38040)
    static let rankSilver = Color(hex: 0xBFBFCC)
    static let rankGold = Color(hex: 0xFFD600)
    static let rankPlatinum = Color(hex: 0x66CCCC)
    static let rankDiamond = Color(hex: 0x99CCFF)
    // W3.D5 — BAL-05 8-tier ladder adds Master & Challenger on top of the
    // existing 6-tier palette. Grandmaster stays at 0xFF4D4D (ruby red);
    // Master sits below it (royal purple, distinct but "elite"); Challenger
    // is the apex (white-gold laurel gradient, rendered in TierBadge).
    static let rankMaster = Color(hex: 0xB266FF)
    static let rankGrandmaster = Color(hex: 0xFF4D4D)
    static let rankChallenger = Color(hex: 0xFFE27A)

    // MARK: - Hub Character Card Colors

    static let xpRing = Color(hex: 0x5DADE2)
    static let xpRingTrack = Color(hex: 0x2A2A4A)

    // MARK: - Hub Hero Medallion (2026-12-16)
    // Forged-iron medallion header on the hub: XP is the ring, HP a blood-red bar.
    static let medallionIron = Color(hex: 0x14100C)          // Medallion backplate, level shield fill
    static let medallionIronTrack = Color(hex: 0x3A2F24)     // Empty part of the XP ring
    static let medallionRim = Color(hex: 0x6B5840)           // Thin bronze rims, HP bar border
    static let medallionXp = gold                            // XP ring fill
    static let medallionParchment = Color(hex: 0xF6E7C4)     // Name and level number
    static let medallionParchmentDim = Color(hex: 0xC9B48A)  // HP numbers line
    static let medallionPip = Color(hex: 0xB3312A)           // Unspent stat points dot
    static let medallionChipBorder = Color(hex: 0x4A3C2C)    // Warm iron rim (NPC frame, speech plates)
    static let hpBloodFill = Color(hex: 0xB8352B)            // Medallion HP fill (hpBlood below is the older combat red)
    static let hpBloodHighlight = Color(hex: 0xE0574A)       // Top edge of the HP fill
    static let hpBloodTrack = Color(hex: 0x2A0F0C)           // Empty HP track

    // MARK: - Forged HP bars (painted frames, 2026-12-18)
    // The blood, the trough and the frames are painted; these tint the neutral
    // strip (`hp-fill-neutral`) for the chunks code adds, and draw the ink.
    static let hpBarText = Color(hex: 0xF6EAD0)              // The number on the bar
    static let hpBarDeadText = Color(hex: 0x8C7F6C)          // The number at 0 HP
    static let hpBarInk = Color(hex: 0x140A0B)               // Edge of the blood, outline of the number
    static let hpBarInkSoft = Color(hex: 0x3B2A1E)           // Edge of a ghost / heal chunk
    static let hpGhostTint = Color(hex: 0xF4E9CE)            // Damage trail: what a hit just took
    static let hpHealTint = Color(hex: 0xD2F29A)             // What a heal is about to add
    static let hpPoisonTint = Color(hex: 0x86A834)           // What poison takes next round
    static let hpBurnTint = Color(hex: 0xF09A3A)             // What burning takes next round
    static let hpBleedTint = Color(hex: 0xE8B4A4)            // What bleeding takes next round
    static let hpFrostTint = Color(hex: 0xBFE3F2)            // Frost over the blood while frozen
    /// See-through fade behind the hero medallion header (hub HUD, arena, dungeon):
    /// 72% → 50% → 22% → clear, top to bottom.
    static let hudFade = LinearGradient(
        stops: [
            .init(color: bgPrimary.opacity(0.72), location: 0),
            .init(color: bgPrimary.opacity(0.5), location: 0.4),
            .init(color: bgPrimary.opacity(0.22), location: 0.72),
            .init(color: .clear, location: 1),
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    // MARK: - NPC speech (`NPCSpeech.swift`)
    static let npcFrameBronze = Color(hex: 0xA08A64)         // Rim of a step rivet and of a speaker's round face
    static let npcRivetDark = Color(hex: 0x2A2118)           // Unlit step rivet
    static let npcSpeechText = Color(hex: 0xE4D5B0)          // What NPCs say, on the iron
    static let hubTicketInk = Color(hex: 0x3A2412)           // Ink on the hub sign's quest medal
    static let hubSealInk = Color(hex: 0xF3E2C0)             // Number on the hub sign's wax seal and pennant
    static let itemForgeHeat = Color(hex: 0xFF7A1F)           // Metal heated on the anvil (item card upgrade)
    static let itemForgeHeatCore = Color(hex: 0xFFD27A)       // The hottest part of that metal
    static let itemForgeSparkWhite = Color(hex: 0xFFF6DC)     // A spark just off the hammer
    /// A scene's soft top edge where it meets the screen's `bgPrimary` (the hub
    /// maps under the hero header, 2026-12-17): solid at the top, clear at the
    /// bottom, easing in and out (smoothstep) so neither end draws a line.
    static let sceneTopFade = LinearGradient(
        stops: [
            .init(color: bgPrimary, location: 0),
            .init(color: bgPrimary.opacity(0.84), location: 0.25),
            .init(color: bgPrimary.opacity(0.5), location: 0.5),
            .init(color: bgPrimary.opacity(0.16), location: 0.75),
            .init(color: bgPrimary.opacity(0), location: 1),
        ],
        startPoint: .top,
        endPoint: .bottom
    )
    static let bgCardGradientStart = Color(hex: 0x1C1C30)
    static let bgCardGradientEnd = Color(hex: 0x2A2A40)
    /// The battle result's one rewards panel ("spoils"): a step above the card body.
    static let spoilsPanelFill = bgCardGradientEnd.opacity(0.7)
    static let bgCardBorder = Color(hex: 0x3A3A55)
    static let bgDarkPanel = Color(hex: 0x141428)
    static let bgDarkPanelBorder = Color(hex: 0x252545)

    static let bgCardGradient = LinearGradient(
        colors: [bgCardGradientStart, bgCardGradientEnd],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )

    static let bgCardGradientVertical = LinearGradient(
        colors: [bgCardGradientStart, bgCardGradientEnd],
        startPoint: .top, endPoint: .bottom
    )

    // MARK: - HP Bar Gradients (Canonical: green → amber → red)

    static let hpFullGradient = LinearGradient(
        colors: [success, Color(hex: 0x55EFC4)],
        startPoint: .leading, endPoint: .trailing
    )
    static let hpGoodGradient = LinearGradient(
        colors: [success, textStatusGood],
        startPoint: .leading, endPoint: .trailing
    )
    static let hpMediumGradient = LinearGradient(
        colors: [stamina, Color(hex: 0xF1C40F)],
        startPoint: .leading, endPoint: .trailing
    )
    static let hpCriticalGradient = LinearGradient(
        colors: [Color(hex: 0xC0392B), Color(hex: 0xE74C3C)],
        startPoint: .leading, endPoint: .trailing
    )

    static func canonicalHpGradient(percentage: Double) -> LinearGradient {
        if percentage >= 1.0 { return hpFullGradient }
        if percentage >= 0.75 { return hpGoodGradient }
        if percentage >= 0.25 { return hpMediumGradient }
        return hpCriticalGradient
    }

    // MARK: - Durability Colors (aliases to feedback)

    static let durabilityGood = success          // >60%  (= 0x2ECC71)
    static let durabilityMedium = stamina         // 30-60% (= 0xE67E22)
    static let durabilityLow = danger             // <30%  (= 0xE63946)

    static func durabilityColor(fraction: Double) -> Color {
        if fraction > 0.6 { return durabilityGood }
        if fraction > 0.3 { return durabilityMedium }
        return durabilityLow
    }

    // MARK: - Stance Zone Colors

    static let zoneHead = Color(hex: 0xE66666)
    static let zoneChest = Color(hex: 0x6699E6)
    static let zoneLegs = Color(hex: 0x66E666)

    // MARK: - Dice Table — forged lettering (ribbons, damage plaque, block shield; 2026-12-10)

    static let diceForgeGoldLight = Color(hex: 0xF6DC8C)  // gold edge, lit side
    static let diceForgeGoldDark = Color(hex: 0x6E5018)   // gold edge, shadow side
    static let diceStrikeTop = Color(hex: 0x7A201A)       // strike ribbon / hit plaque
    static let diceStrikeBottom = Color(hex: 0x2C0706)
    static let diceCritTop = Color(hex: 0xD4572A)         // crit plaque, hot centre
    static let diceGuardTop = Color(hex: 0x2C5488)        // guard ribbon / block shield
    static let diceGuardBottom = Color(hex: 0x0B1729)
    static let dicePierceTop = Color(hex: 0x1E5F69)       // pierce plaque
    static let diceIronTop = Color(hex: 0x2A2620)         // neutral ribbon (round, phase), miss
    static let diceIronBottom = Color(hex: 0x14120F)
    static let diceLetterBone = Color(hex: 0xF3E6C4)      // bone lettering on the ribbons
    static let diceNumberHot = Color(hex: 0xF7B733)       // crit numerals, lower half
    static let diceSplatHot = Color(hex: 0xFF6A4A)        // damage burst on a portrait, centre
    static let diceCritEmber = Color(hex: 0x8A1A08)       // crit burst rim, crit numeral shadow

    // MARK: - Die sheet (tap a die: what it does this round, its six faces; 2026-12-18)

    static let diceSheetAttack = Color(hex: 0xD9573F)     // attack die ring + badge
    static let diceSheetAttackText = Color(hex: 0xFFB09A) // "ATTACK DIE", the struck zone
    static let diceSheetGuard = Color(hex: 0x4F7FE0)      // guard die ring + badge, block edge
    static let diceSheetGuardText = Color(hex: 0xA9C4FF)  // "GUARD DIE", the covered zone
    static let diceSheetHitTint = Color(hex: 0xE8402A)    // struck zone washed over the figure
    static let diceSheetGuardTint = Color(hex: 0x4A7FE8)  // covered zone washed over the figure
    static let diceSheetGuardGlow = Color(hex: 0x8FB4FF)  // its highlight
    static let diceSheetCritText = Color(hex: 0xFFC29E)   // CRIT verdict + face label
    static let diceSheetCritEdge = Color(hex: 0xFF8A4A)
    static let diceSheetCritFill = Color(hex: 0x3B1608)
    static let diceSheetHitText = Color(hex: 0xFFAAA0)    // HIT / YOU TAKE verdict + face label
    static let diceSheetHitFill = Color(hex: 0x2C1212)
    static let diceSheetBlockText = Color(hex: 0xB3CAFF)  // BLOCKED verdict
    static let diceSheetBlockFill = Color(hex: 0x132036)
    static let diceSheetSafeText = Color(hex: 0xA5E8B3)   // YOU BLOCK verdict + face label
    static let diceSheetSafeFill = Color(hex: 0x11281A)
    static let diceSheetFaceDim = Color(hex: 0x6F7590)    // a face that does nothing
    static let diceSheetRuneSeal = Color(hex: 0x4B3480)   // rune plaque seal
    static let diceSheetRuneTop = Color(hex: 0x2C2045)    // rune plaque fill
    static let diceSheetRuneBottom = Color(hex: 0x1A1730)
    static let diceSheetRuneEdge = Color(hex: 0x7B5CC4)
    static let diceSheetRuneText = Color(hex: 0xDCCBFF)
    static let diceSheetRuneDesc = Color(hex: 0xBCB4D2)
    static let diceSheetNeed = Color(hex: 0xFF9A7A)       // "NEED 1 MORE"

    // MARK: - Forged kit «Плита» (painted plates, panels, bars, the loading seal; 2026-12-18)

    // Caption colour on each painted plate (the gold plate uses `textOnGold`).
    static let forgedInkIron = Color(hex: 0xF0EAD8)
    static let forgedInkSmoke = Color(hex: 0xE4DFD0)
    static let forgedInkCrimson = Color(hex: 0xFBEFE6)
    static let forgedInkCobalt = Color(hex: 0xEAF1FA)
    static let forgedInkAmethyst = Color(hex: 0xF6EEFF)
    static let forgedInkEmber = Color(hex: 0xFFF3E4)
    static let forgedInkDisabled = Color(hex: 0x26262E)       // on the grey disabled plate
    static let forgedInkSmokeDisabled = Color(hex: 0x8A8A96)  // on the disabled outline plate
    static let forgedInkEngrave = Color(hex: 0xFFECAA)        // light hairline under letters on gold
    // The seal's light: its core stone, the lit rivets, the glow on a busy button.
    // The blast that tears the loser's card apart, by the winner's class (`DuelElement`).
    static let blastFireLight = Color(hex: 0xFFC850)
    static let blastFireGlow = Color(hex: 0xFF8A1E)
    static let blastPoisonLight = Color(hex: 0xA8FF50)
    static let blastPoisonGlow = Color(hex: 0x5FD020)
    static let blastArcaneLight = Color(hex: 0x8F9BFF)
    static let blastArcaneGlow = Color(hex: 0x6A50FF)
    static let blastStormLight = Color(hex: 0xD0E2FF)
    static let blastStormGlow = Color(hex: 0x8FB8FF)
    static let forgedGlowCore = Color(hex: 0xFFFAE1)
    static let forgedGlowAmber = Color(hex: 0xFFBE50)
    static let forgedGlowEmber = Color(hex: 0xFF9628)

    // MARK: - Item slots (a painted frame per rarity and its state pieces; 2026-12-18)

    static let itemSlotLevelInk = Color(hex: 0xFFD66B)        // +1…+5 on the iron tab
    static let itemSlotLevelInkHot = Color(hex: 0xFFF0C2)     // +6…+10 on the ember tab
    static let itemSlotCountInk = Color(hex: 0xF0EAD8)        // x10 on the count tab
    static let itemSlotTwoHandInk = Color(hex: 0xF0A040)      // 2H
    static let itemSlotWornInk = Color(hex: 0x2A1B06)         // the E on the gold shield
    static let itemSlotSaleInk = Color(hex: 0xFFF1E6)         // −30% on the crimson tag
    static let itemSlotPriceGold = Color(hex: 0xFFD66B)
    static let itemSlotPriceShort = Color(hex: 0xFF7A6E)      // a price the hero can't pay
    static let itemSlotNeedInk = Color(hex: 0xFF9A8E)         // LV 24 on a shop item above the hero's level
    static let badgeStudInk = Color(hex: 0xFFF1E6)            // the count on the red stud of a tab
    static let itemSlotVeil = Color(hex: 0x781016)            // over an item the hero can't wear
    static let itemSlotBarBed = Color(hex: 0x0A0A0E)          // the durability bar's trough
    static let itemSlotCornerGlow = Color(hex: 0xFFCD5A)      // light on the gold corner brackets
    // The hero in his frame on the Hero screen
    static let heroSealInk = Color(hex: 0x3A2606)             // the level on the gold seal
    // The hall of champions (leaderboard, 2026-12-19)
    static let ladderSealInkSilver = Color(hex: 0x23282F)     // "2" on the silver seal
    static let ladderSealInkBronze = Color(hex: 0x2E1606)     // "3" on the bronze seal
    static let ladderName = Color(hex: 0xF4EDE0)              // a name on a row or the podium
    static let ladderSub = Color(hex: 0x9A927F)               // class · level under it
    static let ladderPlace = Color(hex: 0xB9B2A3)             // the place number on a row
    static let ladderYouFill = Color(hex: 0xF2C94C)           // the YOU tag
    static let ladderYouInk = Color(hex: 0x2A1A08)
    // The raven post (a conversation, 2026-12-19)
    static let scrollParchmentInk = Color(hex: 0x2B1D0E)      // your words on the parchment
    static let scrollTimeInk = Color(hex: 0x8A8374)            // the time under a letter
    static let scrollQuickInk = Color(hex: 0xE9CF8A)           // quick replies on smoke plates
    static let scrollDuelInk = Color(hex: 0xFFB070)            // "… calls you to a duel"
    static let scrollDuelGlow = Color(hex: 0xFF7828)           // the light around that card
    // The armory (hero STATUS, 2026-12-19)
    static let statSectionInk = Color(hex: 0xE9CF8A)          // OFFENSIVE / ARENA on the section tag
    static let statNameInk = Color(hex: 0xE9CF8A)             // STRENGTH on a stat plate
    static let statEffectInk = Color(hex: 0xB9B2A3)           // "Damage 100"
    static let statWinInk = Color(hex: 0x7FD17F)
    static let statLossInk = Color(hex: 0xFF8A73)
    static let statTierInk = Color(hex: 0xD3DAE2)              // SILVER I beside the crest

    // MARK: - Notifications (the ribbon, the wallet's answers; 2026-12-18)

    static let heraldInk = Color(hex: 0xF3E6C4)               // a ribbon's line
    static let heraldSubInk = Color(hex: 0xC9C2AE)            // its second line
    static let walletGainInk = Color(hex: 0x8CF09A)           // "+75" beside the wallet

    // MARK: - Duel strike effects (the light a status throws on a portrait; 2026-12-18)

    static let fxTintFire = Color(hex: 0xFF8C1E)              // burning
    static let fxTintFireDeep = Color(hex: 0xFF500A)
    static let fxTintIce = Color(hex: 0x96D2FF)               // frozen, top
    static let fxTintIceDeep = Color(hex: 0x3C7DEB)           // frozen, bottom
    static let fxTintPoison = Color(hex: 0x78DC3C)            // poisoned
    static let fxTintPoisonDeep = Color(hex: 0x3CA014)
    static let fxTintBolt = Color(hex: 0xFFFFDC)              // stunned
    static let fxTintBoltDeep = Color(hex: 0xFFF08C)
    static let fxTintBlood = Color(hex: 0xC81E1E)             // bleeding

    // MARK: - Dungeon Colors

    static let bgDungeonDeep = Color(hex: 0x0C0C18)
    static let bgDungeonPurple = Color(hex: 0x120E24)
    static let bgDungeonCard = Color(hex: 0x1A1A30)
    static let bossBorderPurple = Color(hex: 0x6C3483)
    static let lootGold = Color(hex: 0xF1C40F)
    static let lockedGray = Color(hex: 0x2A2A45)
    static let defeatedGreen = Color(hex: 0x1A9C54)

    static let bgDungeonGradient = LinearGradient(
        colors: [bgDungeonDeep, bgDungeonPurple, bgDungeonDeep],
        startPoint: .top, endPoint: .bottom
    )

    static let bossCardGradient = LinearGradient(
        colors: [Color(hex: 0x1A1230), bgDungeonPurple, bgDungeonDeep],
        startPoint: .top, endPoint: .bottom
    )

    static let dungeonHpGradient = LinearGradient(
        colors: [Color(hex: 0xC0392B), Color(hex: 0xE74C3C), textDanger],
        startPoint: .leading, endPoint: .trailing
    )

    // MARK: - Arena Colors

    static let arenaRankGold = Color(hex: 0xF39C12) // Also used as difficultyMedium
    static let arenaCardInnerGlow = Color(hex: 0x2A2A50)
    static let arenaShimmerColor = Color.white.opacity(0.07)

    static let bgArenaSheet = LinearGradient(
        colors: [Color(hex: 0x1A1A35), Color(hex: 0x111128)],
        startPoint: .top, endPoint: .bottom
    )

    static let bgArenaCard = LinearGradient(
        colors: [Color(hex: 0x161630), Color(hex: 0x111125)],
        startPoint: .top, endPoint: .bottom
    )

    static let bgArenaCardPremium = LinearGradient(
        colors: [Color(hex: 0x1A1A38), Color(hex: 0x12122A), Color(hex: 0x0E0E20)],
        startPoint: .top, endPoint: .bottom
    )

    // Difficulty colors — semantic aliases
    static let difficultyEasy = success
    static let difficultyMedium = arenaRankGold
    static let difficultyHard = Color(hex: 0xE74C3C)

    // MARK: - Premium / Shop Colors

    static let premiumPink = Color(hex: 0xE5A0FF)
    static let bgPremium = Color(hex: 0x2A1040)
    static let bgPremiumDeep = Color(hex: 0x1A0A2E)
    static let borderPremium = Color(hex: 0x352050)

    // MARK: - Shopkeeper Headers (Shop / Black Market, 2026-10-16)

    /// Shop: oak signboard + counter, gold lettering.
    static let shopSignTop = Color(hex: 0x5A3E22)
    static let shopSignBottom = Color(hex: 0x3B2814)
    static let shopSignEdge = Color(hex: 0x1E140A)
    static let shopSignTagline = Color(hex: 0xE2C68A)
    static let shopCounterTop = Color(hex: 0x4A3420)
    static let shopCounterBottom = Color(hex: 0x2E2013)
    static let shopCounterEdge = Color(hex: 0x7A5A30)
    static let shopChain = Color(hex: 0x6B5A3A)
    /// Black Market: charred board, crimson lettering, lantern light.
    static let contrabandBright = Color(hex: 0xE06A8A)
    static let contrabandMuted = Color(hex: 0x9A7F88)
    static let contrabandInk = Color(hex: 0xF0D8DF)
    static let bmSignTop = Color(hex: 0x2A1E1E)
    static let bmSignBottom = Color(hex: 0x160F10)
    static let bmSignEdge = Color(hex: 0x050304)
    static let bmCounterTop = Color(hex: 0x221519)
    static let bmCounterBottom = Color(hex: 0x120B0E)
    static let bmCounterEdge = Color(hex: 0x6E2A3E)
    static let bmChain = Color(hex: 0x4A3A40)
    /// Gold Mine (2026-10-17): weathered pit-prop board, iron chains, timber beam counter.
    static let mineSignTop = Color(hex: 0x4A4036)
    static let mineSignBottom = Color(hex: 0x2A231C)
    static let mineSignEdge = Color(hex: 0x120E0A)
    static let mineSignTagline = Color(hex: 0xD9C08A)
    static let mineChain = Color(hex: 0x5E5850)
    static let mineCounterTop = Color(hex: 0x3B3127)
    static let mineCounterBottom = Color(hex: 0x211B15)
    static let mineCounterEdge = Color(hex: 0x8B6914)
    /// Parchment (2026-11-04): ink on `rush2-map-parchment` — the Guild Hall's letters.
    static let parchmentInk = Color(hex: 0x2A1A0C)
    static let parchmentInkSoft = Color(hex: 0x5A3A1E)
    /// The paper showing through a cracked wax seal.
    static let parchmentPaper = Color(hex: 0xF4E3C3)
    /// Bone paint on the first-win ribbon and its wax seal, and the wine under it.
    static let spoilsBone = Color(hex: 0xF6E9CC)
    static let spoilsBoneShade = Color(hex: 0x280406)

    // The Library (the Book on its shelves, 2026-12-26)
    static let loreGold = Color(hex: 0xE9C46A)            // labels on the shelves, the header
    static let loreSpineInk = Color(hex: 0xF0D28A)        // gilt lettering on a spine
    static let loreRubric = Color(hex: 0x7A1F14)          // red ink: headings, links, a lead
    static let loreInkSoft = Color(hex: 0x4A2F18)         // italics and small print on the page
    static let loreCandle = Color(hex: 0xFFBE64)          // the flame's light
    static let loreNight = Color(hex: 0x060301)           // what the candle does not reach
    static let loreRibbonInk = Color(hex: 0xF8EAD0)       // a title on a dyed ribbon
    static let loreWeb = Color(hex: 0xE1E1D7)             // cobweb, the spider's thread
    static let loreVermin = Color(hex: 0x0A0604)          // spider, cockroach, mouse

    // Settings, the alchemical machine (2026-12-26)
    static let machineInk = Color(hex: 0x1C0F05)          // words cut into brass
    static let machineIvory = Color(hex: 0xF0E6D0)        // words on iron
    static let machineNote = Color(hex: 0xC4B08C)         // small print on iron
    static let machineGilt = Color(hex: 0xF3D98A)         // headings, numbers, arrows
    static let machineWarn = Color(hex: 0xFFB45A)         // progress not saved
    static let machineDanger = Color(hex: 0xFF8A7A)       // delete account
    static let machineOnEnamel = Color(hex: 0xFBE9D2)     // words on red enamel
    static let machineGood = Color(hex: 0x8FE36B)
    static let machineCross = Color(hex: 0xE0392F)        // a silenced sound
    static let machineRain = Color(hex: 0xBECDE6)
    /// Multiplied over the painted parts: as painted, the dial, what is asleep.
    static let machineLit = Color(white: 1)
    static let machineShade = Color(white: 0.8)
    static let machineAsleep = Color(white: 0.6)
    // What each orb gives off
    static let machineRed = Color(hex: 0xD6281E)
    static let machineGreen = Color(hex: 0x5AC828)
    static let machineBlue = Color(hex: 0x505AE6)
    static let machineAmber = Color(hex: 0xF0961E)
    // What runs in the tubes, from the shine down
    static let machineOil = [Color(hex: 0xFFECB4), Color(hex: 0xF0A22A), Color(hex: 0xC26A0C), Color(hex: 0x6E3404)]
    static let machineMercury = [Color(hex: 0xC8CDFF), Color(hex: 0x5B66E8), Color(hex: 0x3436A8), Color(hex: 0x171656)]
    static let machineBlood = [Color(hex: 0xFFBEAF), Color(hex: 0xD8291F), Color(hex: 0x96110D), Color(hex: 0x4A0508)]

    /// Inked display title (2026-11-15): the Descent's depth names in Pirata One —
    /// cream at the top of the letters down to antique gold, under an ink outline.
    static let titleEnamelTop = Color(hex: 0xFFF6E0)
    static let titleEnamelMid = Color(hex: 0xF1DDB0)
    static let titleEnamelBottom = Color(hex: 0xB8975E)
    static let titleInk = Color(hex: 0x0B0806)
    /// Hero Forge (2026-12-17): light, fog and particles drawn over the origin scenes
    /// (`ForgeBackdropView`), the Chronicler's ledger (`ForgeChroniclerDesk`).
    static let forgeFireLight = Color(hex: 0xFFAA50)       // braziers, torches, camp fire
    static let forgeColdLight = Color(hex: 0x7888C8)       // overcast sky over the keep
    static let forgeGhostLight = Color(hex: 0x9DFFAA)      // crypt candles, the tomb door
    static let forgeLavaLight = Color(hex: 0xFF5A1E)       // demon braziers, lava cracks
    static let forgeCrimsonLight = Color(hex: 0xFF2814)    // the horned gate's sky
    static let forgeMoonLight = Color(hex: 0xE6F0FF)       // the dogfolk moon
    static let forgeFogHuman = Color(hex: 0x96A0BE)
    static let forgeFogOrc = Color(hex: 0x96644A)
    static let forgeFogSkeleton = Color(hex: 0x6EC896)
    static let forgeFogDemon = Color(hex: 0xD23C14)
    static let forgeFogDogfolk = Color(hex: 0x96B4D2)
    static let forgeTintOrc = Color(hex: 0xC0392B)         // flash when the origin changes
    static let forgeTintSkeleton = Color(hex: 0x57C785)
    static let forgeTintDemon = Color(hex: 0xE0561C)
    static let forgeTintDogfolk = Color(hex: 0xC9A24A)
    static let forgeTileShade = Color(white: 0.72)         // multiplied over the races and classes not chosen
    static let forgeDust = Color(hex: 0xFFECC8)
    static let forgeFirefly = Color(hex: 0xDCFF78)
    static let forgeNeedle = Color(hex: 0x283C28)
    static let forgeAsh = Color(hex: 0x968C82)
    static let forgeRogueSmoke = Color(hex: 0x182819)
    static let forgeMageMote = Color(hex: 0x9FB0FF)
    static let forgeWardLight = Color(hex: 0xC9CBE8)
    static let forgeLedgerShade = Color(hex: 0xD8C497)     // parchment, lower edge
    static let forgeLedgerRule = Color(hex: 0xA0281E)      // the ledger's red margin line, strike-through
    static let forgeLedgerBinding = Color(hex: 0x5A3A1E)
    static let forgeWaxSeal = Color(hex: 0xA3221A)
    static let forgeWaxSealDark = Color(hex: 0x5A0E0A)
    static let forgeWaxSealLight = Color(hex: 0xE8786A)

    // MARK: - VFX Glow Colors

    static let vfxPoisonGlow = Color(hex: 0x7CFC00)
    static let vfxBurnGlow = Color(hex: 0xFF6B35)
    static let vfxStunGlow = Color(hex: 0xFFF8DC)

    // Ambient storm over title art (AmbientStormView)
    static let vfxLightningCore = Color(hex: 0xEAF3FF)  // bolt core — white with a cold cast
    static let vfxLightningGlow = Color(hex: 0x7FAEFF)  // bolt halo, sky flash, lit clouds
    static let vfxStormFog = Color(hex: 0x8C9DA3)       // drifting mist — the title art's teal-grey
    static let vfxAsh = Color(hex: 0x9A929E)            // falling ash flecks

    // MARK: - Toast Indicator Colors

    static let toastAchievement = goldBright
    static let toastLevelUp     = Color(hex: 0x66FF66)
    static let toastRankUp      = Color(hex: 0x9966FF)
    static let toastQuest       = cyan
    static let toastReward      = stamina
    static let toastInfo        = Color(hex: 0xCCCCDA)
    static let toastError       = textDanger

    // MARK: - Event Banner Colors

    static let eventNormalBg   = Color(hex: 0x29252F)  // Event banner normal bg tint
    static let eventUrgentBg   = Color(hex: 0x2A1E2F)  // Event banner urgent bg tint
    static let eventNormalIcon = Color(hex: 0x3F3630)  // Event banner normal icon bg
    static let eventUrgentIcon = Color(hex: 0x432431)  // Event banner urgent icon bg

    // MARK: - Payout Pill Backgrounds

    static let payoutX15Bg = Color(hex: 0x302B2F)     // x1.5 payout pill tinted bg
    static let payoutX2Bg  = Color(hex: 0x353128)     // x2 payout pill tinted bg
    static let payoutX3Bg  = Color(hex: 0x29223E)     // x3 payout pill tinted bg
    static let payoutX5Bg  = Color(hex: 0x1D2943)     // x5 payout pill tinted bg

    // ╔══════════════════════════════════════════════════════════╗
    // ║  PILL COLOR FACTORY — replaces 20 individual tokens     ║
    // ║  Usage: DarkFantasyTheme.pill(.heal, .bg)               ║
    // ╚══════════════════════════════════════════════════════════╝

    // MARK: - Pill System

    enum PillVariant { case heal, urgent, energy, stat, warn, pvp, streak, bonus, error, offline }
    enum PillLayer { case bg, border, text }

    /// Pill backgrounds, borders, and text — all derived from 4 base feedback colors.
    static func pill(_ variant: PillVariant, _ layer: PillLayer) -> Color {
        switch (variant, layer) {
        // Heal (green)
        case (.heal, .bg):     return success.opacity(0.12)
        case (.heal, .border): return success.opacity(0.25)
        case (.heal, .text):   return textStatusGood
        // Urgent (red, critical HP)
        case (.urgent, .bg):     return danger.opacity(0.12)
        case (.urgent, .border): return danger.opacity(0.30)
        case (.urgent, .text):   return textDanger
        // Energy (orange, stamina)
        case (.energy, .bg):     return stamina.opacity(0.12)
        case (.energy, .border): return stamina.opacity(0.25)
        case (.energy, .text):   return stamina
        // Stat Points (gold)
        case (.stat, .bg):     return gold.opacity(0.12)
        case (.stat, .border): return gold.opacity(0.30)
        case (.stat, .text):   return goldBright
        // Warning (red, broken gear)
        case (.warn, .bg):     return danger.opacity(0.10)
        case (.warn, .border): return danger.opacity(0.20)
        case (.warn, .text):   return textDanger
        // PvP (gold tint)
        case (.pvp, .bg):     return gold.opacity(0.08)
        case (.pvp, .border): return gold.opacity(0.15)
        case (.pvp, .text):   return goldBright
        // Win Streak (red tint)
        case (.streak, .bg):     return danger.opacity(0.08)
        case (.streak, .border): return danger.opacity(0.15)
        case (.streak, .text):   return textDanger
        // Bonus (green tint, first win)
        case (.bonus, .bg):     return success.opacity(0.10)
        case (.bonus, .border): return success.opacity(0.20)
        case (.bonus, .text):   return textSuccess
        // Error (red, API failure)
        case (.error, .bg):     return danger.opacity(0.10)
        case (.error, .border): return danger.opacity(0.20)
        case (.error, .text):   return textDanger
        // Offline (neutral)
        case (.offline, .bg):     return Color.white.opacity(0.04)
        case (.offline, .border): return Color.white.opacity(0.08)
        case (.offline, .text):   return textSecondary
        }
    }

    // Legacy pill tokens — kept for backward compat during migration
    static let pillHealBg = pill(.heal, .bg)
    static let pillHealBorder = pill(.heal, .border)
    static let pillHealText = pill(.heal, .text)
    static let pillUrgentBg = pill(.urgent, .bg)
    static let pillUrgentBorder = pill(.urgent, .border)
    static let pillUrgentText = pill(.urgent, .text)
    static let pillEnergyBg = pill(.energy, .bg)
    static let pillEnergyBorder = pill(.energy, .border)
    static let pillEnergyText = pill(.energy, .text)
    static let pillStatBg = pill(.stat, .bg)
    static let pillStatBorder = pill(.stat, .border)
    static let pillStatText = pill(.stat, .text)
    static let pillWarnBg = pill(.warn, .bg)
    static let pillWarnBorder = pill(.warn, .border)
    static let pillWarnText = pill(.warn, .text)
    static let pillPvpBg = pill(.pvp, .bg)
    static let pillPvpBorder = pill(.pvp, .border)
    static let pillStreakBg = pill(.streak, .bg)
    static let pillStreakBorder = pill(.streak, .border)
    static let pillBonusBg = pill(.bonus, .bg)
    static let pillBonusBorder = pill(.bonus, .border)
    static let pillErrorBg = pill(.error, .bg)
    static let pillErrorBorder = pill(.error, .border)
    static let pillOfflineBg = pill(.offline, .bg)
    static let pillOfflineBorder = pill(.offline, .border)
    static let pillOfflineText = pill(.offline, .text)

    // XP bar golden variant
    static let xpGoldenGradient = LinearGradient(
        colors: [gold, goldBright],
        startPoint: .leading, endPoint: .trailing
    )

    // MARK: - Button Chrome Colors

    // Danger button chrome
    static let btnDangerFill = Color(hex: 0x8B1A22)
    static let btnDangerStroke = Color(hex: 0x5A0A10)
    static let btnDangerAccent = textDanger             // = 0xFF6B6B (was duplicate)

    // Orange button chrome (fight, stamina)
    static let btnOrangePrimary = Color(hex: 0xFF6600)
    static let btnOrangeBright = Color(hex: 0xFF8833)
    static let btnOrangeGlow = Color(hex: 0xFF5000)
    static let btnOrangeShine = Color(hex: 0xFF7832)
    static let btnOrangeStroke = Color(hex: 0x4A1500)
    static let btnOrangeDark = Color(hex: 0x8B1A00)
    static let btnOrangeMid = Color(hex: 0xC44200)
    static let btnOrangeBase = Color(hex: 0xD35400)

    // Purple button chrome (premium)
    static let btnPurpleDark = Color(hex: 0x7B2D8E)
    static let btnPurpleBright = Color(hex: 0xC77DDF)
    static let btnPurpleStroke = bossBorderPurple       // = 0x6C3483 (was duplicate)

    // MARK: - Misc UI Colors

    static let upgradeBlue = Color(hex: 0x60A5FA)

    // MARK: - City Map Glow Effects

    static let glowFire = btnOrangePrimary              // = 0xFF6600 (was duplicate)
    static let glowWarm = Color(hex: 0xFFAA33)
    static let glowEmber = btnOrangeBright               // = 0xFF8833 (was duplicate)

    // Dungeon Building Glows
    static let glowArena = classWarrior                  // = 0xE68C33 (was duplicate)
    static let glowMystic = Color(hex: 0x8040B0)
    static let glowForge = Color(hex: 0xFF6626)
    static let glowNature = Color(hex: 0x4CAF50)
    static let glowVolcanic = Color(hex: 0xE65100)
    static let glowIce = Color(hex: 0x42A5F5)
    static let glowTreasure = Color(hex: 0xFFD54F)
    static let glowShadow = Color(hex: 0x424242)
    static let glowStone = Color(hex: 0x78909C)
    static let glowBlood = Color(hex: 0xB71C1C)
    /// The blue blood of He Who Remembers: what the wall of a live duel's hall bleeds
    /// and what the rival comes out of his mouth in (`LiveHallStage`).
    static let hallBlood = Color(hex: 0x2F3D6E)

    // MARK: - Daily Login Gradients

    static let dailyGradientTopGold = Color(hex: 0x3D2E0A)
    static let dailyGradientBottomGold = Color(hex: 0x2A1F05)
    static let dailyGradientTopGreen = Color(hex: 0x1A3A1A)
    static let dailyGradientBottomGreen = Color(hex: 0x0A2A0A)

    // MARK: - Stamin Button Gradient

    static let staminaButtonGradient = LinearGradient(
        colors: [btnOrangeBase, arenaRankGold],
        startPoint: .leading, endPoint: .trailing
    )

    static let fightButtonGradient = staminaButtonGradient

    // ╔══════════════════════════════════════════════════════════╗
    // ║  FONTS                                                   ║
    // ╚══════════════════════════════════════════════════════════╝

    // MARK: - Fonts (AAA Typography Scale)

    /// The game's display face (2026-12-21, Art: "Oswald looks like a template —
    /// get rid of it everywhere"; picked A, Pirata One, OFL). Titles, names,
    /// results and button captions, in title case — never set it in capitals.
    /// Pirata's capitals run smaller than Oswald's, so these sizes are ×1.15.
    /// Numbers that are read as numbers (damage, ratings, stat totals, ladder
    /// values) stay on Oswald.
    /// Pirata One with Russian letters in it (`scripts/l10n/build_display_font.py`): Pirata itself has no Cyrillic.
    static let displayFace = "SkargathDisplay-Regular"
    /// How tall a capital stands, as a share of the type size (the font files'
    /// own cap heights). Lettering on a plate of a fixed height is measured by
    /// it, not by the line box: see `View.inkLine`.
    static let displayCapHeight: CGFloat = 0.793
    static let numeralCapHeight: CGFloat = 0.81
    /// Inter's, the reading face (`body`, `uiLabel`, `caption`).
    static let bodyCapHeight: CGFloat = 0.727
    /// Ruslan Display's, the Russian lettering.
    static let cyrillicCapHeight: CGFloat = 0.5
    // Oswald — numerals and tabular figures (see `displayFace` for words)
    static let cinematicTitle = Font.custom(displayFace, size: 46)
    /// A depth's name on the Descent's gate screen: hand-drawn gothic (Pirata One, OFL), Art's pick 2026-11-15.
    static let depthTitle = Font.custom(displayFace, size: 58)
    /// The gate screen's title on its skull crest (2026-12-19, Art's pick "B" + the crest).
    static let gateTitle = Font.custom(displayFace, size: 34)
    /// A hero's name on the plate under his wooden piece, on the gate's shelf (2026-12-26).
    static let gatePieceName = Font.custom(displayFace, size: 16)
    /// VICTORY / DEFEAT on the duel's painted banner (2026-12-20).
    static let duelVerdict = Font.custom(displayFace, size: 40)
    /// The numbers on the victory emblem's pennants: sized with the emblem, not with the text setting.
    static func victoryTally(_ size: CGFloat) -> Font { Font.custom("Oswald-Regular", fixedSize: size) }
    /// VS on the splash of blood as an arena fight opens (2026-12-24).
    static let arenaVersus = Font.custom(displayFace, size: 92)
    /// Hero Forge ledger (2026-12-17): names written in the Chronicler's book. Georgia ships with iOS.
    static let ledgerScript = Font.custom("Georgia-Italic", size: 21)
    /// Guided tutorial (2026-12-21): what the guide says, the hint under it, the name on the gold tab.
    static let guideHint = Font.custom("Oswald-Regular", size: 16)
    static let bossNameHero = Font.custom(displayFace, size: 60)       // Boss name on the pre-fight intro
    static let bossBackdropTitle = Font.custom(displayFace, size: 138) // Faded giant name behind a boss (decorative)
    static let combatCallout = Font.custom(displayFace, size: 55)      // DODGE / MISS combat callouts
    static let combatCalloutLarge = Font.custom(displayFace, size: 64) // CRIT combat callout
    static let title = Font.custom(displayFace, size: 32)
    static let section = Font.custom(displayFace, size: 25)
    // The Book in Russian: Pirata One has no Cyrillic. Smaller, because Ruslan is wider.
    static let titleCyrillic = Font.custom("RuslanDisplay", size: 27)
    static let sectionCyrillic = Font.custom("RuslanDisplay", size: 20)
    // The Library: the pages are set in an old printed face, one for each alphabet.
    static let loreText = Font.custom("IM_FELL_English_Roman", size: 18)
    static let loreItalic = Font.custom("IM_FELL_English_Italic", size: 18)
    static let loreTextCyrillic = Font.custom("OldStandardTT-Regular", size: 18)
    static let loreItalicCyrillic = Font.custom("OldStandardTT-Italic", size: 18)
    static let loreInitial = Font.custom(displayFace, size: 44)
    static let loreInitialCyrillic = Font.custom("RuslanDisplay", size: 36)
    /// The name of an act on its title card.
    static let questAct = Font.custom(displayFace, size: 66)
    static let questActCyrillic = Font.custom("RuslanDisplay", size: 46)
    static let loreSpine = Font.custom(displayFace, size: 18)
    static let loreSpineCyrillic = Font.custom("RuslanDisplay", size: 16)
    static let loreRow = Font.custom(displayFace, size: 22)
    static let loreRowCyrillic = Font.custom("RuslanDisplay", size: 17)
    static let loreLabel = Font.custom("Oswald-Regular", size: 16)
    /// What a hero shouts in the duel, in capitals (Art, 2026-12-30, of 22 pt: "very big; caps may stay,
    /// but smaller"). `ShoutPage` measures it: a fixed size.
    static let heroShoutFace = "Oswald-Regular"
    static let heroShoutSize: CGFloat = 16
    static let heroShout = Font.custom(heroShoutFace, fixedSize: heroShoutSize)
    static let heroShoutBone = Color(hex: 0xF6EAD0)
    static let heroShoutBlood = Color(hex: 0xFF4B38)         // his last words
    // Settings (2026-12-26): rows and small print in Oswald, like the orbs' labels, in both
    // languages. Art turned the Library's serifs down here.
    static let machineText = Font.custom("Oswald-Regular", size: 20)
    static let machineNoteFace = Font.custom("Oswald-Regular", size: 16)
    static let machineCode = Font.custom("Oswald-Regular", size: 29)
    static let worldNameCyrillic = Font.custom("RuslanDisplay", size: 28)
    static let cardTitle = Font.custom(displayFace, size: 21)
    /// Numbers stay in Oswald: Pirata One's blackletter figures read poorly in
    /// counters. `cardTitle` / `section` / `title` with monospaced digits map here.
    static let numeralSize: CGFloat = 20
    static let numeral = Font.custom("Oswald-Regular", size: numeralSize)
    static let numeralLarge = Font.custom("Oswald-Regular", size: 26)
    static let numeralHuge = Font.custom("Oswald-Regular", size: 34)
    static let arenaRating = Font.custom("Oswald-Regular", size: 36)   // Rating in the arena rank medallion
    // The spoils card (2026-12-26): the rival's name and line on his grave board,
    // the word on the first-win ribbon, the multiplier on its seal, an amount struck out.
    static let bountyName = Font.custom(displayFace, size: 25)
    static let bountyLine = Font.custom("IM_FELL_English_Italic", size: 16)
    static let spoilsRibbon = Font.custom(displayFace, size: 20)
    static let spoilsSeal = Font.custom("Oswald-Regular", size: 22)
    static let spoilsStruck = Font.custom("Oswald-Regular", size: 16)
    static let buttonLabel = Font.custom(displayFace, size: 21)
    static let buttonLabelCompactSize: CGFloat = 18
    static let buttonLabelCompact = Font.custom(displayFace, size: buttonLabelCompactSize) // Compact/small buttons
    // Dice table lettering (ribbons, plaques, damage burst) — Oswald, sized for the
    // 3D table; nothing under the 16 pt floor.
    static let diceRibbon = Font.custom("Oswald-Regular", size: 16)
    static let diceChipTag = Font.custom("Oswald-Regular", size: 16)
    // A blow's number over a duel portrait (2026-12-19, Art: "much bigger and more visible")
    static let diceStrikeNumber = Font.custom("Oswald-Regular", size: 64)
    static let diceStrikeNumberCrit = Font.custom("Oswald-Regular", size: 84)
    static let diceStrikeCrit = Font.custom("Oswald-Regular", size: 26)
    // Duel board (2026-12-19): the verdict plates, the lane labels, the order coin
    static let diceVerdictKeyword = Font.custom("Oswald-Regular", size: 17)
    static let diceVerdictValue = Font.custom("Oswald-Regular", size: 26)
    static let diceVerdictWord = Font.custom("Oswald-Regular", size: 20)
    static let diceLaneLabel = Font.custom("Oswald-Regular", size: 17)
    /// The last three seconds of a turn: a painted digit, so Pirata like the words.
    static let roundCountdown = Font.custom(displayFace, size: 124)
    static let diceOrderCoin = Font.custom("Oswald-Regular", size: 18)
    // Die sheet (2026-12-18)
    static let diceSheetTitle = Font.custom(displayFace, size: 28)
    static let diceSheetAction = Font.custom("Oswald-Regular", size: 22)
    static let diceSheetVerdict = Font.custom("Oswald-Regular", size: 32)
    // Item slots (2026-12-18): what is written on a slot's tabs and tags
    static let itemSlotTab = Font.custom("Oswald-Regular", size: 16)
    // The hero in his frame: the level on the seal, the name on the iron ribbon
    static let heroSealLevel = Font.custom("Oswald-Regular", size: 20)
    static let heroRibbonName = Font.custom(displayFace, size: 18)
    // The hall of champions (leaderboard, 2026-12-19): rows and the podium
    static let ladderPlaceFont = Font.custom("Oswald-Regular", size: 19)
    static let ladderNameFont = Font.custom(displayFace, size: 21)
    static let ladderValueFont = Font.custom("Oswald-Regular", size: 21)
    static let ladderPodiumName = Font.custom(displayFace, size: 20)
    static let ladderPodiumNameTop = Font.custom(displayFace, size: 22)
    static let ladderPodiumValue = Font.custom("Oswald-Regular", size: 19)
    static let ladderPodiumValueTop = Font.custom("Oswald-Regular", size: 22)
    static let ladderSealPlace = Font.custom("Oswald-Regular", size: 17)
    static let ladderYouTag = Font.custom("Oswald-Regular", size: 16)
    // The raven post (a conversation, 2026-12-19)
    static let scrollThreadName = Font.custom(displayFace, size: 30)
    static let scrollTime = Font.custom("Oswald-Regular", size: 16)
    static let scrollDuelTitle = Font.custom(displayFace, size: 23)
    // The armory (hero STATUS, 2026-12-19)
    static let statPlateName = Font.custom(displayFace, size: 22)
    static let statPlateTotal = Font.custom("Oswald-Regular", size: 38)
    static let statPlateEffect = Font.custom("Oswald-Regular", size: 17)
    static let statArenaTier = Font.custom(displayFace, size: 23)
    static let statArenaRating = Font.custom("Oswald-Regular", size: 52)
    static let statPlaqueValue = Font.custom("Oswald-Regular", size: 21)
    static let statLedgerValue = Font.custom("Oswald-Regular", size: 20)
    static let statBonusTag = Font.custom("Oswald-Regular", size: 17)
    // The forge (hero creation, 2026-12-29): medals under the card, the sheet on its back
    static let forgeMedalName = Font.custom(displayFace, size: 18)
    static let forgeMedalValue = Font.custom("Oswald-Regular", size: 17)
    static let forgeSheetStat = Font.custom("Oswald-Regular", size: 16)
    static let forgeSheetValue = Font.custom("Oswald-Regular", size: 18)
    // The wardrobe (appearance, 2026-12-19)
    static let wardrobeLookName = Font.custom(displayFace, size: 40)
    // Notifications (2026-12-18): a ribbon's line, "+75" beside the wallet, "NEED 320 MORE" under it
    static let heraldTitle = Font.custom(displayFace, size: 18)
    static let heraldTag = Font.custom("Oswald-Regular", size: 18)

    // Storybook narration (Dungeon Rush "The Descent" tale lines) — system serif italic
    static let tale = Font.system(size: 17, design: .serif).italic()

    // Inter — body text, UI labels, captions
    static let body = Font.custom("Inter-Regular", size: 16)
    static let uiLabel = Font.custom("Inter-Regular", size: 14)
    static let caption = Font.custom("Inter-Regular", size: 12)
    static let badge = Font.custom("Inter-Regular", size: 11).bold()

    // Special-purpose font tokens (SF Symbols, branded text, debug)
    static let iconHero = Font.system(size: 64)                       // Large decorative SF Symbols
    static let iconCinematic = Font.system(size: 44)                  // Ceremony SF Symbols
    static let iconLarge = Font.system(size: 24, design: .rounded)    // Featured SF Symbol icons
    static let iconMedium = Font.system(size: 20)                     // Medium emoji/SF Symbols
    static let iconSmall = Font.system(size: 14)                      // Small emoji/SF Symbols
    static let iconMini = Font.system(size: 12)                       // Mini emoji indicators
    static let iconFlame = Font.system(size: 11, design: .rounded)    // Smallest allowed icon (min 11pt)
    static let brandButtonTitle = Font.system(size: 19, weight: .medium)  // Sign in with Google title (SF beside Apple's own button)
    static let debugMono = Font.system(size: 12, weight: .medium, design: .monospaced) // Dev tools only
    static let debugMonoSmall = Font.system(size: 10, design: .monospaced)            // Catalog IDs

    // MARK: - Brand sign-in (Google's light theme, 2026-12-19)
    // Google's branding guidelines: white face, #747775 hairline, #1F1F1F title.
    // Not house colours — do not reuse them for anything but `SocialSignInButtons`.
    static let googleButtonFill = Color(hex: 0xFFFFFF)
    static let googleButtonStroke = Color(hex: 0x747775)
    static let googleButtonText = Color(hex: 0x1F1F1F)

    // MARK: - Opacity Scale

    static let opacityMicro: Double = 0.04
    static let opacitySoft: Double = 0.08
    static let opacityLight: Double = 0.12
    static let opacityMild: Double = 0.15
    static let opacityMedium: Double = 0.25
    static let opacityStrong: Double = 0.40
    static let opacityHeavy: Double = 0.60
    static let opacityDense: Double = 0.75
    static let opacityOpaque: Double = 0.85

    // ╔══════════════════════════════════════════════════════════╗
    // ║  GRADIENTS                                               ║
    // ╚══════════════════════════════════════════════════════════╝

    // MARK: - Gradients

    static let goldGradient = LinearGradient(
        colors: [gold, borderOrnament],
        startPoint: .top, endPoint: .bottom
    )

    static let xpGradient = LinearGradient(
        colors: [xpRing, Color(hex: 0x3B8BC4)],
        startPoint: .leading, endPoint: .trailing
    )

    static let staminaGradient = LinearGradient(
        colors: [stamina, btnOrangeBase],
        startPoint: .leading, endPoint: .trailing
    )

    static let progressGradient = LinearGradient(
        colors: [gold, borderOrnament],
        startPoint: .leading, endPoint: .trailing
    )

    static let bgGradient = LinearGradient(
        colors: [bgPrimary, Color(hex: 0x0D0D18)],
        startPoint: .top, endPoint: .bottom
    )

    // ╔══════════════════════════════════════════════════════════╗
    // ║  HELPERS                                                 ║
    // ╚══════════════════════════════════════════════════════════╝

    // MARK: - Helpers

    static func classColor(for charClass: CharacterClass) -> Color {
        switch charClass {
        case .warrior: classWarrior
        case .rogue: classRogue
        case .mage: classMage
        case .tank: classTank
        }
    }

    static func rarityColor(for rarity: ItemRarity) -> Color {
        switch rarity {
        case .common: rarityCommon
        case .uncommon: rarityUncommon
        case .rare: rarityRare
        case .epic: rarityEpic
        case .legendary: rarityLegendary
        }
    }

    static func rarityGlow(for rarity: ItemRarity) -> Color {
        switch rarity {
        case .common: rarityCommonGlow
        case .uncommon: rarityUncommonGlow
        case .rare: rarityRareGlow
        case .epic: rarityEpicGlow
        case .legendary: rarityLegendaryGlow
        }
    }

    /// Tier color by canonical tier key — the single mapping for the app.
    ///
    /// `TierBadge`, the arena rank pills and the rank-up ceremony all route
    /// here. An unknown key (a tier the server added after this build shipped)
    /// gets neutral styling rather than a wrong tier's color.
    static func rankColor(forTierKey key: String) -> Color {
        switch key {
        case "bronze":      rankBronze
        case "silver":      rankSilver
        case "gold":        rankGold
        case "platinum":    rankPlatinum
        case "diamond":     rankDiamond
        case "master":      rankMaster
        case "grandmaster": rankGrandmaster
        case "challenger":  rankChallenger
        default:            textSecondary
        }
    }

    /// Tier color for a rating.
    ///
    /// The thresholds that used to live here (Bronze below 1200, Silver at
    /// 1200…) were a third copy of the ladder, and disagreed with both the
    /// server and `PvPRank`. Classification now happens in exactly one place.
    static func rankColor(for rating: Int) -> Color {
        rankColor(forTierKey: PvPLadder.current.rank(for: rating).key)
    }

    // ╔══════════════════════════════════════════════════════════╗
    // MARK: - Specialized Colors (active usage)

    static let hpBlood = Color(hex: 0xC41E3A)    // Deep HP red for consumable/combat accents
}

// MARK: - Color hex initializer

extension Color {
    init(hex: UInt, opacity: Double = 1.0) {
        self.init(
            red: Double((hex >> 16) & 0xFF) / 255.0,
            green: Double((hex >> 8) & 0xFF) / 255.0,
            blue: Double(hex & 0xFF) / 255.0,
            opacity: opacity
        )
    }
}

// MARK: - Color convenience accessors

extension Color {
    static var bgAbyss: Color { DarkFantasyTheme.bgAbyss }
    static var bgPrimary: Color { DarkFantasyTheme.bgPrimary }
    static var bgBackdropLight: Color { DarkFantasyTheme.bgBackdropLight }
    static var textPrimary: Color { DarkFantasyTheme.textPrimary }
}

extension ShapeStyle where Self == Color {
    static var bgAbyss: Color { DarkFantasyTheme.bgAbyss }
    static var bgPrimary: Color { DarkFantasyTheme.bgPrimary }
    static var bgBackdropLight: Color { DarkFantasyTheme.bgBackdropLight }
    static var textPrimary: Color { DarkFantasyTheme.textPrimary }
}

// MARK: - Gate of Trials (tutorial, 2026-12-17)

extension DarkFantasyTheme {
    // Active seal: hammered gold
    static let gateSealLight = Color(hex: 0xFFF0B8)
    static let gateSealMid = Color(hex: 0xE2A83A)
    static let gateSealDeep = Color(hex: 0x8A5A14)
    static let gateSealRing = Color(hex: 0xFFD36B)
    static let gateSealInk = Color(hex: 0x3A2206)
    // Locked seal: iron
    static let gateIronLight = Color(hex: 0x6B6A72)
    static let gateIronDark = Color(hex: 0x2B2A31)
    static let gateIronEdge = Color(hex: 0x4A4850)
    static let gateIronGlyph = Color(hex: 0xB5B0BD)
    // Trial card and speech
    static let gateCardTop = Color(hex: 0x221C14)
    static let gateCardBottom = Color(hex: 0x15121A)
    static let gateCardEdge = Color(hex: 0xA8823A)
    static let gateLabel = Color(hex: 0xC9B27A)
    static let gateTitleGold = Color(hex: 0xF6E2A8)
    static let gateParchment = Color(hex: 0xE6DCC6)
    static let gateBody = Color(hex: 0xBFB6A3)
    // Ambience
    static let gateEmber = Color(hex: 0xFFB347)
    /// The Fate Dragon's runes and eyes (`FateDeckScene`).
    static let fateViolet = Color(hex: 0xA56BFF)
    static let gateFog = Color(hex: 0xAAAABE)
    /// Multiplied over the beast that keeps to the dark at the city gate.
    static let gateBeastDark = Color(hex: 0x42586A)
    static let gateDoorLight = Color(hex: 0xFFCF6A)

    static let gateTrialTitle = Font.custom("Oswald-Regular", size: 32)
    static let gateNumeral = Font.custom("Oswald-Regular", size: 13)
    static let gateRewardValue = Font.custom("Oswald-Regular", size: 22)
}

// MARK: - Item cards (2026-12-18)
//
// The painted item card (`ItemModalCard`): a frame per rarity over a leather
// card face. The tints are lighter cuts of the rarity colours so names and
// labels on the dark face pass 4.5:1.
extension DarkFantasyTheme {
    static let itemCardTintCommon = Color(hex: 0xD4D4D4)
    static let itemCardTintUncommon = Color(hex: 0x7FE27F)
    static let itemCardTintRare = Color(hex: 0x93B3FF)
    static let itemCardTintEpic = Color(hex: 0xCC94F5)
    static let itemCardTintLegendary = Color(hex: 0xFFD35E)

    static func itemCardTint(for rarity: ItemRarity) -> Color {
        switch rarity {
        case .common: itemCardTintCommon
        case .uncommon: itemCardTintUncommon
        case .rare: itemCardTintRare
        case .epic: itemCardTintEpic
        case .legendary: itemCardTintLegendary
        }
    }

    // Card face and the panels on it
    static let itemCardFace = Color(hex: 0x17161E)
    static let itemCardScrim = Color(hex: 0x09090E)
    static let itemCardEffect = Color(hex: 0xFFD86B)
    static let itemCardLoss = Color(hex: 0xFF7B7B)
    static let itemCardWarning = Color(hex: 0xFFB547)
    static let itemCardSaved = Color(hex: 0x9AF5C6)
    static let itemCardCrackShadow = Color(hex: 0x1A0606)
    // Stamps on the art: upgraded, failed, protected, broken
    static let itemCardStampMintTop = Color(hex: 0xB8F7D4)

    static let itemCardName = Font.custom("Oswald-Regular", size: 26)
    static let itemCardNameLong = Font.custom("Oswald-Regular", size: 22)
    static let itemCardLabel = Font.custom("Oswald-Regular", size: 16)
    static let itemCardValue = Font.custom("Oswald-Regular", size: 20)

    // The card without a scroll (2026-12-27): the name in Pirata, numbers in Oswald.
    static let itemCardTitle = Font.custom(displayFace, size: 36)
    static let itemCardTitleLong = Font.custom(displayFace, size: 29)
    static let itemCardStat = Font.custom("Oswald-Regular", size: 28)
    static let itemCardStatTight = Font.custom("Oswald-Regular", size: 22)
    static let itemCardDelta = Font.custom("Oswald-Regular", size: 18)
    static let itemCardAction = Font.custom(displayFace, size: 18)
    static let itemCardActionNumber = Font.custom("Oswald-Regular", size: 16)

    // The ranks of the Brood sets
    static let setRot = Color(hex: 0xB4DE6A)
    static let setFrost = Color(hex: 0xA5E2F7)
    static let setEclipse = Color(hex: 0xD3B4FF)
    static let setHide = Color(hex: 0xA9C4FF)
}

// MARK: - Hero card face (2026-12-18)
// The inside of the painted hero cards (arena deck): class mat, portrait, name,
// and the win-chance ring on the frame's corner (Art's pick A, "Hexbound — Arena hero card").

extension DarkFantasyTheme {
    /// Hero name on the card: bone, not gold — the art and the odds carry the colour.
    static let heroFaceNameInk = Color(hex: 0xF4E8CC)
    /// Warm light behind the head, over the dimmed class mat.
    // The win-chance ring: a dark socket with a bronze rim, like the level socket opposite.
    static let heroFaceRingRim = Color(hex: 0x8A6E45)
    static let heroFaceRingRimDark = Color(hex: 0x2A2118)
    static let heroFaceRingCenter = Color(hex: 0x1B1922)

    static let heroFaceName = Font.custom("Oswald-Regular", size: 24).weight(.medium)
    static let heroFaceOdds = Font.custom("Oswald-Regular", size: 19).weight(.semibold)
}

// MARK: - Talent tree (2026-12-18)
//
// The forged talent tree (Art's "Talent tree" canvas): painted frames and lane
// banners over the vault backdrop, glowing veins for learned links. Lane colours
// match each banner's cloth, lifted so the names pass 4.5:1 on the dark vault.
extension DarkFantasyTheme {
    // Lanes — warrior
    static let talentLaneResilience = Color(hex: 0x9DBFE3)
    static let talentLaneFaith = Color(hex: 0xEBCB7E)
    static let talentLaneExecutioner = Color(hex: 0xD3CABC)
    static let talentLaneBerserker = Color(hex: 0xEC6A55)
    static let talentLaneCrusader = Color(hex: 0xD9C79A)
    // Lanes — rogue
    static let talentLaneAssassin = Color(hex: 0xE07A6F)
    static let talentLaneDuelist = Color(hex: 0xB9C4CF)
    static let talentLaneSaboteur = Color(hex: 0xD8B65A)
    // Lanes — mage
    static let talentLanePyromancer = Color(hex: 0xF29A52)
    static let talentLaneArcanist = Color(hex: 0x9FB4F0)
    static let talentLaneCryomancer = Color(hex: 0xA8DDF5)
    // Lanes — tank
    static let talentLaneProtector = Color(hex: 0xE58B6E)
    static let talentLaneWarden = Color(hex: 0xC9C2AE)
    static let talentLaneJuggernaut = Color(hex: 0xD9A26B)
    /// Foundation / no lane.
    static let talentLaneNeutral = Color(hex: 0xE9DDBE)

    // Links
    static let talentGroove = Color(hex: 0x2B2219)        // empty channel every link runs in
    static let talentGrooveEdge = Color(hex: 0x050403)    // its dark rim
    static let talentChain = Color(hex: 0x6B5840)         // dotted chain to a lesser rune
    static let talentVein = Color(hex: 0xF2B54A)          // learned: molten vein
    static let talentVeinCore = Color(hex: 0xFFE9B0)      // the vein's hot core
    static let talentVeinGlow = Color(hex: 0xFF9A2E)      // glow around a vein
    static let talentStaged = Color(hex: 0xFFF1C9)        // staged, not applied: running light
    static let talentPath = Color(hex: 0xE8D7A8)          // path to a locked node
    static let talentReach = Color(hex: 0xE9B44C)         // next step from what is learned

    // Nodes
    static let talentSocketTop = Color(hex: 0x221B14)
    static let talentSocketBottom = Color(hex: 0x050403)
    static let talentMoltenLight = Color(hex: 0xE9B25C)
    static let talentMoltenMid = Color(hex: 0xB8621F)
    static let talentMoltenDeep = Color(hex: 0x5E230A)
    static let talentMoltenEdge = Color(hex: 0x1F0B04)
    static let talentStagedDeep = Color(hex: 0xD8B36A)
    static let talentStagedEdge = Color(hex: 0x3A2A12)
    static let talentPipOff = Color(hex: 0x231C15)
    static let talentPipOffEdge = Color(hex: 0x5A4A35)
    static let talentPipOn = Color(hex: 0xE3A33C)
    static let talentLabel = Color(hex: 0xD9C9A3)
    static let talentLabelLit = Color(hex: 0xF6E7C4)
    static let talentLabelLocked = Color(hex: 0x8A8170)

    // Card, dock and sheets
    static let talentMuted = Color(hex: 0xC9B48A)
    static let talentHint = Color(hex: 0xA6977A)
    static let talentGood = Color(hex: 0x9BD08F)
    static let talentBad = Color(hex: 0xF08C7A)
    static let talentFlavor = Color(hex: 0xB8A47E)

    static let talentHudPoints = Font.custom("Oswald-Regular", size: 30)
    static let talentLabelFont = Font.custom("Oswald-Regular", size: 16)
    static let talentLaneName = Font.custom("Oswald-Regular", size: 16)
    static let talentCardTag = Font.custom("Oswald-Regular", size: 16)
    static let talentCardName = Font.custom(displayFace, size: 30)
    static let talentCardValueSmall = Font.custom("Oswald-Regular", size: 22)
    static let talentStepNumber = Font.custom("Oswald-Regular", size: 16)
    static let talentSheetTitle = Font.custom(displayFace, size: 30)
    static let talentToastTitle = Font.custom(displayFace, size: 24)
    static let talentFlavorFont = Font.custom("Georgia-Italic", size: 16)
}

// MARK: - The duel board drawn flat (`DiceNestBoard`, 2026-12-27)

extension DarkFantasyTheme {
    /// The wood of `DiceTableScene`'s board, and its front edge in the light.
    static let duelBoard = Color(hex: 0x2B1B12)
    static let duelBoardEdge = Color(hex: 0x4B3120)
}

// MARK: - Title crest (the living logo, 2026-12-19)
//
// The motto ribbon, the slate a hero presses out of, and the embers
// (`HexboundCrest`, `CrestRibbon`, `CrestSoul`). Art's pick B of the tagline
// concepts: bone paint with an ink rim on blood-red leather.

extension DarkFantasyTheme {
    /// "Forge your Fate" on the ribbon: hand-drawn gothic (Pirata One, OFL).
    static let crestMotto = Font.custom(displayFace, size: 27)
    static let crestMottoBone = Color(hex: 0xF3E6C4)
    static let crestMottoBoneShade = Color(hex: 0xD8C49A)
    static let crestMottoInk = Color(hex: 0x140A0B)

    // A hero carved in the slate: the portrait's tones mapped onto the plate's stone.
    static let crestSlateDark = Color(hex: 0x0E1017)
    static let crestSlateMid = Color(hex: 0x5C6878)
    static let crestSlateLight = Color(hex: 0xCDD9E4)
    /// The hero's brightest spots (eyes, runes, gems) burning through the stone.
    static let crestSoulEmber = Color(hex: 0xE4C8FF)
    /// Violet light behind the hero and in the cracks.
    static let crestSoulGlow = Color(hex: 0xB060FF)
    static let crestCrackGlow = Color(hex: 0xBE78FF)
    static let crestCrackInk = Color(hex: 0x0F080A)
    static let crestSoulShadow = Color(hex: 0x08060A)
}

// MARK: - The open world (2026-12-23)
//
// `OpenWorldView`: the dark past the edge of the map, the card under it, the
// names on the ground. The painting's own colours live in OpenWorld.metal.

extension DarkFantasyTheme {
    /// Same as the mist at the world's edge in OpenWorld.metal.
    static let worldDark = Color(hex: 0x0B0F13)
    static let worldDock = Color(hex: 0x0C0B0A)
    static let worldInk = Color(hex: 0xFFF4DC)
    static let worldInkClosed = Color(hex: 0xC9BFA8)
    static let worldLine = Color(hex: 0xF0B45C)
    static let worldCleared = Color(hex: 0x9BD07A)
    static let worldSocket = Color(hex: 0x1B1815)
    static let worldSocketRim = Color(hex: 0x4A4238)
    static let worldLantern = Color(hex: 0xFFAA46)

    static let worldName = Font.custom(displayFace, size: 36)
    // What NPCs say (2026-12-27, Art: "the answer's text is very small"): `NPCSpokenLine`.
    static let npcTalk = Font.custom("Inter-Regular", size: 22)
    static let npcRemark = Font.custom("Inter-Regular", size: 20)
    static let npcNote = Font.custom("Inter-Regular", size: 18)
    /// The narrator: the same face, slanted here. The game carries no italic of Inter.
    static let npcNarration: Font = {
        guard let upright = UIFont(name: "Inter-Regular", size: 22) else { return npcTalk }
        let slant = CGAffineTransform(a: 1, b: 0, c: 0.2, d: 1, tx: 0, ty: 0)
        return Font(UIFont(descriptor: upright.fontDescriptor.withMatrix(slant), size: 22))
    }()
    static let npcNameCyrillic = Font.custom("RuslanDisplay", size: 16)
    static let npcChoice = Font.custom("Oswald-Regular", size: 20)
    static let worldLevel = Font.custom("Oswald-Regular", size: 17)
    /// A drop chance on the dungeon's page: the display face's digits blur into each other.
    static let dungeonChance = Font.custom("Oswald-Regular", size: 22)
    /// The level a closed place asks for, on the iron at the end of its chain.
    static let worldSealLevel = Font.custom("Oswald-Regular", size: 30)
    static let worldPinLineSize: CGFloat = 16
    static let worldPinLine = Font.custom("Oswald-Regular", size: worldPinLineSize)
    /// A dungeon's name on its plate, a thing's name under its marker, the
    /// boss's name in the card's window.
    static let worldPlateSize: CGFloat = 20
    static let worldPlate = Font.custom(displayFace, size: worldPlateSize)
    /// Ruslan is half as wide again: larger, and two plates would meet on the map of the world.
    static let worldPlateCyrillicSize: CGFloat = 16
    static let worldPlateCyrillic = Font.custom("RuslanDisplay", size: worldPlateCyrillicSize)
    static let worldMarker = Font.custom(displayFace, size: 17)
    static let worldBoss = Font.custom(displayFace, size: 29)
    static let worldCardName = Font.custom(displayFace, size: 32)

    /// A boss behind chains, and one nobody has met yet: laid over the art.
    static let worldChained = Color(hex: 0x9A9A9A)
    static let worldUnmet = Color(hex: 0x1E1C1C)

    /// The light of each land, behind the figure on its card.
    static func worldTint(_ dungeonId: String) -> Color { worldTints[dungeonId] ?? worldLine }
    private static let worldTints: [String: Color] = [
        "training_camp": Color(hex: 0xF09A3C),
        "desecrated_catacombs": Color(hex: 0xA98BE8),
        "volcanic_forge": Color(hex: 0xFF6A2A),
        "fungal_grotto": Color(hex: 0x9CC84A),
        "scorched_mines": Color(hex: 0xFF7A2E),
        "frozen_abyss": Color(hex: 0x8FD8F5),
        "realm_of_light": Color(hex: 0xFFDF7A),
        "shadow_realm": Color(hex: 0x9A5CFF),
        "clockwork_citadel": Color(hex: 0xE0A24A),
        "abyssal_depths": Color(hex: 0x4FC3C7),
        "infernal_throne": Color(hex: 0xFF4A3A),
        "dragon": Color(hex: 0xB45CFF),
    ]
}

// MARK: - Living dungeons (2026-12-24)
//
// `LivingDungeonView`: the shade behind the words. The worlds' own colours are in
// their scripts (Resources/LivingWorlds).

extension DarkFantasyTheme {
    static let livingDark = Color(hex: 0x050403)
    static let livingBlood = Color(hex: 0xE0573F)
}

// MARK: - The dragon's lair (2026-12-23)
//
// `DragonLairView`: his own violet, the light of each class's dice, the board.

extension DarkFantasyTheme {
    static let lairShade = Color(hex: 0x06040A)
    static let lairHex = Color(hex: 0x9A3BF0)
    static let lairSpark = Color(hex: 0xEBCBFF)
    static let lairAsh = Color(hex: 0xB8AD9C)

    static let lairGuardian = Color(hex: 0x78BEFF)
    static let lairWarrior = Color(hex: 0xFF6040)
    static let lairWarlock = Color(hex: 0xBE6EFF)
    static let lairAssassin = Color(hex: 0x78FF5A)

    static let lairSign = Font.custom(displayFace, size: 46)
    static let lairHeading = Font.custom(displayFace, size: 24)
}

// MARK: - Boss cinematics (2026-12-20)
//
// The intro before a boss fight, the boss breaking apart after the killing
// blow and the next boss awakening (`BossIntroOverlay`, `BossFinale`,
// `BossAwakeningOverlay`): the light of the cracks, the rim on a silhouette,
// the wax of the seal a new boss sleeps under.

extension DarkFantasyTheme {
    /// Fire in the cracks running over a boss before it breaks: core, body, edge.
    static let bossCrackCore = Color(hex: 0xFFF3C4)
    static let bossCrackFire = Color(hex: 0xFFB347)
    static let bossCrackEdge = Color(hex: 0xFF6A1A)
    /// The rim of a boss rising out of the dark, and the glow it leaves on the floor.
    static let bossEmberRim = Color(hex: 0xFF7A2E)
    /// Ash the broken boss leaves in the air.
    static let bossAsh = Color(hex: 0x4A3A5C)
    /// The stage number pressed into the seal's wax, and the light on its edge.
    static let bossSealInk = Color(hex: 0x5E1010)
    static let bossSealEdge = Color(hex: 0xFF9682)
    /// Red light behind a sealed boss.
    static let bossSealGlow = Color(hex: 0x781010)
}

// MARK: - The defeat emblem (2026-12-31)
//
// A lost fight's coat of arms and the coffin it ends in (`DefeatEmblem`): the
// victory's arms in a cold night, ash for its embers, and what is seen from
// inside the box.

extension DarkFantasyTheme {
    /// Night laid over the victory's spears, swords and He Who Remembers.
    static let defeatNight = Color(hex: 0x0A0E1C)
    /// The cold light behind the arms, and the red at their heart.
    static let defeatCorpseLight = Color(hex: 0x5C7AB0)
    static let defeatBlood = Color(hex: 0x961818)
    /// The banner's fall and the swords' ring: where the victory flashes warm.
    static let defeatFlash = Color(hex: 0xAABEE6)
    /// Ash in the air; every fifth flake, and a chip of a split die, is bone.
    static let defeatAsh = Color(hex: 0xA0A0AC)
    static let defeatBoneAsh = Color(hex: 0xD6CEBE)
    /// The numbers: what he dealt has gone pale, what he took burns.
    static let defeatDealt = Color(hex: 0xB9B3A4)
    static let defeatTaken = Color(hex: 0xFF5A47)
    /// A tomato on the eyes: what runs down from it, and the dark laid over its splat.
    static let defeatPulp = Color(hex: 0x96160E)
    static let defeatPulpDark = Color(hex: 0x3C0000)
    /// The dark inside the coffin, the light through its lid's seams, and the dust
    /// a nail knocks out of the wood.
    static let defeatBoards = Color(hex: 0x030202)
    static let defeatSeamLight = Color(hex: 0xFFC480)
    static let defeatNailDust = Color(hex: 0xBEAA8C)
}

// MARK: - The Hoard (2026-12-23)
//
// The goblin's shop (`CurrencyPurchaseView`, `Views/Shop/Hoard/`): ink on the
// parchment price tags, the lamps over the shelves, and the light each thing
// throws when it is taken off its shelf.

extension DarkFantasyTheme {
    static let hoardTagInk = Color(hex: 0x2B1709)
    static let hoardSoldInk = Color(hex: 0x7D1D12)
    /// The outline of the numbers painted over the goods.
    static let hoardOutline = Color(hex: 0x120B07)
    static let hoardInk = Color(hex: 0xFFF3D6)
    static let hoardInkDim = Color(hex: 0xDCCAA8)
    static let hoardFloor = Color(hex: 0x1A100A)
    static let hoardDark = Color(hex: 0x080507)
    static let hoardFlash = Color(hex: 0xFFF3D0)

    static let hoardLampWarm = Color(hex: 0xFFB45C)
    static let hoardLampViolet = Color(hex: 0xB98CFF)

    static let hoardAmber = Color(hex: 0xFFA63D)
    static let hoardEmber = Color(hex: 0xFF8B3D)
    static let hoardFire = Color(hex: 0xFF6A2B)
    static let hoardViolet = Color(hex: 0x9B6BFF)
    static let hoardAmethyst = Color(hex: 0xB05CFF)

    static let hoardPrice = Font.custom(displayFace, size: 22)
    static let hoardTagNote = Font.custom(displayFace, size: 16)
    static let hoardAmount = Font.custom("Oswald-Regular", size: 21)
    static let hoardAmountSmall = Font.custom("Oswald-Regular", size: 16)
    static let hoardName = Font.custom(displayFace, size: 38)
    static let hoardLoot = Font.custom("Oswald-Regular", size: 25)
}
