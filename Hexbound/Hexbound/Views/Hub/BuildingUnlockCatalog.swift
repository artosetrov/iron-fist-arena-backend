import SwiftUI

/// W2.D4 — Snarky unlock copy for the building ceremony.
///
/// Each entry is the voice of a dark-fantasy NPC announcing a new building
/// has awakened. Tone: medieval braggadocio + dry humor. Kept SHORT because
/// the ceremony overlay auto-dismisses after ~3s.
///
/// Keys are CityBuilding.id values. If a key is missing we fall back to a
/// generic "{LABEL} is yours" line so a new building never crashes the flow.
///
/// Paired with `BuildingUnlockCeremony.swift` which reads these entries.
enum BuildingUnlockCatalog {
    struct Entry {
        let headline: String      // Big gold title
        let barkline: String      // Smaller subtitle, NPC voice
        let icon: String          // SF Symbol accent icon
        let accent: Color         // Accent color for the ceremony banner
    }

    /// Ordered by unlock level so the tone escalates from "small win" to
    /// "endgame is yours". One entry per unlock building.
    static let entries: [String: Entry] = [
        "shop": Entry(
            headline: tr("The Shop Opens", "Лавка открыта"),
            barkline: tr("The merchant sharpens his prices. Spend or perish.", "Торговец точит цены. Плати или погибай."),
            icon: "bag.fill",
            accent: DarkFantasyTheme.gold
        ),
        "achievements": Entry(
            headline: tr("Hall of Deeds", "Зал летописи"),
            barkline: tr("The scribes have noticed you. Try not to disappoint them.", "Писцы тебя заметили. Постарайся их не разочаровать."),
            icon: "medal.fill",
            accent: DarkFantasyTheme.toastAchievement
        ),
        "dungeon": Entry(
            headline: tr("The Depths Call", "Глубины зовут"),
            barkline: tr("Something below just heard your name. It laughed.", "Там внизу кто-то услышал твоё имя. И засмеялся."),
            icon: "door.left.hand.open",
            accent: DarkFantasyTheme.danger
        ),
        "gold-mine": Entry(
            headline: tr("The Mine Is Yours", "Шахта твоя"),
            barkline: tr("Gold for the patient. Rocks for everyone else.", "Терпеливым золото. Остальным камни."),
            icon: "hammer.fill",
            accent: DarkFantasyTheme.gold
        ),
        "tavern": Entry(
            headline: tr("The Tavern Opens", "Таверна открыта"),
            barkline: tr("Drinks, rumors, questionable decisions. Come in.", "Выпивка, слухи, сомнительные решения. Заходи."),
            icon: "mug.fill",
            accent: DarkFantasyTheme.toastReward
        ),
        "battlepass": Entry(
            headline: tr("The Long Road", "Долгая дорога"),
            barkline: tr("A pass for the devoted. Tiers stack higher than corpses.", "Сезон для упорных. Ступеней там больше, чем трупов."),
            icon: "star.circle.fill",
            accent: DarkFantasyTheme.toastLevelUp
        ),
        "ranks": Entry(
            headline: tr("The Ladder Awakens", "Доска имён проснулась"),
            barkline: tr("Climb, fall, climb again. The crown is patient.", "Лезь, падай, лезь снова. Корона подождёт."),
            icon: "trophy.fill",
            accent: DarkFantasyTheme.toastRankUp
        ),
        // Both of these unlock at Lv 12 and both used to fall through to the
        // generic "A new door creaks open" line.
        "guild-hall": Entry(
            headline: tr("The Guild Hall", "Зал гильдии"),
            barkline: tr("Allies, duels, gossip. Pick your company carefully.", "Союзники, дуэли, сплетни. Выбирай компанию с умом."),
            icon: "person.3.fill",
            accent: DarkFantasyTheme.toastReward
        ),
        "black-market": Entry(
            headline: tr("The Back Alley", "Подворотня"),
            barkline: tr("The Scavenger deals one crate a day. Don't ask where from.", "Барыга отдаёт один ящик в день. Откуда, не спрашивай."),
            icon: "eye.slash",
            accent: DarkFantasyTheme.contrabandAccent
        ),
    ]

    /// Lookup with a sane fallback for unknown building IDs.
    static func entry(for buildingId: String, fallbackLabel: String) -> Entry {
        if let found = entries[buildingId] { return found }
        return Entry(
            headline: tr("\(fallbackLabel.uppercased()) OPENS", "ОТКРЫТО: \(fallbackLabel.uppercased())"),
            barkline: tr("A new door creaks open in the city.", "В городе скрипнула новая дверь."),
            icon: "building.columns.fill",
            accent: DarkFantasyTheme.gold
        )
    }

}
