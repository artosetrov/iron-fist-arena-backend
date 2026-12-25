import Foundation

struct Character: Codable, Identifiable {
    let id: String
    var characterName: String
    var characterClass: CharacterClass
    var origin: CharacterOrigin
    var gender: CharacterGender?
    var avatar: String?
    /// Worn portrait frame key (PortraitFrameArt); nil = the plain ring.
    var portraitFrame: String?
    /// Worn hero hall key (`HeroHall`); nil = the hall his level reached.
    var heroHall: String?
    var level: Int
    var experience: Int?
    var gold: Int
    var gems: Int?
    var currentHp: Int
    var maxHp: Int
    var currentStamina: Int
    var maxStamina: Int
    var pvpRating: Int
    var pvpWins: Int
    var pvpLosses: Int
    var pvpWinStreak: Int?
    var pvpLossStreak: Int?
    var firstWinToday: Bool?
    var freePvpToday: Int?
    var inventorySlots: Int?
    var createdAt: String?

    // Stats
    var strength: Int?
    var agility: Int?
    var vitality: Int?
    var endurance: Int?
    var intelligence: Int?
    var wisdom: Int?
    var luck: Int?
    var charisma: Int?
    var statPoints: Int?
    var passivePointsAvailable: Int?

    // Stance
    var combatStance: CombatStance?

    // Prestige
    var prestige: Int?

    // Gear score (calculated by backend from equipped items)
    var gearScore: Int?

    // Armor & derived
    var armor: Int?
    var magicResist: Int?

    enum CodingKeys: String, CodingKey {
        case id
        case characterName                          // JSON: "characterName"
        case characterClass = "class"               // JSON: "class" (Swift reserved word)
        case origin
        case gender
        case avatar
        case portraitFrame
        case heroHall
        case level
        case experience = "currentXp"               // JSON: "currentXp" (Prisma field name)
        case gold, gems
        case currentHp
        case maxHp
        case currentStamina
        case maxStamina
        case pvpRating
        case pvpWins
        case pvpLosses
        case pvpWinStreak
        case pvpLossStreak
        case firstWinToday
        case freePvpToday
        case inventorySlots
        case createdAt
        case strength = "str"                       // JSON: "str" (Prisma 3-letter field)
        case agility = "agi"
        case vitality = "vit"
        case endurance = "end"
        case intelligence = "int"
        case wisdom = "wis"
        case luck = "luk"
        case charisma = "cha"
        case statPoints = "statPointsAvailable"     // JSON: "statPointsAvailable"
        case passivePointsAvailable                 // JSON: "passivePointsAvailable" (talent/skill points)
        case combatStance
        case prestige = "prestigeLevel"             // JSON: "prestigeLevel"
        case gearScore
        case armor
        case magicResist
    }

    // Computed

    /// The hero as a wooden game piece, by race and class: the pawn on every map
    /// (`Assets.xcassets/Figurines`). All twenty share one base and one torch.
    var figurineAsset: String { "figurine-\(origin.rawValue)-\(characterClass.rawValue)" }

    /// The hooded piece with no race and no class, while the hero is not loaded yet.
    static let plainFigurine = "rush2-map-hero"

    var rankName: String {
        PvPLadder.current.rank(for: pvpRating).label
    }

    /// Character age in days since creation (from createdAt ISO string)
    var ageDays: Int? {
        guard let dateString = createdAt else { return nil }
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        guard let date = formatter.date(from: dateString) else {
            // Try without fractional seconds
            let basic = ISO8601DateFormatter()
            basic.formatOptions = [.withInternetDateTime]
            guard let d = basic.date(from: dateString) else { return nil }
            return Calendar.current.dateComponents([.day], from: d, to: Date()).day
        }
        return Calendar.current.dateComponents([.day], from: date, to: Date()).day
    }

    /// Formatted age string: "12d", "3mo", "1yr"
    var ageFormatted: String {
        guard let days = ageDays else { return "" }
        if days < 1 { return "Today" }
        if days < 30 { return "\(days)d" }
        if days < 365 {
            let months = days / 30
            return "\(months)mo"
        }
        let years = days / 365
        return "\(years)yr"
    }

    /// XP to finish the current level. Mirrors backend `xpToNextLevel`:
    /// delta of the cumulative curve `100N + 20N²`, times `xpCurveScale`
    /// → `(120 + 40·level) × scale`. (Was the cumulative value itself — ×18
    /// too slow; AUDIT-2026-10-13 H6.)
    var xpNeeded: Int { Character.xpToNextLevel(level) }

    /// Mirrors backend `XP_CURVE_SCALE`. Change both or the XP bar lies.
    static let xpCurveScale = 3

