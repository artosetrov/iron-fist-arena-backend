import Foundation

/// What the title scene looks like at a moment: every layer is a function of the
/// time, so nothing is kept between frames. Measured on a stage 393 by 800 points,
/// the canvas it was drawn on ("Hexbound: новый вход").
///
/// From far to near: the world's hide on its chains, a wyvern and crows, Skargath,
/// He Who Remembers, the dungeons' bosses, the dragon's door, the five of five
/// peoples; mist between them.
struct TitleScene {
    static let width: Double = 393

    // MARK: What the screen tells

    /// Seconds of the scene's own clock. The curtain rises until `settled`.
    var time: Double = 0
    static let settled: Double = 3.3
    /// He looks there and leans after it, -1...1: a finger, or the phone's tilt.
    var gaze: SIMD2<Double> = .zero
    /// When he was last touched.
    var roaredAt: Double = -99
    /// A screen shorter than the stage: the door and the five stand higher by this much.
    var lift: Double = 0
    /// Something stands in front of the five, the last hero's plate: they come up to be
    /// seen over it. The door stays.
    var rise: Double = 0
    /// Reduce Motion: one drawn moment.
    var isStill = false
    var shakes = true

    /// Seconds into a roar: he bends down, eyes shut for a blink, the door rattles.
    static let roarLength: Double = 2

    // MARK: Easing

