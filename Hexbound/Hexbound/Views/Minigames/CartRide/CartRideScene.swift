import Foundation
import simd

/// Lays the ride out for the renderer: timber, crystals, the road's things and
/// the cart, back to front.
struct CartRideScene {
    /// Puts the painted wheels on the painted rails: a new cart picture or a
    /// new track needs this checked again.
    static let cartWidth: Float = 1.45
    static let cartHeight: Float = cartWidth * CartAtlas.cart.aspect
    /// Where the front board's top edge is, as a share of the picture's height.
    private static let rim: Float = 0.823
    /// The load is sized to the cart.
    static let loadShare: Float = 0.52
    static let chestWidth: Float = 0.85
    /// Half the gauge: what the cart rolls over when it leans.
    static let gauge: Float = 0.35

    /// A place in the cart, in the cart's own plane.
    static func seat(side: Float, below: Int) -> SIMD2<Float> {
        SIMD2(side * Float.random(in: 0.17...0.52),
              cartHeight * rim - 0.02 + min(0.35, Float(below) * 0.023) + Float.random(in: 0...0.04))
    }

    static let chestSeat = SIMD2<Float>(0, cartHeight * rim + 0.32)

    private struct Crystal {
        var lap = -1
        var place = SIMD3<Float>.zero
        var size: Float = 1
        var turn: Float = 0
    }

    private var crystals = [Crystal](repeating: Crystal(), count: 22)

    init() {}

    /// Paint, dark and crystal colours of each depth.
    private static let moods: [(tint: SIMD3<Float>, fog: SIMD3<Float>, crystal: SIMD3<Float>)] = [
        (SIMD3(1, 1, 1), SIMD3(0.07, 0.047, 0.11), SIMD3(1, 1, 1)),
        (SIMD3(0.85, 0.9, 1), SIMD3(0.04, 0.067, 0.094), SIMD3(0.91, 0.87, 0.78)),
        (SIMD3(1, 0.6, 0.44), SIMD3(0.12, 0.03, 0.02), SIMD3(1, 0.54, 0.29)),
    ]
    private(set) var tint = CartRideScene.moods[0].tint
    private(set) var fog = CartRideScene.moods[0].fog
    private var crystalColor = CartRideScene.moods[0].crystal

    mutating func drift(to depth: Int, step: Float) {
        let mood = Self.moods[min(depth, Self.moods.count - 1)]
        let share = min(1, step * 1.6)
        tint += (mood.tint - tint) * share
        fog += (mood.fog - fog) * share
        crystalColor += (mood.crystal - crystalColor) * share
    }

    /// How the cart stands: a lean on one wheel, or on its way over.
    struct Pose {
        var place = SIMD2<Float>.zero
        var roll: Float = 0
    }

    static func pose(tilt: Float, hop: Float, scroll: Float) -> Pose {
        let roll = -tilt * 0.34
        let wheel: Float = tilt < 0 ? -gauge : gauge
        let lift = abs(sin(roll) * gauge) + abs(sin(scroll * 2.7)) * 0.014 + hop
        return Pose(place: SIMD2(wheel - wheel * cos(roll), lift), roll: roll)
    }

    static func pose(tippedFor time: Float, side: Float) -> Pose {
        Pose(place: SIMD2(side * min(1, time * 1.4), 0), roll: -side * min(1.75, 0.45 + time * time * 5))
    }

    mutating func boards(engine: CartRideEngine, pose: Pose, time: Float, spilled: Bool) -> [CartBoard] {
        var boards = road(scroll: engine.scroll)
        for thing in engine.things where thing.isInTunnel {
            boards.append(Self.board(of: thing, time: time, scroll: engine.scroll))
        }
        boards.sort { $0.origin.z < $1.origin.z }

        let centre = Self.inCart(SIMD2(0, Self.cartHeight / 2), pose)
        boards.append(CartBoard(CartAtlas.cart, at: centre, width: Self.cartWidth, height: Self.cartHeight,
                                turn: pose.roll, hot: 0.35))
        if !spilled {
            // The chest rides on top; of the rest, the last ones in show.
            let gold = engine.load.filter { $0.kind != .chest }.suffix(46)
            let chest = engine.load.filter { $0.kind == .chest }
            for thing in Array(gold) + chest {
                boards.append(CartBoard(
                    thing.kind.sprite, at: Self.inCart(thing.seat, pose),
                    width: thing.width, height: thing.width * thing.kind.sprite.aspect,
                    turn: pose.roll + thing.seatTurn, hot: 0.7
                ))
            }
        }
        for thing in engine.things {
            if let flight = thing.flight { boards.append(Self.flying(thing, at: min(1, flight))) }
        }
        // The front board again, over what lies behind it.
        boards.append(CartBoard(CartAtlas.cart, at: centre, width: Self.cartWidth, height: Self.cartHeight,
                                turn: pose.roll, hot: 0.35, cut: Self.rim))
        return boards
    }

