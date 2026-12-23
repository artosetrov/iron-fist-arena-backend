import SwiftUI

/// The storm the Fate Dragon brings (Art, 2026-12-22: "молнии, ветер, искры"):
/// bolts behind him, wind streaks, stone chips and violet arcs off his landing.
/// Pure functions of time, like the rest of `FateDeckScene`.
struct FateStorm {
    let t: Double
    let idle: Double
    let size: CGSize

    private struct Strike {
        let at: Double, x: Double, reach: Double, power: Double
    }

    /// On the story's beats: he comes, he lands (two at once), the server's
    /// answer, the fire, the leap.
    private static let strikes: [Strike] = [
        Strike(at: 0.25, x: 0.24, reach: 0.50, power: 0.8), Strike(at: 0.95, x: 0.80, reach: 0.56, power: 0.8),
        Strike(at: 2.27, x: 0.11, reach: 0.62, power: 1), Strike(at: 2.33, x: 0.90, reach: 0.60, power: 1),
        Strike(at: 4.35, x: 0.86, reach: 0.44, power: 0.6), Strike(at: 5.75, x: 0.14, reach: 0.48, power: 0.7),
        Strike(at: 7.02, x: 0.88, reach: 0.60, power: 1), Strike(at: 8.40, x: 0.10, reach: 0.52, power: 0.7),
        Strike(at: 10.45, x: 0.18, reach: 0.60, power: 0.9), Strike(at: 10.60, x: 0.78, reach: 0.58, power: 1),
    ]

    /// Two blinks and a fade.
    private static func blink(_ age: Double) -> Double {
        guard age >= 0, age < 0.55 else { return 0 }
        if age < 0.05 { return 1 }
        if age < 0.09 { return 0.25 }
        return pow(1 - (age - 0.09) / 0.46, 2) * 0.9
    }

    /// Strikes burning right now, with the seed that shapes each bolt.
    private var burning: [(strike: Strike, seed: Int, light: Double)] {
        var list: [(strike: Strike, seed: Int, light: Double)] = []
        for (i, strike) in Self.strikes.enumerated() {
            let light = Self.blink(t - strike.at) * strike.power
            if light > 0.01 { list.append((strike, i, light)) }
        }
        // While the story stands still the storm goes on.
        if t == FateDeck.hold {
            let turn = Int(idle / 2.3)
            let strike = Strike(at: 0, x: turn.isMultiple(of: 2) ? 0.12 : 0.87,
                                reach: 0.45 + 0.15 * GateRift.hash(turn, 61), power: 0.7)
            let light = Self.blink(idle - Double(turn) * 2.3) * strike.power
            if light > 0.01 { list.append((strike, 20 + turn, light)) }
        }
        return list
    }

    /// 0…1, how lit the whole scene is.
    var flash: Double { min(1, burning.map(\.light).max() ?? 0) }

    /// How hard the wind blows: always a little, a gale when he lands and leaps.
    static func wind(_ t: Double) -> Double {
        let landing = FateDeck.ramp(t, 1.6, 2.3) * (1 - FateDeck.ramp(t, 2.8, 4.6))
        let leap = FateDeck.ramp(t, 10.4, 10.7) * (1 - FateDeck.ramp(t, 11.6, 13.0))
        return 0.22 + 0.78 * max(landing, leap)
    }

    // MARK: Bolts

    func drawBolts(_ ctx: inout GraphicsContext) {
        for bolt in burning {
            let trunk = Self.path(seed: bolt.seed, x: bolt.strike.x, reach: bolt.strike.reach, size: size)
            stroke(&ctx, points: trunk, width: 3.4, light: bolt.light)
            for b in 0..<3 {
                let from = 3 + Int(GateRift.hash(bolt.seed * 7 + b, 63) * 8)
                let side: Double = GateRift.hash(bolt.seed * 7 + b, 64) > 0.5 ? 1 : -1
                var p = trunk[from]
                var limb = [p]
                for k in 0..<5 {
                    let h = GateRift.hash(bolt.seed * 31 + b * 7 + k, 65)
                    p = CGPoint(x: p.x + CGFloat(side * (6 + 16 * h)), y: p.y + CGFloat(10 + 14 * (1 - h)))
                    limb.append(p)
                }
                stroke(&ctx, points: limb, width: 1.7, light: bolt.light * 0.8)
            }
        }
    }

