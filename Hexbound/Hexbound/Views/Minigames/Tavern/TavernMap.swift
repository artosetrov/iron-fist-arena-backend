import ImageIO
import UIKit
import simd

// MARK: - The hall

/// What stands where in the tavern's hall. Everything is painted into one picture
/// (`tavern-hall`); these are its units, y down.
enum TavernMap {
    /// Whoever and whatever answers a touch.
    enum Spot: String, CaseIterable {
        case mort, thief, grotmund, gretta, thorgul, osric
        case rat, box, helm, portrait, tapestry, chalkHand, mug, ledger, basin, barrels, vials, slab, shards, gold, otherDoor
        /// Up the stairs, on the left: the hero's own.
        case ownDoor

        static let people: [Spot] = [.mort, .thief, .grotmund, .gretta, .thorgul, .osric]
        var isPerson: Bool { Self.people.contains(self) }
    }

    static let size = CGSize(width: 4672, height: 3504)
    /// The bar with Grotmund, and Gretta at her table: where the camera stands at first.
    static let bar: CGFloat = 2180

    static func frame(of spot: Spot) -> CGRect {
        switch spot {
        case .mort: box(100, 2200, 545, 2745)
        case .thief: box(900, 2110, 1330, 2780)
        case .grotmund: box(1640, 1530, 2010, 2060)
        case .gretta: box(2250, 1930, 2720, 2700)
        case .thorgul: box(2960, 1790, 3600, 2620)
        case .osric: box(3690, 1960, 4560, 3300)
        case .rat: box(770, 1950, 900, 2115)
        case .box: box(55, 2750, 265, 2925)
        case .helm: box(615, 2255, 840, 2420)
        case .portrait: box(585, 215, 965, 765)
        case .tapestry: box(55, 165, 390, 1030)
        case .chalkHand: box(1435, 465, 1760, 910)
        case .mug: box(1360, 1305, 1545, 1460)
        case .ledger: box(1385, 1985, 1725, 2180)
        case .basin: box(2035, 1385, 2325, 1775)
        case .barrels: box(2330, 1505, 2935, 2020)
        case .vials: box(2085, 1912, 2375, 2078)
        case .slab: box(2060, 2610, 3560, 3150)
        case .shards: box(2375, 2415, 2875, 2600)
        case .gold: box(2965, 2325, 3335, 2495)
        case .otherDoor: box(2085, 725, 2355, 1255)
        case .ownDoor: box(1000, 455, 1405, 1165)
        }
    }

    /// The middle of a name's plate over a head, and of the stud on a thing. The rat has none:
    /// it is found.
    static func mark(of spot: Spot) -> CGPoint? {
        switch spot {
        case .mort: CGPoint(x: 330, y: 2140)
        case .thief: CGPoint(x: 1130, y: 2050)
        case .grotmund: CGPoint(x: 1830, y: 1458)
        case .gretta: CGPoint(x: 2480, y: 1872)
        case .thorgul: CGPoint(x: 3300, y: 1690)
        case .osric: CGPoint(x: 4190, y: 1880)
        case .rat: nil
        case .box: CGPoint(x: 160, y: 2770)
        case .helm: CGPoint(x: 725, y: 2275)
        case .portrait: CGPoint(x: 775, y: 240)
        case .tapestry: CGPoint(x: 220, y: 200)
        case .chalkHand: CGPoint(x: 1600, y: 490)
        case .mug: CGPoint(x: 1452, y: 1338)
        case .ledger: CGPoint(x: 1560, y: 2010)
        case .basin: CGPoint(x: 2180, y: 1415)
        case .barrels: CGPoint(x: 2640, y: 1530)
        case .vials: CGPoint(x: 2240, y: 1925)
        case .slab: CGPoint(x: 2810, y: 2700)
        case .shards: CGPoint(x: 2600, y: 2440)
        case .gold: CGPoint(x: 3150, y: 2350)
        case .otherDoor: CGPoint(x: 2240, y: 1000)
        case .ownDoor: CGPoint(x: 1205, y: 400)
        }
    }

