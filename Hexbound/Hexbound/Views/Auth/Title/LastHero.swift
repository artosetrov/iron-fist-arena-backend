import Foundation

/// Who played on this phone last, for the title screen's plate: a player who comes
/// back signed out sees his hero, not a stranger's PLAY. Only what the plate shows.
struct LastHero: Codable, Equatable {
    let name: String
    let level: Int
    /// "Human Warrior"
    let kind: String
    let figurine: String
    /// PLAY brings a guest back by the phone itself; an account has to sign in.
    let isGuest: Bool

    private static let key = "title.last_hero"

    static var saved: LastHero? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(LastHero.self, from: $0) }
    }

    static func remember(_ hero: Character, isGuest: Bool) {
        let last = LastHero(
            name: hero.characterName, level: hero.level,
            kind: "\(hero.origin.displayName) \(hero.characterClass.displayName)",
            figurine: hero.figurineAsset, isGuest: isGuest
        )
        guard let data = try? JSONEncoder().encode(last) else { return }
        UserDefaults.standard.set(data, forKey: key)
    }

    static func forget() { UserDefaults.standard.removeObject(forKey: key) }
}
