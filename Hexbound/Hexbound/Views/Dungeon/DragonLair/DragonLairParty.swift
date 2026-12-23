import SwiftUI

// MARK: - The four

extension LairScript.Hero {
    var characterClass: CharacterClass {
        switch self {
        case .guardian: return .tank
        case .warrior: return .warrior
        case .warlock: return .mage
        case .assassin: return .rogue
        }
    }

    var sprite: String { "lair-hero-" + characterClass.rawValue }
    var strikeSprite: String { sprite + "-strike" }

    /// Their dice wear the game's own skins.
    fileprivate var dieSkin: String {
        switch self {
        case .guardian: return "dice-skin-frostbound-guard"
        case .warrior: return "dice-skin-bone-carver-attack"
        case .warlock: return "dice-skin-void-shard-attack"
        case .assassin: return "dice-skin-obsidian-vein-attack"
        }
    }

    /// The class runes on the six faces.
    fileprivate var marks: [String] {
        let names: [String]
        switch self {
        case .guardian: names = ["ram", "thorns", "thorns", "ram", "ram", "thorns"]
        case .warrior: names = ["blade", "wrath", "endurance", "mail", "blade", "wrath"]
        case .warlock: names = ["mana", "mirror", "flow", "mirror", "mana", "flow"]
        case .assassin: names = ["dagger", "bloodletting", "riposte", "vanish", "dagger", "riposte"]
        }
        return names.map { "lair-mark-\(characterClass.rawValue)-\($0)" }
    }

    fileprivate var light: Color {
        switch self {
        case .guardian: return DarkFantasyTheme.lairGuardian
        case .warrior: return DarkFantasyTheme.lairWarrior
        case .warlock: return DarkFantasyTheme.lairWarlock
        case .assassin: return DarkFantasyTheme.lairAssassin
        }
    }

    /// Where the die hangs before the throw.
    fileprivate var hand: CGPoint {
        switch self {
        case .guardian: return CGPoint(x: 178, y: 536)
        case .warrior: return CGPoint(x: 92, y: 548)
        case .warlock: return CGPoint(x: 262, y: 556)
        case .assassin: return CGPoint(x: 330, y: 556)
        }
    }
}

// MARK: - The fight

/// The party in front of the dragon and everything that flies between them.
/// Draws in the 402 × 874 points of the canvas "Hexbound — логово дракона";
/// `DragonLairView` scales it to the phone. No state: a frame is a function of
/// the clock.
struct DragonLairParty {
    let time: Double
    let roar: Double
    let isStill: Bool

    private var beat: Double { isStill ? -1 : (LairScript.beat(at: time) ?? -1) }

    func draw(in context: inout GraphicsContext) {
        if !isStill { drawAir(context) }
        guard isStill || time >= LairScript.partyAt else { return }
        let arrived = isStill ? 1 : LairScript.ease(LairScript.partyAt, 5.5, time)
        drawGround(context, opacity: arrived)
        for figure in figures() { draw(figure, arrived: arrived, in: context) }
        guard !isStill else { return }
        drawShield(context)
        guard beat >= 0 else { return }
        for (index, die) in LairScript.throwList.enumerated() { draw(die, index: index, in: context) }
    }

    // MARK: Figures

    private struct Figure {
        let hero: LairScript.Hero
        let isStriking: Bool
        let feet: CGPoint
        let ground: CGFloat
        let facesLeft: Bool
        var lean: Double = 0
    }

    /// The lunge as a hero lets go of a die, 0…1.
    private func lunge(_ hero: LairScript.Hero) -> Double {
        for die in LairScript.throwList where die.hero == hero {
            let since = beat - die.release + 0.1
            if since >= 0, since < 0.5 { return sin(.pi * since / 0.5) }
        }
        return 0
    }

    private func isRaising(_ hero: LairScript.Hero) -> Bool {
        LairScript.throwList.contains { $0.hero == hero && beat >= $0.raise && beat < $0.release }
    }

