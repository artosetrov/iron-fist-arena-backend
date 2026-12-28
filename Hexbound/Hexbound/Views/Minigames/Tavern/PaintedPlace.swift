import CoreGraphics
import Foundation
import simd

// MARK: - A painted place

/// A painting to look around in: where its lights stand and what in it moves. The tavern's
/// hall and the hero's room are two of these; `PaintedStage` brings one to the screen.
///
/// Points are units of the painting, y down.
struct PaintedPlace {
    /// Screened into the cool dark the whole painting lies in.
    struct Light {
        let spot: SIMD2<Float>
        let reach: Float
        let color: SIMD3<Float>
        let strength: Float
        /// How steeply it falls off on the way to its reach.
        var fall: Float = 1.5
        /// How much it trembles, 0…1. A light nobody lit, there only to show what stands in a
        /// dark corner, does not.
        var flicker: Float = 0
        /// The three paces of the tremble, Hz.
        var pace = SIMD3<Float>(1.4, 3.7, 8.6)
        /// A draught presses it down.
        var isHearth = false
    }

    /// The air glowing around a flame, over the lit painting.
    struct Halo {
        let spot: SIMD2<Float>
        let reach: Float
        let color: SIMD3<Float>
        let strength: Float
        /// The light it trembles with, by its place in `lights`.
        let light: Int
    }

    /// A piece laid over the painting.
    struct Piece {
        enum Motion {
            /// Eyelids: shut for a moment now and then.
            case blink
            /// A hand rubbing with a rag, about its wrist.
            case wipe(SIMD2<Float>)
            /// A tankard raised to somebody, about the elbow.
            case toast(SIMD2<Float>)
            case still
        }

        /// x, y, width, height in the painting.
        let frame: SIMD4<Float>
        /// The same in the pieces' picture, px.
        let source: SIMD4<Float>
        var motion: Motion = .still
    }

    /// The pieces' picture (`scripts/tavern_assets.py`).
    struct Sheet {
        let asset: String
        let size: SIMD2<Float>
        /// Cut-outs have their alpha in the right half of the picture. A patch without one is
        /// the painting's own piece, painted differently, and only melts at its edges.
        let isCutOut: Bool
    }

    let painting: String
    let size: CGSize
    /// The dark, as the share of the paint's own light it leaves.
    let dark: SIMD3<Float>
    let lights: [Light]
    let halos: [Halo]
    /// Painted flames that lick: centre and half sizes.
    var flames: [SIMD4<Float>] = []
    /// Painted candles without a flame: the shader lights them. The upper end of each wick.
    var wicks: [SIMD2<Float>] = []
    /// Where embers rise from: centre and half sizes of the coals.
    var coals: SIMD4<Float>?
    var sheet: Sheet?
    var pieces: [Piece] = []
}

// MARK: - What the shader is given

/// Mirrors the structs in PaintedPlace.metal.
struct PlaceLight {
    /// x, y, reach, strength at this moment.
    var spot: SIMD4<Float>
    /// rgb, fall.
    var color: SIMD4<Float>
}

struct PlaceSprite {
    /// Centre and half sizes, units.
    var place: SIMD4<Float>
    /// x, y, width, height in the pieces' picture, px.
    var source: SIMD4<Float>
    /// rgb, strength.
    var look: SIMD4<Float>
    /// Angle, kind, a flame's own phase, 0.
    var turn: SIMD4<Float>

    enum Kind: Float { case cutOut, patch, ember, flame }
}

// MARK: - Life

/// What a place does by itself: its lights tremble, people blink, one wipes his mug and one
/// drinks to you, embers rise. Without steps it stands still, lit.
struct PaintedLife {
    private struct Lids {
        var next: Double
        var until = -1.0
    }

    private struct Gesture {
        var next: Double
        var began: Double?
    }

    private struct Ember {
        var place: SIMD2<Double>
        var speed: Double
        var sway: Double
        var size: Double
        var born: Double
        var span: Double
    }

