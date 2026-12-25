import Foundation
import simd

// MARK: - Sprites

/// One quad for `pitSpriteVertex`. Mirrors `PitSprite` in ArenaPit.metal.
struct PitSprite {
    var position: SIMD2<Float>
    var reach: SIMD2<Float>
    var source: SIMD4<Float> = .zero
    var color: SIMD4<Float>
    var kind: Float
    var angle: Float = 0
    private var pad: SIMD2<Float> = .zero

    enum Kind: Float { case glow, dot, dust, picture, sheet }

    init(_ kind: Kind, x: Double, y: Double, width: Double, height: Double,
         color: SIMD3<Float> = SIMD3(1, 1, 1), strength: Double = 1, angle: Double = 0, source: SIMD4<Float> = .zero) {
        position = SIMD2(Float(x), Float(y))
        reach = SIMD2(Float(width / 2), Float(height / 2))
        self.source = source
        self.color = SIMD4(color, Float(max(0, min(1, strength))))
        self.kind = kind.rawValue
        self.angle = Float(angle)
    }
}

/// Where each picture lies in `pit-atlas`, px (printed by `scripts/arena_pit_assets.py`).
enum PitAtlas {
    /// 0...7 cheer at the viewer, 8...15 look to the right.
    static let fans: [SIMD4<Float>] = [
        SIMD4(1656, 776, 380, 372), SIMD4(8, 1441, 381, 372), SIMD4(397, 1441, 322, 372), SIMD4(727, 1441, 395, 372),
        SIMD4(1130, 1441, 378, 372), SIMD4(1516, 1441, 362, 372), SIMD4(8, 1821, 353, 372), SIMD4(369, 1821, 344, 372),
        SIMD4(721, 1821, 427, 372), SIMD4(1156, 1821, 372, 372), SIMD4(1536, 1821, 384, 372), SIMD4(8, 2201, 404, 372),
        SIMD4(420, 2201, 409, 372), SIMD4(837, 2201, 345, 372), SIMD4(1190, 2201, 431, 372), SIMD4(1629, 2201, 367, 372),
    ]
    static let ox = SIMD4<Float>(8, 8, 237, 760)
    static let cage = SIMD4<Float>(253, 8, 225, 760)
    static let skulls = SIMD4<Float>(486, 8, 200, 760)
    static let heap = SIMD4<Float>(8, 776, 1640, 657)

    static let bone = SIMD4<Float>(8, 2581, 194, 150)
    static let skull = SIMD4<Float>(210, 2581, 150, 150)
    static let meat = SIMD4<Float>(368, 2581, 212, 150)
    static let tomato = SIMD4<Float>(588, 2581, 185, 150)
    static let eye = SIMD4<Float>(781, 2581, 230, 150)
    static let ribs = SIMD4<Float>(1019, 2581, 219, 150)
    static let jaw = SIMD4<Float>(1246, 2581, 174, 150)
    static let fish = SIMD4<Float>(1428, 2581, 261, 150)
    static let leg = SIMD4<Float>(1697, 2581, 199, 150)
    static let mug = SIMD4<Float>(8, 2739, 150, 150)
    static let hand = SIMD4<Float>(166, 2739, 194, 150)
    static let blood = SIMD4<Float>(368, 2739, 279, 150)

    static let thrown: [SIMD4<Float>] = [tomato, bone, eye, meat, tomato, fish, jaw, mug, hand, leg, skull, ribs]
    static let remains: [SIMD4<Float>] = [bone, skull, meat, jaw, ribs, eye, hand]

    static func isWet(_ thing: SIMD4<Float>) -> Bool {
        thing == tomato || thing == eye || thing == meat || thing == hand || thing == leg
    }
}

// MARK: - Fight clock

/// The beats of the opening, seconds: the rival lands 0.68, you land 1.14, VS
/// 1.36, the cards collide 2.2, the duel's curtain falls shut from 3.05 and is
/// closed by 3.72. The scene and the cards read the same clock.
struct ArenaFightClock: Equatable {
    static let rivalLands = 0.68, heroLands = 1.14, versus = 1.36, windUp = 1.72, clash = 2.2
    static let curtain = 3.05, covered = 3.72, over = 4.42

