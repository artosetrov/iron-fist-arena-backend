import SwiftUI

// MARK: - The hall alive

/// The hall is one painting. What moves in it is a zone of that painting, bent by a shader
/// (`TavernWarp.metal`): heads turn, chests breathe, the chandelier sways (prototype "Живая
/// таверна", Art 2026-12-30: "все статичные, скука"). Zones that touch share a patch, and only the
/// patches on the screen are drawn. Coordinates are scene units: the hall as 1600 x 1200.
struct TavernZone {
    let id: String
    let center: CGPoint
    let radii: CGSize
    let pivot: CGPoint
    /// How much of the zone moves as one; negative: it stands behind the balcony's rail.
    let share: Double

    init(_ id: String, _ x: CGFloat, _ y: CGFloat, _ rx: CGFloat, _ ry: CGFloat, turnsAt px: CGFloat, _ py: CGFloat, _ share: Double) {
        self.id = id
        center = CGPoint(x: x, y: y)
        radii = CGSize(width: rx, height: ry)
        pivot = CGPoint(x: px, y: py)
        self.share = share
    }

    var box: CGRect {
        CGRect(x: center.x - radii.width, y: center.y - radii.height, width: radii.width * 2, height: radii.height * 2)
    }
}

/// How a zone stands at one moment: turned (radians, clockwise), shifted, stretched.
struct TavernPose {
    var turn = 0.0
    var x = 0.0
    var y = 0.0
    var wide = 0.0
    var tall = 0.0

    /// The shift in hall pixels, for the pieces laid over the painting.
    var shift: CGSize { CGSize(width: CGFloat(x) * TavernHall.unit, height: CGFloat(y) * TavernHall.unit) }
}

/// Zones drawn together, because they overlap.
struct TavernPatch: Identifiable {
    let id: String
    let zones: [TavernZone]
    let box: CGRect

    init(_ id: String, _ zones: [TavernZone]) {
        self.id = id
        self.zones = zones
        let all = zones.dropFirst().reduce(zones[0].box) { $0.union($1.box) }
        box = all.intersection(CGRect(origin: .zero, size: TavernHall.size))
    }
}

enum TavernHall {
    static let size = CGSize(width: 1600, height: 1200)
    /// Hall pixels to a scene unit.
    static let unit: CGFloat = TavernArt.hallSize.width / 1600