    /// Mirrors backend `PRESTIGE.MAX_LEVEL` and `gear-level.ts`.
    static let maxLevel = 50
    /// Below the level cap: XP still fills a bar.
    var earnsXp: Bool { level < Character.maxLevel }

    /// The level this character may equip / shop gear at. Prestige resets
    /// `level` to 1 but keeps the gear earned, so every client-side level gate
    /// on gear (shop, inventory equip) uses this, not `level`. Mirrors backend
    /// `effectiveGearLevel`.
    var gearLevel: Int { (prestige ?? 0) > 0 ? max(level, Character.maxLevel) : level }

    /// Mirrors backend `class-compat.ts` CLASS_COMPAT: warrior ↔ tank share
    /// weapons; rogue and mage gear is their own. nil/empty/"none" = universal.
    static func canWear(characterClass: String, restriction: String?) -> Bool {
        guard let r = restriction?.trimmingCharacters(in: .whitespaces).lowercased(),
              !r.isEmpty, r != "none" else { return true }
        let own = characterClass.lowercased()
        if r == own { return true }
        let melee: Set<String> = ["warrior", "tank"]
        return melee.contains(own) && melee.contains(r)
    }

    static func xpToNextLevel(_ level: Int) -> Int { (120 + 40 * level) * xpCurveScale }

    var xpPercentage: Double {
        guard let xp = experience else { return 0 }
        guard xpNeeded > 0 else { return 0 }
        return min(Double(xp) / Double(xpNeeded), 1.0)
    }

    var hpPercentage: Double {
        guard maxHp > 0 else { return 0 }
        return Double(currentHp) / Double(maxHp)
    }

    var staminaPercentage: Double {
        guard maxStamina > 0 else { return 0 }
        return Double(currentStamina) / Double(maxStamina)
    }

    var critChance: Double {
        // Matches backend: luk * 0.7 + agi * 0.15
        Double(luck ?? 0) * 0.7 + Double(agility ?? 0) * 0.15
    }

    var dodgeChance: Double {
        // Matches backend: agi * 0.2 + luk * 0.1
        Double(agility ?? 0) * 0.2 + Double(luck ?? 0) * 0.1
    }

    var attackPower: Int {
        // Matches backend combat.ts baseDamage() fallback formulas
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

    var damageTypeName: String {
        switch characterClass {
        case .mage: "Magical"
        case .rogue: "Poison"
        default: "Physical"
        }
    }

    // MARK: - Client-Side Stat Preview

    /// Preview derived stats if an item were equipped, replacing any current item in that slot.
    /// Uses same formulas as backend `equipment-stats.ts`.
    func previewStatsWithItem(_ newItem: Item, replacing currentItem: Item?) -> StatPreview {
        var totalStr = strength ?? 0
        var totalAgi = agility ?? 0
        var totalVit = vitality ?? 0
        var totalEnd = endurance ?? 0
        var totalInt = intelligence ?? 0
        var totalWis = wisdom ?? 0
        var totalLuk = luck ?? 0

        // Remove old item stats (if replacing)
        if let old = currentItem {
            let stats = old.totalStats
            totalStr -= stats["str"] ?? 0
            totalAgi -= stats["agi"] ?? 0
            totalVit -= stats["vit"] ?? 0
            totalEnd -= stats["end"] ?? 0
            totalInt -= stats["int"] ?? 0
            totalWis -= stats["wis"] ?? 0
            totalLuk -= stats["luk"] ?? 0
        }

        // Add new item stats
        let newStats = newItem.totalStats
        totalStr += newStats["str"] ?? 0
        totalAgi += newStats["agi"] ?? 0
        totalVit += newStats["vit"] ?? 0
        totalEnd += newStats["end"] ?? 0
        totalInt += newStats["int"] ?? 0
        totalWis += newStats["wis"] ?? 0
        totalLuk += newStats["luk"] ?? 0

        // Derived stats (same formulas as backend equipment-stats.ts)
        let newMaxHp = 80 + totalVit * 5 + totalEnd * 3
        let newArmor = totalEnd * 2 + Int(Double(totalStr) * 0.5)
        let newMagicResist = totalWis * 2 + Int(Double(totalInt) * 0.5)

        return StatPreview(
            maxHp: newMaxHp,
            maxHpDiff: newMaxHp - maxHp,
            armor: newArmor,
            armorDiff: newArmor - (armor ?? 0),
            magicResist: newMagicResist,
            magicResistDiff: newMagicResist - (magicResist ?? 0)
        )
    }
}

/// Client-side stat diff for equip preview
struct StatPreview {
    let maxHp: Int
    let maxHpDiff: Int
    let armor: Int
    let armorDiff: Int
    let magicResist: Int
    let magicResistDiff: Int
}

// MARK: - Combat Stance

struct CombatStance: Codable {
    var attack: String
    var defense: String

