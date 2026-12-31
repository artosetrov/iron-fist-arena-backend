import SwiftUI

// MARK: - Claim Reward Modal
//
// Universal reward ceremony for ALL claim actions across the game:
//   • Shop contraband, special offers
//   • Daily login, daily quests (individual + bonus)
//   • Achievements, battle pass nodes
//
// Since 2026-10-22 the panel is a painted reward card (RewardCard.swift): the
// frame says where the reward came from (`family`), its metal what it is worth
// (`cardTier` — the richest of the window's own reading, the amounts and the
// loot), the illustration shows the most valuable thing in it (`cardArt`).
// Backdrop, rays, burst and the tick-up ceremony are unchanged.
//
// Usage:
//   .claimRewardModal(config: $vm.claimRewardConfig)
//
// Set `claimRewardConfig` to a non-nil value to present; the modal
// auto-dismisses when the user taps CONTINUE.

struct ClaimRewardConfig: Equatable {
    let title: String            // e.g. "REWARD CLAIMED!"
    let subtitle: String?        // e.g. "Contraband Drop #3"

    // Rewards — show counters for non-zero values
    let goldReward: Int
    let gemsReward: Int
    let xpReward: Int

    // Loot items / consumables (optional)
    let lootItems: [ClaimLootItem]

    // Dismiss callback (called when CONTINUE tapped)
    // Not part of Equatable — always treated as equal
    var onDismiss: (() -> Void)?

    // Card (2026-10-22). Where the reward came from, and — when the window knows
    // better than the amounts do (streak day, battle-pass level) — what it is worth,
    // and what the illustration shows. Defaults: a tribute card, tier and art from
    // the contents.
    var family: RewardCardFamily = .tribute
    var tier: RewardCardTier? = nil
    var art: RewardCardArt? = nil
    /// The hero already holds this reward when the modal opens (the caller
    /// credited it, optimistically or with the server's totals): the reward
    /// cells show the balances after it and the level bar. Leave it off when
    /// the reward lands on the hero later (a shop offer, a referral).
    var showsBalance: Bool = false

    /// The richest reading of this reward: the window's own tier, the amounts, the loot.
    var cardTier: RewardCardTier {
        let loot: [RewardCardTier?] = lootItems.map { RewardCardTier(rarity: $0.rarity) }
        return RewardCardTier.best([tier, RewardCardTier(gold: goldReward, gems: gemsReward, xp: xpReward)] + loot)
    }

    /// The illustration: the window's own, or the most valuable thing in the reward.
    var cardArt: RewardCardArt {
        art ?? .headline(
            gold: goldReward,
            gems: gemsReward,
            xp: xpReward,
            items: lootItems.map { (imageKey: $0.imageKey, rarity: $0.rarity) },
            hasConsumables: lootItems.contains { $0.fallbackIcon == "cross.vial" }
        )
    }

    /// View identity for the modal: replacing the config with different
    /// numbers (an optimistic modal corrected by the server) restarts the
    /// ceremony instead of keeping counters ticking toward stale targets.
    var identityKey: String {
        "\(title)|\(subtitle ?? "")|\(goldReward)|\(gemsReward)|\(xpReward)|"
            + lootItems.map { "\($0.id)x\($0.quantity)" }.joined(separator: ",")
    }

    static func == (lhs: ClaimRewardConfig, rhs: ClaimRewardConfig) -> Bool {
        lhs.title == rhs.title &&
        lhs.subtitle == rhs.subtitle &&
        lhs.goldReward == rhs.goldReward &&
        lhs.gemsReward == rhs.gemsReward &&
        lhs.xpReward == rhs.xpReward &&
        lhs.lootItems == rhs.lootItems
    }
}

struct ClaimLootItem: Equatable, Identifiable {
    let id: String
    let name: String
    let quantity: Int
    let imageKey: String?
    let fallbackIcon: String
    let rarity: ItemRarity
    let rarityColor: Color

    static func == (lhs: ClaimLootItem, rhs: ClaimLootItem) -> Bool {
        lhs.id == rhs.id && lhs.name == rhs.name && lhs.quantity == rhs.quantity
    }
}

// MARK: - View

struct ClaimRewardModalView: View {

    @Environment(AppState.self) private var appState

    let config: ClaimRewardConfig
    let onDismiss: () -> Void

    // MARK: Animation State

