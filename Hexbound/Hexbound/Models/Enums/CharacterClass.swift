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
        case .warrior: tr("Warrior", "Воин")
        case .rogue: tr("Assassin", "Ассасин")
        case .mage: tr("Warlock", "Варлок") // "Mage" read as nothing (Art, 2026-12-21); the enum stays `mage`
        case .tank: tr("Guardian", "Страж")
        }
    }

    var icon: String { iconAsset }

    var description: String {
        switch self {
        case .warrior: tr("Masters of melee combat. Fearless front-liners who crush foes with raw power.", "Мастера ближнего боя. Идут первыми и ломают врага голой силой.")
        case .rogue: tr("Silent and deadly. Strike from the shadows with precision and speed.", "Тихие и смертельные. Бьют из тени, точно и быстро.")
        case .mage: tr("Wielders of arcane power. Devastate enemies with elemental magic.", "Владеют тайной силой. Выжигают врагов магией стихий.")
        case .tank: tr("Living fortresses. Absorb punishment and protect allies with iron will.", "Живые крепости. Принимают удары на себя и не гнутся.")
        }
    }

    var mainAttribute: String {
        switch self {
        case .warrior: tr("Strength", "Сила")
        case .rogue: tr("Agility", "Ловкость")
        case .mage: tr("Intelligence", "Интеллект")
        case .tank: tr("Vitality", "Живучесть")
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
        case .warrior: tr("Warrior", "Воин")
        case .rogue: tr("Assassin", "Ассасин")
        case .mage: tr("Warlock", "Варлок")
        case .tank: tr("Guardian", "Страж")
        }
    }

    var bonuses: String {
        switch self {
        case .warrior: tr("+3 Strength  +2 Vitality", "+3 Сила  +2 Живучесть")
        case .rogue: tr("+3 Agility  +2 Luck", "+3 Ловкость  +2 Удача")
        case .mage: tr("+3 Intelligence  +2 Wisdom", "+3 Интеллект  +2 Мудрость")
        case .tank: tr("+3 Vitality  +2 Endurance", "+3 Живучесть  +2 Стойкость")
        }
    }
}
