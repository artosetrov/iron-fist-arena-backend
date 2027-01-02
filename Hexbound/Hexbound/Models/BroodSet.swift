import SwiftUI

/// The rank of a Brood set: its land, its sign, its colour. Pictures only; what a
/// set gives comes from the server (`BroodSet`).
enum SetRank: String, Decodable, CaseIterable {
    case rot, frost, eclipse, skargath

    /// By the thing's catalog id (`brood_<set>_<slot>`); nil = not of a set.
    init?(catalogId: String?) {
        guard let id = catalogId, id.hasPrefix("brood_") else { return nil }
        let set = id.dropFirst("brood_".count)
        func isOne(of names: [String]) -> Bool { names.contains { set.hasPrefix($0) } }
        if isOne(of: ["seven_scars", "living_palisade", "spore_whisper", "rotshade"]) {
            self = .rot
        } else if isOne(of: ["frozen_wrath", "permafrost", "stopped_hour", "silent_snow"]) {
            self = .frost
        } else if isOne(of: ["black_sun", "last_wall", "forgotten_name", "nobody"]) {
            self = .eclipse
        } else if isOne(of: ["skargaths_hide"]) {
            self = .skargath
        } else {
            return nil
        }
    }

    var title: String {
        switch self {
        case .rot: tr("Rot", "Гниль")
        case .frost: tr("Frost", "Стужа")
        case .eclipse: tr("Eclipse", "Затмение")
        case .skargath: tr("The Last Set", "Последний сет")
        }
    }

    /// "Rot set", after the thing's kind.
    var setWord: String { self == .skargath ? tr("Skargath", "Скаргат") : tr("\(title) set", "Сет «\(title)»") }

    var sign: String {
        switch self {
        case .rot: "icon-poison"
        case .frost: "icon-frost"
        case .eclipse: "icon-magic"
        case .skargath: "world-dragon-face"
        }
    }

    var backdrop: String {
        switch self {
        case .rot: "bg-pit-fungal-grotto"
        case .frost: "bg-pit-frozen-abyss"
        case .eclipse: "bg-pit-shadow-realm"
        case .skargath: "bg-pit-infernal-throne"
        }
    }

    var ink: Color {
        switch self {
        case .rot: DarkFantasyTheme.setRot
        case .frost: DarkFantasyTheme.setFrost
        case .eclipse: DarkFantasyTheme.setEclipse
        case .skargath: DarkFantasyTheme.setHide
        }
    }
}

/// A Brood set as the hero's class wears it (`GET /api/sets`).
struct BroodSet: Decodable, Identifiable, Equatable {
    struct Piece: Decodable, Identifiable, Equatable {
        let catalogId: String
        let slot: String
        let name: String
        let imageKey: String
        let owned: Bool
        var id: String { catalogId }
        var isWeapon: Bool { slot == "weapon" }
    }

    struct Beast: Decodable, Identifiable, Equatable {
        let id: String
        let name: String
        /// `WorldSpot.name` of the point it hides at.
        let spot: String
        /// "armour" or "weapon".
        let holds: String
        let dropChance: Int
        let level: Int
        let unlocked: Bool
    }

    let key: String
    let name: String
    let tier: SetRank
    let classRestriction: String?
    let level: Int
    let unlocked: Bool
    /// Two pieces: strikes harder by this many percent.
    let strike: Int
    /// Four pieces: takes this many percent less.
    let guardPercent: Int
    /// Five armour pieces.
    let five: String
    /// What the fifth step becomes with the set's own weapon.
    let kindred: String
    let pieces: [Piece]
    let beasts: [Beast]

    private enum CodingKeys: String, CodingKey {
        case key, name, tier, classRestriction, level, unlocked, strike
        case guardPercent = "guard"
        case five, kindred, pieces, beasts
    }

    var id: String { key }

    func holds(_ catalogId: String?) -> Bool {
        guard let catalogId else { return false }
        return pieces.contains { $0.catalogId == catalogId }
    }

    func beast(for piece: Piece?) -> Beast? {
        guard let piece else { return nil }
        return beasts.first { ($0.holds == "weapon") == piece.isWeapon }
    }
}

struct BroodSetsResponse: Decodable {
    let sets: [BroodSet]
}

