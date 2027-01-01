import Foundation

// The bag as a grid (2026-12-31, server flag `bag_grid`).
//
// A thing takes as many cells as it is big, the hero owns rows of cells and buys
// more for gold. Everything here comes from the server: where a thing stands,
// how many cells it takes, what a row costs, what found no room. The app draws
// it and asks to move; it decides nothing about room itself.
// Rules: backend/src/lib/game/bag-grid.ts, bag.ts.

/// Where a thing stands and how many cells it takes. `x`/`y` nil: it has no
/// place (worn, on its way, or lying at the hero's feet).
struct BagSpot: Codable, Equatable {
    var x: Int?
    var y: Int?
    var w: Int
    var h: Int

    var isPlaced: Bool { x != nil && y != nil }
}

/// What GET /api/inventory says under `bag`. Absent: the hero's bag is the
/// plain list it always was.
struct BagGrid: Codable, Equatable {
    /// A piece of gear that found no room, and what would let it in.
    struct Loose: Codable, Equatable, Identifiable {
        let id: String
        /// Packing the bag anew is enough.
        let repack: Bool
        /// Selling the bag's junk is enough: how many pieces, for how much.
        let junk: Junk?
    }

    struct Junk: Codable, Equatable {
        let count: Int
        let gold: Int
    }

    let cols: Int
    let rows: Int
    /// The last row that is sold.
    let maxRows: Int
    /// Gold for the next row; nil when no more are sold.
    let nextRowPrice: Int?
    /// How many drops may wait at the hero's feet.
    let looseMax: Int
    let loose: [Loose]
}

/// The answer of every route under /api/inventory/bag: the bag and where each
/// thing stands now, plus what that route did.
struct BagLayoutResponse: Decodable {
    struct Place: Decodable {
        let id: String
        let x: Int?
        let y: Int?
    }

    struct Shard: Decodable {
        let tier: String
        let amount: Int
    }

    let bag: BagGrid
    let gear: [Place]
    let stacks: [Place]
    /// The purse after a row was bought or junk sold.
    let gold: Int?
    let paid: Int?
    let sold: Int?
    let soldFor: Int?
    let shard: Shard?
}