    private static func inCart(_ seat: SIMD2<Float>, _ pose: Pose) -> SIMD3<Float> {
        let s = sin(pose.roll), c = cos(pose.roll)
        let x = pose.place.x + seat.x * c - seat.y * s
        let y = pose.place.y + seat.x * s + seat.y * c
        return SIMD3(x, y, CartTuning.cartZ)
    }

    private mutating func road(scroll: Float) -> [CartBoard] {
        var boards: [CartBoard] = []
        for index in 0..<6 {
            var z = (scroll - Float(index) * 12).truncatingRemainder(dividingBy: 72)
            if z < 0 { z += 72 }
            if z > 4 { z -= 72 }
            // A frame fades as it passes over the camera.
            let alpha = z > -1 ? min(1, max(0, 1 - (z + 1) / 2.6)) : 1
            boards.append(CartBoard(CartAtlas.arch, at: SIMD3(0, 2.3, z), width: 5.2, height: 4.7, hot: 0.3, alpha: alpha))
        }
        let span: Float = 61.6
        for index in crystals.indices {
            let along = scroll + Float(index) * 2.8
            let lap = Int((along / span).rounded(.down))
            if crystals[index].lap != lap { crystals[index] = Self.crystal(lap: lap) }
            let crystal = crystals[index]
            let z = along - Float(lap) * span - 58
            boards.append(CartBoard(
                CartAtlas.crystal, at: SIMD3(crystal.place.x, crystal.place.y, z),
                width: crystal.size * 0.8, height: crystal.size, turn: crystal.turn, hot: 0.12, color: crystalColor
            ))
        }
        return boards
    }

    private static func crystal(lap: Int) -> Crystal {
        let side: Float = Bool.random() ? -1 : 1
        let hangs = Float.random(in: 0...1) < 0.3
        let y = hangs ? Float.random(in: 3.7...4.2) : Float.random(in: 0.35...1.5)
        let turn = hangs ? Float.pi + side * 0.3 : side * Float.random(in: 0.25...0.9)
        return Crystal(lap: lap, place: SIMD3(side * Float.random(in: 2.2...2.8), y, 0),
                       size: Float.random(in: 0.8...1.9), turn: turn)
    }

    private static func board(of thing: CartThing, time: Float, scroll: Float) -> CartBoard {
        var place = thing.place
        var width = thing.width * (1 + thing.pop * 0.22)
        var squeeze: Float = 1
        var turn: Float = 0
        var hot: Float = 0.7
        var sprite = thing.kind.sprite
        let beat = time + thing.phase

        switch thing.kind {
        case .boulder:
            turn = -scroll * 0.5
            hot = 0.3
        case .wall:
            if thing.isOpen {
                sprite = CartAtlas.hole
                hot = 0.3
            } else {
                width *= 1 + sin(time * 9) * 0.03
            }
        case .coin:
            squeeze = 0.35 + 0.65 * abs(cos(beat * 3))
        case .bat:
            squeeze = 0.72 + 0.3 * sin(time * 17)
        case .keg:
            turn = sin(beat * 5) * 0.12
        default: break
        }
        if thing.kind != .boulder, thing.kind != .wall { place.y += sin(beat * 3) * 0.07 }
        return CartBoard(sprite, at: place, width: width * squeeze, height: width * sprite.aspect, turn: turn, hot: hot)
    }

    private static func flying(_ thing: CartThing, at share: Float) -> CartBoard {
        let ease = share * share * (3 - 2 * share)
        let goal = SIMD3<Float>(thing.side * 0.32, cartHeight * 0.95, CartTuning.cartZ + 0.05)
        var place = thing.from + (goal - thing.from) * ease
        place.y += sin(share * .pi) * 1.1
        let width = thing.width * (1 - (1 - loadShare) * ease)
        let turn = share * 6 * (thing.side == 0 ? 1 : thing.side)
        return CartBoard(thing.kind.sprite, at: place, width: width, height: width * thing.kind.sprite.aspect,
                         turn: turn, hot: 0.8)
    }
}