    let start: Double
    /// After the day's first fight only the collision is left, about a second and a half.
    let isShort: Bool
    private(set) var skippedAt: Double?

    init(start: Double, isShort: Bool) {
        self.start = start
        self.isShort = isShort
    }

    mutating func skip(at now: Double) {
        guard skippedAt == nil, beat(at: now) < Self.curtain else { return }
        skippedAt = now
    }

    func beat(at now: Double) -> Double {
        if let skippedAt { return Self.curtain + max(0, now - skippedAt) }
        let gone = max(0, now - start)
        guard isShort else { return gone }
        let rush = 0.46, joined = 2.07, cut = 2.45
        if gone < rush { return gone * joined / rush }
        let beat = joined + gone - rush
        return beat < cut ? beat : Self.curtain + beat - cut
    }
}

/// Where a card is at a beat of the opening, in cards' widths from the middle.
struct ArenaDuelPose {
    var x: Double
    var y: Double
    var scale: Double
    var tilt: Double

    static func ease(_ x: Double) -> Double {
        let x = max(0, min(1, x))
        return x * x * (3 - 2 * x)
    }

    /// `side` 1 = the rival, upper right; -1 = you, lower left. Points of a 256 pt card.
    static func at(_ f: Double, side: Double) -> ArenaDuelPose {
        func mix(_ a: Double, _ b: Double, _ k: Double) -> Double { a + (b - a) * k }
        let restX = side * 98, restY: Double = side > 0 ? -224 : 46, rest = 0.84, lean = side * 6
        var x: Double, y: Double, s: Double, r: Double
        if side > 0 {
            let k = max(0, min(1, (f - 0.18) / 0.5))
            let hop = sin(k * .pi)
            x = mix(0, restX, ease(k))
            y = mix(0, restY, ease(k)) - 90 * hop
            s = mix(1, rest, k * k * k) + 0.34 * hop
            r = mix(0, lean, k) + 14 * hop
        } else {
            let k = max(0, min(1, (f - 0.74) / 0.4))
            let b = 1 - (1 - k) * (1 - k)
            x = mix(-360, restX, b)
            y = mix(330, restY, b) - 70 * sin(k * .pi)
            s = mix(1.7, rest, k * k)
            r = mix(-46, lean, b)
        }
        if f > 1.2 {
            x += sin(f * 9 + side) * 1.5
            y += cos(f * 7) * 1.5
        }
        if f > ArenaFightClock.windUp {
            let w = ease((f - ArenaFightClock.windUp) / 0.32)
            let c = max(0, min(1, (f - 2.06) / 0.14))
            x = mix(x + side * 44 * w, side * 34, c * c)
            y = mix(y - side * 34 * w, -88 - side * 26, c * c)
            r = mix(r + side * 12 * w, side * -7, c)
            s += 0.05 * c
            if f > ArenaFightClock.clash {
                let b = 1 - pow(1 - min(1, (f - ArenaFightClock.clash) / 0.5), 3)
                x = mix(x, side * 118, b)
                y = mix(y, side > 0 ? -210 : 60, b)
                r = mix(r, side * 15, b)
            }
        }
        return ArenaDuelPose(x: x, y: y, scale: s, tilt: r)
    }
}

private func roll(_ low: Double, _ high: Double) -> Double { .random(in: low...high) }

// MARK: - Scene

/// Everything that lives in the pit. No views and no Metal: `ArenaPitStage`
/// steps it, `ArenaPitRenderer` draws what it lists. Distances are points; `u`
/// is a point of the 440 pt phone it was composed on.
struct ArenaPitScene {
    enum Cue { case thud(Float), splat, crunch, crit, roar(Float), whoosh }