    private func figures() -> [Figure] {
        let braced = max(roar, beat > 4.6 && beat < 7 ? 1 : 0)
        let warrior = lunge(.warrior), assassin = lunge(.assassin)
        let warlock = lunge(.warlock), guardian = lunge(.guardian)
        // While he breathes the others crowd in behind the shield.
        let crowd = braced * (1 - max(warrior, assassin))
        func sway(_ phase: Double) -> Double { isStill ? 0 : sin(time * 3.1 + phase) * 1.1 }
        let tremble = braced > 0.3 ? 3 + sin(time * 40) * roar * 1.4 : 0

        return [
            Figure(hero: .warlock, isStriking: warlock > 0 || isRaising(.warlock),
                   feet: CGPoint(x: 266 - crowd * 34, y: 668 - warlock * 8 + sway(2)),
                   ground: 666, facesLeft: true),
            Figure(hero: .warrior, isStriking: warrior > 0 || isRaising(.warrior),
                   feet: CGPoint(x: 82 + warrior * 26 + crowd * 34, y: 662 - warrior * 30 + sway(0)),
                   ground: 660, facesLeft: false, lean: warrior * 0.2),
            Figure(hero: .assassin, isStriking: assassin > 0,
                   feet: CGPoint(x: 338 - assassin * 34 - crowd * 40, y: 656 - assassin * 44 + sway(4)),
                   ground: 654, facesLeft: true, lean: -assassin * 0.2),
            Figure(hero: .guardian, isStriking: braced > 0.3 || guardian > 0,
                   feet: CGPoint(x: 178, y: 648 - guardian * 10 + sway(1) + tremble),
                   ground: 646, facesLeft: false),
        ]
    }

    private func draw(_ figure: Figure, arrived: Double, in context: GraphicsContext) {
        let rise = (1 - arrived) * 210
        let shadow = CGRect(x: figure.feet.x - 34, y: figure.ground + rise - 8, width: 68, height: 16)
        context.fill(Path(ellipseIn: shadow), with: .color(DarkFantasyTheme.lairShade.opacity(0.55)))
        var layer = context
        layer.translateBy(x: figure.feet.x, y: figure.feet.y + rise)
        layer.scaleBy(x: figure.facesLeft ? -1 : 1, y: 1)
        layer.rotate(by: .radians(figure.lean))
        let name = figure.isStriking ? figure.hero.strikeSprite : figure.hero.sprite
        // The cell is 136 × 120 with the feet at 68, 117.6.
        layer.draw(layer.resolve(Image(name)), in: CGRect(x: -68, y: -117.6, width: 136, height: 120))
    }

    /// Darkness under the four, or they drown in the bones.
    private func drawGround(_ context: GraphicsContext, opacity: Double) {
        var layer = context
        layer.opacity = opacity
        layer.translateBy(x: 201, y: 622)
        layer.scaleBy(x: 1, y: 0.42)
        let shade = DarkFantasyTheme.lairShade
        layer.fill(
            Path(CGRect(x: -230, y: -230, width: 460, height: 460)),
            with: .radialGradient(
                Gradient(stops: [
                    .init(color: shade.opacity(0.74), location: 0),
                    .init(color: shade.opacity(0.5), location: 0.6),
                    .init(color: shade.opacity(0), location: 1),
                ]),
                center: .zero, startRadius: 40, endRadius: 230
            )
        )
    }

    // MARK: The shield

