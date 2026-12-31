import SwiftUI

/// W2.D3 — Tutorial victory overlay.
///
/// Shown after the scripted first fight resolves. Reveals rewards with a
/// staggered opacity fade (no scale, per design preference) and then routes
/// the player to the game.
///
/// Flow: tutorialVictory → game
///
/// Rewards read from `appState.tutorialRewards` which was populated by
/// `TutorialFightViewModel.resolve`. If the payload is missing (shouldn't
/// happen, but defensive), we skip straight to the game.
///
/// Since 2026-10-22 the rewards sit on an arena reward card (RewardCard.swift):
/// iron — the first fight — with the new hero as the illustration.
struct VictoryOverlayView: View {
    let heroName: String

    @Environment(AppState.self) private var appState

    @State private var titleOpacity: Double = 0
    /// The gold and XP cells start (and stagger themselves) when this turns on.
    @State private var goldRowOpacity: Double = 0
    @State private var itemRowOpacity: Double = 0
    @State private var levelUpRowOpacity: Double = 0
    @State private var statPointsRowOpacity: Double = 0
    @State private var passivePointsRowOpacity: Double = 0
    @State private var ctaOpacity: Double = 0
    @State private var didAdvance = false

    var body: some View {
        ZStack {
            // Dark ceremonial backdrop
            DarkFantasyTheme.bgPrimary
                .ignoresSafeArea()

            Image("bg-arena")
                .resizable()
                .scaledToFill()
                .opacity(0.25)
                .ignoresSafeArea()

            RadialGradient(
                colors: [DarkFantasyTheme.gold.opacity(0.15), .clear],
                center: .center,
                startRadius: 40,
                endRadius: 400,
            )
            .ignoresSafeArea()

            RewardCardStage { width, artRatio in
                RewardCard(
                    family: .arena,
                    tier: .iron,
                    art: heroArt,
                    width: width,
                    artRatio: artRatio,
                    header: {
                        RewardCardTitle(
                            title: tr("Victory", "Победа"),
                            subtitle: tr("Well fought, \(heroName).", "Хороший бой, \(heroName)."),
                            color: DarkFantasyTheme.gold
                        )
                        .opacity(titleOpacity)
                    },
                    content: { rewardRows },
                    actions: { continueButton }
                )
            }
            .opacity(titleOpacity)
        }
        .onAppear(perform: startRevealSequence)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Victory. Continue to the city.")
    }

    // MARK: - Card

    /// The hero who just won; the arena's victory painting if the hero is not loaded yet.
    private var heroArt: RewardCardArt {
        guard let hero = appState.currentCharacter else {
            return RewardCardArt(subject: .none, backdrop: "onboarding-victory")
        }
        return .hero(skinKey: hero.avatar, characterClass: hero.characterClass, seed: hero.id)
    }

    /// Reward lines, revealed one after another.
    @ViewBuilder
    private var rewardRows: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            if let rewards = appState.tutorialRewards {
                // The hero was reloaded from the server before this opened,
                // so it already holds the gold and XP: balance and level bar.
                let hero = appState.currentCharacter
                RewardCells(items: [
                    RewardCell.Item(kind: .gold, amount: rewards.gold, total: hero?.gold),
                    RewardCell.Item(kind: .xp, amount: rewards.xp, level: hero.flatMap {
                        RewardCellLevel.after(level: $0.level, xp: $0.experience ?? 0, gained: rewards.xp)
                    }),
                ], isActive: goldRowOpacity > 0)

                if let itemName = rewards.itemName {
                    RewardCardRow(
                        icon: UIImage(named: rewards.itemCatalogKey) != nil ? rewards.itemCatalogKey : "reward-loot",
                        value: itemName.uppercased(),
                        label: "",
                        color: DarkFantasyTheme.textPrimary
                    )
                    .opacity(itemRowOpacity)
                }

                if rewards.leveledUp, let newLevel = rewards.newLevel {
                    RewardCardRow(icon: "reward-level-up", value: tr("LEVEL \(newLevel)", "УРОВЕНЬ \(newLevel)"), label: tr("reached", "взят"),
                                  color: DarkFantasyTheme.toastLevelUp)
                        .opacity(levelUpRowOpacity)
                }

                if rewards.statPointsAwarded > 0 {
                    RewardCardRow(
                        icon: "reward-level-up",
                        value: "+\(rewards.statPointsAwarded)",
                        label: rewards.statPointsAwarded == 1 ? tr("Stat Point", "Очко характеристик") : tr("Stat Points", "Очки характеристик"),
                        color: DarkFantasyTheme.gold
                    )
                    .opacity(statPointsRowOpacity)
                }

                if rewards.passivePointsAwarded > 0 {
                    RewardCardRow(
                        icon: "reward-first-win",
                        value: "+\(rewards.passivePointsAwarded)",
                        label: rewards.passivePointsAwarded == 1 ? tr("Passive Point", "Очко талантов") : tr("Passive Points", "Очки талантов"),
                        color: DarkFantasyTheme.toastLevelUp
                    )
                    .opacity(passivePointsRowOpacity)
                }
            }
        }
    }

    private var continueButton: some View {
        Button {
            advance()
        } label: {
            Text(tr("Continue", "Дальше"))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.primary)
        .opacity(ctaOpacity)
    }

    // MARK: - Reveal Sequence

    private func startRevealSequence() {
        HapticManager.rankUp()
        SFXManager.shared.play(.uiConfirm)

        // Staggered opacity reveal — no scale animations (per design preference)
        withAnimation(.easeOut(duration: 0.5)) {
            titleOpacity = 1
        }
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(.easeOut(duration: 0.4)) { goldRowOpacity = 1 }
            // The XP cell follows a beat later on its own; the next row after it.
            try? await Task.sleep(for: .milliseconds(500))
            withAnimation(.easeOut(duration: 0.4)) { itemRowOpacity = 1 }
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeOut(duration: 0.4)) { levelUpRowOpacity = 1 }
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeOut(duration: 0.4)) { statPointsRowOpacity = 1 }
            try? await Task.sleep(for: .milliseconds(250))
            withAnimation(.easeOut(duration: 0.4)) { passivePointsRowOpacity = 1 }
            try? await Task.sleep(for: .milliseconds(400))
            withAnimation(.easeOut(duration: 0.4)) { ctaOpacity = 1 }
        }
    }

    // MARK: - Advance

    private func advance() {
        guard !didAdvance else { return }
        didAdvance = true
        HapticManager.heavy()
        SFXManager.shared.play(.uiConfirm)

        // Queue building unlocks so the hub can ceremonialize them
        if let unlocks = appState.tutorialRewards?.unlocks, !unlocks.isEmpty {
            appState.pendingBuildingUnlocks = unlocks
        }

        withAnimation(.easeInOut(duration: 0.35)) {
            appState.currentScreen = .game
        }
    }
}