    @State private var showCard = false
    @State private var showTitle = false
    @State private var showRewards = false
    @State private var showLoot = false
    @State private var showButton = false
    @State private var titleGlowPulse = false
    @State private var screenFlashOpacity: Double = 0
    @State private var showRewardBurst = false

    // Tick-up counters
    @State private var goldDisplay = 0
    @State private var gemsDisplay = 0
    @State private var xpDisplay = 0
    /// Set by a tap on the backdrop: every remaining beat lands at once and
    /// CONTINUE is available immediately (it used to be locked for
    /// 1.2–1.8 s with taps on the backdrop swallowed).
    @State private var ceremonySkipped = false

    private let accentColor = DarkFantasyTheme.goldBright

    var body: some View {
        ZStack {
            // Dimmed background
            DarkFantasyTheme.bgModal
                .ignoresSafeArea()
                .contentShape(Rectangle())
                .onTapGesture { skipCeremony() } // absorb taps + skip ahead

            // Particles
            VictoryParticlesView(isVictory: true, particleCount: 25)
                .ignoresSafeArea()

            // Screen flash
            accentColor
                .ignoresSafeArea()
                .opacity(screenFlashOpacity)
                .allowsHitTesting(false)

            // Reward burst
            GeometryReader { geo in
                RewardBurstView(
                    style: .victory,
                    isActive: $showRewardBurst
                )
                .position(x: geo.size.width / 2, y: geo.size.height * 0.35)
            }
            .ignoresSafeArea()
            .allowsHitTesting(false)

            // Radial glow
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

            // Spinning rays
            SpinningRaysView()
                .ignoresSafeArea()
                .opacity(showCard ? 0.7 : 0)
                .animation(.easeIn(duration: 0.6), value: showCard)
                .allowsHitTesting(false)

            // The card
            RewardCardStage { width, artRatio in
                RewardCard(
                    family: config.family,
                    tier: config.cardTier,
                    art: config.cardArt,
                    width: width,
                    artRatio: artRatio,
                    header: {
                        RewardCardTitle(
                            title: config.title,
                            subtitle: config.subtitle,
                            color: accentColor,
                            glow: titleGlowPulse
                        )
                        .opacity(showTitle ? 1 : 0)
                    },
                    content: { cardContent },
                    actions: { continueButton }
                )
            }
            .opacity(showCard ? 1 : 0)
        }
        // VoiceOver stays on the card: the screen under it (CLAIM, UPGRADE…)
        // was reachable through it (QA 2026-12-21, as B23 / B59).
        .accessibilityAddTraits(.isModal)
        .onAppear {
            runCeremony()
        }
    }

    // MARK: - Card Content

