import Foundation

/// How a fight with this rival should go, counted by the server from both heroes
/// whole: worn gear, talents, armor. Nil from old servers.
/// Courage (2026-12-29): the hero who calls out a stronger one strikes harder and is
/// struck weaker. The server counts it, the app only says so.
struct CourageLine: Codable, Hashable {
    /// Percent: 28.
    let heroBlow: Int
    /// Percent, negative: -22.
    let foeBlow: Int
    /// In the history only: this hero was the one who called.
    var mine: Bool? = nil

    var title: String { tr("Courage +\(heroBlow)%", "Кураж +\(heroBlow)%") }
    /// "Courage: your blows +28%, his −22%"
    var line: String { tr("Courage: your blows +\(heroBlow)%, his \u{2212}\(abs(foeBlow))%", "Кураж: твои удары +\(heroBlow)%, его \u{2212}\(abs(foeBlow))%") }
    /// Whose it was, in a past fight.
    var pastTitle: String { mine == false ? tr("His courage +\(heroBlow)%", "Его кураж +\(heroBlow)%") : title }
}

struct RivalOdds: Codable, Hashable {
    let win: Int
    let attack: Int
    let yourAttack: Int
    /// Every attribute as it goes into the fight, by its API key ("str"); on a profile only.
    var yours: [String: Int]? = nil
    var his: [String: Int]? = nil
    /// Nil from older servers, and against a rival who is not stronger.
    var courage: CourageLine? = nil
}

struct Opponent: Codable, Identifiable {
    let id: String
    let characterName: String
    let characterClass: CharacterClass
    let origin: CharacterOrigin
    let level: Int
    let pvpRating: Int
    let pvpWins: Int
    let pvpLosses: Int
    let maxHp: Int
    let armor: Int?
    let gearScore: Int?
    let avatar: String?
    /// The hall his card stands in (nil for bots and old servers: by level).
    var heroHall: String? = nil
    /// The portrait frame he wears (`PortraitFrameArt` key); nil = the standard arch.
    var portraitFrame: String? = nil
    /// No player stands behind him; nil from old servers.
    var isBot: Bool? = nil
    /// Whether the living player is in the game now; nil for bots and old servers.
    var isOnline: Bool? = nil
    var odds: RivalOdds? = nil

    // Base stats for preview
    let strength: Int?
    let agility: Int?
    let vitality: Int?
    let intelligence: Int?
    let wisdom: Int?
    let luck: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case characterName                  // JSON: "characterName"
        case characterClass = "class"       // JSON: "class" (Swift reserved word)
        case origin, level
        case pvpRating
        case pvpWins
        case pvpLosses
        case maxHp
        case armor
        case gearScore
        case avatar
        case heroHall
        case portraitFrame, isBot, isOnline, odds
        case strength = "str"               // JSON: "str" (Prisma 3-letter field)
        case agility = "agi"
        case vitality = "vit"
        case intelligence = "int"
        case wisdom = "wis"
        case luck = "luk"
    }

    var winRate: Double {
        let total = pvpWins + pvpLosses
        guard total > 0 else { return 0 }
        return Double(pvpWins) / Double(total) * 100.0
    }

    var rank: PvPRank {
        PvPLadder.current.rank(for: pvpRating)
    }

    /// Computed attack power — mirrors Character.attackPower formula per class
    var attackPower: Int {
        switch characterClass {
        case .warrior:
            return Int(Double(strength ?? 0) * 1.5 + Double(agility ?? 0) * 0.3) + level * 2
        case .tank:
            return Int(Double(strength ?? 0) * 1.3 + Double(vitality ?? 0) * 0.3) + level * 2
        case .rogue:
            return Int(Double(agility ?? 0) * 1.5 + Double(luck ?? 0) * 0.3) + level * 2
        case .mage:
            return Int(Double(intelligence ?? 0) * 1.2 + Double(wisdom ?? 0) * 0.5) + level * 2
        }
    }
}