    /// What lies under a touch. A stud counts before the person it lies in front of: Gretta sits
    /// behind her shards; then people, then things.
    static func spot(at point: CGPoint, stud reach: CGFloat) -> Spot? {
        let things = Spot.allCases.filter { !$0.isPerson }
        let near = things.filter { $0 != .ownDoor }.compactMap { spot -> (spot: Spot, away: CGFloat)? in
            guard let mark = mark(of: spot) else { return nil }
            let away = hypot(mark.x - point.x, mark.y - point.y)
            return away < reach ? (spot, away) : nil
        }
        if let nearest = near.min(by: { $0.away < $1.away }) { return nearest.spot }
        return (Spot.people + things).first { frame(of: $0).contains(point) }
    }

    private static func box(_ x0: CGFloat, _ y0: CGFloat, _ x1: CGFloat, _ y1: CGFloat) -> CGRect {
        CGRect(x: x0, y: y0, width: x1 - x0, height: y1 - y0)
    }
}

// MARK: - Its light and its life

extension TavernMap {
    private static let candle = SIMD3<Float>(1, 0.78, 0.5)
    private static let hearth = SIMD3<Float>(1, 0.67, 0.37)
    /// What nobody lit: it only keeps the stairs and the walls from going black.
    private static let fill = SIMD3<Float>(0.9, 0.76, 0.6)

    static let hall = PaintedPlace(painting: "tavern-hall", size: size, dark: SIMD3(0.376, 0.408, 0.541), lights: lights, halos: halos,
                                   flames: flames, wicks: wicks, coals: SIMD4(3920, 2195, 110, 26),
                                   sheet: .init(asset: "tavern-parts", size: SIMD2(1024, 336), isCutOut: true), pieces: pieces)

    // The chandelier, the hearth, Gretta's lantern, Thorgul's helmet, the bar; then the fills.
    private static let lights: [PaintedPlace.Light] = [
        .init(spot: SIMD2(3200, 800), reach: 1700, color: SIMD3(1, 0.84, 0.63), strength: 0.7, fall: 1.3,
              flicker: 0.05, pace: SIMD3(1.1, 2.7, 6.1)),
        .init(spot: SIMD2(3930, 1980), reach: 1900, color: hearth, strength: 1, fall: 1.4,
              flicker: 0.16, pace: SIMD3(1.7, 3.9, 8.3), isHearth: true),
        .init(spot: SIMD2(2795, 2290), reach: 900, color: candle, strength: 0.85, flicker: 0.09, pace: SIMD3(1.3, 3.1, 7.7)),
        .init(spot: SIMD2(3272, 1840), reach: 650, color: candle, strength: 0.7, flicker: 0.12, pace: SIMD3(1.9, 4.6, 9.4)),
        .init(spot: SIMD2(2066, 1981), reach: 1350, color: candle, strength: 0.85, flicker: 0.11, pace: SIMD3(1.5, 4.2, 8.9)),
        .init(spot: SIMD2(1120, 2330), reach: 950, color: fill, strength: 0.5, fall: 1.3),
        .init(spot: SIMD2(380, 2520), reach: 820, color: fill, strength: 0.45, fall: 1.3),
        .init(spot: SIMD2(560, 600), reach: 900, color: fill, strength: 0.42, fall: 1.2),
        .init(spot: SIMD2(1600, 690), reach: 520, color: fill, strength: 0.35, fall: 1.2),
    ]

    private static let halos: [PaintedPlace.Halo] = [
        .init(spot: SIMD2(3930, 1960), reach: 620, color: SIMD3(1, 0.59, 0.24), strength: 0.34, light: 1),
        .init(spot: SIMD2(3200, 750), reach: 520, color: candle, strength: 0.16, light: 0),
        .init(spot: SIMD2(2785, 2315), reach: 210, color: SIMD3(1, 0.75, 0.39), strength: 0.42, light: 2),
        .init(spot: SIMD2(3268, 1806), reach: 150, color: candle, strength: 0.42, light: 3),
        .init(spot: SIMD2(2065, 1970), reach: 150, color: candle, strength: 0.48, light: 4),
    ]

    private static let flames: [SIMD4<Float>] = [
        SIMD4(3964, 2040, 126, 200),    // the hearth
        SIMD4(3268, 1806, 16, 28),      // Thorgul's helmet
        SIMD4(2065, 1970, 12, 20),      // the bar
    ]

