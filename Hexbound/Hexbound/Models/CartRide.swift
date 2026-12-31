import Foundation

// The Runaway Cart (backend/src/lib/game/runaway-cart.ts).

/// The ride's terms and the player's history with it, from /gold-mine/status.
struct CartRideTerms: Codable, Equatable {
    struct Odd: Codable, Equatable {
        let tier: String
        let percent: Double
    }

    let maxGold: Int
    /// Rides an account has per UTC day, all its heroes together.
    let ridesPerDay: Int
    let ridesLeft: Int
    let ridesResetAt: String
    let tipKeepPercent: Int
    let wallChancePercent: Int
    let chestOdds: [Odd]
    let chestGoldMin: Int
    let chestGoldMax: Int
    /// The chest that holds rare gear or better if none before it did.
    let chestPity: Int
    let chestsFound: Int
    var chestsSinceGear: Int
    var bestGold: Int

    var resetDate: Date? { parseGoldMineISODate(ridesResetAt) }

    /// A new day began while the screen was open: the rides are back.
    func ridesLeft(now: Date) -> Int {
        guard let resetDate, now >= resetDate else { return ridesLeft }
        return ridesPerDay
    }

    var chestsToGear: Int { max(1, chestPity - chestsSinceGear) }

    /// "Rare gear 4.2%", one line per kind of prize.
    var oddsText: String {
        let lines = chestOdds.map { odd -> String in
            let percent = odd.percent.formatted(.number.precision(.fractionLength(0...1)))
            return "\(name(of: odd.tier)): \(percent)%"
        }
        let promise = tr("A secret wall hides in \(wallChancePercent)% of rides. Without gear before it, chest \(chestPity) always holds rare gear or better.", "Тайная стена прячется в \(wallChancePercent)% заездов. Если до него вещей не было, в сундуке №\(chestPity) всегда редкая вещь или лучше.")
        return lines.joined(separator: "\n") + "\n\n" + promise
    }

    private func name(of tier: String) -> String {
        switch tier {
        case "gold": return tr("Gold, \(chestGoldMin)–\(chestGoldMax)", "Золото, \(chestGoldMin)–\(chestGoldMax)")
        case "potion": return tr("Small stamina potion", "Малое зелье выносливости")
        default: return tr("\(tier.capitalized) gear", "\(tier.capitalized.tr) вещь")
        }
    }
}

/// A ride opened by /ride/start.
struct CartRideSession: Codable, Equatable, Identifiable {
    let id: String
    let slotIndex: Int
    let secretWall: Bool
    let maxGold: Int
}

struct CartRideStartResponse: Codable, GoldMineSlotsBridge {
    let slots: [GoldMineSlotResponse]
    let ride: CartRideSession
}

/// What the client saw happen; the server decides what it is worth.
struct CartRideReport: Equatable {
    let depth: Int
    let goldCarried: Int
    let tipped: Bool
    let gem: Bool
    let wallBroken: Bool
}

struct CartRideFinishRequest: Encodable {
    let characterId: String
    let slotIndex: Int
    let sessionId: String
    let depth: Int
    let goldCarried: Int
    let tipped: Bool
    let gem: Bool
    let wallBroken: Bool
}

struct SecretChestPrize: Codable {
    /// gold, potion, rare, epic, legendary
    let tier: String
    let gold: Int
    let consumable: String?
    let item: CombatLootItem?
}

struct CartRidePayout: Codable, GoldMineSlotsBridge {
    let rideGold: Int
    let rideGems: Int
    let chest: SecretChestPrize?
    let chestsSinceGear: Int
    let bestGold: Int
    let gold: Int
    let gems: Int
    let slots: [GoldMineSlotResponse]
}
