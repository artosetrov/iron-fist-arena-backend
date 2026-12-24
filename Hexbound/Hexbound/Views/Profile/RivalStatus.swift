import SwiftUI

// The STATUS side of another player's profile, on the pieces of your own hero's
// STATUS tab (2026-12-24, Art: "use the ready elements from my own profile").

/// Every stat of his against yours, on the arena's tug-of-war bars (2026-12-24,
/// Art: "his stats must come compared with yours at once, like in the arena").
struct RivalStats: View {
    let me: Character
    let rival: OpponentProfile

    var body: some View {
        ForEach(StatGroup.allCases, id: \.self) { group in
            section(group.rawValue) {
                ForEach(group.stats, id: \.self) { stat in
                    bar(stat.fullName, stat.iconAsset, mine(stat), rival.statValue(for: stat))
                }
            }
        }
        section("Derived") {
            bar("Magic resist", "icon-magic", me.magicResist ?? 0, rival.magicResist ?? 0)
            bar("Crit chance", "icon-crit", Int(me.critChance.rounded()), Int(rival.critChance.rounded()), suffix: "%")
            bar("Dodge", "icon-agility", Int(me.dodgeChance.rounded()), Int(rival.dodgeChance.rounded()), suffix: "%")
        }
    }

    private func section<Bars: View>(_ word: String, @ViewBuilder bars: () -> Bars) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            StatGroupHeader(word)
            VStack(spacing: LayoutConstants.spaceMS) { bars() }
                .padding(LayoutConstants.spaceMD + 4)
                .forgedPanel()
        }
    }

    private func bar(_ label: String, _ icon: String, _ mine: Int, _ theirs: Int, suffix: String = "") -> VersusBar {
        VersusBar(label: label, icon: icon, mine: mine, theirs: theirs, rivalName: rival.characterName, suffix: suffix)
    }

    private func mine(_ stat: StatType) -> Int {
        switch stat {
        case .strength: me.strength ?? 0
        case .agility: me.agility ?? 0
        case .vitality: me.vitality ?? 0
        case .endurance: me.endurance ?? 0
        case .intelligence: me.intelligence ?? 0
        case .wisdom: me.wisdom ?? 0
        case .luck: me.luck ?? 0
        case .charisma: me.charisma ?? 0
        }
    }
}