    static let `default` = CombatStance(attack: "chest", defense: "chest")
}

// MARK: - Stat Helpers

enum StatType: String, CaseIterable {
    case strength = "STR"
    case agility = "AGI"
    case vitality = "VIT"
    case endurance = "END"
    case intelligence = "INT"
    case wisdom = "WIS"
    case luck = "LUK"
    case charisma = "CHA"

    var fullName: String {
        switch self {
        case .strength: "Strength"
        case .agility: "Agility"
        case .vitality: "Vitality"
        case .endurance: "Endurance"
        case .intelligence: "Intelligence"
        case .wisdom: "Wisdom"
        case .luck: "Luck"
        case .charisma: "Charisma"
        }
    }

    var description: String {
        switch self {
        case .strength:     "Increases physical attack power"
        case .agility:      "Increases dodge chance and attack speed"
        case .vitality:     "Increases max HP"
        case .endurance:    "Increases armor and damage reduction"
        case .intelligence: "Increases magic attack power"
        case .wisdom:       "Increases magic resistance"
        case .luck:         "Increases critical hit chance and loot quality"
        case .charisma:     "Increases gold and XP rewards"
        }
    }

    /// What one point buys, in two or three words (Forge bonuses, stat rows).
    var shortEffect: String {
        switch self {
        case .strength:     "Attack power"
        case .agility:      "Dodge chance"
        case .vitality:     "Max HP"
        case .endurance:    "Armor"
        case .intelligence: "Magic attack"
        case .wisdom:       "Magic resist"
        case .luck:         "Crit chance"
        case .charisma:     "Gold & XP"
        }
    }

    var iconAsset: String {
        switch self {
        case .strength:     "icon-strength"
        case .agility:      "icon-agility"
        case .vitality:     "icon-vitality"
        case .endurance:    "icon-endurance"
        case .intelligence: "icon-intelligence"
        case .wisdom:       "icon-wisdom"
        case .luck:         "icon-luck"
        case .charisma:     "icon-charisma"
        }
    }

    var apiKey: String {
        switch self {
        case .strength:     "str"
        case .agility:      "agi"
        case .vitality:     "vit"
        case .endurance:    "end"
        case .intelligence: "int"
        case .wisdom:       "wis"
        case .luck:         "luk"
        case .charisma:     "cha"
        }
    }

    func value(from character: Character) -> Int {
        switch self {
        case .strength: character.strength ?? 0
        case .agility: character.agility ?? 0
        case .vitality: character.vitality ?? 0
        case .endurance: character.endurance ?? 0
        case .intelligence: character.intelligence ?? 0
        case .wisdom: character.wisdom ?? 0
        case .luck: character.luck ?? 0
        case .charisma: character.charisma ?? 0
        }
    }

    /// Primary stats for each class — used for recommendation badges
    static func primaryStats(for characterClass: CharacterClass) -> Set<StatType> {
        switch characterClass {
        case .warrior: [.strength, .endurance]
        case .rogue:   [.agility, .luck]
        case .mage:    [.intelligence, .wisdom]
        case .tank:    [.endurance, .vitality]
        }
    }
}

// MARK: - Stat Group

enum StatGroup: String, CaseIterable {
    case offensive = "OFFENSIVE"
    case defensive = "DEFENSIVE"
    case magicUtility = "MAGIC & UTILITY"

    var stats: [StatType] {
        switch self {
        case .offensive:    [.strength, .agility, .luck]
        case .defensive:    [.vitality, .endurance]
        case .magicUtility: [.intelligence, .wisdom, .charisma]
        }
    }
}

// MARK: - PvPStatsProvider Conformance

extension Character: PvPStatsProvider {}

struct CharactersListResponse: Decodable {
    let characters: [Character]

    private enum CodingKeys: String, CodingKey {
        case characters
        case data
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)

        if let characters = try container.decodeIfPresent([Character].self, forKey: .characters) {
            self.characters = characters
            return
        }

        if let characters = try container.decodeIfPresent([Character].self, forKey: .data) {
            self.characters = characters
            return
        }

        if let singleCharacter = try? Character(from: decoder) {
            self.characters = [singleCharacter]
            return
        }

        throw DecodingError.dataCorrupted(
            .init(codingPath: decoder.codingPath, debugDescription: "Expected characters list response")
        )
    }
}
