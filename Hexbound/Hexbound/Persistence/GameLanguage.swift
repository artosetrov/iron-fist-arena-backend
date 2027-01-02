import SwiftUI

/// The language of the game, chosen in Settings; until then it follows the phone.
/// Both are whole (2026-12-31, Art: "a full Russian translation, not only the voices but everything"): every word a
/// player reads has its Russian beside it, `tr("Shop", "Лавка")`, or in a view that watches the choice itself,
/// `language("Shop", "Лавка")`. What the server names in English (things, beasts, quests, deeds of the ledger) is
/// looked up in `WorldRussian`.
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

    /// A line or a name from the city, or a name the server and the game's tables keep in English (`WorldRussian`).
    func city(_ english: String) -> String {
        self == .en ? english : CityTalk.russian[english] ?? TavernTalk.russian[english] ?? TavernLore.russian[english]
            ?? TutorialTalk.russian[english] ?? WorldRussian.names[english] ?? english
    }
}

/// The player's choice for whoever has no `@AppStorage` of its own. Read inside a `body` (through `tr`), it draws that
/// view again when the language is changed in Settings: the hub under the Settings screen must not stay in the old one.
@Observable
final class GameTongue: @unchecked Sendable {
    static let shared = GameTongue()

    private(set) var language: GameLanguage = .chosen

    private init() {
        NotificationCenter.default.addObserver(forName: UserDefaults.didChangeNotification, object: nil, queue: .main) { [weak self] _ in
            guard let self else { return }
            let now = GameLanguage.chosen
            if now != self.language { self.language = now }
        }
    }
}

/// The words of a screen in the game's language, wherever they are written: `tr("Shop", "Лавка")`.
/// A constant (`static let`) keeps the language it was first read in until the game is opened again.
func tr(_ english: String, _ russian: String) -> String {
    GameTongue.shared.language == .en ? english : russian
}

/// Russian counts in three forms: `ruPlural(n, "бой", "боя", "боёв")` gives 1 бой, 3 боя, 5 боёв, 21 бой.
func ruPlural<Number: BinaryInteger>(_ n: Number, _ one: String, _ few: String, _ many: String) -> String {
    let count = Int(n.magnitude % 100)
    if (11...14).contains(count) { return many }
    switch count % 10 {
    case 1: return one
    case 2, 3, 4: return few
    default: return many
    }
}

extension String {
    /// A name kept in English where it is also a key (a thing, a beast, a place, a keeper, a rune), in the game's
    /// language: `boss.name.tr`. Whatever has no Russian comes back as it is.
    var tr: String { GameTongue.shared.language.city(self) }
}