    static let patches: [TavernPatch] = [
        TavernPatch("chandelier", [TavernZone("chandelier", 1098, 215, 185, 205, turnsAt: 1097, 25, 0.72)]),
        TavernPatch("tapestry", [TavernZone("tapestry", 78, 205, 72, 160, turnsAt: 78, 70, 0.4)]),
        TavernPatch("towel", [TavernZone("towel", 405, 590, 20, 42, turnsAt: 404, 555, 0.4)]),
        TavernPatch("door", [
            TavernZone("sign", 404, 222, 50, 42, turnsAt: 407, 188, 0.72),
            TavernZone("doorLamp", 517, 218, 20, 30, turnsAt: 517, 192, 0.6),
        ]),
        TavernPatch("balcony", [
            TavernZone("skeleton", 696, 266, 56, 52, turnsAt: 683, 302, -0.6),
            TavernZone("orc", 757, 275, 42, 42, turnsAt: 757, 308, -0.5),
            TavernZone("orcMug", 757, 322, 42, 30, turnsAt: 757, 340, -0.5),
            TavernZone("wolf", 836, 305, 44, 40, turnsAt: 822, 335, -0.5),
            TavernZone("wolfMug", 848, 374, 17, 28, turnsAt: 850, 351, 0.7),
        ]),
        TavernPatch("smoker", [TavernZone("smoker", 954, 328, 36, 32, turnsAt: 962, 356, -0.5)]),
        TavernPatch("mort", [
            TavernZone("mortBody", 112, 840, 92, 100, turnsAt: 112, 930, 0.3),
            TavernZone("mort", 136, 745, 60, 62, turnsAt: 126, 800, 0.55),
            TavernZone("mortEyes", 142, 747, 30, 11, turnsAt: 142, 747, 0.5),
            TavernZone("mortFoot", 186, 1000, 46, 34, turnsAt: 160, 1008, 0.4),
        ]),
        TavernPatch("thief", [
            TavernZone("thief", 385, 760, 46, 44, turnsAt: 383, 800, 0.55),
            TavernZone("thiefBag", 412, 808, 34, 38, turnsAt: 412, 840, 0.4),
            TavernZone("thiefLegs", 406, 890, 26, 30, turnsAt: 398, 852, 0.35),
        ]),
        TavernPatch("rat", [TavernZone("rat", 290, 690, 26, 20, turnsAt: 292, 704, 0.5)]),
        TavernPatch("bar", [
            TavernZone("groth", 628, 570, 46, 52, turnsAt: 628, 625, 0.55),
            TavernZone("grothBody", 625, 665, 70, 60, turnsAt: 625, 710, 0.3),
            TavernZone("basin", 742, 565, 66, 84, turnsAt: 740, 478, 0.6),
        ]),
        TavernPatch("gretta", [
            TavernZone("gretta", 878, 715, 56, 60, turnsAt: 865, 772, 0.55),
            TavernZone("lantern", 951, 795, 36, 60, turnsAt: 950, 737, 0.62),
            TavernZone("grettaHand", 852, 842, 34, 20, turnsAt: 822, 835, 0.4),
        ]),
        TavernPatch("thorgul", [
            TavernZone("thorgul", 1140, 682, 46, 54, turnsAt: 1140, 728, 0.5),
            TavernZone("thorgulBody", 1165, 755, 92, 76, turnsAt: 1165, 820, 0.3),
        ]),
        TavernPatch("osric", [
            TavernZone("osric", 1443, 715, 50, 54, turnsAt: 1440, 768, 0.55),
            TavernZone("osricBody", 1440, 830, 98, 96, turnsAt: 1440, 900, 0.35),
        ]),
    ]

    static let zones: [String: TavernZone] = Dictionary(
        uniqueKeysWithValues: patches.flatMap(\.zones).map { ($0.id, $0) })

    static let fire = CGRect(x: 1290, y: 604, width: 140, height: 176)

    /// Which zone the shut eyes and the moving pieces go with.
    static let eyes = ["gretta": "gretta", "thorgul": "thorgul", "osric": "osric", "thief": "thief"]
    static let hands = ["groth": "grothBody", "osric": "osricBody"]
}

// MARK: - The motion

/// What the hall does at one moment.
struct TavernMotion {
    var poses: [String: TavernPose] = [:]
    /// Seconds on the hall's clock.
    var time = 0.0
    /// How hard the smoker draws, 0…1.
    var puff = 0.0
    /// Seconds since the last draught.
    var draught = 99.0

    subscript(id: String) -> TavernPose { poses[id] ?? TavernPose() }

    /// A point of a zone where the zone has carried it.
    func carried(_ point: CGPoint, by id: String) -> CGPoint {
        guard let zone = TavernHall.zones[id] else { return point }
        let pose = self[id]
        let c = cos(pose.turn), s = sin(pose.turn)
        let x = Double(point.x - zone.pivot.x), y = Double(point.y - zone.pivot.y)
        return CGPoint(x: c * x - s * y + Double(zone.pivot.x) + pose.x,
                       y: s * x + c * y + Double(zone.pivot.y) + pose.y)
    }
}

/// Who moves when. A reference, as `TavernLife`: read only from the hall's timeline.
final class TavernHallClock {
    private var starts: [String: Double] = [:]
    private var pokes: [String: Double] = [:]
    private var toastAt = -99.0
    private var nextToast = 9.0
    private var gustAt = -99.0
    private var nextGust = 4.0
    private var eyesAt = 2.0
    private var last = 0.0