    private struct Fan {
        let picture: Int
        /// Units of the painting (900 wide).
        let x: Double, rail: Double, height: Double
        let phase: Double, tempo: Double
        var hop = 0.0
        /// The second eight look to the right: on the far side they turn round.
        var isFlipped: Bool { picture >= 8 && x > 450 }
    }
    private struct Throw {
        let thing: SIMD4<Float>
        let from: SIMD2<Double>, to: SIMD2<Double>
        let length: Double, rise: Double, turn: Double, spin: Double
        let hitsCard: Bool
        var t = 0.0
    }
    private struct Bit {
        enum Kind { case thing(SIMD4<Float>), dust, blood }
        let kind: Kind
        var at: SIMD2<Double>
        var speed: SIMD2<Double>
        let weight: Double
        var size: Double
        var life: Double
        var turn = 0.0
        var spin = 0.0
    }
    private struct Stain {
        let page: Int
        var at: SIMD2<Double>
        let size: Double, turn: Double
        var age = 0.0
    }
    private struct Loudmouth {
        let picture: Int
        let isLeft: Bool
        var t: Double
    }
    private struct Ember {
        var x: Double, y: Double
        let speed: Double, size: Double, phase: Double
    }

    // MARK: Where things are

    private(set) var view = CGSize.zero
    /// The card in the middle of the deck.
    var card = CGRect.zero
    /// From one card of the deck to the next.
    var pageStep = 200.0
    var page = 0.0
    var pageCount = 1

    // MARK: State

    private(set) var time = 0.0
    private(set) var fever = 0.35
    private(set) var fury = 0.0
    private(set) var shake = 0.0
    private(set) var flash = 0.0
    private(set) var zoom = 1.0
    private(set) var pan = SIMD2<Double>.zero
    private(set) var eyes = SIMD3<Double>(0.25, 0.95, 0.4)
    var eyesTarget = SIMD3<Double>(0.25, 0.95, 0.4)
    /// The beat of the opening, nil outside it.
    var beat: Double?
    /// Reduce Motion: the painting and the crowd, nothing moves by itself.
    var isStill = false
    /// Set by the last step, taken by the stage.
    var cues: [Cue] = []

    private var lastBeat = 0.0
    private var nextThrow = 1.6
    private var queued: [(at: Double, fan: Int, to: SIMD2<Double>, hits: Bool)] = []
    private var fans: [Fan]
    private var throwing: [Throw] = []
    private var bits: [Bit] = []
    private var stains: [Stain] = []
    private var loud: [Loudmouth] = []
    private var embers: [Ember] = []

    init() {
        let row: [(Int, Double, Double, Double)] = [
            (8, 6, 800, 215), (0, 62, 806, 190), (4, 152, 806, 185), (9, 225, 812, 195), (2, 285, 818, 165),
            (13, 632, 818, 170), (5, 690, 812, 200), (11, 768, 808, 190), (6, 842, 804, 205), (15, 905, 800, 200),
        ]
        fans = row.enumerated().map { i, seat in
            Fan(picture: seat.0, x: seat.1, rail: seat.2, height: seat.3,
                phase: Double(i) * 1.73, tempo: 5.2 + Double(i * 37 % 10) / 5)
        }
    }

    /// Things in the air: the stage draws at full rate.
    var isBusy: Bool { beat != nil || !throwing.isEmpty || !bits.isEmpty || !loud.isEmpty || shake > 0.4 }

    // MARK: Layout

    var u: Double { Double(view.width) / 440 }

    /// The painting on screen: the skull's eyes look over the card's upper edge,
    /// and the picture always covers the glass.
    var painting: CGRect {
        let w = Double(view.width), h = Double(view.height)
        guard w > 0, h > 0 else { return .zero }
        let eyesAt = card.height > 0 ? max(60, Double(card.minY) - 13 * u) : h * 0.41
        let ratio = 1600.0 / 900
        let tall = max(w * 1.368 * ratio, (h - eyesAt + 12) / 0.524, (eyesAt + 12) / 0.476)
        let wide = tall / ratio
        return CGRect(x: (w - wide) / 2, y: eyesAt - 0.476 * tall, width: wide, height: tall)
    }

    /// The middle the camera leans into.
    var pivot: SIMD2<Double> { SIMD2(Double(view.width) / 2, Double(view.height) * 0.42) }
    var shakeNow: SIMD2<Double> { SIMD2(sin(time * 71), cos(time * 83)) * shake * 0.5 }

    mutating func resize(_ size: CGSize) {
        guard size != view, size.width > 0 else { return }
        view = size
        let w = Double(size.width), h = Double(size.height)
        embers = (0..<34).map { _ in
            Ember(x: roll(0, w), y: roll(h * 0.1, h * 0.8), speed: roll(14, 48),
                  size: roll(0.8, 2.4), phase: roll(0, 6))
        }
    }