    /// The Guardian's own die holds the shield up; the breath splits on it.
    private func drawShield(_ context: GraphicsContext) {
        var lit = context
        lit.blendMode = .plusLighter
        if roar > 0.05 {
            glow(lit, at: CGPoint(x: 170, y: 552), radius: 90, color: DarkFantasyTheme.lairHex, opacity: roar * 0.5)
            for ring in 0..<3 {
                let radius = 80 + Double(ring) * 3 + sin(time * 50 + Double(ring)) * 1.5
                var arc = Path()
                arc.addArc(center: CGPoint(x: 176, y: 616), radius: radius,
                           startAngle: .degrees(201.6), endAngle: .degrees(338.4), clockwise: false)
                let color = ring == 0 ? DarkFantasyTheme.lairSpark : DarkFantasyTheme.lairHex
                lit.opacity = roar * (0.75 - Double(ring) * 0.2)
                lit.stroke(arc, with: .color(color),
                           style: StrokeStyle(lineWidth: ring == 0 ? 2.2 : CGFloat(5 + ring * 3), lineCap: .round))
            }
            for index in 0..<12 {
                let side: Double = index.isMultiple(of: 2) ? -1 : 1
                let p = (time * 2.6 + Double(index) * 0.37).truncatingRemainder(dividingBy: 1)
                let from = CGPoint(x: 176 + side * (34 + p * 160), y: 548 + p * p * 90)
                lit.opacity = roar * (1 - p) * 0.8
                line(lit, from: from, to: CGPoint(x: from.x + side * 16, y: from.y + 4 + p * 14),
                     width: 2, color: DarkFantasyTheme.lairSpark)
            }
        }
        guard beat > 4.5, beat < 7 else { return }
        let grown = LairScript.ease(4.5, 4.9, beat) * (1 - LairScript.ease(6.7, 7, beat))
        let center = CGPoint(x: 176, y: 544)
        lit.opacity = 1
        glow(lit, at: center, radius: 84, color: DarkFantasyTheme.lairGuardian, opacity: grown * 0.8)
        drawDie(context, hero: .guardian, at: center, side: 54 * grown,
                turn: Turn(x: 0.5 + sin(time * 1.6) * 0.25, y: time * 1.9, z: 0), glow: grown, opacity: 1)
    }

    // MARK: A throw

    private func draw(_ die: LairScript.Throw, index: Int, in context: GraphicsContext) {
        guard beat >= die.raise, beat < die.land + 1.5 else { return }
        var lit = context
        lit.blendMode = .plusLighter
        let color = die.hero.light
        let seed = Double(index)
        let hand = die.hero.hand

        if beat < die.release {
            // Raised: it spins up and the runes catch fire.
            let p = (beat - die.raise) / (die.release - die.raise)
            let spin = p * p * 9
            let at = CGPoint(x: hand.x, y: hand.y + 26 * (1 - LairScript.ease(0, 0.6, p)))
            glow(lit, at: at, radius: 40 + 40 * p, color: color, opacity: 0.35 + 0.55 * p)
            drawDie(context, hero: die.hero, at: at, side: 50 * LairScript.ease(0, 0.35, p),
                    turn: Turn(x: 0.6 + spin, y: seed + spin * 1.3, z: 0.2), glow: 0.4 + p * 0.6, opacity: 1)
            return
        }
        if beat < die.land {
            let p = (beat - die.release) / (die.land - die.release)
            func path(_ v: Double) -> CGPoint {
                CGPoint(x: hand.x + (die.target.x - hand.x) * v,
                        y: hand.y + (die.target.y - hand.y) * v - sin(.pi * v) * 46)
            }
            for step in stride(from: 7, to: 0, by: -1) {
                let back = Double(step)
                glow(lit, at: path(max(0, p - back * 0.075)), radius: 46 - back * 3.6,
                     color: color, opacity: 0.8 - back * 0.09)
            }
            drawDie(context, hero: die.hero, at: path(p), side: 50 - p * 4,
                    turn: Turn(x: 9.6 + p * 9, y: seed + 12 + p * 11, z: p * 3), glow: 1, opacity: 1)
            return
        }
        let since = beat - die.land
        drawBurst(lit, die: die, index: index, since: since)
        drawTumble(context, die: die, index: index, since: since)
    }