    /// Touched, or speaking: he starts.
    func poke(_ id: String) { pokes[id] = last }
    /// Everyone lifts his mug.
    func toast() { toastAt = last }

    private func kick(_ id: String, _ t: Double) -> Double {
        let d = t - (pokes[id] ?? -99)
        return d < 0.9 ? sin(d * 18) * exp(-d * 4) : 0
    }

    /// Seconds since the act began; negative while it is still ahead. It comes again `rest` after its end.
    private func act(_ id: String, _ t: Double, rest: ClosedRange<Double>, lasts: Double) -> Double {
        if let start = starts[id], t <= start + lasts { return t - start }
        let first = starts[id] == nil
        starts[id] = t + (first ? Double.random(in: 0...rest.lowerBound) : Double.random(in: rest))
        return t - (starts[id] ?? t)
    }

    private func ease(_ x: Double) -> Double {
        let k = min(1, max(0, x))
        return k * k * (3 - 2 * k)
    }

    /// Up, held, down.
    private func bump(_ t: Double, _ up: Double, _ hold: Double, _ down: Double) -> Double {
        if t < 0 { return 0 }
        if t < up { return ease(t / up) }
        return t < up + hold ? 1 : 1 - ease((t - up - hold) / down)
    }

    /// A head that looks about: rests at one side, goes over to the other. -1…1.
    private func look(_ t: Double, _ phase: Double, _ speed: Double) -> Double {
        let x = t * speed + phase
        let wave = (sin(x) + sin(x * 1.7 + 1)) * 1.2 + 0.5
        return ease(wave) * 2 - 1
    }

    func motion(at t: Double) -> TavernMotion {
        last = t
        if t > nextGust {
            gustAt = t
            nextGust = t + Double.random(in: 6...13)
        }
        if t > nextToast {
            toastAt = t
            nextToast = t + Double.random(in: 13...21)
        }
        var m = TavernMotion()
        m.time = t
        m.draught = t - gustAt
        let gust = sin(m.draught * 2.4) * exp(-m.draught * 0.55)
        let toast = bump(t - toastAt, 0.35, 0.9, 0.5)
        hang(&m, t, gust)
        balcony(&m, t, gust, toast)
        stairs(&m, t)
        bar(&m, t)
        table(&m, t, toast)
        return m
    }

    /// What hangs: the draught swings it.
    private func hang(_ m: inout TavernMotion, _ t: Double, _ gust: Double) {
        m.poses["chandelier"] = TavernPose(turn: 0.009 * sin(t * 1.05) + 0.022 * gust)
        m.poses["tapestry"] = TavernPose(turn: 0.012 * sin(t * 0.8) + 0.05 * gust)
        m.poses["basin"] = TavernPose(turn: 0.012 * sin(t * 1.3) + 0.05 * gust)
        m.poses["towel"] = TavernPose(turn: 0.05 * sin(t * 1.1) + 0.16 * gust)
        m.poses["lantern"] = TavernPose(turn: 0.035 * sin(t * 1.7) + 0.09 * gust + 0.1 * kick("gretta", t))
        // The sign on the hero's door jerks now and then: it asks to be touched.
        let jerk = bump(act("sign", t, rest: 4...7, lasts: 1.6), 0.05, 0.1, 1.4)
        m.poses["sign"] = TavernPose(turn: 0.025 * sin(t * 1.6) + 0.075 * jerk * sin(t * 9) + 0.06 * gust)
        m.poses["doorLamp"] = TavernPose(turn: 0.07 * sin(t * 1.8) + 0.14 * gust)
    }