    private static func path(seed: Int, x: Double, reach: Double, size: CGSize) -> [CGPoint] {
        var points: [CGPoint] = []
        var drift: Double = 0
        for k in 0...14 {
            let h = GateRift.hash(seed * 17 + k, 62) - 0.5
            drift += h * 46
            drift *= 0.86
            let fall: CGFloat = size.height * CGFloat(reach) + 12
            let px: CGFloat = size.width * CGFloat(x) + CGFloat(drift)
            points.append(CGPoint(x: px, y: fall * CGFloat(k) / 14 - 12))
        }
        return points
    }

    /// Halo, colour, white core; each limb thins out towards its tip.
    private func stroke(_ ctx: inout GraphicsContext, points: [CGPoint], width: CGFloat, light: Double) {
        let last = CGFloat(points.count - 1)
        for pass in 0..<3 {
            let wide: CGFloat = [5.5, 2.4, 1][pass]
            let color = [DarkFantasyTheme.fateViolet.opacity(0.16 * light), DarkFantasyTheme.fateViolet.opacity(0.55 * light),
                         DarkFantasyTheme.gateSealLight.opacity(light)][pass]
            for k in 1..<points.count {
                var piece = Path()
                piece.move(to: points[k - 1])
                piece.addLine(to: points[k])
                let taper = 1 - 0.7 * CGFloat(k) / last
                ctx.stroke(piece, with: .color(color), style: StrokeStyle(lineWidth: width * wide * taper, lineCap: .round))
            }
        }
    }

    // MARK: Wind

    /// Long thin gusts racing across, bent a little; they only show when it blows.
    func drawWind(_ ctx: inout GraphicsContext) {
        let force = Self.wind(t)
        for i in 0..<22 {
            let h1 = GateRift.hash(i, 71), h2 = GateRift.hash(i, 72), h3 = GateRift.hash(i, 73)
            let period: Double = 0.8 + h1 * 0.9
            let k = (idle / period + h2).truncatingRemainder(dividingBy: 1)
            let turn = Int(idle / period + h2)
            let lane = GateRift.hash(i * 13 + turn, 74)
            let strength: Double = 0.05 + 0.34 * force * force
            let alpha: Double = sin(k * .pi) * strength * (0.5 + 0.5 * h3)
            guard alpha > 0.015 else { continue }
            let head: Double = -0.35 + k * 1.9
            let length: Double = 0.22 + 0.4 * h3 * force
            var line = Path()
            for s in 0...8 {
                let u: Double = head - length * Double(s) / 8
                let bend: Double = 0.018 * sin(u * 7 + Double(i))
                let y: Double = lane * 0.86 + 0.05 + bend
                let p = CGPoint(x: size.width * CGFloat(u), y: size.height * CGFloat(y))
                if s == 0 { line.move(to: p) } else { line.addLine(to: p) }
            }
            let start = CGPoint(x: size.width * CGFloat(head), y: 0)
            let end = CGPoint(x: size.width * CGFloat(head - length), y: 0)
            ctx.stroke(line, with: .linearGradient(
                Gradient(colors: [DarkFantasyTheme.gateSealLight.opacity(alpha), DarkFantasyTheme.fateViolet.opacity(0)]),
                startPoint: start, endPoint: end
            ), style: StrokeStyle(lineWidth: 0.8 + 1.4 * CGFloat(h1), lineCap: .round))
        }
    }

    /// Embers torn along by the wind, each with a tail.
    func drawSparks(_ ctx: inout GraphicsContext) {
        let force = Self.wind(t)
        for i in 0..<64 {
            let h1 = GateRift.hash(i, 81), h2 = GateRift.hash(i, 82), h3 = GateRift.hash(i, 83)
            let period: Double = 1.5 + h1 * 1.8
            let k = (idle / period + h2).truncatingRemainder(dividingBy: 1)
            let turn = Int(idle / period + h2)
            let lane = GateRift.hash(i * 11 + turn, 84)
            guard h3 < 0.35 + 0.65 * force else { continue }
            let alpha: Double = sin(k * .pi) * (0.25 + 0.75 * force)
            guard alpha > 0.03 else { continue }
            let x: Double = -0.1 + k * 1.25
            let sway: Double = 0.02 * sin(k * 14 + Double(i))
            let y: Double = 0.2 + lane * 0.75 - k * 0.28 + sway
            let head = CGPoint(x: size.width * CGFloat(x), y: size.height * CGFloat(y))
            let trail: Double = 5 + 20 * force * (0.4 + h1)
            let tail = CGPoint(x: head.x - CGFloat(trail), y: head.y + CGFloat(2 + 5 * force))
            tailed(&ctx, head: head, tail: tail, width: 0.9 + 1.5 * CGFloat(h1), alpha: alpha, core: DarkFantasyTheme.gateEmber)
        }
    }

