import Foundation

extension OpponentProfile {
    /// Every stat of his beside yours, for the arena's comparison panel on his
    /// profile (attack, defense and HP are already on it).
    ///
    /// With the server's totals both sides count what they wear. Without them (an older
    /// server) the bare points stand here: his Strength read 49 under an attack made of 87
    /// (QA 2026-12-29).
    func versusDetails(me: Character) -> [VersusRow] {
        let (mine, his) = (odds?.yours, odds?.his)
        let stats = StatGroup.allCases.flatMap(\.stats).map { stat in
            VersusRow(label: stat.fullName, icon: stat.iconAsset,
                      mine: mine?[stat.apiKey] ?? Self.value(of: stat, in: me),
                      theirs: his?[stat.apiKey] ?? statValue(for: stat))
        }
        let myMath = mine.map { HeroMath(characterClass: me.characterClass, level: me.level, totals: $0) }
        let hisMath = his.map { HeroMath(characterClass: characterClass, level: level, totals: $0) }
        func percent(_ value: Double) -> Int { Int(value.rounded()) }
        return stats + [
            VersusRow(label: tr("Resist", "Сопрот."), icon: "icon-magic", mine: me.magicResist ?? 0, theirs: magicResist ?? 0),
            VersusRow(label: tr("Crit", "Крит"), icon: "icon-crit", mine: percent(myMath?.crit ?? me.critChance),
                      theirs: percent(hisMath?.crit ?? critChance), suffix: "%"),
            VersusRow(label: tr("Dodge", "Уклон"), icon: "icon-boots", mine: percent(myMath?.dodge ?? me.dodgeChance),
                      theirs: percent(hisMath?.dodge ?? dodgeChance), suffix: "%"),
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