    private func balcony(_ m: inout TavernMotion, _ t: Double, _ gust: Double, _ toast: Double) {
        let gulp = bump(act("skeleton", t, rest: 2.2...4.5, lasts: 2.6), 0.5, 1.4, 0.7)
        let turn = -0.13 * gulp - 0.06 * toast + 0.12 * kick("skeleton", t) + 0.015 * sin(t * 2)
        m.poses["skeleton"] = TavernPose(turn: turn, y: -3 * gulp + (gulp > 0.9 ? sin(t * 22) * 0.8 : 0))

        let sip = bump(act("orc", t, rest: 3...6, lasts: 2.4), 0.6, 1.1, 0.7)
        m.poses["orcMug"] = TavernPose(y: -9 * max(sip, toast) + 4 * kick("orc", t))
        m.poses["orc"] = TavernPose(turn: 0.05 * look(t, 2, 0.7) * (1 - sip) + 0.1 * kick("orc", t), y: 2 * sin(t * 1.6) - 3 * toast)

        m.poses["wolf"] = TavernPose(turn: 0.07 * look(t, 5, 0.9) + 0.12 * kick("wolf", t) - 0.1 * toast, y: 1.6 * sin(t * 1.9))
        m.poses["wolfMug"] = TavernPose(turn: 0.09 * sin(t * 2.1) + 0.1 * gust + 0.25 * kick("wolf", t))

        m.puff = bump(act("smoker", t, rest: 3.5...6, lasts: 2.6), 0.5, 1.2, 0.9)
        m.poses["smoker"] = TavernPose(turn: -0.05 * m.puff + 0.09 * kick("smoker", t), y: 1.2 * sin(t * 1.1))
    }

    private func stairs(_ m: inout TavernMotion, _ t: Double) {
        let breath = sin(t * 1.5)
        m.poses["mortBody"] = TavernPose(wide: 0.01 * breath, tall: 0.016 * breath)
        let gaze = look(t, 1, 0.45)
        let cough = sin(t * 0.37) > 0.8 ? sin(t * 17) * 1.4 : 0
        let head = TavernPose(turn: 0.045 * gaze + 0.09 * kick("mort", t), x: 2.5 * gaze, y: -1.6 * breath + cough)
        m.poses["mort"] = head
        // His eyes shut by the warp itself: he has no painted lids.
        if t > eyesAt + 0.14 { eyesAt = t + (Double.random(in: 0...1) < 0.2 ? 0.25 : Double.random(in: 2...6)) }
        m.poses["mortEyes"] = TavernPose(x: head.x, y: head.y, tall: t > eyesAt ? -0.86 : 0)
        m.poses["mortFoot"] = TavernPose(turn: sin(t * 0.5) > 0 ? -0.11 * max(0, sin(t * 6.5)) : 0)

        let sneak = look(t, 8, 1.3)
        m.poses["thief"] = TavernPose(turn: 0.11 * sneak + 0.2 * kick("thief", t), x: 3 * sneak)
        let rummage = bump(act("bag", t, rest: 2...4, lasts: 1), 0.1, 0.6, 0.2)
        m.poses["thiefBag"] = TavernPose(y: rummage * sin(t * 30) * 2.6)
        m.poses["thiefLegs"] = TavernPose(turn: 0.07 * sin(t * 2.6))

        let hop = act("rat", t, rest: 1.5...5, lasts: 0.8)
        let scare = t - (pokes["rat"] ?? -99)
        let jump = scare < 0.7 ? -abs(sin(scare * 13.5)) * 11 : hop > 0 ? -abs(sin(hop * 8)) * 7 : 0
        let sniff = look(t, 3, 2.3)
        m.poses["rat"] = TavernPose(turn: 0.1 * sniff + 0.3 * kick("rat", t), x: 2 * sniff, y: jump)
    }

    private func bar(_ m: inout TavernMotion, _ t: Double) {
        // A drop from the balcony lands on his hood: he ducks.
        let duck = bump(TavernDrip.balcony.sinceLanding(at: t), 0.12, 0.9, 0.5)
        m.poses["groth"] = TavernPose(turn: 0.05 * look(t, 4, 0.6) * (1 - duck) + 0.13 * duck + 0.1 * kick("groth", t),
                                      y: 4 * duck + 1.2 * sin(t * 1.4))
        m.poses["grothBody"] = TavernPose(tall: 0.012 * sin(t * 1.4))
    }

