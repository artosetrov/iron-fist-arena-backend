import Foundation

enum CharacterClass: String, Codable, CaseIterable, Identifiable {
    case warrior
    case rogue
    case mage
    case tank

    var id: String { rawValue }

    /// BUG-28 (QA 2026-04-10): Previously returned `rawValue.capitalized`
    /// (Warrior / Rogue / Mage / Tank), which ClassTagView then uppercased
    /// into raw enum names (`ROGUE`, `TANK`) on Arena opponent cards — while
    /// Character Creation used `sfName` (Assassin / Guardian). Unify on the
    /// fantasy names so every surface — Arena, Comparison, Hero Detail,
    /// ClassTagView — matches onboarding.
    var displayName: String {
        switch self {
        case .warrior: "Warrior"
        case .rogue: "Assassin"
        case .mage: "Warlock" // "Mage" read as nothing (Art, 2026-12-21); the enum stays `mage`
        case .tank: "Guardian"
        }
    }

    var icon: String {
        switch self {
        case .warrior: "bolt.sword"
        case .rogue: "arrow.trianglehead.up.and.arrow.trianglehead.down"
        case .mage: "wand.and.stars"
        case .tank: "shield.fill"
        }
    }

    var description: String {
        switch self {
        case .warrior: "Masters of melee combat. Fearless front-liners who crush foes with raw power."
        case .rogue: "Silent and deadly. Strike from the shadows with precision and speed."
        case .mage: "Wielders of arcane power. Devastate enemies with elemental magic."
        case .tank: "Living fortresses. Absorb punishment and protect allies with iron will."
        }
    }

    var mainAttribute: String {
        switch self {
        case .warrior: "Strength"
        case .rogue: "Agility"
        case .mage: "Intelligence"
        case .tank: "Vitality"
        }
    }

    var mainAttributeDescription: String {
        switch self {
        case .warrior: "Deals devastating physical blows."
        case .rogue: "Can dodge enemy attacks."
        case .mage: "Unleashes powerful spells."
        case .tank: "Absorbs massive amounts of damage."
        }
    }

    var iconAsset: String {
        switch self {
        case .warrior: "class-arms-warrior"
        case .rogue: "class-arms-rogue"
        case .mage: "class-arms-mage"
        case .tank: "class-arms-tank"
        }
    }

    var sfName: String {
        switch self {
        case .warrior: "Warrior"
        case .rogue: "Assassin"
        case .mage: "Warlock"
        case .tank: "Guardian"
        }
    }

    var bonuses: String {
        switch self {
        case .warrior: "+3 Strength  +2 Vitality"
        case .rogue: "+3 Agility  +2 Luck"
        case .mage: "+3 Intelligence  +2 Wisdom"
        case .tank: "+3 Vitality  +2 Endurance"
        }
    }
}