/// How far a number of pieces gets the hero. Mirrors `setPowerFor` (brood-sets.ts):
/// the weapon counts for the steps at 2 and 4, never as the fifth piece.
struct SetProgress: Equatable {
    let armour: Int
    let hasWeapon: Bool

    init(_ set: BroodSet, having ids: Set<String>) {
        let mine = set.pieces.filter { ids.contains($0.catalogId) }
        armour = mine.filter { !$0.isWeapon }.count
        hasWeapon = mine.contains { $0.isWeapon }
    }

    var total: Int { armour + (hasWeapon ? 1 : 0) }
    var isFull: Bool { armour >= 5 }

    /// 0 nothing, 1 strikes, 2 guard, 3 the set's power, 4 doubled.
    var step: Int {
        if isFull { return hasWeapon ? 4 : 3 }
        return total >= 4 ? 2 : total >= 2 ? 1 : 0
    }

    var count: String {
        if isFull { return hasWeapon ? tr("All 6", "Все 6") : tr("Complete", "Собран") }
        if armour == 0, hasWeapon { return tr("Weapon only", "Только оружие") }
        return tr("\(armour) of 5", "\(armour) из 5") + (hasWeapon ? tr(" + weapon", " + оружие") : "")
    }

    /// What a step gives, in a few words.
    static func gift(_ step: Int, _ set: BroodSet) -> String {
        switch step {
        case 1: tr("you hit \(set.strike)% harder", "бьёшь на \(set.strike)% сильнее")
        case 2: tr("you take \(set.guardPercent)% less damage", "получаешь на \(set.guardPercent)% меньше урона")
        case 3: tr("the set's full power", "полная сила сета")
        default: tr("the set's power grows", "сила сета растёт")
        }
    }

    /// "1 more: you hit 3% harder".
    func next(_ set: BroodSet) -> String {
        switch step {
        case 0: tr("\(2 - total) more: \(Self.gift(1, set))", "ещё \(2 - total): \(Self.gift(1, set))")
        case 1: tr("\(4 - total) more: \(Self.gift(2, set))", "ещё \(4 - total): \(Self.gift(2, set))")
        case 2: tr("\(5 - armour) more: \(Self.gift(3, set))", "ещё \(5 - armour): \(Self.gift(3, set))")
        case 3: tr("Its own weapon makes it stronger", "Своё оружие делает сет сильнее")
        default: tr("The set at its full strength", "Сет в полной силе")
        }
    }
}

// MARK: - Store

/// The hero's sets, loaded once a hero and refreshed when a screen of theirs opens.
@MainActor @Observable
final class SetBookStore {
    static let shared = SetBookStore()

    private(set) var sets: [BroodSet] = []
    private(set) var failed = false
    private var owner: String?

    func load(_ appState: AppState) async {
        guard let id = appState.currentCharacter?.id else { return }
        if owner != id {
            sets = []
            owner = id
        }
        failed = false
        do {
            let answer: BroodSetsResponse = try await APIClient.shared.get(APIEndpoints.sets, params: ["character_id": id])
            guard owner == id else { return }
            sets = answer.sets
        } catch {
            #if DEBUG
            print("[SetBook] \(error)")
            #endif
            failed = sets.isEmpty
        }
    }

    func set(of catalogId: String?) -> BroodSet? {
        sets.first { $0.holds(catalogId) }
    }

    #if DEBUG
    func preload(_ sets: [BroodSet], for owner: String?) {
        self.sets = sets
        self.owner = owner
    }
    #endif
}

extension AppState {
    /// What the hero wears that works: a broken piece does not count.
    var wornCatalogIds: Set<String> {
        Set((cachedInventory ?? []).compactMap { $0.isEquipped == true && ($0.durability ?? 1) > 0 ? $0.catalogId : nil })
    }

    /// The pieces of a set the hero has anywhere: on him, in the bag, in the chest.
    func ownedPieces(of set: BroodSet) -> Set<String> {
        let bag = Set((cachedInventory ?? []).compactMap(\.catalogId))
        return Set(set.pieces.filter { $0.owned || bag.contains($0.catalogId) }.map(\.catalogId))
    }
}
