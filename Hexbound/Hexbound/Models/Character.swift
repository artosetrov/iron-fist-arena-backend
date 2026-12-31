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
    /// Laid-down dice nest key (`DiceNest`); nil = the one of his hall.
    var diceNest: String?
    var level: Int
    var experience: Int?
    var gold: Int
    var gems: Int?
    var currentHp: Int
    var maxHp: Int
    var currentStamina: Int
    var maxStamina: Int
    /// The moment the next point of stamina counts from (server clock); nil from an older server.
    var lastStaminaUpdate: String?
    var pvpRating: Int
    var pvpWins: Int
    var pvpLosses: Int
    var pvpWinStreak: Int?
    var pvpLossStreak: Int?
    var firstWinToday: Bool?
    var freePvpToday: Int?
    /// Stamina potions drunk today (UTC); nil when the server's answer didn't carry it.
    var staminaPotionsToday: Int?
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
        case diceNest
        case level
        case experience = "currentXp"               // JSON: "currentXp" (Prisma field name)
        case gold, gems
        case currentHp
        case maxHp
        case currentStamina
        case maxStamina
        case lastStaminaUpdate
        case pvpRating
        case pvpWins
        case pvpLosses
        case pvpWinStreak
        case pvpLossStreak
        case firstWinToday
        case freePvpToday
        case staminaPotionsToday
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
    /// (`Assets.xcassets/Figurines`). All twenty share one base and one torch. This is his
    /// face; `-back` and `-side` are for the road (`FigurineTurn`).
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
        if days < 1 { return tr("Today", "Сегодня") }
        if days < 30 { return "\(days)d" }
        if days < 365 {
            let months = days / 30
            return tr("\(months)mo", "\(months) мес")
        }
        let years = days / 365
        return tr("\(years)yr", "\(years) г")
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

    var staminaSince: Date? {
        get { lastStaminaUpdate.flatMap { try? Date($0, strategy: Self.serverTime) } }
        set { lastStaminaUpdate = newValue?.formatted(Self.serverTime) }
    }

    private static let serverTime = Date.ISO8601FormatStyle(includingFractionalSeconds: true)

    /// Adds the points that came by `now`, and moves the clock by whole points as the
    /// server does (`calculateCurrentStamina`). False when none has come.
    @discardableResult
    mutating func regainStamina(now: Date, secondsPerPoint: TimeInterval) -> Bool {
        guard currentStamina < maxStamina, let since = staminaSince, secondsPerPoint > 0 else { return false }
        let points = Int(now.timeIntervalSince(since) / secondsPerPoint)
        guard points > 0 else { return false }
        currentStamina = min(maxStamina, currentStamina + points)
        staminaSince = since.addingTimeInterval(TimeInterval(points) * secondsPerPoint)
        return true
    }

    var staminaPercentage: Double {
        guard maxStamina > 0 else { return 0 }
        return Double(currentStamina) / Double(maxStamina)
    }

    var critChance: Double { HeroMath(of: self).crit }

    var dodgeChance: Double { HeroMath(of: self).dodge }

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
        case .mage: tr("Magical", "Магический")
        case .rogue: tr("Poison", "Яд")
        default: tr("Physical", "Физический")
        }
    }

    // MARK: - Client-Side Stat Preview

}

// MARK: - Hero math

/// What the stats give before dice, armor and talents: one copy of the server's
/// numbers (`baseDamage`, `critChance`, `dodgeChance` in combat.ts, COMBAT in
/// balance.ts). Status used to hold three copies that disagreed, and none of
/// them counted the worn gear (QA, 2026-12-28). For display only.
struct HeroMath {
    static let warriorDamage = 1.9
    static let tankDamage = 1.3
    static let rogueDamage = 1.5
    static let mageDamage = 1.4
    static let critPerLuck = 0.6
    static let critPerAgility = 0.2
    static let dodgePerAgility = 0.2
    static let dodgePerLuck = 0.1
    static let rogueDodge = 2.0
    static let maxCrit = 50.0
    static let maxDodge = 30.0