    static func ramp(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    private struct Key {
        let at, x, y: Double

        init(_ at: Double, _ x: Double, _ y: Double) {
            self.at = at
            self.x = x
            self.y = y
        }
    }

    private static func pass(_ keys: [Key], at t: Double) -> SIMD2<Double> {
        for (a, b) in zip(keys, keys.dropFirst()) where t < b.at {
            let way = ramp(a.at, b.at, t)
            return SIMD2<Double>(a.x + (b.x - a.x) * way, a.y + (b.y - a.y) * way)
        }
        return SIMD2<Double>(keys[keys.count - 1].x, keys[keys.count - 1].y)
    }

    /// Nine seconds of looking about, and round again.
    private static let looks: [Key] = [
        Key(0, 0, 0), Key(0.8, 0, 0), Key(0.95, -1, 0), Key(1.8, -1, 0.1), Key(2.05, 1, 0.2), Key(3, 1, 0.1),
        Key(3.2, 0, 0), Key(4, 0, 0), Key(4.2, -0.7, 0.9), Key(4.8, -0.6, 0.9), Key(5, 0.8, 0.9), Key(5.6, 0.7, 0.9),
        Key(5.8, 0, 1), Key(6.8, 0, 1), Key(7, 0.9, -0.7), Key(7.7, 0.9, -0.6), Key(7.9, 0, 0), Key(9, 0, 0),
    ]
    /// The lean to a side, and how near he bends.
    private static let leans: [Key] = [
        Key(0, 0, 0), Key(1, -0.75, 0.1), Key(2.1, -0.85, 0.15), Key(3.2, 0.8, 0.1), Key(4.2, 0.7, 0.2),
        Key(5.3, 0, 1), Key(6.9, 0.05, 1), Key(8.1, 0, 0), Key(9, 0, 0),
    ]
    private static let blinks: [Double] = [1.92, 3.9, 6.75, 6.98]

    // MARK: Lightning

    /// Two strikes close together, every nine seconds.
    static func bolt(at time: Double) -> Double {
        guard time >= 3.6 else { return 0 }
        let t = (time - 3.6).truncatingRemainder(dividingBy: 9)
        guard t >= 0.53 else { return 0 }
        let first: Double = ramp(0.53, 0.58, t) * (1 - ramp(0.6, 0.68, t))
        let second: Double = ramp(0.72, 0.75, t) * (1 - ramp(0.78, 1.05, t)) * 0.8
        return max(first, second)
    }

    /// Which strike this is, for its thunder.
    static func strike(at time: Double) -> Int { Int(((time - 4.13) / 9).rounded(.down)) }

    // MARK: The bodies' pose

    private struct Pose {
        var lean = 0.0, near = 0.0, lids = 0.0, jaw = 0.0, dragonJaw = 0.0
        var eyes = SIMD2<Double>.zero
        var shake = SIMD2<Double>.zero
        var roars = false
    }

    private var pose: Pose {
        let t = time
        let turn = max(0, t - Self.settled).truncatingRemainder(dividingBy: 9)
        let awake = Self.ramp(3.2, 4.2, t)
        let look = Self.pass(Self.looks, at: turn), lean = Self.pass(Self.leans, at: turn)
        // The more the player asks for his eyes, the less they go their own way.
        let ownX: Double = 1 - min(1, abs(gaze.x) * 1.4), ownY: Double = 1 - min(1, abs(gaze.y) * 1.4)

        var pose = Pose()
        pose.eyes.x = look.x * awake * ownX + gaze.x
        pose.eyes.y = look.y * awake * ownY + gaze.y
        pose.lean = lean.x * awake * 0.85 + sin(t * 0.7) * 0.14 + gaze.x * 0.55
        pose.near = lean.y * awake
        for blink in Self.blinks {
            let lid: Double = Self.ramp(blink - 0.09, blink, turn) * (1 - Self.ramp(blink + 0.07, blink + 0.19, turn))
            pose.lids = max(pose.lids, lid * awake)
        }
        let opening: Double = Self.ramp(0.3, 0.9, t) * (1 - Self.ramp(1.4, 2.6, t))
        pose.jaw = pose.near * 0.9 + 0.12 * sin(t * 1.9) + opening * 1.1

        let since = t - roaredAt
        if since > 0, since < Self.roarLength {
            let force: Double = Self.ramp(0, 0.25, since) * (1 - Self.ramp(1.4, 2, since))
            pose.roars = true
            pose.near = max(pose.near, force * 1.15)
            pose.jaw = max(pose.jaw, 1.7 * force)
            if shakes {
                pose.shake.x = sin(since * 61) * 4 * force
                pose.shake.y = cos(since * 53) * 3 * force
            }
            let wince: Double = Self.ramp(0, 0.08, since) * (1 - Self.ramp(0.35, 0.6, since))
            pose.lids = max(pose.lids, wince)
        }
        let sky = max(0, t - 3.6).truncatingRemainder(dividingBy: 9)
        let answer: Double = Self.ramp(0.5, 0.62, sky) * (1 - Self.ramp(1.6, 2.2, sky))
        pose.dragonJaw = 0.35 + 0.35 * sin(t * 1.1) + answer * 0.9 * awake
        return pose
    }

    // MARK: Cast

    private struct Eye {
        let x, y, reach: Double

        init(_ x: Double, _ y: Double, _ reach: Double) {
            self.x = x
            self.y = y
            self.reach = reach
        }
    }

    /// Where his fifteen eyes look from, on the titan's own canvas, and how far each can turn.
    private static let eyes: [Eye] = [
        Eye(399.33, 293.37, 10.84), Eye(469.93, 290.9, 11.87), Eye(441.28, 335.35, 13.36), Eye(378.5, 351.98, 9.81),
        Eye(495.56, 352.85, 11.1), Eye(415.62, 376.64, 10.32), Eye(509.89, 312.05, 6.19), Eye(468.74, 379.98, 6.97),
        Eye(384.64, 396.28, 6.71), Eye(359.52, 318.34, 8.52), Eye(444.59, 394.13, 3.1), Eye(515.36, 387.99, 3.61),
        Eye(478.75, 322.54, 4.39), Eye(438.79, 273.74, 4.39), Eye(453.26, 367.32, 2.58),
    ]

    private struct Boss {
        let art: TitleArt
        /// The middle of its feet, its width.
        let x, y, width: Double
        let light, phase, sway, ripple: Double
        var isMirrored = false
        var isNear = false
    }

    private static let bosses: [Boss] = [
        Boss(art: .colossus, x: 52, y: 560, width: 100, light: 0.5, phase: 1, sway: 0.045, ripple: 0.004),
        Boss(art: .kraken, x: 350, y: 556, width: 112, light: 0.52, phase: 2, sway: 0.03, ripple: 0.022),
        Boss(art: .guardian, x: 112, y: 552, width: 70, light: 0.5, phase: 3, sway: 0.035, ripple: 0),
        Boss(art: .lich, x: 290, y: 556, width: 72, light: 0.6, phase: 1.4, sway: 0.02, ripple: 0.006),
        Boss(art: .wolf, x: 96, y: 606, width: 76, light: 0.85, phase: 0, sway: 0.05, ripple: 0.007, isNear: true),
        Boss(art: .troll, x: 22, y: 606, width: 100, light: 0.62, phase: 1.2, sway: 0.05, ripple: 0.003, isNear: true),
        Boss(art: .whisper, x: 370, y: 604, width: 94, light: 0.95, phase: 0.5, sway: 0.035, ripple: 0.016,
             isMirrored: true, isNear: true),
        Boss(art: .plague, x: 306, y: 606, width: 78, light: 0.66, phase: 2.1, sway: 0.05, ripple: 0.004,
             isMirrored: true, isNear: true),
    ]

    private struct Crow {
        let size, y, speed: Double
        let index: Int
        /// Between the titan and the bosses, or behind the dragon; the last one flies past the player.
        var isNear = false

        var goesRight: Bool { index % 3 != 1 }
        var start: Double { Double(index) * 97.3 }
        var wings: Double { 7 + (Double(index) * 1.7).truncatingRemainder(dividingBy: 4) }
    }

    private static let farCrows: [Crow] = [
        Crow(size: 24, y: 96, speed: 26, index: 0),
        Crow(size: 30, y: 118, speed: 30, index: 1),
        Crow(size: 36, y: 82, speed: 36, index: 2),
        Crow(size: 42, y: 150, speed: 44, index: 3),
        Crow(size: 26, y: 60, speed: 24, index: 4),
        Crow(size: 32, y: 132, speed: 33, index: 5),
        Crow(size: 38, y: 175, speed: 40, index: 6),
    ]

    private static let nearCrows: [Crow] = [
        Crow(size: 28, y: 110, speed: 28, index: 7, isNear: true),
        Crow(size: 34, y: 262, speed: 31, index: 8, isNear: true),
        Crow(size: 46, y: 205, speed: 50, index: 9, isNear: true),
        Crow(size: 36, y: 330, speed: 35, index: 10, isNear: true),
        Crow(size: 27, y: 165, speed: 27, index: 11, isNear: true),
    ]

    private static let passingCrow = Crow(size: 80, y: 300, speed: 150, index: 12, isNear: true)

    // MARK: The layers

    /// One moment's layers, laid far to near.
    private struct Pile {
        var layers: [TitleLayer] = []
        let gaze: SIMD2<Double>
        let shake: SIMD2<Double>

        /// `depth`: the nearer a layer, the further it goes with the gaze.
        mutating func add(_ paint: TitleDraw.Paint, _ art: TitleArt? = nil, bends: Bool = false,
                          body: TitleDraw.Body = .layer, at rect: SIMD4<Float>, depth: Double,
                          color: SIMD4<Float> = SIMD4<Float>(1, 1, 1, 1), _ more: (inout TitleDraw) -> Void = { _ in }) {
            var draw = TitleDraw(rect: rect)
            draw.color = color
            draw.shift = SIMD2<Float>(Float(gaze.x * depth + shake.x), Float(gaze.y * depth * 0.5 + shake.y))
            draw.paint = paint.rawValue
            draw.body = body.rawValue
            more(&draw)
            layers.append(TitleLayer(art: art, bends: bends, draw: draw))
        }

        mutating func mist(_ y: Double, _ height: Double, _ color: SIMD4<Float>,
                           scale: Float, speed: Float, seed: Float, depth: Double) {
            add(.mist, .fog, at: four(-30, y, 453, height), depth: depth, color: color) {
                $0.shade = SIMD4<Float>(scale, speed, seed, 0)
            }
        }
    }

    /// Everything on the stage, and the moment's own numbers for the shader.
    func picture(aspect: (TitleArt) -> Double) -> (layers: [TitleLayer], frame: TitleFrame) {
        let t = time, pose = self.pose, flash = Self.bolt(at: t)
        var frame = TitleFrame()
        frame.titan = four(pose.lean, pose.near, sin(t * 1.25), pose.lean * 0.10 + sin(t * 0.9) * 0.025)
        frame.beast = four(pose.jaw, sin(t * 0.8 + 0.6) + pose.lean * 0.6, pose.dragonJaw, sin(t * 0.37) + gaze.x)
        // An hour of it does not run a Float out of digits; a night would.
        frame.time = Float(t.truncatingRemainder(dividingBy: 3600))
        frame.lids = Float(pose.lids)
        frame.flash = Float(flash * 0.55)

        var pile = Pile(gaze: gaze, shake: pose.shake)
        pile.layers.reserveCapacity(110)
        sky(&pile, t, flash, aspect)
        skargath(&pile, t, pose)
        titan(&pile, t, pose)
        dungeons(&pile, t, aspect)
        door(&pile, t, pose)
        return (pile.layers, frame)
    }

    /// 1 before a layer has come up, 0 when it stands.
    private func below(_ start: Double, _ length: Double) -> Double { 1 - Self.ramp(start, start + length, time) }

    /// The hide with the whole world on it, a wyvern and crows over it.
    private func sky(_ pile: inout Pile, _ t: Double, _ flash: Double, _ aspect: (TitleArt) -> Double) {
        pile.add(.world, .world, bends: true, at: four(-28 + sin(t * 0.16) * 4, -138, 450, 800), depth: -3,
                 color: SIMD4<Float>(0.40, 0.45, 0.56, 1))
        if flash > 0 {
            pile.add(.lightning, at: four(-28, -20, 450, 820), depth: 0, color: four(0.55, 0.62, 0.8, flash * 0.42))
        }
        pile.mist(-10, 330, SIMD4<Float>(0.13, 0.17, 0.25, 0.9), scale: 0.8, speed: 0.010, seed: 0.1, depth: -4)
        let x: Double = 6 + sin(t * 0.5) * 22, y: Double = 30 + cos(t * 0.85) * 10
        pile.add(.cutout, .wyvern, bends: true, at: four(x, y, 54, 54 * aspect(.wyvern)), depth: -5,
                 color: SIMD4<Float>(0.62, 0.68, 0.84, 1)) {
            $0.ripple = 0.05
            $0.sway = 0.05
            $0.phase = Float((t * 3.2).truncatingRemainder(dividingBy: 200 * Double.pi))
        }
        for bird in Self.farCrows { crow(&pile, bird, t) }
    }

    private func crow(_ pile: inout Pile, _ bird: Crow, _ t: Double) {
        let way: Double = (bird.start * 5 + t * bird.speed).truncatingRemainder(dividingBy: Self.width + 200) - 100
        let x: Double = bird.goesRight ? way : Self.width - way
        let y: Double = bird.y + sin(t * 1.3 + bird.start) * 9 + sin(t * 0.4 + bird.start) * 16
        let wing = Double(Int(t * bird.wings + bird.start) % 4)
        let left: Double = wing / 4 + 0.004, right: Double = (wing + 1) / 4 - 0.004
        let passes = bird.size > 50, light: Double = bird.isNear ? 0.012 : 0.25
        pile.add(.crow, .crows, at: four(x, y, bird.size, bird.size), depth: passes ? -30 : -6,
                 color: four(light, light * 1.08, light * 1.35, passes ? 0.95 : 1)) {
            $0.source = bird.goesRight ? four(left, 0, right, 1) : four(right, 0, left, 1)
        }
    }

    /// The dragon behind his shoulder, light in the eyes and in the throat.
    private func skargath(_ pile: inout Pile, _ t: Double, _ pose: Pose) {
        let lair = four(186, 16 + 60 * below(1, 1.4), 0.262, 0)
        pile.add(.cutout, .dragon, bends: true, body: .dragon, at: lair, depth: -8, color: SIMD4<Float>(0.62, 0.62, 0.74, 1))
        func glow(_ x: Double, _ y: Double, _ size: Double, _ color: SIMD4<Float>) {
            pile.add(.light, body: .dragon, at: lair, depth: -8, color: color) {
                $0.centre = SIMD2<Float>(Float(x), Float(y))
                $0.reach = SIMD2<Float>(Float(size), Float(size))
            }
        }
        func gleam(_ x: Double, _ y: Double, _ size: Double, _ light: Double) {
            glow(x, y, size, four(0.62, 0.22, 1, light * (0.75 + 0.25 * sin(t * 2.7 + x))))
        }
        gleam(325, 400, 170, 0.8)
        gleam(172, 398, 130, 0.7)
        gleam(300, 580, 280, 0.55 * (0.4 + pose.dragonJaw))
        for i in 0..<9 {
            let n = Double(i), p: Double = (t * 0.55 + n / 9).truncatingRemainder(dividingBy: 1)
            let y: Double = 640 + p * 60 + sin(n * 4 + t) * 30
            glow(215 - p * 150, y, 60 + p * 130, four(0.5, 0.16, 0.9, (1 - p) * 0.30 * pose.dragonJaw))
        }
        pile.mist(140, 270, SIMD4<Float>(0.12, 0.15, 0.22, 1), scale: 1.0, speed: -0.016, seed: 0.4, depth: -9)
    }

    /// He Who Remembers: the body, fifteen eyes under twenty-two lids, what drips off him.
    private func titan(_ pile: inout Pile, _ t: Double, _ pose: Pose) {
        let place = four(-8, 8, 0.4516, 0), depth: Double = -12
        pile.add(.roundDark, at: four(30, 110, 340, 420), depth: depth, color: SIMD4<Float>(0.02, 0.02, 0.035, 0.55))
        pile.add(.titan, .remembering, bends: true, body: .titan, at: place, depth: depth)
        let count = Double(Self.eyes.count)
        for (index, eye) in Self.eyes.enumerated() {
            let i = Double(index), twitch: Double = sin(t * 7 + i * 2.4) > 0.97 ? 0.25 : 0
            let x: Double = eye.x + pose.eyes.x * eye.reach + twitch
            let y: Double = eye.y + pose.eyes.y * eye.reach * 0.62
            pile.add(.iris, .irises, body: .titan, at: place, depth: depth) {
                $0.centre = SIMD2<Float>(Float(x), Float(y))
                $0.reach = SIMD2<Float>(30.82, 30.82)
                $0.source = four(i / count, 0, (i + 1) / count, 1)
            }
        }
        // Blue blood off the stump, spit off the jaw.
        for drop in Self.blood { fall(&pile, drop, t, by: 120, width: 11, SIMD4<Float>(0.14, 0.30, 0.72, 1)) }
        for drop in Self.spit { fall(&pile, drop, t, by: 150, width: 6, SIMD4<Float>(0.80, 0.84, 0.84, 0.85)) }
    }

    private struct Drop {
        let x, y, seed, every: Double

        init(_ x: Double, _ y: Double, _ seed: Double, _ every: Double) {
            self.x = x
            self.y = y
            self.seed = seed
            self.every = every
        }
    }

    private static let blood: [Drop] = [
        Drop(150, 1000, 0, 3), Drop(188, 1075, 0.4, 2.5), Drop(203, 995, 0.7, 2.8), Drop(166, 1005, 0.2, 2.2), Drop(214, 985, 0.55, 3.4),
    ]
    private static let spit: [Drop] = [
        Drop(412, 575, 0, 4.3), Drop(480, 570, 0.5, 3.7), Drop(505, 540, 0.3, 5.1), Drop(445, 540, 0.75, 4.6),
    ]

    private func fall(_ pile: inout Pile, _ drop: Drop, _ t: Double, by far: Double, width: Double, _ color: SIMD4<Float>) {
        let p: Double = (t / drop.every + drop.seed).truncatingRemainder(dividingBy: 1), fallen = p * p
        let seen: Double = Self.ramp(0, 0.06, p) * (1 - Self.ramp(0.9, 1, p))
        var paint = color
        paint.w *= Float(seen)
        pile.add(.drop, body: .titan, at: four(-8, 8 + fallen * far, 0.4516, 0), depth: -12, color: paint) {
            $0.centre = SIMD2<Float>(Float(drop.x), Float(drop.y))
            $0.reach = SIMD2<Float>(Float(width), Float(width * (1.5 + fallen * 1.6)))
        }
    }

    /// The dark his belt goes into, crows, and the dungeons' own in two rows.
    private func dungeons(_ pile: inout Pile, _ t: Double, _ aspect: (TitleArt) -> Double) {
        pile.add(.dark, at: four(-10, 380 - lift, 413, 330 + lift), depth: 0, color: Self.ink) {
            $0.shade = SIMD4<Float>(0, 0.5, 0, 0.82)
        }
        for bird in Self.nearCrows { crow(&pile, bird, t) }
        pile.mist(290, 250, SIMD4<Float>(0.15, 0.18, 0.25, 0.9), scale: 1.2, speed: 0.020, seed: 0.7, depth: -13)
        for boss in Self.bosses where !boss.isNear { stand(&pile, boss, aspect) }
        pile.mist(420 - lift, 210, SIMD4<Float>(0.13, 0.16, 0.23, 1), scale: 1.3, speed: -0.022, seed: 0.2, depth: -15)
        for boss in Self.bosses where boss.isNear { stand(&pile, boss, aspect) }
    }

    private func stand(_ pile: inout Pile, _ boss: Boss, _ aspect: (TitleArt) -> Double) {
        let height: Double = boss.width * aspect(boss.art)
        let y: Double = boss.y - lift * 0.8 - height + 90 * below(1.4 + boss.phase * 0.1, 1)
        let place = four(boss.x - boss.width / 2, y, boss.isMirrored ? -boss.width : boss.width, height)
        pile.add(.cutout, boss.art, bends: true, at: place, depth: boss.isNear ? -17 : -14,
                 color: four(boss.light, boss.light * 1.02, boss.light * 1.12, 1)) {
            $0.phase = Float(boss.phase)
            $0.sway = Float(boss.sway)
            $0.ripple = Float(boss.ripple)
        }
    }

    /// The dragon's door with the light in its gap, and the five with their backs to the player.
    private func door(_ pile: inout Pile, _ t: Double, _ pose: Pose) {
        let y: Double = 392 - lift * 0.8 + 80 * below(1.2, 1.3)
        let rattle: Double = pose.roars && shakes ? sin(t * 47) * 3 : 0
        pile.add(.cutout, .gate, at: four(31.5 + rattle, y, 330, 247.5), depth: -14, color: SIMD4<Float>(0.86, 0.86, 0.95, 1))
        let light: Double = 0.6 + 0.3 * sin(t * 2.3) + (pose.roars ? 1.2 : 0)
        pile.add(.light, at: four(168, y + 72, 82, 150), depth: -14, color: four(0.5, 0.2, 0.95, 0.7 * light))
        pile.mist(490 - lift - rise, 200, SIMD4<Float>(0.15, 0.18, 0.26, 0.95), scale: 1.1, speed: 0.030, seed: 0.55, depth: -17)
        pile.add(.cutout, .five, bends: true, at: four(-53.5, 508 - lift - rise + 170 * below(1.7, 1.4), 500, 281.3), depth: -20,
                 color: SIMD4<Float>(0.92, 0.92, 0.98, 1)) {
            $0.phase = 1
            $0.sway = 0.006
            $0.ripple = 0.0032
        }
        pile.mist(575 - lift - rise, 225, SIMD4<Float>(0.14, 0.17, 0.24, 0.9), scale: 0.9, speed: -0.040, seed: 0.9, depth: -26)
        crow(&pile, Self.passingCrow, t)
        pile.add(.dark, at: four(-10, -lift, 413, 800), depth: 0, color: Self.ink) {
            $0.shade = SIMD4<Float>(0.8, 0.96, 0, 0.92)
        }
    }

    private static let ink = SIMD4<Float>(0.031, 0.031, 0.047, 1)
}

/// Doubles into the shader's numbers. A function and not an initializer: the
/// compiler gives up on long sums inside a generic `SIMD4(…)`.
private func four(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> SIMD4<Float> {
    SIMD4<Float>(Float(a), Float(b), Float(c), Float(d))
}
