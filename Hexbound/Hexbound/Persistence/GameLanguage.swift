import SwiftUI

/// The language of the game, chosen in Settings; until then it follows the phone.
/// Russian is partial: the Book, the talk of the city (words and voices) and the lands of the world's map. The rest is in English.
enum GameLanguage: String, CaseIterable, Identifiable {
    case en, ru

    /// Kept from the time when only the Book had a language, so nobody's choice is lost.
    static let storageKey = "lore.language"

    static var ofPhone: GameLanguage {
        Locale.preferredLanguages.first?.hasPrefix("ru") == true ? .ru : .en
    }

    /// The player's choice, for whoever is not a view (a view watches it: `@AppStorage(storageKey)`).
    static var chosen: GameLanguage {
        UserDefaults.standard.string(forKey: storageKey).flatMap(GameLanguage.init(rawValue:)) ?? .ofPhone
    }

    var id: String { rawValue }

    /// The language in its own words.
    var name: String { self == .en ? "English" : "Русский" }

    // The game's display faces have no Cyrillic.
    var titleFont: Font { self == .en ? DarkFantasyTheme.title : DarkFantasyTheme.titleCyrillic }
    var sectionFont: Font { self == .en ? DarkFantasyTheme.section : DarkFantasyTheme.sectionCyrillic }
    var worldNameFont: Font { self == .en ? DarkFantasyTheme.worldName : DarkFantasyTheme.worldNameCyrillic }

    var worldPlateFont: Font { self == .en ? DarkFantasyTheme.worldPlate : DarkFantasyTheme.worldPlateCyrillic }
    /// The height of its capitals, for `inkLine`.
    var worldPlateCap: CGFloat {
        self == .en ? DarkFantasyTheme.worldPlateSize * DarkFantasyTheme.displayCapHeight
            : DarkFantasyTheme.worldPlateCyrillicSize * DarkFantasyTheme.cyrillicCapHeight
    }

    /// The words of a screen.
    func callAsFunction(_ english: String, _ russian: String) -> String {
        self == .en ? english : russian
    }

    /// A line or a name from the city.
    func city(_ english: String) -> String {
        self == .en ? english : CityTalk.russian[english] ?? TavernTalk.russian[english] ?? TavernLore.russian[english]
            ?? TutorialTalk.russian[english] ?? english
    }
}
