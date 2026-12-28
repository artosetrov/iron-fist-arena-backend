import Foundation
import Observation

// MARK: - The door with a face

/// Where a hero stands with the quest that opens the Descent (`/api/quests/face-door`, Art
/// 2026-12-28): Gretta gives it at level 4, the Knot under the tavern wears one half of the
/// jaw, the other half lies in its nest, and both go into the door. The server keeps every step.
struct FaceDoorQuest: Decodable, Equatable {
    enum Stage: String, Decodable {
        case locked, offered, taken, open
        case knotSlain = "knot_slain"
        case jawWhole = "jaw_whole"
    }

    let stage: Stage
    /// The level Gretta waits for.
    let level: Int
    /// The halves of the jaw the hero has: off the Knot's face, out of its nest.
    let shards: [Bool]
    /// The purses of the nest already taken, by the account.
    let purses: [Bool]
    /// The first descent through the open door is not paid for.
    var freeDescent: Bool
}

struct FaceDoorAnswer: Decodable {
    let quest: FaceDoorQuest
    /// A purse: what lay in it and the wallet with it.
    let paid: Int?
    let gold: Int?
}

/// The quest of the hero on the screen. The tavern, the cellar, the door and the city's signs
/// read it here, so they agree.
@MainActor @Observable
final class FaceDoorStore {
    static let shared = FaceDoorStore()

    enum Action: String { case take, shard, purse, open }

    private var quest: FaceDoorQuest?
    private var heroId: String?

    private struct StateResponse: Decodable { let quest: FaceDoorQuest }
    private struct ActionRequest: Encodable {
        let characterId: String
        let action: String
        let place: Int?
    }

    func quest(of hero: Character?) -> FaceDoorQuest? {
        guard let hero, hero.id == heroId else { return nil }
        return quest
    }

    /// nil while unknown (nothing loaded yet, no connection).
    func stage(of hero: Character?) -> FaceDoorQuest.Stage? {
        guard let hero, let quest = quest(of: hero) else { return nil }
        // Loaded before the level was reached.
        return quest.stage == .locked && hero.level >= quest.level ? .offered : quest.stage
    }

    /// The building of the city where the next step is; nil when there is none.
    func signedBuilding(for hero: Character?) -> String? {
        switch stage(of: hero) {
        case .offered, .taken, .knotSlain: "tavern"
        case .jawWhole: "dungeon"
        case .locked, .open, nil: nil
        }
    }

    /// Asks the server; an open door stays open and is not asked about again, unless its free
    /// descent is still to be made. A failure keeps what was known.
    func load(for hero: Character?) async {
        guard let hero else { return }
        if let known = quest(of: hero), known.stage == .open, !known.freeDescent { return }
        guard let answer: StateResponse = try? await APIClient.shared.get(
            APIEndpoints.faceDoor, params: ["character_id": hero.id]) else { return }
        heroId = hero.id
        quest = answer.quest
    }

    /// One step; nil when it did not go through. A step taken already answers the same again.
    func act(_ action: Action, place: Int? = nil, for hero: Character?) async -> FaceDoorAnswer? {
        guard let hero else { return nil }
        let body = ActionRequest(characterId: hero.id, action: action.rawValue, place: place)
        guard let answer: FaceDoorAnswer = try? await APIClient.shared.post(APIEndpoints.faceDoor, body: body) else { return nil }
        heroId = hero.id
        quest = answer.quest
        return answer
    }

    /// The free descent has begun.
    func spendFreeDescent() { quest?.freeDescent = false }

    #if DEBUG
    /// Pictures only (`FaceDoorPreviewView`).
    func pretend(_ stage: FaceDoorQuest.Stage, for hero: Character?) {
        heroId = hero?.id
        quest = FaceDoorQuest(stage: stage, level: 4, shards: [stage != .taken, false], purses: [false, false], freeDescent: true)
    }
    #endif
}

// MARK: - The Knot

/// The rats that drank the forty-second well dry and grew together by the tails. Numbers mirror
/// `backend/src/lib/game/face-door.ts`: the battle screen puts it on its stage before the server
/// answers; the fight itself always runs on the server's.
enum KnotBoss {
    static let id = "the_knot"
    static let info = BossInfo(id: 1, name: "The Knot", level: 4, hp: 300, description: "",
                               portraitImage: "boss-the-knot-full", fullImage: "boss-the-knot-full", loot: [])
    /// Whose hall stands behind it in the fight.
    static let hall = "desecrated_catacombs"

    static func isNamed(_ name: String) -> Bool { name.lowercased() == info.name.lowercased() }
}
