import SwiftUI

/// The result of a fight or a find, on a painted reward card (`RewardCard`).
///
/// Used by:  CombatResultDetailView (arena, PvP, challenges, training),
/// DungeonDefeatView, LootDetailView. DungeonVictoryView draws its own card
/// (stars, the dungeon's progress, the next boss).
///
/// The card's family, tier and illustration come from `BattleResultConfig`
/// (`cardFamily`, `resolvedCardTier`, `resolvedCardArt`); a loss dims it.
/// Around it, the ceremony:
///  • Screen flash (gold=victory, red=defeat) (Motion Audit §2.12)
///  • RewardBurstView particle explosion on victory
///  • Pulsing title glow (victory=gold, defeat=red)
///  • Staggered reward counters with tick-up
///  • Loot tiles flipped one by one (per-item haptics scaled by rarity)
///  • Shake + haptic on defeat
///  • Primary CTA: gold glowPulse + shimmer (victory) / red glowPulse (defeat)
///  • HapticManager integration throughout ceremony
///
/// Everything is laid out from the first frame and revealed with opacity, so
/// the stage never jumps between its full and compact sizes mid-ceremony.
struct BattleResultCardView: View {

    // MARK: - Config

    let config: BattleResultConfig

    // MARK: - Animation State

    @State var showCard = false
    @State var showTitle = false
    @State var showRewards = false
    @State var showLoot = false
    @State var showButtons = false
    @State var titleGlowPulse = false
    @State var shakeOffset: CGFloat = 0
    @State var revealedLootIndices: Set<Int> = []

    // Ceremony enhancements (Motion Audit §2.12, §3.8)
    @State var screenFlashOpacity: Double = 0
    @State var showRewardBurst = false
    @Environment(\.accessibilityReduceMotion) var reduceMotion

    // Reward counter roll-ups
    @State var goldDisplay = 0
    @State var xpDisplay = 0
    @State var ratingDisplay = 0

    // Per-item reveal state (Gold / XP / Rating staggered fade-in)
    // NOTE: defaults to true as a safety net — staggered reveal flips them to false
    // at start of runAnimationSequence and then back to true on schedule. If reveal
    // logic fails for any reason, items remain visible rather than disappearing.
    @State var goldItemVisible = true
    @State var xpItemVisible = true
    @State var ratingItemVisible = true

    // Rating line's completion pulse (1.0 → 0.7 → 1.0 when its count lands;
    // the gold and XP cells glow instead)
    @State var ratingPulseOpacity: Double = 1.0

    // Hero XP counter roll-up
    @State var xpHeroDisplay: Int = 0

    // Victory stars
    @State var revealedStars: Int = 0

    // The spoils card (ArenaSpoils.swift): the rival's coffin (its clock, whether
    // it has played, its sounds), the first-win ribbon, its seal, the struck-out
    // amounts.
    @State var coffinStart: Date?
    @State var isCoffinShut = false
    @State var coffinBlows: Task<Void, Never>?
    @State var showFirstWinRibbon = false
    @State var showFirstWinSeal = false
    @State var showFirstWinStruck = false

    // The rewards phase (`runRewardsPhase`): due at its moment in the
    // ceremony, started once — later if the server is still counting.
    @State var rewardsDue = false
    @State var rewardsStarted = false

    // Combat log section (collapsed by default)
    @State var showCombatLog: Bool = false