    // MARK: Events

    /// A card has come to rest: the harder the rival, the louder the stands.
    mutating func arrive(chance: Int) {
        let isHard = chance < 40, isEven = chance < 65
        shake = isHard ? 13 : isEven ? 8 : 5
        fever = isHard ? 1.1 : isEven ? 0.9 : 0.72
        fury = isHard ? 1 : isEven ? 0.35 : 0
        dust(at: SIMD2(Double(card.midX), Double(card.maxY)), count: 13, width: 240 * u)
        cues += [.thud(isHard ? 1 : 0.7), .roar(Float(0.45 + Double(100 - chance) / 180))]
        if !isEven {
            // They find it funny.
            for i in 0..<2 { heckle(fan: 3 + i * 3, after: 0.26 + Double(i) * 0.17) }
        }
        shout()
    }

    /// The first set of cards came out of the skull's mouth.
    mutating func enter() {
        shake = 9
        fever = 1
        fury = max(fury, 0.5)
        dust(at: SIMD2(Double(card.midX), Double(card.maxY)), count: 20, width: 260 * u)
        cues.append(.thud(1))
        shout()
    }

    mutating func swallow() {
        fever = 0.8
        fury = 1
        cues.append(.crunch)
    }

    /// The player poked the rival: the nearest three throw what they have.
    mutating func jeer() {
        fever = min(1, fever + 0.3)
        cues.append(.roar(0.5))
        for i in 0..<3 { heckle(fan: [3, 6, 2, 7, 5].randomElement() ?? 3, after: Double(i) * 0.11) }
    }

    private mutating func heckle(fan: Int, after delay: Double) {
        let to = SIMD2(Double(card.midX) + roll(-44, 44) * u, Double(card.midY) + roll(-70, 30) * u)
        queued.append((time + delay, fan, to, true))
    }

    private mutating func shout() {
        let one = Int.random(in: 0..<16)
        loud = [Loudmouth(picture: one, isLeft: true, t: 0), Loudmouth(picture: (one + 5) % 16, isLeft: false, t: -0.12)]
    }

    private func place(_ fan: Fan) -> SIMD2<Double> {
        let p = painting, q = Double(p.width) / 900
        return SIMD2(Double(p.minX) + fan.x * q + pan.x * 0.6, Double(p.minY) + fan.rail * q + pan.y * 0.6 + 12 * u)
    }

    private mutating func hurl(fan index: Int, to: SIMD2<Double>, hits: Bool) {
        guard throwing.count < 26, fans.indices.contains(index) else { return }
        fans[index].hop = 1
        let fan = fans[index]
        let from = place(fan) - SIMD2(0, fan.height * 0.6 * Double(painting.width) / 900)
        throwing.append(Throw(thing: PitAtlas.thrown.randomElement() ?? PitAtlas.bone, from: from, to: to,
                              length: roll(0.62, 0.82), rise: roll(90, 180) * u,
                              turn: roll(0, 6), spin: roll(-8, 8), hitsCard: hits))
    }

    private mutating func land(_ shot: Throw) {
        let isWet = PitAtlas.isWet(shot.thing)
        var bounce = Bit(kind: .thing(shot.thing), at: shot.to, speed: .zero, weight: 900 * u, size: 50 * u, life: 0.9,
                         turn: shot.turn + shot.spin, spin: shot.spin)
        if shot.hitsCard, beat == nil {
            shake = max(shake, 3)
            cues.append(.splat)
            if isWet {
                stains.append(Stain(page: Int(page.rounded()),
                                    at: shot.to - SIMD2(Double(card.midX), Double(card.midY)),
                                    size: roll(34, 58) * u, turn: roll(0, 6)))
                spill(at: shot.to, count: 12, force: 200)
            }
            bounce.speed = SIMD2(roll(-85, 85), -170) * u
            bounce.life = 1.4
        } else {
            dust(at: shot.to + SIMD2(0, 8 * u), count: 3, width: 30 * u)
            if isWet { spill(at: shot.to, count: 8, force: 150) }
            bounce.speed = SIMD2((shot.to.x - shot.from.x) * 0.3, -150 * u)
        }
        bits.append(bounce)
    }