    let place: PaintedPlace
    private var clock = 0.0
    private var phases: [SIMD3<Float>]
    private var lids: [Int: Lids] = [:]
    private var gestures: [Int: Gesture] = [:]
    private var draught = 0.0
    private var nextDraught = Double.random(in: 3...7)
    private var embers: [Ember] = []
    private var nextEmber = 0.0

    init(place: PaintedPlace) {
        self.place = place
        phases = place.lights.map { _ in
            SIMD3(Float.random(in: 0...6), Float.random(in: 0...6), Float.random(in: 0...6))
        }
        for (index, piece) in place.pieces.enumerated() {
            switch piece.motion {
            case .blink: lids[index] = Lids(next: Double.random(in: 1...4))
            case .wipe: gestures[index] = Gesture(next: Double.random(in: 1.5...3))
            case .toast: gestures[index] = Gesture(next: Double.random(in: 3...6))
            case .still: break
            }
        }
    }

    // MARK: Time

    mutating func step(_ dt: Double, drawsEmbers: Bool) {
        guard dt > 0 else { return }
        clock += dt
        for (index, lid) in lids where clock >= lid.next {
            // Now and then twice in a row.
            let pause: Double = Double.random(in: 0...1) < 0.18 ? 0.3 : Double.random(in: 2.4...6.2)
            lids[index] = Lids(next: clock + pause, until: clock + 0.13)
        }
        for (index, gesture) in gestures {
            if let began = gesture.began {
                if clock - began >= seconds(of: index) {
                    gestures[index] = Gesture(next: clock + rest(of: index))
                }
            } else if clock >= gesture.next {
                gestures[index]?.began = clock
            }
        }
        draught = max(0, draught - dt / 0.9)
        if clock >= nextDraught {
            draught = 1
            nextDraught = clock + Double.random(in: 3...8)
        }
        stepEmbers(drawsEmbers: drawsEmbers)
    }

    private mutating func stepEmbers(drawsEmbers: Bool) {
        let now = clock
        embers.removeAll { now - $0.born > $0.span }
        guard drawsEmbers, let coals = place.coals, clock >= nextEmber else { return }
        nextEmber = clock + Double.random(in: 0.08...0.3)
        let x: Double = Double(coals.x) + Double.random(in: -1...1) * Double(coals.z)
        let y: Double = Double(coals.y) + Double.random(in: -1...1) * Double(coals.w)
        embers.append(Ember(place: SIMD2(x, y), speed: Double.random(in: 120...260), sway: Double.random(in: 0...6),
                            size: Double.random(in: 5...10), born: clock, span: Double.random(in: 1.1...2.3)))
    }

    private func seconds(of index: Int) -> Double {
        if case .toast = place.pieces[index].motion { return Self.raise + Self.hold + Self.lower }
        return Self.wipe
    }

    private func rest(of index: Int) -> Double {
        if case .toast = place.pieces[index].motion { return Double.random(in: 5...10) }
        return Double.random(in: 2.5...5.5)
    }

    private static let wipe = 1.9
    private static let raise = 0.55
    private static let hold = 1.5
    private static let lower = 0.7

    // MARK: What is seen now

    /// The lights as they burn now, the halos after them.
    func lights() -> [PlaceLight] {
        let time = Float(clock)
        let turn = 2 * Float.pi
        var now: [Float] = []
        var all: [PlaceLight] = []
        for (light, phase) in zip(place.lights, phases) {
            var strength: Float = 1
            if light.flicker > 0, clock > 0 {
                let slow: Float = sin(time * light.pace.x * turn + phase.x)
                let quick: Float = sin(time * light.pace.y * turn + phase.y)
                let nervous: Float = sin(time * light.pace.z * turn + phase.z)
                strength += light.flicker * (0.55 * slow + 0.3 * quick + 0.15 * nervous)
                if light.isHearth { strength -= Float(draught) * 0.18 }
            }
            now.append(strength)
            all.append(PlaceLight(spot: SIMD4(light.spot.x, light.spot.y, light.reach, min(1, light.strength * strength)),
                                  color: SIMD4(light.color, light.fall)))
        }
        for halo in place.halos {
            let strength: Float = now.indices.contains(halo.light) ? now[halo.light] : 1
            all.append(PlaceLight(spot: SIMD4(halo.spot.x, halo.spot.y, halo.reach, halo.strength * strength),
                                  color: SIMD4(halo.color, 1.6)))
        }
        return all
    }