    /// It lands: the rune burns into him.
    private func drawBurst(_ lit: GraphicsContext, die: LairScript.Throw, index: Int, since: Double) {
        let left = 1 - since / 0.55
        guard left > 0 else { return }
        let at = die.target
        glow(lit, at: at, radius: 80 + since * 170, color: die.hero.light, opacity: left)
        glow(lit, at: at, radius: 26, color: DarkFantasyTheme.lairSpark, opacity: max(0, 1 - since / 0.16))
        var layer = lit
        layer.opacity = left
        let side = 120 + since * 130
        let mark = die.hero.marks[index % 4]
        layer.draw(layer.resolve(Image(mark)), in: CGRect(x: at.x - side / 2, y: at.y - side / 2, width: side, height: side))
        for spark in 0..<14 {
            let angle = Double(spark) * 0.449 + Double(index)
            let reach = 14 + since * (120 + Double(spark % 3) * 60)
            let fall = since * since * 120
            let from = CGPoint(x: at.x + cos(angle) * reach, y: at.y + sin(angle) * reach + fall)
            let to = CGPoint(x: at.x + cos(angle) * (reach + 12), y: at.y + sin(angle) * (reach + 12) + fall)
            line(layer, from: from, to: to, width: 2.4 * left + 0.4, color: die.hero.light)
        }
    }

    /// And the die rolls down the mound.
    private func drawTumble(_ context: GraphicsContext, die: LairScript.Throw, index: Int, since: Double) {
        let side: Double = die.target.x < 201 ? -1 : 1
        let floor = 604 + Double(index % 3) * 10
        let gravity = 620.0
        let bounce = 0.34
        let fall = (2 * (floor - die.target.y) / gravity).squareRoot()
        let y: Double
        if since < fall {
            y = die.target.y + gravity * since * since / 2
        } else if since < fall + bounce {
            y = floor - sin(.pi * (since - fall) / bounce) * 22
        } else {
            y = floor
        }
        // It keeps the face it lands on.
        let rolled = min(since, fall + bounce)
        let opacity = 1 - LairScript.ease(1.1, 1.5, since)
        let turn = Turn(x: 18 + rolled * 9, y: Double(index) + rolled * 7 * side, z: rolled * 4)
        drawDie(context, hero: die.hero, at: CGPoint(x: die.target.x + side * rolled * 58, y: y), side: 44,
                turn: turn, glow: 0.45, opacity: opacity)
    }

    // MARK: The die

    private struct Turn {
        let x: Double
        let y: Double
        let z: Double

        func apply(_ v: SIMD3<Double>) -> SIMD3<Double> {
            let y1 = v.y * cos(x) - v.z * sin(x)
            let z1 = v.y * sin(x) + v.z * cos(x)
            let x2 = v.x * cos(y) + z1 * sin(y)
            let z2 = z1 * cos(y) - v.x * sin(y)
            return SIMD3(x2 * cos(z) - y1 * sin(z), x2 * sin(z) + y1 * cos(z), z2)
        }
    }

    /// Outward normal, then the face's own right and down.
    private static let faces: [(SIMD3<Double>, SIMD3<Double>, SIMD3<Double>)] = [
        (SIMD3(0, 0, 1), SIMD3(1, 0, 0), SIMD3(0, 1, 0)),
        (SIMD3(0, 0, -1), SIMD3(-1, 0, 0), SIMD3(0, 1, 0)),
        (SIMD3(1, 0, 0), SIMD3(0, 0, -1), SIMD3(0, 1, 0)),
        (SIMD3(-1, 0, 0), SIMD3(0, 0, 1), SIMD3(0, 1, 0)),
        (SIMD3(0, 1, 0), SIMD3(1, 0, 0), SIMD3(0, 0, -1)),
        (SIMD3(0, -1, 0), SIMD3(1, 0, 0), SIMD3(0, 0, 1)),
    ]