    private mutating func dust(at p: SIMD2<Double>, count: Int, width: Double) {
        for _ in 0..<count {
            let side = roll(-1, 1)
            bits.append(Bit(kind: .dust, at: SIMD2(p.x + side * width / 2, p.y),
                            speed: SIMD2(side * 150, roll(-73, -18)) * u, weight: 12 * u,
                            size: roll(16, 42) * u, life: roll(0.7, 1.3)))
        }
    }

    private mutating func spill(at p: SIMD2<Double>, count: Int, force: Double) {
        for _ in 0..<count {
            let a = roll(0, (2 * .pi)), v = force * roll(0, 1)
            bits.append(Bit(kind: .blood, at: p, speed: SIMD2(cos(a) * v, sin(a) * v - force * 0.3) * u, weight: 1000 * u,
                            size: (1 + 5 * roll(0, 1) * roll(0, 1)) * u, life: 1))
        }
    }

    private mutating func burst(at p: SIMD2<Double>, count: Int, force: Double) {
        for _ in 0..<count {
            let a = roll(0, (2 * .pi)), v = force * roll(0.3, 1.2)
            bits.append(Bit(kind: .thing(PitAtlas.remains.randomElement() ?? PitAtlas.bone), at: p,
                            speed: SIMD2(cos(a) * v, sin(a) * v - force * 0.55) * u, weight: 900 * u,
                            size: roll(24, 56) * u, life: 1.5, turn: a, spin: roll(-9, 9)))
        }
    }

    // MARK: Step

    mutating func step(_ dt: Double) {
        eyes += (eyesTarget - eyes) * min(1, dt * 7)
        let middle = (Double(max(1, pageCount)) - 1) / 2
        guard !isStill else {
            pan = SIMD2(middle - page, 0) * 17 * u
            fever = 0.3
            return
        }
        time += dt
        opening()

        let isFight = beat != nil
        fever += ((isFight ? 0.95 : 0.3) - fever) * (isFight ? 5 : 0.75) * dt
        fury = max(0, fury - dt * 1.1)
        shake *= exp(-dt * 7)
        flash = max(0, flash - dt * 4)
        let calm = beat.map { $0 < ArenaFightClock.covered ? 1 - ArenaDuelPose.ease($0 / 0.6) : 1 } ?? 1
        pan = SIMD2(((middle - page) * 17 * calm + sin(time * 0.5) * 6) * u, sin(time * 0.37) * 4 * u)
        var lens = 1 + fever * 0.012
        if let beat {
            lens = 1 + 0.1 * ArenaDuelPose.ease(beat / 0.7)
            if beat > ArenaFightClock.clash { lens += 0.12 * exp(-(beat - ArenaFightClock.clash) * 3) }
            if beat > ArenaFightClock.covered { lens = 1 }
        }
        zoom += (lens - zoom) * min(1, dt * 14)

        if !isFight, card.height > 0 {
            nextThrow -= dt * (1 + fever)
            if nextThrow < 0 {
                nextThrow = roll(0.9, 2.8)
                let hits = roll(0, 1) < 0.2
                let edge = Bool.random() ? roll(20, 90) : roll(350, 420)
                let to = hits
                    ? SIMD2(Double(card.midX) + roll(-50, 50) * u, Double(card.midY) + roll(-70, 40) * u)
                    : SIMD2(edge * u, Double(card.maxY) + roll(-20, 30) * u)
                hurl(fan: .random(in: 0..<fans.count), to: to, hits: hits)
            }
        }
        let due = queued.filter { $0.at <= time }
        queued.removeAll { $0.at <= time }
        for one in due { hurl(fan: one.fan, to: one.to, hits: one.hits) }

        for i in fans.indices { fans[i].hop = max(0, fans[i].hop - dt * 2.2) }
        for i in loud.indices { loud[i].t += dt }
        loud.removeAll { $0.t >= 2 }
        for i in throwing.indices { throwing[i].t += dt / throwing[i].length }
        let landed = throwing.filter { $0.t >= 1 }
        throwing.removeAll { $0.t >= 1 }
        for shot in landed { land(shot) }

        for i in bits.indices {
            bits[i].life -= dt
            bits[i].speed.y += bits[i].weight * dt
            bits[i].at += bits[i].speed * dt
            bits[i].turn += bits[i].spin * dt
            if case .dust = bits[i].kind {
                bits[i].speed.x *= 1 - 2.4 * dt
                bits[i].size += 26 * u * dt
            }
        }
        let floor = Double(view.height) + 50
        bits.removeAll { $0.life <= 0 || $0.at.y > floor }
        for i in stains.indices {
            stains[i].age += dt
            if stains[i].age > 0.5 { stains[i].at.y += (stains[i].age - 0.5) * 20 * u * dt }
        }
        stains.removeAll { $0.age > 3.2 }
        let w = Double(view.width), h = Double(view.height)
        for i in embers.indices {
            embers[i].y -= embers[i].speed * dt * (1 + fever)
            embers[i].x += sin(time * 1.4 + embers[i].phase) * 12 * dt
            if embers[i].y < h * 0.12 {
                embers[i].y = h * 0.82
                embers[i].x = roll(0, w)
            }
        }
    }

