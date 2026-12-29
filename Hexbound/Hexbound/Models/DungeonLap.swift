import Foundation

// MARK: - A dungeon walked again

/// Where the hero is on this time through a dungeon (2026-12-25, Art: "a cleared
/// dungeon can be walked again"). The rules are the server's: `dungeon-laps.ts`.
struct DungeonLap: Decodable, Equatable {
    let dungeonId: String
    var lap: Int
    /// Bosses slain on this lap.
    var slain: Int
    /// Who they are, 1…10: on a free lap not the first so many. nil: an older server.
    var slainFloors: [Int]? = nil
    /// From the second lap on the hero picks whom to fight (2026-12-26, Art:
    /// "you need not walk it from the start"), each once until they stand up.
    var isFree: Bool? = nil
    /// Stamina each boss of this lap costs. nil: an older server.
    var bossStamina: Int? = nil
    /// Everybody is slain.
    var isAsleep: Bool
    /// The server's word at the time of the answer; `wakesFreely` also watches the clock.
    var wakesFree: Bool
    /// ISO 8601, the next UTC midnight; nil while there is nobody to wake.
    var wakesAt: String?
    /// Gold or gems wake it once a UTC day.
    var paidWakeUsed: Bool

    var wakeDate: Date? { wakesAt.flatMap(Self.date) }

    var picksBoss: Bool { isFree == true && slainFloors != nil }

    /// Who is slain, as places 1…10.
    var slainPlaces: Set<Int> { picksBoss ? Set(slainFloors ?? []) : slain > 0 ? Set(1...slain) : [] }

    /// The slain have lain long enough: no price any more. A free lap need not be finished.
    func wakesFreely(at now: Date = .now) -> Bool {
        guard isAsleep || (picksBoss && slain > 0) else { return false }
        return wakesFree || (wakeDate.map { $0 <= now } ?? false)
    }

    /// The lap after a win here, before the server is asked again.
    func afterWin(floor: Int, isCleared: Bool, now: Date = .now) -> DungeonLap {
        var next = self
        if picksBoss {
            next.slainFloors = slainPlaces.union([floor]).sorted()
            next.slain = next.slainFloors?.count ?? floor
        } else {
            next.slain = floor
        }
        next.isAsleep = isCleared
        next.wakesFree = false
        next.wakesAt = isCleared || picksBoss ? Self.nextMidnight(after: now).formatted(.iso8601) : nil
        return next
    }

    private static func nextMidnight(after now: Date) -> Date {
        Date(timeIntervalSince1970: (floor(now.timeIntervalSince1970 / 86_400) + 1) * 86_400)
    }

    private static func date(_ text: String) -> Date? {
        (try? Date(text, strategy: .iso8601)) ?? (try? Date(text, strategy: Date.ISO8601FormatStyle(includingFractionalSeconds: true)))
    }
}

/// What waking a sleeping dungeon costs, and what it may still give.
struct DungeonWakeOffer: Decodable {
    struct Price: Decodable {
        let gold: Int
        let gems: Int
    }
    struct Trophy: Decodable {
        let floor: Int
        let name: String
        let type: String
        let rarity: String
        let imageKey: String?
        let imageUrl: String?
        /// The hero has had it already.
        let isFound: Bool
        /// Percent, on the next lap.
        let chance: Double
    }
    let lap: DungeonLap
    let price: Price
    /// Added to a trophy's chance for every lap without it.
    let pityPoints: Double
    /// Stamina every fight of the next lap costs. nil: an older server.
    let fightStamina: Int?
    let trophies: [Trophy]
}

enum DungeonWakePay: String { case free, gold, gems }

struct DungeonWakeRequest: Encodable {
    let characterId: String
    let dungeonId: String
    let pay: String
}

struct DungeonWakeResponse: Decodable {
    let lap: DungeonLap
    let spent: DungeonWakeOffer.Price
    let gold: Int
    let gems: Int
    /// What lies hidden on the new lap.
    var things: [String?]?
}

// MARK: - Small things hidden on the way

/// What still lies at the ten places of a dungeon, seen only by torchlight
/// (2026-12-25, Art: "hide small things, so that it is interesting to explore").
/// The server decides and gives: `dungeon-finds.ts`.
struct DungeonFinds: Decodable, Equatable {
    let dungeonId: String
    /// coins, purse, gem, note, journal; nil where nothing lies.
    var things: [String?]
}

struct DungeonFindRequest: Encodable {
    let characterId: String
    let dungeonId: String
    let place: Int
}

struct DungeonFindResponse: Decodable {
    struct Page: Decodable, Equatable {
        let title: String
        let text: String
    }
    let kind: String
    let found: DungeonWakeOffer.Price
    /// Words of the people who died here.
    let page: Page?
    let gold: Int
    let gems: Int
}
