import Foundation

extension OpponentProfile {
    /// Every stat of his beside yours, for the arena's comparison panel on his
    /// profile (attack, defense and HP are already on it).
    func versusDetails(me: Character) -> [VersusRow] {
        let stats = StatGroup.allCases.flatMap(\.stats).map { stat in
            VersusRow(label: stat.fullName, icon: stat.iconAsset, mine: Self.value(of: stat, in: me), theirs: statValue(for: stat))
        }
        return stats + [
            VersusRow(label: "Resist", icon: "icon-magic", mine: me.magicResist ?? 0, theirs: magicResist ?? 0),
            VersusRow(label: "Crit", icon: "icon-crit", mine: Int(me.critChance.rounded()), theirs: Int(critChance.rounded()), suffix: "%"),
            VersusRow(label: "Dodge", icon: "icon-boots", mine: Int(me.dodgeChance.rounded()), theirs: Int(dodgeChance.rounded()), suffix: "%"),
        ]
    }

    private static func value(of stat: StatType, in me: Character) -> Int {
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