    let characterClass: CharacterClass
    let level: Int
    let value: (StatType) -> Int

    /// From attributes already added up (the server's `RivalOdds.yours` / `.his`).
    init(characterClass: CharacterClass, level: Int, totals: [String: Int]) {
        self.characterClass = characterClass
        self.level = level
        value = { totals[$0.apiKey] ?? 0 }
    }

    /// `gear`: what the worn things add, by the stat's API key; `extra`: points
    /// being placed and not saved yet.
    init(of character: Character, gear: [String: Int] = [:], extra: [StatType: Int] = [:]) {
        characterClass = character.characterClass
        level = character.level
        value = { stat in
            stat.value(from: character) + (gear[stat.apiKey] ?? 0) + (extra[stat] ?? 0)
        }
    }

    var damage: Int { Int(Self.damage(of: characterClass, value)) + level * 2 }

    /// What these stats, or a change in them, are worth in a class's blow.
    static func damage(of heroClass: CharacterClass, _ value: (StatType) -> Int) -> Double {
        switch heroClass {
        case .warrior: Double(value(.strength)) * warriorDamage
        case .tank: Double(value(.strength)) * tankDamage + Double(value(.vitality)) * 0.3
        case .rogue: Double(value(.agility)) * rogueDamage
        case .mage: Double(value(.intelligence)) * mageDamage + Double(value(.wisdom)) * 0.25
        }
    }

    var crit: Double {
        min(Self.maxCrit, Double(value(.luck)) * Self.critPerLuck + Double(value(.agility)) * Self.critPerAgility)
    }

    var dodge: Double {
        let own = characterClass == .rogue ? Self.rogueDodge : 0
        return min(Self.maxDodge, Double(value(.agility)) * Self.dodgePerAgility + Double(value(.luck)) * Self.dodgePerLuck + own)
    }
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
        case .strength: tr("Strength", "Сила")
        case .agility: tr("Agility", "Ловкость")
        case .vitality: tr("Vitality", "Живучесть")
        case .endurance: tr("Endurance", "Стойкость")
        case .intelligence: tr("Intelligence", "Интеллект")
        case .wisdom: tr("Wisdom", "Мудрость")
        case .luck: tr("Luck", "Удача")
        case .charisma: tr("Charisma", "Харизма")
        }
    }

    var description: String {
        switch self {
        case .strength:     tr("Increases physical attack power", "Усиливает физическую атаку")
        case .agility:      tr("Increases dodge chance and attack speed", "Повышает шанс уклонения и скорость атаки")
        case .vitality:     tr("Increases max HP", "Повышает макс. здоровье")
        case .endurance:    tr("Increases armor and damage reduction", "Повышает броню и снижает урон")
        case .intelligence: tr("Increases magic attack power", "Усиливает магическую атаку")
        case .wisdom:       tr("Increases magic resistance", "Повышает защиту от магии")
        case .luck:         tr("Increases critical hit chance and loot quality", "Повышает шанс крита и качество добычи")
        case .charisma:     tr("Increases gold and XP rewards", "Повышает награды: золото и опыт")
        }
    }

    /// What one point buys, in two or three words (Forge bonuses, stat rows).
    var shortEffect: String {
        switch self {
        case .strength:     tr("Attack power", "Сила атаки")
        case .agility:      tr("Dodge chance", "Шанс уклонения")
        case .vitality:     tr("Max HP", "Макс. здоровье")
        case .endurance:    tr("Armor", "Броня")
        case .intelligence: tr("Magic attack", "Маг. атака")
        case .wisdom:       tr("Magic resist", "Защита от магии")
        case .luck:         tr("Crit chance", "Шанс крита")
        case .charisma:     tr("Gold & XP", "Золото и опыт")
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
