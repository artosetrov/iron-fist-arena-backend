import Foundation

struct LeaderboardEntry: Codable, Identifiable {
    var id: String { characterId }
    let characterId: String
    let characterName: String
    let characterClass: String
    let avatar: String?
    /// The hall and the frame he wears, as others see them (nil from old servers).
    var heroHall: String? = nil
    var portraitFrame: String? = nil
    /// No player stands behind him; nil from old servers.
    var isBot: Bool? = nil
    /// Whether the living player is in the game now; nil for bots and old servers.
    var isOnline: Bool? = nil
    let level: Int?
    let value: Int
    var rank: Int
    // W3.D5 — BAL-05 ladder: tier info resolved server-side from pvpRating + rank
    // so iOS only needs to render, never classify. All three are optional for
    // forward-compat with older responses / gold leaderboard entries without
    // an attached character.
    let tierKey: String?
    let division: String?
    let tierLabel: String?

    enum CodingKeys: String, CodingKey {
        case characterId
        case characterName
        case characterClass = "class"  // Swift reserved word
        case avatar, heroHall, portraitFrame, isBot, isOnline, level, value, rank
        case tierKey, division, tierLabel
    }

    var eye: RivalEye? { RivalEye(isBot: isBot, isOnline: isOnline) }

    var classIcon: String {
        CharacterClass(rawValue: characterClass)?.iconAsset ?? "icon-stranger"
    }

    /// Portrait asset key derived from avatar string
    var portraitAsset: String? {
        guard let avatar else { return nil }
        return "portrait-\(avatar)"
    }
}

// MARK: - Search Result

struct LeaderboardSearchResult: Codable, Identifiable {
    var id: String { characterId }
    let characterId: String
    let characterName: String
    let characterClass: String
    let avatar: String?
    let rating: Int
    let level: Int
    var isBot: Bool? = nil
    /// Whether the living player is in the game now; nil for bots and old servers.
    var isOnline: Bool? = nil

    enum CodingKeys: String, CodingKey {
        case characterId
        case characterName
        case characterClass = "class"
        case avatar, rating, level, isBot, isOnline
    }

    var eye: RivalEye? { RivalEye(isBot: isBot, isOnline: isOnline) }

    var classIcon: String {
        CharacterClass(rawValue: characterClass)?.iconAsset ?? "icon-stranger"
    }

}

struct LeaderboardSearchResponse: Codable {
    let results: [LeaderboardSearchResult]
}
