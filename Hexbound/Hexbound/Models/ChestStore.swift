import SwiftUI

/// The account's shared chest: which of the four it owns, what is in it, what the
/// others cost. Every load of the stash and every purchase lands here, so the hero's
/// screen, the tavern and the item card agree.
@MainActor @Observable
final class ChestStore {
    static let shared = ChestStore()

    /// A size as the server sells it (`STASH_CHESTS` in balance.ts).
    struct Offer: Codable, Identifiable, Equatable {
        let tier: Int
        let key: String
        let name: String
        let slots: Int
        /// Gold from the chest owned now; nil = this one or a smaller one.
        let cost: Int?
        var id: Int { tier }
        var picture: String { ChestStore.picture(key) }
        var openPicture: String { ChestStore.picture(key, isOpen: true) }
    }

    private(set) var isLoaded = false
    /// 0 = no chest yet.
    private(set) var tier = 0
    private(set) var used = 0
    private(set) var slots = 0
    private(set) var offers: [Offer] = []

    /// Loaded, and there is a chest to put things in.
    var isOwned: Bool { tier > 0 }
    var isFull: Bool { used >= slots }
    var owned: Offer? { offers.first { $0.tier == tier } }
    /// Nothing bigger is sold.
    var isLargest: Bool { !offers.contains { $0.cost != nil } }
    /// The chest on buttons and signs: the player's own, or the first he can buy.
    var picture: String { (owned ?? offers.first)?.picture ?? Self.picture("pauper") }

    func take(_ response: StashResponse) {
        isLoaded = true
        used = response.usedSlots
        slots = response.maxSlots
        // A server older than the bought chest: everyone has the free one.
        tier = response.chestTier ?? 1
        offers = response.chests
    }

    func bought(tier: Int, slots: Int, offers: [Offer]) {
        self.tier = tier
        self.slots = slots
        self.offers = offers
    }

    func moved(_ delta: Int) { used = max(0, used + delta) }

    func forget() {
        isLoaded = false
        tier = 0
        used = 0
        slots = 0
        offers = []
    }

    #if DEBUG
    func previewLoaded() { isLoaded = true }
    #endif

    nonisolated static func picture(_ key: String, isOpen: Bool = false) -> String {
        let art = ["pauper": "pauper", "traveler": "apothecary", "bone": "bone", "gem": "gem"][key] ?? "pauper"
        return "tribute-chest-\(art)-\(isOpen ? "open" : "closed")"
    }
}