    /// What falls on which beat of the opening.
    private mutating func opening() {
        guard let beat else {
            lastBeat = 0
            return
        }
        let before = lastBeat
        lastBeat = beat
        func passed(_ at: Double) -> Bool { before < at && beat >= at }
        let middle = SIMD2(Double(view.width) / 2, Double(card.midY) - 78 * u)
        // A skipped or shortened opening jumps over beats: no thuds in a heap.
        let isJump = beat - before > 0.3
        if passed(ArenaFightClock.rivalLands), !isJump {
            shake = 12
            dust(at: middle + SIMD2(98, -48) * u, count: 14, width: 170 * u)
            cues += [.thud(1), .roar(0.8)]
        }
        if passed(ArenaFightClock.heroLands), !isJump {
            shake = 16
            dust(at: middle + SIMD2(-98, 224) * u, count: 18, width: 190 * u)
            cues += [.thud(1), .roar(1)]
        }
        if passed(ArenaFightClock.versus), !isJump {
            shake = 8
            fury = 0.5
            spill(at: middle, count: 34, force: 340)
            cues.append(.crunch)
        }
        if passed(ArenaFightClock.clash), !isJump {
            shake = 26
            flash = 0.85
            fury = 1
            burst(at: middle, count: 24, force: 520)
            spill(at: middle, count: 90, force: 620)
            dust(at: middle + SIMD2(0, 20) * u, count: 12, width: 200 * u)
            cues.append(.crit)
            for i in 0..<12 {
                let to = SIMD2(roll(40, 400) * u, Double(view.height) * roll(0.58, 0.8))
                queued.append((time + 0.15, i % fans.count, to, false))
            }
        }
        if passed(ArenaFightClock.covered) {
            stains = []
            bits = []
            throwing = []
            queued = []
            fever = 0.7
        }
    }

    // MARK: Sprites

    private func turned(_ source: SIMD4<Float>, _ isFlipped: Bool) -> SIMD4<Float> {
        isFlipped ? SIMD4(source.x, source.y, -source.z, source.w) : source
    }

    private func wide(_ source: SIMD4<Float>, _ height: Double) -> Double { height * Double(source.z / source.w) }

    /// A figure that stands on `foot`, or hangs from it.
    private func figure(_ source: SIMD4<Float>, foot: SIMD2<Double>, height: Double, angle: Double, hangs: Bool = false,
                        flipped: Bool = false, tint: Float = 1, strength: Double = 1, squash: Double = 1) -> PitSprite {
        let half = height / 2 * (hangs ? 1 : -1)
        return PitSprite(.picture, x: foot.x - sin(angle) * half, y: foot.y + cos(angle) * half,
                         width: wide(source, height) / squash, height: height * squash,
                         color: SIMD3(repeating: tint), strength: strength, angle: angle, source: turned(source, flipped))
    }

    /// Through the camera's lens, like the painting.
    private func lens(_ p: SIMD2<Double>) -> SIMD2<Double> { (p - pivot) * zoom + pivot + shakeNow * 0.6 }