    private func table(_ m: inout TavernMotion, _ t: Double, _ toast: Double) {
        let watch = look(t, 6, 0.5)
        m.poses["gretta"] = TavernPose(turn: 0.055 * watch + 0.08 * kick("gretta", t), x: 2 * watch)
        m.poses["grettaHand"] = TavernPose(y: sin(t * 0.8) > 0.1 ? -3.5 * max(0, sin(t * 9)) : 0)

        let breath = sin(t * 1.25)
        m.poses["thorgulBody"] = TavernPose(wide: 0.014 * breath, tall: 0.02 * breath)
        m.poses["thorgul"] = TavernPose(turn: 0.05 * look(t, 9, 0.5) + 0.1 * kick("thorgul", t), y: -2.2 * breath)

        let laugh = max(toast, bump(act("osric", t, rest: 3...6, lasts: 2.2), 0.2, 1.4, 0.6))
        m.poses["osric"] = TavernPose(turn: 0.1 * laugh + 0.12 * kick("osric", t) + 0.02 * sin(t * 1.3), y: laugh * sin(t * 24) * 2.4)
        m.poses["osricBody"] = TavernPose(y: laugh * sin(t * 24 + 1) * 1.8, tall: 0.01 * sin(t * 1.4))
    }
}

// MARK: - The patches

/// The zones of the painting that move now, laid over the still one.
struct TavernWarpLayer: View {
    let motion: TavernMotion
    /// Points to a scene unit.
    let unit: CGFloat
    /// The part of the hall on the screen, scene units.
    let seen: CGRect

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(TavernHall.patches.filter { $0.box.intersects(seen) }) { patch in
                piece(patch.box) { origin in
                    ShaderLibrary.tavernWarp(.float2(origin), .float(Float(unit)), .floatArray(values(patch)))
                }
            }
            if TavernHall.fire.intersects(seen) {
                piece(TavernHall.fire) { origin in
                    ShaderLibrary.tavernFire(.float2(origin), .float(Float(unit)), .float(Float(motion.time.truncatingRemainder(dividingBy: 3600))))
                }
            }
        }
    }

    /// A cut of the hall on whole points, so that an unbent pixel lies exactly on its own.
    private func piece(_ box: CGRect, shader: (CGPoint) -> Shader) -> some View {
        let x = (box.minX * unit).rounded(.down), y = (box.minY * unit).rounded(.down)
        let width = (box.maxX * unit).rounded(.up) - x, height = (box.maxY * unit).rounded(.up) - y
        let hall = CGSize(width: TavernHall.size.width * unit, height: TavernHall.size.height * unit)
        return Image("tavern-hall")
            .resizable()
            .interpolation(.high)
            .frame(width: hall.width, height: hall.height)
            .offset(x: -x, y: -y)
            .frame(width: width, height: height, alignment: .topLeading)
            .clipped()
            .distortionEffect(shader(CGPoint(x: x / unit, y: y / unit)), maxSampleOffset: .zero)
            .offset(x: x, y: y)
    }

    private func values(_ patch: TavernPatch) -> [Float] {
        var out: [Float] = []
        out.reserveCapacity(patch.zones.count * 12)
        for zone in patch.zones {
            let pose = motion[zone.id]
            out += [Float(zone.center.x), Float(zone.center.y), Float(zone.radii.width), Float(zone.radii.height)]
            out += [Float(zone.pivot.x), Float(zone.pivot.y), Float(pose.turn), Float(zone.share)]
            out += [Float(pose.x), Float(pose.y), Float(pose.wide), Float(pose.tall)]
        }
        return out
    }
}

// MARK: - What falls, burns and smokes

/// A drop that falls from the same place again and again.
struct TavernDrip {
    let x: Double
    let from: Double
    let to: Double
    let every: Double
    let phase: Double

    private static let pull = 520.0

    private var fall: Double { (2 * (to - from) / Self.pull).squareRoot() }

    private func clock(_ t: Double) -> Double { (t + phase).truncatingRemainder(dividingBy: every) }