    private func tailed(_ ctx: inout GraphicsContext, head: CGPoint, tail: CGPoint, width: CGFloat, alpha: Double, core: Color) {
        var line = Path()
        line.move(to: head)
        line.addLine(to: tail)
        ctx.stroke(line, with: .linearGradient(Gradient(colors: [core.opacity(alpha), core.opacity(0)]),
                                               startPoint: head, endPoint: tail),
                   style: StrokeStyle(lineWidth: width, lineCap: .round))
        let r = width * 0.75
        ctx.fill(Path(ellipseIn: CGRect(x: head.x - r, y: head.y - r, width: r * 2, height: r * 2)),
                 with: .color(DarkFantasyTheme.gateSealLight.opacity(alpha)))
    }

    // MARK: Landing

    /// Stone and sparks thrown from under his feet; `ground` is where they stand.
    func drawImpact(_ ctx: inout GraphicsContext, ground: CGPoint) {
        let age = t - FateDragon.lands
        guard age > 0, age < 1.6 else { return }

        // The blow runs out along the flagstones.
        let ring = FateDeck.easeOut(min(1, age / 0.55))
        if ring < 1 {
            let w = size.width * CGFloat(0.35 + 0.95 * ring)
            let box = CGRect(x: ground.x - w / 2, y: ground.y - w * 0.09, width: w, height: w * 0.18)
            ctx.stroke(Path(ellipseIn: box), with: .color(DarkFantasyTheme.gateSealLight.opacity(0.7 * (1 - ring))),
                       lineWidth: 5 * CGFloat(1 - ring) + 0.5)
        }
        for i in 0..<90 {
            let h1 = GateRift.hash(i, 91), h2 = GateRift.hash(i, 92), h3 = GateRift.hash(i, 93)
            let life: Double = 0.5 + h1 * 1.1
            let k = age / life
            guard k < 1 else { continue }
            let foot: Double = i.isMultiple(of: 2) ? -1 : 1
            let angle: Double = -.pi / 2 + (h2 - 0.5) * 2.5
            let speed: Double = 150 + 330 * h3
            func place(_ s: Double) -> CGPoint {
                let dx: Double = cos(angle) * speed * s
                let dy: Double = sin(angle) * speed * s + 520 * s * s
                let from: CGFloat = ground.x + CGFloat(foot * 0.24) * size.width
                return CGPoint(x: from + CGFloat(dx), y: ground.y + CGFloat(dy))
            }
            let head = place(age)
            let tail = place(max(0, age - 0.045))
            let violet = i.isMultiple(of: 3)
            tailed(&ctx, head: head, tail: tail, width: 1 + 1.8 * CGFloat(h1), alpha: 1 - k * k,
                   core: violet ? DarkFantasyTheme.fateViolet : DarkFantasyTheme.gateEmber)
        }
    }

    /// Chips of the parapet, tumbling: drawn solid, not as light.
    func drawChips(_ ctx: inout GraphicsContext, ground: CGPoint) {
        let age = t - FateDragon.lands
        guard age > 0, age < 1.5 else { return }
        for i in 0..<34 {
            let h1 = GateRift.hash(i, 95), h2 = GateRift.hash(i, 96), h3 = GateRift.hash(i, 97)
            let side: Double = i.isMultiple(of: 2) ? -1 : 1
            let vx: Double = side * (60 + 210 * h1)
            let vy: Double = -(160 + 300 * h2)
            let from: CGFloat = ground.x + CGFloat(side * (0.10 + 0.25 * h3)) * size.width
            let drop: Double = vy * age + 620 * age * age
            let p = CGPoint(x: from + CGFloat(vx * age), y: ground.y + CGFloat(drop))
            let r = CGFloat(2 + 6 * h3)
            let spin: Double = age * (6 + 10 * h1) * side
            var chip = Path()
            for c in 0..<4 {
                let uneven: Double = (GateRift.hash(i * 5 + c, 98) - 0.5) * 0.9
                let a: Double = spin + Double(c) * Double.pi / 2 + uneven
                let q = CGPoint(x: p.x + r * CGFloat(cos(a)), y: p.y + r * 0.8 * CGFloat(sin(a)))
                if c == 0 { chip.move(to: q) } else { chip.addLine(to: q) }
            }
            chip.closeSubpath()
            let gone = 1 - FateDeck.ramp(age, 1.0, 1.5)
            ctx.fill(chip, with: .color(DarkFantasyTheme.textTertiary.opacity(gone)))
            ctx.stroke(chip, with: .color(DarkFantasyTheme.bgAbyss.opacity(gone)), lineWidth: 1.2)
        }
    }
}
