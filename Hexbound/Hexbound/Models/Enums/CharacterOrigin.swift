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
        case .dogfolk: tr("Beastfolk", "Зверолюд")
        default: rawValue.capitalized
        }
    }

    var icon: String { iconAsset }

    var iconAsset: String {
        switch self {
        case .human: "race-face-human"
        case .orc: "race-face-orc"
        case .skeleton: "race-face-skeleton"
        case .demon: "race-face-demon"
        case .dogfolk: "race-face-dogfolk"
        }
    }

    var bonuses: String {
        switch self {
        case .human: tr("+2 Charisma  +1 Wisdom", "+2 Харизма  +1 Мудрость")
        case .orc: tr("+3 Strength  -1 Charisma", "+3 Сила  -1 Харизма")
        case .skeleton: tr("+2 Endurance  +1 Agility", "+2 Стойкость  +1 Ловкость")
        case .demon: tr("+2 Intelligence  +2 Wisdom  -1 Charisma", "+2 Интеллект  +2 Мудрость  -1 Харизма")
        case .dogfolk: tr("+2 Agility  +1 Luck", "+2 Ловкость  +1 Удача")
        }
    }

    var description: String {
        switch self {
        case .human: tr("Adaptable and charismatic. Bonus to gold and diplomacy.", "Гибкие и обаятельные. Бонус к золоту и умению договориться.")
        case .orc: tr("Brutal and powerful. Born warriors with primal strength.", "Грубые и мощные. Прирождённые бойцы с первобытной силой.")
        case .skeleton: tr("Undying resilience. Immune to poison, resistant to bleed.", "Живучесть мертвеца. Яд не берёт, кровотечение почти тоже.")
        case .demon: tr("Infernal power. Dark magic runs through their veins.", "Адская сила. Тёмная магия у них в крови.")
        case .dogfolk: tr("Beasts of every kind, from wolves to crocodiles. Keen senses and swift reflexes.", "Звери всех мастей, от волков до крокодилов. Острое чутьё и быстрая реакция.")
        }
    }
}