    /// Seconds since it hit; negative while it falls.
    func sinceLanding(at t: Double) -> Double { clock(t) - fall }

    /// Where it is now, nil once it has landed.
    func height(at t: Double) -> Double? {
        let u = clock(t)
        return u < fall ? from + Self.pull / 2 * u * u : nil
    }

    /// From the balcony onto Grotmund's hood.
    static let balcony = TavernDrip(x: 648, from: 432, to: 556, every: 2.9, phase: 0.4)
    static let all: [(area: CGRect, drips: [TavernDrip])] = [
        (CGRect(x: 622, y: 424, width: 52, height: 142), [balcony]),
        (CGRect(x: 822, y: 398, width: 54, height: 302), [TavernDrip(x: 849, from: 405, to: 690, every: 2.6, phase: 1.1)]),
        (CGRect(x: 662, y: 324, width: 54, height: 104), [TavernDrip(x: 688, from: 330, to: 418, every: 3.1, phase: 2.2)]),
        (CGRect(x: 888, y: 680, width: 152, height: 112), [
            TavernDrip(x: 915, from: 687, to: 701, every: 1.7, phase: 0),
            TavernDrip(x: 982, from: 692, to: 782, every: 2.1, phase: 0.9),
            TavernDrip(x: 1013, from: 706, to: 776, every: 2.9, phase: 1.6),
        ]),
    ]
}

