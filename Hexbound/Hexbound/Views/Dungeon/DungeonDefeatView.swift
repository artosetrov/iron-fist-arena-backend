import SwiftUI

struct DungeonDefeatView: View {
    let vm: DungeonRoomViewModel

    @Environment(AppState.self) private var appState

    var body: some View {
        BattleResultCardView(config: buildConfig())
            // A boss won: the smith's first lesson is due (GuideScript.firstUpgrade).
            .onAppear {
                if let hero = appState.currentCharacter?.id { GuideManager.shared.lostAFight(heroId: hero) }
            }
    }

    private func buildConfig() -> BattleResultConfig {
        let boss = vm.dungeon?.bosses[safe: vm.selectedBossIndex] ?? vm.selectedBoss
        let subtitle = boss.map { tr("Defeated by \($0.name)", "Тебя побил: \($0.name.tr)") } ?? tr("You have fallen", "Поражение")

        // Show progress earned during the run even on defeat.
        // Bug #16: honour Training Camp label too.
        let dungeonProgress: DungeonProgressConfig? = {
            guard let total = vm.dungeon?.totalBosses, total > 0 else { return nil }
            let isTraining = vm.dungeon?.id.contains("training") ?? false
            return DungeonProgressConfig(
                defeated: vm.defeatFloorsCleared,
                total: total,
                isComplete: false,
                progressLabel: isTraining ? tr("Training Progress", "Прогресс обучения") : tr("Dungeon Progress", "Прогресс подземелья"),
                completeLabel: isTraining ? tr("TRAINING COMPLETE!", "ОБУЧЕНИЕ ПРОЙДЕНО!") : tr("DUNGEON CLEARED!", "ПОДЗЕМЕЛЬЕ ПРОЙДЕНО!")
            )
        }()

        let buttons: [ResultButton] = [
            ResultButton(title: tr("Try Again", "Ещё раз"), icon: "arrow.clockwise", style: .primary) {
                withAnimation { vm.dismissDefeat() }
            }
        ]

        // Reward card: the dungeon frame at the boss's level (dimmed — a loss),
        // the boss that won standing on its lair.
        return BattleResultConfig(
            isVictory: false,
            title: tr("Defeated", "Побеждён"),
            // Why he lost, and when to come back: it takes the line's place.
            levelGap: boss?.door?.levelGap,
            subtitle: subtitle,
            illustrationImage: nil,
            goldReward: vm.defeatTotalGold > 0 ? vm.defeatTotalGold : nil,
            xpReward: vm.defeatTotalXP > 0 ? vm.defeatTotalXP : nil,
            ratingChange: nil,
            firstWinBonus: false,
            xpBarConfig: nil,
            dungeonProgress: dungeonProgress,
            lootItems: [],
            onLootTap: nil,
            buttons: buttons,
            cardFamily: .dungeon,
            cardTier: boss.map { RewardCardTier(level: $0.level) },
            cardArt: RewardCardArt.dungeonBoss(boss, dungeonId: vm.dungeon?.id)
        )
    }
}

// MARK: - The level gap

/// What a boss above the hero costs him, on a plate where it is seen: before the
/// fight, and after a lost one with the level that evens it (Art, 2026-12-29).
struct LevelGapPlate: View {
    enum Says { case cost, wayBack }

    let gap: LevelGapLine
    var says: Says = .cost

    /// A small gap is a warning, a wide one is danger.
    private var family: ForgedPlateFamily { abs(gap.heroBlow) <= 10 ? .ember : .crimson }

    private var caption: String {
        if says == .wayBack, let level = gap.evenLevel { return tr("Even ground at level \(level)", "На равных с уровня \(level)") }
        return gap.blows
    }

    var body: some View {
        PlateTwoLines(title: gap.headline, caption: caption)
            .foregroundStyle(family.ink)
            .shadow(color: family.inkShadow, radius: 0, y: 1)
            // Clear of the rivets, and a hair up: the ink sat low on the face.
            .padding(.horizontal, LayoutConstants.spaceXL)
            .padding(.bottom, LayoutConstants.space2XS)
            .frame(minWidth: 220)
            .frame(height: LayoutConstants.buttonHeightLG)
            .background(ForgedPlate(family: family))
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(says == .wayBack && gap.evenLevel != nil ? "\(gap.headline). \(caption)." : gap.spoken)
    }
}