    @ViewBuilder
    private var cardContent: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if hasRewards {
                rewardsSection
                    .opacity(showRewards ? 1 : 0)
                    .offset(y: showRewards ? 0 : 10)
            }
            if !config.lootItems.isEmpty {
                lootSection
                    .opacity(showLoot ? 1 : 0)
            }
        }
    }

    private var continueButton: some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiConfirm)
            onDismiss()
        } label: {
            Text(tr("Continue", "Дальше"))
                .font(DarkFantasyTheme.buttonLabel)
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.primary)
        .opacity(showButton ? 1 : 0)
        .offset(y: showButton ? 0 : 15)
        .shimmer(color: DarkFantasyTheme.goldBright, duration: 2.5)
        .glowPulse(color: DarkFantasyTheme.goldBright, intensity: 0.5, isActive: showButton)
    }

    // MARK: - Rewards

    private var hasRewards: Bool {
        config.goldReward > 0 || config.gemsReward > 0 || config.xpReward > 0
    }

    /// Gold, gems and XP as reward cells, counted by this card's tick-up; with
    /// `config.showsBalance`, the balances after them and the level bar.
    @ViewBuilder
    private var rewardsSection: some View {
        let hero = config.showsBalance ? appState.currentCharacter : nil
        let level = hero.flatMap {
            RewardCellLevel.after(level: $0.level, xp: $0.experience ?? 0, gained: config.xpReward)
        }
        RewardCells(items: [
            RewardCell.Item(kind: .gold, amount: config.goldReward, shown: goldDisplay, total: hero?.gold),
            RewardCell.Item(kind: .gems, amount: config.gemsReward, shown: gemsDisplay, total: hero?.gems),
            RewardCell.Item(kind: .xp, amount: config.xpReward, shown: xpDisplay, level: level),
        ])
        .padding(.vertical, LayoutConstants.spaceXS)
    }

    // MARK: - Loot

    @ViewBuilder
    private var lootSection: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Loot", "Добыча"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .tracking(2)

            // Card-sized tiles, three to a row: the card grows a row at a time.
            // (Plain stacks, not a lazy grid: the stage measures the card's ideal height.)
            let rows = stride(from: 0, to: config.lootItems.count, by: Self.lootPerRow).map {
                Array(config.lootItems[$0..<min($0 + Self.lootPerRow, config.lootItems.count)])
            }
            VStack(spacing: LayoutConstants.spaceSM) {
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    HStack(spacing: LayoutConstants.spaceSM) {
                        ForEach(row) { item in
                            // The name under the slot, not on its tab: a 72 pt
                            // tab read "1 Stamina…" (audit 2026-12-22).
                            VStack(spacing: LayoutConstants.spaceXS) {
                                lootItemCard(item)
                                    .frame(width: Self.lootTile, height: Self.lootTile)
                                Text(item.name.tr)
                                    .font(DarkFantasyTheme.body)
                                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                                    .multilineTextAlignment(.center)
                                    .lineLimit(3)
                                    .minimumScaleFactor(0.85)
                                    // A lone item or a pair has room for a wide
                                    // name; three share the card's 80 pt columns.
                                    .frame(width: row.count < 3 ? 116 : RewardCardLayout.lootCellWidth)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .accessibilityElement(children: .combine)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private static var lootTile: CGFloat { RewardCardLayout.lootTile }
    private static var lootPerRow: Int { RewardCardLayout.lootPerRow }

    @ViewBuilder
    private func lootItemCard(_ item: ClaimLootItem) -> some View {
        let label = item.quantity > 1 ? "×\(item.quantity)" : ""
        ItemCardView(
            rarity: item.rarity,
            imageKey: item.imageKey,
            imageUrl: nil,
            fallbackIcon: item.fallbackIcon,
            context: .offerReward(label: label),
            onTap: {}
        )
        .allowsHitTesting(false)
    }

    // MARK: - Ceremony

    private func runCeremony() {
        // 0.0s — Screen flash + card appears
        screenFlashOpacity = 0.35
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            screenFlashOpacity = 0
        }
        withAnimation(MotionConstants.dramatic) {
            showCard = true
        }

        // 0.25s — Title slam
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.fast) {
            HapticManager.heavy()
            SFXManager.shared.play(.uiRewardClaim)
            withAnimation(MotionConstants.springBouncy) {
                showTitle = true
            }
        }

        // 0.4s — Reward burst
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.normal) {
            showRewardBurst = true
            HapticManager.victory()
        }

        // 0.6s — Title glow pulsing
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.reward) {
            withAnimation(MotionConstants.pulse) {
                titleGlowPulse = true
            }
        }

        // 0.45s — Rewards appear + tick-up (was 0.8 s: the card read as
        // empty while the title slammed in — QA 2026-12-16)
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45) {
            guard !ceremonySkipped else { return }
            withAnimation(.easeOut(duration: MotionConstants.fast)) {
                showRewards = true
            }
            rollUp(to: config.goldReward, binding: $goldDisplay, duration: MotionConstants.tickUpDuration)
            rollUp(to: config.gemsReward, binding: $gemsDisplay, duration: MotionConstants.tickUpDuration)
            rollUp(to: config.xpReward, binding: $xpDisplay, duration: MotionConstants.tickUpDuration)
        }

        // 1.4s — Loot section
        let lootTime: Double = 1.0
        if !config.lootItems.isEmpty {
            DispatchQueue.main.asyncAfter(deadline: .now() + lootTime) {
                guard !ceremonySkipped else { return }
                withAnimation(.easeOut(duration: MotionConstants.fast)) {
                    showLoot = true
                }
                HapticManager.medium()
                SFXManager.shared.play(.itemDrop)
            }
        }

        // 1.8s (or 1.4s if no loot) — Continue button
        let buttonTime = config.lootItems.isEmpty ? 0.8 : lootTime + 0.3
        DispatchQueue.main.asyncAfter(deadline: .now() + buttonTime) {
            guard !ceremonySkipped else { return }
            withAnimation(.easeOut(duration: MotionConstants.fast)) {
                showButton = true
            }
        }
    }

    /// Jump to the end state of the ceremony (backdrop tap).
    private func skipCeremony() {
        guard !ceremonySkipped, !showButton else { return }
        ceremonySkipped = true
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            showCard = true
            showTitle = true
            showRewards = true
            showLoot = !config.lootItems.isEmpty
            showButton = true
            goldDisplay = config.goldReward
            gemsDisplay = config.gemsReward
            xpDisplay = config.xpReward
        }
    }

    // MARK: - Tick-Up Helper

    private func rollUp(to target: Int, binding: Binding<Int>, duration: Double) {
        guard target > 0 else { return }
        let steps = 12
        // Small rewards (≤ steps) would render 0-frames mid-animation due to
        // floor(target * i / steps) = 0 for early steps. Snap to final value
        // immediately so the user never sees a misleading "+0" frame.
        guard target > steps else {
            withAnimation(.easeOut(duration: 0.18)) {
                binding.wrappedValue = target
            }
            HapticManager.light()
            return
        }
        let stepDuration = duration / Double(steps)
        for i in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + stepDuration * Double(i)) {
                guard !ceremonySkipped else { return }
                withAnimation(.linear(duration: stepDuration)) {
                    binding.wrappedValue = Int(Double(target) * Double(i) / Double(steps))
                }
                if i == steps { HapticManager.light() }
            }
        }
    }
}