/// Drops, sparks, smoke, flames and the thief's coin. Small canvases, each where something
/// happens, each a pure function of the clock.
struct TavernParticles: View {
    let motion: TavernMotion
    let unit: CGFloat
    let seen: CGRect
    /// He has drunk clean water: the blood looks like water to him.
    let isSober: Bool

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(TavernDrip.all.indices, id: \.self) { index in
                let spot = TavernDrip.all[index]
                canvas(spot.area) { drops(&$0, spot.drips) }
            }
            canvas(CGRect(x: 950, y: 190, width: 300, height: 130), draw: candles)
            canvas(CGRect(x: 340, y: 176, width: 224, height: 100), draw: door)
            canvas(CGRect(x: 884, y: 170, width: 96, height: 172), draw: pipe)
            canvas(CGRect(x: 1290, y: 550, width: 140, height: 196), draw: sparks)
            canvas(CGRect(x: 398, y: 716, width: 44, height: 76), draw: coin)
        }
    }

    @ViewBuilder
    private func canvas(_ area: CGRect, draw: @escaping (inout GraphicsContext) -> Void) -> some View {
        if area.intersects(seen) {
            Canvas { context, _ in
                context.scaleBy(x: unit, y: unit)
                context.translateBy(x: -area.minX, y: -area.minY)
                draw(&context)
            }
            .frame(width: area.width * unit, height: area.height * unit)
            .offset(x: area.minX * unit, y: area.minY * unit)
        }
    }

    private func ink(_ r: Double, _ g: Double, _ b: Double, _ alpha: Double = 1) -> Color {
        Color(red: r / 255, green: g / 255, blue: b / 255).opacity(alpha)
    }

    /// The same number for the same grain, 0…1.
    private func grain(_ n: Int, _ salt: Int) -> Double {
        let v = sin(Double(n * 127 + salt * 311) + 0.5) * 43758.5453
        return v - v.rounded(.down)
    }

    private func dot(_ x: Double, _ y: Double, _ r: Double) -> Path {
        Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2))
    }

    private func drops(_ context: inout GraphicsContext, _ drips: [TavernDrip]) {
        let t = motion.time
        let blood = isSober ? ink(185, 198, 204) : ink(47, 125, 255)
        for drip in drips {
            if let y = drip.height(at: t) {
                let drop = Path(ellipseIn: CGRect(x: drip.x - 2.4, y: y - 4.2, width: 4.8, height: 8.4))
                context.fill(drop, with: .color(blood))
                context.stroke(drop, with: .color(ink(11, 28, 74)), lineWidth: 1)
                continue
            }
            let u = drip.sinceLanding(at: t)
            guard u < 0.4 else { continue }
            for n in 0..<5 {
                let vx = -45 + grain(n, 1) * 90, vy = -50 - grain(n, 2) * 50
                let x = drip.x + vx * u, y = drip.to + vy * u + 210 * u * u
                context.fill(Path(CGRect(x: x - 1.2, y: y - 1.2, width: 2.4, height: 2.4)), with: .color(blood.opacity(1 - u / 0.4)))
            }
        }
    }

    private static let wicks: [CGPoint] = [
        CGPoint(x: 988, y: 264), CGPoint(x: 1027, y: 238), CGPoint(x: 1103, y: 238), CGPoint(x: 1175, y: 234),
        CGPoint(x: 1211, y: 262), CGPoint(x: 1040, y: 303), CGPoint(x: 1099, y: 303), CGPoint(x: 1161, y: 298),
    ]

    private func glow(_ context: inout GraphicsContext, _ x: Double, _ y: Double, _ r: Double, _ color: Color) {
        let shading = GraphicsContext.Shading.radialGradient(
            Gradient(colors: [color, color.opacity(0)]), center: CGPoint(x: x, y: y), startRadius: 0, endRadius: r)
        context.fill(dot(x, y, r), with: shading)
    }

    private func candles(_ context: inout GraphicsContext) {
        context.blendMode = .plusLighter
        let t = motion.time
        let bow = motion.draught < 1.2 ? 5 * sin(motion.draught * 2.6) : 0
        for (n, wick) in Self.wicks.enumerated() {
            let i = Double(n)
            let p = motion.carried(wick, by: "chandelier")
            let x = Double(p.x), y = Double(p.y)
            let h = 11 + 2.5 * sin(t * (7 + i) + i * 3) + 1.5 * sin(t * 17 + i)
            let lean = 2 * sin(t * 5 + i * 2) + bow
            glow(&context, x, y - 6, 30, ink(255, 180, 90, 0.4))
            var flame = Path()
            flame.move(to: CGPoint(x: x - 3, y: y))
            flame.addQuadCurve(to: CGPoint(x: x + lean, y: y - h), control: CGPoint(x: x - 4, y: y - h / 2))
            flame.addQuadCurve(to: CGPoint(x: x + 3, y: y), control: CGPoint(x: x + 4, y: y - h / 2))
            context.fill(flame, with: .color(ink(255, 217, 138)))
        }
    }

    /// The lamp by the hero's door, and a glint on its key.
    private func door(_ context: inout GraphicsContext) {
        context.blendMode = .plusLighter
        let t = motion.time
        let lamp = motion.carried(CGPoint(x: 517, y: 222), by: "doorLamp")
        glow(&context, Double(lamp.x), Double(lamp.y), 32 + 5 * sin(t * 9) + 3 * sin(t * 23), ink(255, 180, 74, 0.6))
        let w = t.truncatingRemainder(dividingBy: 4.5) / 0.7
        guard w < 1 else { return }
        let r = sin(w * .pi) * 11, x = 368.0, y = 259.0, thin = 1.4
        var star = Path()
        star.addLines([
            CGPoint(x: x, y: y - r), CGPoint(x: x + thin, y: y - thin), CGPoint(x: x + r, y: y), CGPoint(x: x + thin, y: y + thin),
            CGPoint(x: x, y: y + r), CGPoint(x: x - thin, y: y + thin), CGPoint(x: x - r, y: y), CGPoint(x: x - thin, y: y - thin),
        ])
        star.closeSubpath()
        context.fill(star, with: .color(ink(255, 242, 192)))
    }

    private func pipe(_ context: inout GraphicsContext) {
        let t = motion.time, life = 4.0
        for n in 0..<9 {
            let u = (t + Double(n) * life / 9).truncatingRemainder(dividingBy: life)
            let f = 1 - u / life
            let vx = -3 + grain(n, 3) * 5, vy = -13 - grain(n, 4) * 8
            let y = 322 + vy * u
            let x = 931 + vx * u + sin(t * 1.5 + y * 0.05) * 5
            let alpha = 0.56 * f * (1 - f) * (0.55 + 0.45 * motion.puff)
            context.fill(dot(x, y, 2 + grain(n, 5) * 2 + (1 - f) * 15), with: .color(ink(190, 196, 204, alpha)))
        }
        context.blendMode = .plusLighter
        let ember = motion.carried(CGPoint(x: 930.5, y: 328), by: "smoker")
        let heat = 0.35 + 0.2 * sin(t * 3) + 0.4 * motion.puff
        context.fill(dot(Double(ember.x), Double(ember.y), 3), with: .color(ink(255, 110, 30, heat)))
    }

    private func sparks(_ context: inout GraphicsContext) {
        context.blendMode = .plusLighter
        let t = motion.time, life = 1.3
        for n in 0..<14 {
            let turn = t / life + Double(n) / 14
            let lap = Int(turn.rounded(.down))
            let u = (turn - turn.rounded(.down)) * life
            let f = 1 - u / life
            let x = 1325 + grain(n + lap * 17, 6) * 70 + (-10 + grain(n + lap * 17, 7) * 20) * u + sin(t * 8 + Double(n)) * 3
            let y = 735 - (60 + grain(n + lap * 17, 8) * 60) * u
            context.fill(Path(CGRect(x: x, y: y, width: 2.2, height: 2.2)), with: .color(ink(255, 120 + 100 * f, 50, f)))
        }
    }

    /// The thief tosses a coin. Somebody's.
    private func coin(_ context: inout GraphicsContext) {
        let t = motion.time
        let u = t.truncatingRemainder(dividingBy: 3.7)
        let y = 778 - 190 * u + 180 * u * u
        guard u < 1.08, y < 784 else { return }
        let half = abs(sin(t * 16)) * 4.5 + 0.6
        let face = Path(ellipseIn: CGRect(x: 418 + 4 * u - half, y: y - 4.6, width: half * 2, height: 9.2))
        context.fill(face, with: .color(ink(255, 210, 74)))
        context.stroke(face, with: .color(ink(58, 34, 5)), lineWidth: 1)
    }
}