    var body: some View {
        ZStack {
            // Dimmed background
            DarkFantasyTheme.bgModal
                .ignoresSafeArea()
                .onTapGesture { } // absorb taps

            // Particles behind card
            VictoryParticlesView(
                isVictory: config.isVictory,
                particleCount: config.isVictory ? 35 : 15
            )
            .ignoresSafeArea()

            // Screen flash overlay (gold on victory, red on defeat)
            accentColor
                .ignoresSafeArea()
                .opacity(screenFlashOpacity)
                .allowsHitTesting(false)

            // Reward burst particles (victory only)
            if config.isVictory {
                GeometryReader { geo in
                    RewardBurstView(
                        style: .victory,
                        isActive: $showRewardBurst
                    )
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.35)
                }
                .ignoresSafeArea()
                .allowsHitTesting(false)
            }

            // Color glow behind card
            RadialGradient(
                colors: [
                    accentColor.opacity(0.2),
                    accentColor.opacity(0.05),
                    Color.clear
                ],
                center: .center,
                startRadius: 0,
                endRadius: 300
            )
            .ignoresSafeArea()
            .opacity(showCard ? 1 : 0)

            // Spinning rays behind card
            SpinningRaysView()
                .ignoresSafeArea()
                .opacity(showCard ? 0.7 : 0)
                .animation(.easeIn(duration: 0.6), value: showCard)
                .allowsHitTesting(false)

            // The card. The stage shrinks the illustration, then scrolls, when
            // the whole card does not fit — the buttons stay reachable.
            RewardCardStage { width, artRatio in
                RewardCard(
                    family: config.cardFamily,
                    tier: config.resolvedCardTier,
                    dimmed: !config.isVictory,
                    art: config.resolvedCardArt,
                    width: width,
                    artRatio: artRatio,
                    header: { cardHeader(width: width, artRatio: artRatio) },
                    content: { cardContent },
                    actions: { actionsSection }
                )
            }
            .offset(x: shakeOffset)
            .opacity(showCard ? 1 : 0)
        }
        .onAppear {
            runAnimationSequence()
        }
        .onDisappear {
            coffinBlows?.cancel()
            if coffinStart != nil { isCoffinShut = true }
        }
        // A dice duel's rewards can land before or after their moment.
        .onChange(of: rewardsDue) { _, due in
            if due, !config.rewardsPending { runRewardsPhase() }
        }
        .onChange(of: config.rewardsPending) { _, pending in
            if !pending, rewardsDue { runRewardsPhase() }
        }
    }

    // MARK: - Accent Color

    var accentColor: Color {
        config.isVictory ? DarkFantasyTheme.goldBright : DarkFantasyTheme.danger
    }

    // MARK: - Card Content

    @ViewBuilder
    var cardContent: some View {
        if let spoils = config.spoils {
            spoilsCardContent(spoils)
        } else if let duel = config.duel {
            duelCardContent(duel)
        } else {
            classicCardContent
        }
    }

    /// Dungeon / training / loot layout.
    @ViewBuilder
    var classicCardContent: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Victory stars — one row, a short label each
            if let conditions = config.starConditions, config.isVictory, !conditions.isEmpty {
                RewardCardStars(stars: conditions, revealed: revealedStars)
            }

            // Subtitle (near-miss motivation or general)
            if let gap = config.levelGap {
                LevelGapPlate(gap: gap, says: .wayBack)
                    .opacity(showTitle ? 1 : 0)
            } else if let subtitle = config.subtitle {
                subtitleText(subtitle)
            }

            // Rewards — one panel: the rating (if it moved), gold and XP, the
            // first-win tag on its edge
            if hasRewards {
                rewardsSection(ratingBefore: nil)
                    .opacity(showRewards ? 1 : 0)
                    .offset(y: showRewards ? 0 : 10)
            }

            // XP Bar — HERO SIZE with numbers, unless the XP cell carries the level bar
            if config.xpLevel == nil, let xpBarConfig = config.xpBarConfig {
                heroXpBarView(xpBarConfig)
                    .opacity(showRewards ? 1 : 0)
            }

            // Dungeon Progress (optional)
            if let dungeonProgress = config.dungeonProgress {
                dungeonProgressBar(dungeonProgress)
                    .opacity(showRewards ? 1 : 0)
            }

            // Loot section
            if !config.lootItems.isEmpty {
                lootSection
                    .opacity(showLoot ? 1 : 0)
            }

            // Combat log (optional — PvP/Arena) — collapsible round summary
            if !config.combatLog.isEmpty {
                combatLogSection
                    .opacity(showButtons ? 1 : 0)
            }
        }
    }

    /// The buttons, in the card's action band.
    var actionsSection: some View {
        buttonsSection
            .opacity(showButtons ? 1 : 0)
            .offset(y: showButtons ? 0 : 15)
    }

    // MARK: - Title

    /// What stands on the illustration's fade: the title, or on the spoils card
    /// the beaten rival's coffin.
    @ViewBuilder
    func cardHeader(width: CGFloat, artRatio: CGFloat) -> some View {
        if let spoils = config.spoils {
            coffinHeader(spoils, width: width, artRatio: artRatio)
        } else {
            titleView
        }
    }

    /// The title on the illustration's fade (with the card's gold divider).
    var titleView: some View {
        RewardCardTitle(title: config.title, color: accentColor, glow: titleGlowPulse)
            .opacity(showTitle ? 1 : 0)
    }

    /// Near-miss motivation on a loss (gold), a plain line on a win.
    func subtitleText(_ subtitle: String) -> some View {
        Text(subtitle)
            .font(DarkFantasyTheme.body)
            .foregroundStyle(!config.isVictory ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
            .multilineTextAlignment(.center)
            // A long line wraps; the stage must not squeeze it into an ellipsis.
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
            .opacity(showTitle ? 1 : 0)
    }

    // MARK: - Rewards

    var hasRewards: Bool {
        (config.goldReward ?? 0) > 0 || (config.xpReward ?? 0) > 0 || (config.ratingChange ?? 0) != 0
    }
}