// MARK: - View Modifier for easy presentation

extension View {
    /// Present a claim reward modal over the current view.
    /// Set `config` to non-nil to show; set to nil to dismiss.
    func claimRewardModal(config: Binding<ClaimRewardConfig?>) -> some View {
        self.overlay {
            if let cfg = config.wrappedValue {
                ClaimRewardModalView(config: cfg) {
                    cfg.onDismiss?()
                    config.wrappedValue = nil
                }
                .id(cfg.identityKey)
                .transition(.opacity)
                .animation(MotionConstants.snappy, value: config.wrappedValue != nil)
                // No .zIndex here: this is a single-child .overlay, its own
                // stacking context, so a zIndex would be compared against
                // nothing. It sits above whatever it is attached to because
                // an overlay always does. (Was .zIndex(999) — see ZLayer.)
            }
        }
    }
}

// MARK: - Convenience builders from OfferContent

extension ClaimRewardConfig {
    /// Build config from an array of OfferContent (used by shop contraband & special offers).
    static func fromOfferContents(
        title: String,
        subtitle: String? = nil,
        contents: [OfferContent],
        family: RewardCardFamily = .merchant,
        onDismiss: (() -> Void)? = nil
    ) -> ClaimRewardConfig {
        var gold = 0, gems = 0, xp = 0
        var loot: [ClaimLootItem] = []

        for content in contents {
            switch content.type {
            case "gold":
                gold += content.quantity
            case "gems":
                gems += content.quantity
            case "xp":
                xp += content.quantity
            case "consumable":
                loot.append(ClaimLootItem(
                    id: content.id ?? UUID().uuidString,
                    name: Self.consumableName(content.id),
                    quantity: content.quantity,
                    imageKey: content.id,
                    fallbackIcon: "cross.vial",
                    rarity: .uncommon,
                    rarityColor: DarkFantasyTheme.rarityUncommon
                ))
            case "item":
                loot.append(ClaimLootItem(
                    id: content.id ?? UUID().uuidString,
                    name: content.id ?? tr("Item", "Вещь"),
                    quantity: content.quantity,
                    imageKey: content.id,
                    fallbackIcon: "shippingbox",
                    rarity: .rare,
                    rarityColor: DarkFantasyTheme.rarityRare
                ))
            default:
                break
            }
        }

        return ClaimRewardConfig(
            title: title,
            subtitle: subtitle,
            goldReward: gold,
            gemsReward: gems,
            xpReward: xp,
            lootItems: loot,
            onDismiss: onDismiss,
            family: family
        )
    }

    private static func consumableName(_ id: String?) -> String {
        guard let id else { return tr("Potion", "Зелье") }
        // The catalog's own name: "Large Stamina Potion", not "Stamina Potion Large".
        return ConsumableCatalog.displayName(forKnownOrRaw: id)
    }
}
