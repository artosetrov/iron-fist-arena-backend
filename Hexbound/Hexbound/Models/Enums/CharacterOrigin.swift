import Foundation

enum CharacterOrigin: String, Codable, CaseIterable, Identifiable {
    case human
    case orc
    case skeleton
    case demon
    case dogfolk

    var id: String { rawValue }

    /// Training bots come without a race; their skin's key starts with it ("orc_m_…").
    init?(inSkin key: String?) {
        guard let key, let race = Self.allCases.first(where: { key.contains($0.rawValue) }) else { return nil }
        self = race
    }

    /// The `dogfolk` case keeps its raw value (database enum, saved heroes, asset names),
    /// but the race is shown as Beastfolk: since 2026-12-19 its skins are bears, crocodiles,
    /// boars, owls and other beasts, not only dogs.
    var displayName: String {
        switch self {
        case .dogfolk: "Beastfolk"
        default: rawValue.capitalized
        }
    }

    var icon: String {
        switch self {
        case .human: "person.fill"
        case .orc: "figure.strengthtraining.traditional"
        case .skeleton: "skull.fill"
        case .demon: "flame.fill"
        case .dogfolk: "pawprint.fill"
        }
    }

    var iconAsset: String {
        switch self {
        case .human: "race-icon-human"
        case .orc: "race-icon-orc"
        case .skeleton: "race-icon-skeleton"
        case .demon: "race-icon-demon"
        case .dogfolk: "race-icon-dogfolk"
        }
    }

    var bonuses: String {
        switch self {
        case .human: "+2 Charisma  +1 Wisdom"
        case .orc: "+3 Strength  -1 Charisma"
        case .skeleton: "+2 Endurance  +1 Agility"
        case .demon: "+2 Intelligence  +2 Wisdom  -1 Charisma"
        case .dogfolk: "+2 Agility  +1 Luck"
        }
    }

    var description: String {
        switch self {
        case .human: "Adaptable and charismatic. Bonus to gold and diplomacy."
        case .orc: "Brutal and powerful. Born warriors with primal strength."
        case .skeleton: "Undying resilience. Immune to poison, resistant to bleed."
        case .demon: "Infernal power. Dark magic runs through their veins."
        case .dogfolk: "Beasts of every kind, from wolves to crocodiles. Keen senses and swift reflexes."
        }
    }
}