    /// The chandelier: the painter left its candles unlit. The three behind its rim stay dark.
    private static let wicks: [SIMD2<Float>] = [
        SIMD2(2880, 758), SIMD2(2998, 688), SIMD2(3218, 678), SIMD2(3422, 672), SIMD2(3532, 747),
    ]

    /// Osric's tankard, Grotmund's rag, then the eyelids: Osric, Thorgul, Gretta, Mort, the thief.
    private static let pieces: [PaintedPlace.Piece] = [
        .init(frame: SIMD4(3687, 1977, 411, 441), source: SIMD4(8, 8, 240, 258), motion: .toast(SIMD2(4040, 2385))),
        .init(frame: SIMD4(1740, 1865, 126, 213), source: SIMD4(256, 8, 74, 124), motion: .wipe(SIMD2(1752, 1905))),
        .init(frame: SIMD4(4111, 2063, 159, 73), source: SIMD4(338, 8, 93, 43), motion: .blink),
        .init(frame: SIMD4(3231, 1951, 149, 71), source: SIMD4(8, 274, 87, 41), motion: .blink),
        .init(frame: SIMD4(2488, 2068, 135, 68), source: SIMD4(103, 274, 79, 40), motion: .blink),
        .init(frame: SIMD4(313, 2298, 103, 61), source: SIMD4(190, 274, 60, 36), motion: .blink),
        .init(frame: SIMD4(1116, 2202, 100, 59), source: SIMD4(258, 274, 58, 34), motion: .blink),
    ]
}

// MARK: - The hero's room

/// What the mannequin wears.
enum TavernDress: Int, CaseIterable {
    case sand, city, rot, frost, eclipse

    var picture: String { "tavern-dress-\(self)" }
}

/// The hero's room above the hall. It grows with the chest: a bigger chest, a bigger room. The
/// chest and the mannequin are painted into it, the mannequin five times.
struct TavernRoom {
    /// The chest's, 1…4 (`ChestStore.tier`).
    let tier: Int
    let name: String
    let mannequin: CGRect
    let chest: CGRect
    /// Where the camera stands at first, units.
    let start: CGFloat
    fileprivate let lights: [PaintedPlace.Light]
    fileprivate let halos: [PaintedPlace.Halo]
    fileprivate let flames: [SIMD4<Float>]
    fileprivate var coals: SIMD4<Float>?
    /// The piece of the room that is painted anew for every dress, and how wide it is in its picture, px.
    fileprivate let dressed: SIMD4<Float>
    fileprivate let dressWidth: Float
    fileprivate let dressHeight: Float

    static let size = CGSize(width: 1530, height: 2720)

    /// For a chest that is not there yet: the first one's.
    static func of(tier: Int) -> TavernRoom { all[min(max(tier, 1), all.count) - 1] }

    /// The painting is the room with rags on the mannequin; any other dress lies over it.
    func place(dress: TavernDress) -> PaintedPlace {
        var sheet: PaintedPlace.Sheet?
        var pieces: [PaintedPlace.Piece] = []
        if dress != .sand {
            sheet = PaintedPlace.Sheet(asset: "tavern-dress-\(tier)", size: SIMD2(dressWidth * 4, dressHeight), isCutOut: false)
            let left: Float = dressWidth * Float(dress.rawValue - 1)
            pieces = [PaintedPlace.Piece(frame: dressed, source: SIMD4(left, 0, dressWidth, dressHeight))]
        }
        return PaintedPlace(painting: "tavern-room-\(tier)", size: Self.size, dark: SIMD3(0.361, 0.392, 0.533),
                            lights: lights, halos: halos, flames: flames, coals: coals, sheet: sheet, pieces: pieces)
    }