    /// A real cube seen straight on: up to three faces, each one a sheared copy
    /// of the skin with its rune.
    private func drawDie(_ context: GraphicsContext, hero: LairScript.Hero, at center: CGPoint, side: Double,
                         turn: Turn, glow: Double, opacity: Double) {
        guard side > 2, opacity > 0 else { return }
        let half = side / 2
        let face = CGRect(x: 0, y: 0, width: 128, height: 128)
        let skin = context.resolve(Image(hero.dieSkin))
        for (index, axes) in Self.faces.enumerated() {
            let n = turn.apply(axes.0)
            guard n.z > 0.02 else { continue }
            let u = turn.apply(axes.1)
            let v = turn.apply(axes.2)
            let unit = half / 64
            var layer = context
            layer.opacity = opacity
            layer.concatenate(CGAffineTransform(
                a: u.x * unit, b: u.y * unit, c: v.x * unit, d: v.y * unit,
                tx: center.x + (n.x - u.x - v.x) * half,
                ty: center.y + (n.y - u.y - v.y) * half
            ))
            let solid = Path(face.insetBy(dx: 1, dy: 1))
            layer.fill(solid, with: .color(DarkFantasyTheme.lairShade))
            layer.draw(skin, in: face)
            let mark = layer.resolve(Image(hero.marks[index]))
            layer.draw(mark, in: face)
            // Lit from the upper left, like all the art.
            let light = max(0, -0.45 * n.x - 0.65 * n.y + 0.62 * n.z)
            layer.fill(solid, with: .color(DarkFantasyTheme.lairShade.opacity(max(0, 0.5 - light * 0.62))))
            layer.blendMode = .plusLighter
            layer.opacity = opacity * glow
            layer.draw(mark, in: face)
        }
    }

    // MARK: Air

    /// Ash from the ceiling, and sparks from his throat.
    private func drawAir(_ context: GraphicsContext) {
        for index in 0..<40 {
            let seed = Double(index)
            let life = 34 + (seed * 7.3).truncatingRemainder(dividingBy: 22)
            let p = (time / life + seed * 0.137).truncatingRemainder(dividingBy: 1)
            let x = (seed * 71.7).truncatingRemainder(dividingBy: 402) + sin(time * 0.5 + seed) * 12
            let radius = 0.8 + (seed * 0.61).truncatingRemainder(dividingBy: 1.6)
            let dot = CGRect(x: x - radius, y: p * 890 - 8 - radius, width: radius * 2, height: radius * 2)
            context.fill(Path(ellipseIn: dot), with: .color(DarkFantasyTheme.lairAsh.opacity(0.4)))
        }
        guard time > LairScript.roarAt else { return }
        var lit = context
        lit.blendMode = .plusLighter
        for index in 0..<46 {
            let seed = Double(index)
            let life = 0.6 + (seed * 0.23).truncatingRemainder(dividingBy: 0.7)
            let p = (time / life + seed * 0.317).truncatingRemainder(dividingBy: 1)
            // Down and out with the breath; a few rise on their own.
            let isRising = index < 6
            let strength = isRising ? 0.8 : roar
            guard strength > 0.05 else { continue }
            let angle = ((seed * 0.619).truncatingRemainder(dividingBy: 1) - 0.5) * 2.3
            let down: Double = isRising ? -1 : 1
            let reach = isRising ? p * 46 : p * (180 + (seed * 53).truncatingRemainder(dividingBy: 260))
            let from = CGPoint(x: 201 + sin(angle) * (40 + reach), y: 462 + down * cos(angle) * (34 + reach))
            let length = isRising ? 3.0 : 12.0
            lit.opacity = strength * min(1, p * 6) * (1 - p)
            line(lit, from: from,
                 to: CGPoint(x: from.x + sin(angle) * length, y: from.y + down * cos(angle) * length),
                 width: 1.4, color: DarkFantasyTheme.lairSpark)
        }
    }

    // MARK: Strokes

    private func glow(_ context: GraphicsContext, at center: CGPoint, radius: Double, color: Color, opacity: Double) {
        guard opacity > 0.01, radius > 1 else { return }
        let rect = CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
        context.fill(
            Path(ellipseIn: rect),
            with: .radialGradient(Gradient(colors: [color.opacity(min(1, opacity)), color.opacity(0)]),
                                  center: center, startRadius: 0, endRadius: radius)
        )
    }

    private func line(_ context: GraphicsContext, from: CGPoint, to: CGPoint, width: Double, color: Color) {
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        context.stroke(path, with: .color(color), style: StrokeStyle(lineWidth: width, lineCap: .round))
    }
}