// MARK: - What he has drunk

/// The hall as the hero sees it with Grotmund's drink in him: the beer rocks it and turns its
/// edges blue, the blood beats in his eyes. The water is in the hall itself (`isSober`).
struct TavernDaze: ViewModifier {
    let drink: TavernDrink?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOver = false

    private var mugs: Double { Double(drink?.mugs ?? 0) }
    /// Wide enough for its corners never to show as it rocks.
    private var zoom: CGFloat { reduceMotion ? 1 : 1 + 0.013 * CGFloat(mugs) }
    private var tilt: Angle { .degrees(reduceMotion ? 0 : (isOver ? 0.25 : -0.25) * mugs) }

    func body(content: Content) -> some View {
        content
            .scaleEffect(zoom)
            .rotationEffect(tilt)
            .overlay {
                if mugs > 0 {
                    edge(DarkFantasyTheme.classMage, 0.18 * mugs)
                } else if drink == .blood {
                    edge(DarkFantasyTheme.bgAbyss, isOver ? 0.85 : 0.35)
                }
            }
            .task(id: drink) {
                isOver = false
                guard !reduceMotion, mugs > 0 || drink == .blood else { return }
                // After the hall has been laid out: its first layout must not swing too.
                try? await Task.sleep(for: .milliseconds(400))
                guard !Task.isCancelled else { return }
                withAnimation(.easeInOut(duration: drink == .blood ? 0.62 : 2.4).repeatForever(autoreverses: true)) { isOver = true }
            }
    }

    private func edge(_ color: Color, _ strength: Double) -> some View {
        RadialGradient(colors: [.clear, .clear, color.opacity(strength)], center: .center, startRadius: 60, endRadius: 520)
            .ignoresSafeArea()
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