    func sprites() -> [PlaceSprite] {
        var all: [PlaceSprite] = []
        let kind: PlaceSprite.Kind = place.sheet?.isCutOut == true ? .cutOut : .patch
        for (index, piece) in place.pieces.enumerated() {
            var angle: Float = 0
            var pivot = SIMD2<Float>.zero
            switch piece.motion {
            case .blink:
                guard let lid = lids[index], clock < lid.until else { continue }
            case .wipe(let wrist):
                pivot = wrist
                angle = wiping(gestures[index]?.began)
            case .toast(let elbow):
                pivot = elbow
                angle = toasting(gestures[index]?.began)
            case .still:
                break
            }
            let halfWidth: Float = piece.frame.z / 2, halfHeight: Float = piece.frame.w / 2
            let armX: Float = piece.frame.x + halfWidth - pivot.x
            let armY: Float = piece.frame.y + halfHeight - pivot.y
            let c: Float = cos(angle), s: Float = sin(angle)
            let x: Float = pivot.x + armX * c - armY * s
            let y: Float = pivot.y + armX * s + armY * c
            all.append(PlaceSprite(place: SIMD4(x, y, halfWidth, halfHeight), source: piece.source,
                                   look: SIMD4(1, 1, 1, 1), turn: SIMD4(angle, kind.rawValue, 0, 0)))
        }
        for (index, wick) in place.wicks.enumerated() {
            // It stands on its wick; no two sway together.
            let half = SIMD2<Float>(9, 21)
            all.append(PlaceSprite(place: SIMD4(wick.x, wick.y - half.y * 0.8, half.x, half.y), source: .zero,
                                   look: SIMD4(1, 0.62, 0.2, 1),
                                   turn: SIMD4(0, PlaceSprite.Kind.flame.rawValue, Float(index) * 1.7, 0)))
        }
        for ember in embers {
            let age: Double = (clock - ember.born) / ember.span
            let x: Double = ember.place.x + sin(clock * 2.4 + ember.sway) * 16 * (0.3 + age)
            let y: Double = ember.place.y - ember.speed * (clock - ember.born)
            let half = Float(ember.size)
            // Bright on the way out of the coals, gone before it stops.
            let glow = Float(min(1.0, age * 8) * (1 - age))
            all.append(PlaceSprite(place: SIMD4(Float(x), Float(y), half, half), source: .zero,
                                   look: SIMD4(1, 0.62, 0.24, glow), turn: SIMD4(0, PlaceSprite.Kind.ember.rawValue, 0, 0)))
        }
        return all
    }

    /// A few strokes, fading in and out.
    private func wiping(_ began: Double?) -> Float {
        guard let began else { return 0 }
        let k: Double = (clock - began) / Self.wipe * Double.pi
        let degrees: Double = -3.2 * sin(k * 3) * sin(k)
        return Float(degrees) * Float.pi / 180
    }

    /// Up, held with a tremble, down.
    private func toasting(_ began: Double?) -> Float {
        guard let began else { return 0 }
        let t: Double = clock - began
        let height = 6.5
        var degrees: Double
        if t < Self.raise {
            degrees = height * Self.eased(t / Self.raise)
        } else if t < Self.raise + Self.hold {
            let held: Double = t - Self.raise
            degrees = height + 0.7 * sin(held * 22) * (1 - held / Self.hold)
        } else {
            degrees = height * (1 - Self.eased((t - Self.raise - Self.hold) / Self.lower))
        }
        return Float(degrees) * Float.pi / 180
    }

    private static func eased(_ k: Double) -> Double {
        let x = min(1, max(0, k))
        let rest: Double = 2 - 2 * x
        return x < 0.5 ? 2 * x * x : 1 - rest * rest / 2
    }
}