    /// The first row, behind the rail.
    func row() -> [PitSprite] {
        let q = Double(painting.width) / 900
        let night = beat.map { $0 < ArenaFightClock.covered ? Float(0.12 * ArenaDuelPose.ease($0 / 0.5)) : 0 } ?? 0
        return fans.map { fan in
            let j = isStill ? 0.3 : abs(sin(time * fan.tempo * 0.62 + fan.phase))
            let up = (j * (3 + 17 * fever) + sin(min(1, fan.hop) * .pi) * 30) * u
            let foot = lens(place(fan) - SIMD2(0, up))
            let sway = isStill ? 0 : sin(time * 2.1 + fan.phase) * 0.05 * (1 + fever)
            return figure(PitAtlas.fans[fan.picture], foot: foot, height: fan.height * q * zoom, angle: sway,
                          flipped: fan.isFlipped, tint: 0.84 - night, squash: 1 + (j - 0.5) * 0.07 * fever)
        }
    }

    /// Fires, embers and what hangs over the pit, in front of the rail.
    func air() -> [PitSprite] {
        var out: [PitSprite] = []
        let p = painting, q = Double(p.width) / 900
        for x in [92.0, 812.0] {
            let at = lens(SIMD2(Double(p.minX) + x * q + pan.x * 0.6, Double(p.minY) + 735 * q + pan.y * 0.6))
            let r = (110 + sin(time * 11 + x) * 7 + sin(time * 17) * 6 + fever * 26) * u
            out.append(PitSprite(.glow, x: at.x, y: at.y, width: r * 2, height: r * 2, color: SIMD3(1, 0.5, 0.16), strength: 0.5))
        }
        for e in embers {
            let glow = 0.5 + 0.35 * sin(time * 5 + e.phase)
            out.append(PitSprite(.dot, x: e.x + pan.x * 0.9, y: e.y, width: e.size * 1.5, height: e.size * 2.2,
                                 color: SIMD3(1, 0.58, 0.25), strength: glow))
        }
        let lift = beat.map { $0 < ArenaFightClock.covered ? ArenaDuelPose.ease($0 / 0.6) * -60 * u : 0 } ?? 0
        // Low enough to be seen, never over the card.
        let room = max(170 * u, Double(card.height > 0 ? card.minY : view.height * 0.42) + 26 * u)
        func hang(_ thing: SIMD4<Float>, _ x: Double, _ share: Double, _ depth: Double, _ phase: Double, _ swing: Double) {
            let a = isStill ? 0 : sin(time * 1.15 + phase) * swing * (1 + fever * 0.7) + shake * 0.002 * sin(time * 20)
            let top = SIMD2(x * u + pan.x * depth, -26 * u + lift) + shakeNow
            out.append(figure(thing, foot: top, height: min(room * share, 420 * u), angle: a, hangs: true))
        }
        hang(PitAtlas.skulls, 104, 0.72, 1, 2, 0.035)
        hang(PitAtlas.cage, 416, 0.80, 1.25, 1, 0.03)
        hang(PitAtlas.ox, 8, 0.88, 1.5, 0, 0.04)
        if flash > 0.01 {
            out.append(PitSprite(.sheet, x: Double(view.width) / 2, y: Double(view.height) / 2, width: Double(view.width),
                                 height: Double(view.height), color: SIMD3(1, 0.87, 0.67), strength: flash * 0.5))
        }
        return out
    }

