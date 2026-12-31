import SwiftUI

/// The end of a descent (Dungeon Rush v2) as a dungeon reward card
/// (`RewardCard.swift`, 2026-10-22): what the hero carried out of the dark — or,
/// after a fall, what the dark kept — and the way back in. Covers the run screen
/// once the server's snapshot says the run is over, fading in a beat late so the
/// last blow's effects play first; the view model has already played the
/// outcome's sound and haptic.
struct DescentResultCard: View {
    @Environment(AppState.self) private var appState
    let result: DescentResult
    /// The depth the run ended on (`DescentSnapshot.depthKey` / `.depthRoman`).
    let depthKey: String
    let depthRoman: String
    let staminaCost: Int
    let isStarting: Bool
    let onAgain: () -> Void
    let onLeave: () -> Void

    @State private var revealed = false
    @State private var burst = false
    /// Where the run's reward went, for the reward cells: the gold balance and
    /// the level bar, read when the card shows (the server's totals are on the
    /// hero by then — `DescentViewModel.applyRewards`).
    @State private var cellGoldTotal: Int?
    @State private var cellXpLevel: RewardCellLevel?

    /// Long enough for the floating numbers and the coin rain of the last action.
    private static let revealDelay: Double = 0.9

    /// A fall or a retreat: half the bag stays below.
    private var fell: Bool { result.outcome == "dead" || result.outcome == "abandoned" }

    var body: some View {
        ZStack {
            DescentBackdrop(asset: sceneAsset, dim: 0.4)
                .ignoresSafeArea()
            DescentVignette()
                .ignoresSafeArea()

            RewardCardStage { width, artRatio in
                RewardCard(
                    family: .dungeon,
                    tier: tier,
                    dimmed: fell,
                    art: art,
                    width: width,
                    artRatio: artRatio,
                    header: {
                        RewardCardTitle(
                            title: title,
                            subtitle: subtitle,
                            color: fell ? DarkFantasyTheme.danger : DarkFantasyTheme.goldBright
                        )
                        .rewardBurst(isActive: $burst, style: .gold)
                    },
                    content: { rewards },
                    actions: { buttons }
                )
            }
        }
        .opacity(revealed ? 1 : 0)
        // The run screen sits under `.transaction { animation = nil }`, so the
        // reveal carries its own animation.
        .animation(.easeOut(duration: MotionConstants.reward), value: revealed)
        // Until it shows, the run screen underneath keeps its last beat (and its
        // own way out).
        .allowsHitTesting(revealed)
        .accessibilityHidden(!revealed)
        .onAppear {
            DispatchQueue.main.asyncAfter(deadline: .now() + Self.revealDelay) {
                captureRewardCells()
                revealed = true
                guard !fell else { return }
                DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.normal) { burst = true }
            }
        }
    }

    // MARK: - Reading

    /// The run's XP came in kill by kill (level-ups already shown), so the bar
    /// is read back from where the hero ended: a run worth more than a level
    /// reads as one.
    private func captureRewardCells() {
        guard let char = appState.currentCharacter else { return }
        if result.keptGold > 0 {
            cellGoldTotal = char.gold
        }
        cellXpLevel = RewardCellLevel.after(level: char.level, xp: char.experience ?? 0, gained: result.xp)
    }

    private var title: String {
        switch result.outcome {
        case "victory": tr("Victory!", "Победа!")
        case "escaped": tr("ESCAPED", "ВЫБРАЛСЯ")
        case "abandoned": tr("ABANDONED", "БРОШЕНО")
        default: tr("Defeat", "Поражение")
        }
    }

    private var subtitle: String {
        switch result.outcome {
        case "victory": tr("The deep is conquered", "Глубина взята")
        case "escaped": tr("Back in the daylight", "Снова на свету")
        case "abandoned": tr("You turned back", "Ты повернул назад")
        default: tr("You fell in the dark", "Ты упал в темноте")
        }
    }

    /// What came out decides the metal (shards are pieces, not items, and do not
    /// count); conquering all three depths is at least gold.
    private var tier: RewardCardTier {
        let items: [RewardCardTier?] = result.keptItems.filter { !$0.isShard }.map { RewardCardTier(rarity: $0.itemRarity) }
        let floor: RewardCardTier? = result.outcome == "victory" ? .gold : nil
        return RewardCardTier.best([RewardCardTier(gold: result.keptGold, xp: result.xp), floor] + items)
    }

    /// The room behind the card: the treasure vault, the daylight at the entrance,
    /// or the hall of the depth where the run ended.
    private var sceneAsset: String { Self.sceneAsset(outcome: result.outcome, depthKey: depthKey) }

    static func sceneAsset(outcome: String, depthKey: String) -> String {
        switch outcome {
        case "victory": "rush2-bg-treasure"
        case "escaped": "rush2-bg-entrance"
        default: "rush2-bg-\(depthKey)-hall"
        }
    }

    /// A chest that fits the haul in the room it was carried to; after a fall, the
    /// hero in the hall where it happened, greyed like every lost card.
    private var art: RewardCardArt {
        if fell, let hero = appState.currentCharacter {
            var art = RewardCardArt.hero(skinKey: hero.avatar, characterClass: hero.characterClass, seed: hero.id)
            art.backdrop = sceneAsset
            return art
        }
        if fell { return RewardCardArt(subject: .none, backdrop: sceneAsset) }
        var art = RewardCardArt.object(chestAsset, fill: 0.78)
        art.backdrop = sceneAsset
        return art
    }

    private var chestAsset: String {
        switch tier {
        case .iron, .bronze: "rush2-chest-wood-open"
        case .silver: "rush2-chest-iron-open"
        case .gold, .mythic: "rush2-chest-gold-open"
        }
    }

    // MARK: - Content

    private var rewards: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Depth \(depthRoman) · \(result.rooms) rooms · \(result.kills) foes slain", "Глубина \(depthRoman) · комнат: \(result.rooms) · убито врагов: \(result.kills)"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                .multilineTextAlignment(.center)
                .lineLimit(2)

            RewardCells(items: [
                RewardCell.Item(kind: .gold, amount: result.keptGold, total: cellGoldTotal),
                RewardCell.Item(kind: .xp, amount: result.xp, level: cellXpLevel),
            ], isActive: revealed)

            if result.keptItems.isEmpty {
                Text(tr("No items this time", "В этот раз без вещей"))
                    .font(DarkFantasyTheme.tale)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
            } else {
                DescentItemsList(items: result.keptItems)
            }

            if fell {
                DescentSummaryBox(title: tr("Lost in the dark", "Осталось в темноте"), note: tr("Half your bag", "Половина сумки"), danger: true) {
                    DescentValueLine(label: tr("Gold from your bag", "Золото из сумки"), value: "−\(result.lostGold)", color: DarkFantasyTheme.textDanger)
                    if !result.lostItems.isEmpty {
                        DescentItemsList(items: result.lostItems)
                    }
                    Text(tr("The other half made it out with you. Stashed loot and experience are never lost.", "Вторая половина выбралась с тобой. Спрятанное и опыт не теряются никогда."))
                        .font(DarkFantasyTheme.tale)
                        .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(.vertical, LayoutConstants.spaceXS)
    }

    private var buttons: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Button(action: onAgain) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(tr("Descend again", "Спуститься снова"))
                    Image("icon-stamina")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 20, height: 20)
                    Text("\(staminaCost)")
                }
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.primary)
            .disabled(isStarting)
            .accessibilityLabel("Descend again, costs \(staminaCost) stamina")

            Button(action: onLeave) {
                Text(tr("Return to town", "Вернуться в город"))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.secondary)
        }
    }
}