    /// The painting without its light, for a backdrop.
    func picture() async -> UIImage? {
        let name = "tavern-room-\(tier)"
        return await Task.detached(priority: .userInitiated) { () -> UIImage? in
            guard let data = NSDataAsset(name: name)?.data, let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
            let options: [CFString: Any] = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: 1600]
            return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary).map { UIImage(cgImage: $0) }
        }.value
    }

    // MARK: The four

    private static func candle(_ x: Float, _ y: Float, _ reach: Float, _ strength: Float = 0.95) -> PaintedPlace.Light {
        .init(spot: SIMD2(x, y), reach: reach, color: SIMD3(1, 0.77, 0.5), strength: strength, fall: 1.45, flicker: 0.11)
    }

    private static let hearth = PaintedPlace.Light(spot: SIMD2(330, 1740), reach: 1600, color: SIMD3(1, 0.66, 0.36), strength: 1,
                                                   fall: 1.45, flicker: 0.16, isHearth: true)

    private static func window(_ x: Float, _ y: Float, _ reach: Float) -> PaintedPlace.Light {
        .init(spot: SIMD2(x, y), reach: reach, color: SIMD3(0.59, 0.67, 0.88), strength: 0.45, fall: 1.6)
    }

    private static func halo(_ x: Float, _ y: Float, _ reach: Float, _ strength: Float, light: Int) -> PaintedPlace.Halo {
        .init(spot: SIMD2(x, y), reach: reach, color: SIMD3(1, 0.77, 0.43), strength: strength, light: light)
    }

    private static let all: [TavernRoom] = [garret, plain, large, chambers]

    private static let garret = TavernRoom(
        tier: 1, name: "The Garret", mannequin: CGRect(x: 200, y: 1130, width: 420, height: 1170),
        chest: CGRect(x: 855, y: 2115, width: 480, height: 435), start: 765,
        lights: [candle(600, 1530, 1150), window(585, 885, 760)],
        halos: [halo(597, 1524, 120, 0.5, light: 0)],
        flames: [SIMD4(597, 1524, 14, 28)],
        dressed: SIMD4(78, 956, 696, 1414), dressWidth: 524, dressHeight: 1065)

    private static let plain = TavernRoom(
        tier: 2, name: "The Room", mannequin: CGRect(x: 380, y: 1040, width: 340, height: 860),
        chest: CGRect(x: 1035, y: 1935, width: 495, height: 405), start: 1530,
        lights: [candle(1210, 1520, 1100), window(810, 870, 700)],
        halos: [halo(1216, 1498, 110, 0.5, light: 0)],
        flames: [SIMD4(1216, 1497, 12, 25)],
        dressed: SIMD4(216, 1016, 668, 988), dressWidth: 503, dressHeight: 744)

    private static let large = TavernRoom(
        tier: 3, name: "The Large Room", mannequin: CGRect(x: 320, y: 1160, width: 320, height: 940),
        chest: CGRect(x: 945, y: 1800, width: 585, height: 480), start: 1530,
        lights: [candle(1254, 1335, 1250), window(555, 870, 700)],
        halos: [halo(1254, 1320, 160, 0.45, light: 0)],
        flames: [SIMD4(1255, 1289, 12, 22), SIMD4(1205, 1344, 10, 17), SIMD4(1230, 1342, 9, 15),
                 SIMD4(1282, 1340, 10, 17), SIMD4(1304, 1347, 9, 15)],
        dressed: SIMD4(146, 1008, 660, 1192), dressWidth: 497, dressHeight: 898)

    private static let chambers = TavernRoom(
        tier: 4, name: "The Upper Chambers", mannequin: CGRect(x: 600, y: 1200, width: 260, height: 660),
        chest: CGRect(x: 1020, y: 1740, width: 480, height: 495), start: 1530,
        lights: [hearth, candle(633, 1240, 700, 0.8), candle(1210, 1480, 650, 0.8), window(924, 1140, 600)],
        halos: [.init(spot: SIMD2(206, 1690), reach: 340, color: SIMD3(1, 0.59, 0.24), strength: 0.32, light: 0),
                halo(633, 1212, 120, 0.4, light: 1), halo(1212, 1470, 110, 0.45, light: 2)],
        flames: [SIMD4(206, 1670, 44, 86), SIMD4(596, 1212, 9, 15), SIMD4(670, 1211, 9, 15),
                 SIMD4(1195, 1485, 9, 15), SIMD4(1224, 1455, 9, 15)],
        coals: SIMD4(213, 1755, 34, 8),
        dressed: SIMD4(466, 1148, 528, 786), dressWidth: 398, dressHeight: 592)
}