    /// In front of the cards: stains, the loud two, the heap and all that flies.
    func front() -> [PitSprite] {
        var out: [PitSprite] = []
        let w = Double(view.width), h = Double(view.height)
        guard w > 0, card.height > 0 else { return out }
        let f = beat.flatMap { $0 < ArenaFightClock.covered ? $0 : nil }

        if f == nil {
            for s in stains {
                let away = Double(s.page) - page
                guard abs(away) < 1.2 else { continue }
                let pop = min(1, s.age / 0.12)
                let size = s.size * pop
                out.append(PitSprite(.picture, x: Double(card.midX) + s.at.x + away * pageStep, y: Double(card.midY) + s.at.y,
                                     width: wide(PitAtlas.blood, size), height: size * (1 + s.age * 0.12),
                                     strength: (3.2 - s.age) * 1.5, angle: s.turn, source: PitAtlas.blood))
            }
        }
        for one in loud where one.t > 0 {
            let up = ArenaDuelPose.ease(one.t / 0.22) * (1 - ArenaDuelPose.ease((one.t - 1.5) / 0.4))
            let foot = SIMD2((one.isLeft ? 6 : 434) * u + pan.x * 0.4, h + (39 - up * 150 - abs(sin(time * 9)) * 9) * u)
            out.append(figure(PitAtlas.fans[one.picture], foot: foot, height: 178 * u, angle: sin(time * 8) * 0.05,
                              flipped: !one.isLeft))
        }
        let heapWide = 792 * u, heapTall = heapWide * Double(PitAtlas.heap.w / PitAtlas.heap.z)
        let sink = f.map { ArenaDuelPose.ease($0 / 0.6) * 46 * u } ?? 0
        out.append(PitSprite(.picture, x: w / 2 + pan.x * 2.3 + shakeNow.x * 1.3,
                             y: h + 22 * u - heapTall / 2 + sink + shakeNow.y * 1.3,
                             width: heapWide, height: heapTall, color: SIMD3(repeating: 0.8), source: PitAtlas.heap))
        if f == nil, !isStill {
            for i in 0..<9 {
                let k = Double(i), x = (i % 2 == 0 ? 34 + k * 7 : 350 + k * 8) * u
                out.append(PitSprite(.dot, x: x + (sin(time * 5.1 + k * 2) * 16 + sin(time * 13 + k * 5) * 5) * u + pan.x * 2.3,
                                     y: h - (150 + k * 9) * u + cos(time * 6.3 + k * 2) * 11 * u,
                                     width: 3 * u, height: 2.6 * u, color: SIMD3(0.04, 0.03, 0.03)))
            }
        }
        // The rows behind the glass stand up in the dark before the clash.
        if let f {
            let k = ArenaDuelPose.ease((f - 0.15) / 0.55)
            for (i, who) in [4, 0, 7, 3, 1].enumerated() {
                let n = Double(i)
                let up = k * (175 + (i % 2 == 0 ? 0 : 26)) + abs(sin(time * (7 + n * 0.7) + n * 2)) * 26 * fever
                out.append(figure(PitAtlas.fans[who], foot: SIMD2((-10 + n * 115) * u + pan.x * 3, h + (291 - up) * u),
                                  height: 250 * u, angle: sin(time * 5 + n) * 0.05, tint: 0.17))
            }
        }
        for s in throwing {
            let k = s.t
            let size = (22 + 26 * k) * u
            out.append(PitSprite(.picture, x: s.from.x + (s.to.x - s.from.x) * k,
                                 y: s.from.y + (s.to.y - s.from.y) * k * k - sin(k * .pi) * s.rise,
                                 width: wide(s.thing, size), height: size, angle: s.turn + s.spin * k, source: s.thing))
        }
        for b in bits {
            switch b.kind {
            case .thing(let thing):
                out.append(PitSprite(.picture, x: b.at.x, y: b.at.y, width: wide(thing, b.size), height: b.size,
                                     strength: b.life * 3, angle: b.turn, source: thing))
            case .dust:
                out.append(PitSprite(.dust, x: b.at.x, y: b.at.y, width: b.size * 2, height: b.size * 2,
                                     color: SIMD3(0.72, 0.55, 0.36), strength: min(0.34, b.life * 0.3)))
            case .blood:
                let fast = 1 + simd_length(b.speed) / (420 * max(0.1, u))
                out.append(PitSprite(.dot, x: b.at.x, y: b.at.y, width: b.size * 2 * fast, height: b.size * 2,
                                     color: SIMD3(0.56, 0.06, 0.05), strength: b.life * 3, angle: atan2(b.speed.y, b.speed.x)))
            }
        }
        if let f, f > ArenaFightClock.versus - 0.02, f < 2.19 {
            let k = min(1, (f - ArenaFightClock.versus + 0.02) / 0.13), gone = f > 2.05 ? max(0, 1 - (f - 2.05) / 0.14) : 1
            let size = 170 * min(1, k * 1.2) * u
            out.append(PitSprite(.picture, x: w / 2 + 2 * u, y: Double(card.midY) - 74 * u, width: size, height: size * 0.54,
                                 strength: k * gone, angle: -0.2, source: PitAtlas.blood))
        }
        return out
    }
}
