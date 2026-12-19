import SwiftUI

// MARK: - A hero in the slate
//
// Every nine seconds a hero presses out of the crest's slate, behind the
// wordmark, as if trying to break free (2026-12-19, Art: "now and then the
// heroes' avatars behind the letters, as if they want to break out"). The
// portrait is turned to carved stone (`crestStone`, `crestRelief` in
// HexboundCrest.metal), lit violet from behind, and swells toward the viewer
// (`crestBulge`) while cracks run out through the plate; it strains three
// times, the crest trembles, then the stone takes it back.
//
// The portraits are the bundled paid skins: they sit on one grid (eye line
// 0.375 of the canvas, `scripts/avatar_grid.py`), so one placement fits all.
// Every layer is masked to the plate's hexagonal window on its own, so the
// overlay and the light blend with the plate under them.
//
// Timeline of one visit (seconds into the cycle):
//  0.0–1.4  surfaces in the stone
//  1.4–3.0  pushes out, the cracks run, the light grows
//  3.0–4.0  strains three times, the crest trembles at each heave
//  4.0–5.2  sinks back, the cracks close
//  5.2–9.0  only the slate

struct CrestSoul: View {
    /// Crest width; the soul is placed in the crest's box.
    let width: CGFloat
    /// Seconds on the soul's clock; nothing shows before 0.
    let time: Double

    struct Beat {
        let skin: String
        /// How much of the hero is in the stone (0…1).
        let presence: Double
        /// How hard he strains outward (0…1).
        let push: Double
        /// How far the cracks have run (0…1).
        let run: Double
        /// Violet light behind him and in the cracks (0…1).
        let glow: Double
        /// Which visit this is: picks the cracks.
        let visit: Int
    }

    static let cycle: Double = 9

    /// The skins that visit, in a new order every launch.
    private static let order: [String] = [
        "demon_f_hellfire_empress", "skeleton_f_lich_queen", "orc_m_iron_khan",
        "human_m_storm_magus", "dogfolk_m_bear_berserker", "skeleton_m_dread_champion",
        "demon_m_soul_broker", "orc_f_storm_mother", "human_f_velvet_mask",
        "dogfolk_f_tigress_blade", "demon_f_ashen_valkyrie", "skeleton_f_ossuary_saint",
        "dogfolk_m_croc_warlord", "human_m_archmage", "orc_m_bloodlord",
        "demon_m_inferno_lord", "skeleton_m_bone_king", "dogfolk_m_wolf_lord",
        "human_f_valkyrie", "orc_f_war_queen"
    ].shuffled()

    /// The state of the visit at `t`, or nil while the slate is empty.
    static func beat(at t: Double) -> Beat? {
        guard t >= 0 else { return nil }
        let visit = Int(t / cycle)
        let s = t - Double(visit) * cycle
        guard s < 5.2 else { return nil }

        var presence = 1.0, push = 0.0, run = 0.0, glow = 0.0
        switch s {
        case ..<1.4:
            let k = ease(s / 1.4)
            presence = k
            push = 0.15 * k
            glow = 0.2 * k
        case ..<3.0:
            let k = ease((s - 1.4) / 1.6)
            push = 0.15 + 0.85 * k
            run = k
            glow = 0.2 + 0.8 * k
        case ..<4.0:
            // Three heaves: he sags back a little and throws himself at the stone again.
            let sag = abs(sin((s - 3.0) * .pi * 3))
            push = 1 - 0.2 * sag
            run = 1
            glow = 1 - 0.25 * sag
        default:
            let k = ease((s - 4.0) / 1.2)
            presence = 1 - k
            push = 1 - k
            run = 1
            glow = 1 - k
        }
        return Beat(
            skin: order[visit % order.count],
            presence: presence, push: push, run: run, glow: glow, visit: visit
        )
    }

    /// The crest trembles while a hero throws his weight at the stone.
    static func shake(at t: Double) -> CGSize {
        guard let b = beat(at: t), b.push > 0.85 else { return .zero }
        let a = 1.4 * (b.push - 0.85) / 0.15
        return CGSize(width: a * sin(t * 83), height: a * 0.6 * cos(t * 61))
    }

    private static func ease(_ x: Double) -> Double {
        let k = min(max(x, 0), 1)
        return k * k * (3 - 2 * k)
    }

    // MARK: Placement (crest widths)

    private enum Place {
        /// Side of the square portrait.
        static let side: CGFloat = 0.80
        /// Where the hero's eyes sit: just over the middle letters' tops.
        static let eyeLine: CGFloat = 0.318
        /// The portraits' own eye line, as a fraction of their canvas.
        static let gridEye: CGFloat = 0.375
        /// The middle of the face, below the eyes.
        static let faceDrop: CGFloat = 0.055
        /// The plate's hexagonal slate window.
        static let window: [CGPoint] = [
            CGPoint(x: 0.5, y: 0.279), CGPoint(x: 0.7275, y: 0.3663),
            CGPoint(x: 0.7275, y: 0.6251), CGPoint(x: 0.5, y: 0.7594),
            CGPoint(x: 0.2725, y: 0.6251), CGPoint(x: 0.2725, y: 0.3663)
        ]
    }

    private var side: CGFloat { width * Place.side }
    /// Top-left of the portrait in the crest.
    private var origin: CGPoint {
        CGPoint(x: width * 0.5 - side / 2, y: width * Place.eyeLine - side * Place.gridEye)
    }
    /// The middle of the face, in the portrait's own coordinates.
    private var face: CGPoint {
        CGPoint(x: side / 2, y: side * Place.gridEye + width * Place.faceDrop)
    }

    // MARK: Body

    var body: some View {
        if let beat = Self.beat(at: time) {
            visit(beat)
                .frame(width: side, height: side)
                .position(x: origin.x + side / 2, y: origin.y + side / 2)
                .frame(width: width, height: width * HexboundCrest.aspect)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
    }

    private func visit(_ b: Beat) -> some View {
        let lift = CGFloat(1 + 3 * b.push)

        return ZStack {
            // The hollow he rises from: a shadow that falls further as he lifts.
            silhouette(b.skin, DarkFantasyTheme.crestSoulShadow)
                .blur(radius: CGFloat(1.5 + 1.5 * b.push))
                .offset(x: lift * 0.6, y: lift)
                .opacity(0.8 * b.presence)
                .mask(window)

            // Violet light leaking round him.
            silhouette(b.skin, DarkFantasyTheme.crestSoulGlow)
                .blur(radius: width * 0.018)
                .opacity((0.12 + 0.5 * b.glow) * b.presence)
                .mask(window)
                .blendMode(.plusLighter)

            // The hero, carved in slate; then once more over it as overlay,
            // so the plate's grain runs through him.
            carved(b)
                .opacity(0.8 * b.presence)
                .mask(window)
            carved(b)
                .opacity(0.45 * b.presence)
                .mask(window)
                .blendMode(.overlay)

            // Light behind the eyes at the height of the push.
            eyeGlare(b)
                .opacity(0.55 * b.glow * b.presence)
                .mask(window)
                .blendMode(.plusLighter)

            cracks(b, glowing: true)
                .opacity(b.glow * b.presence)
                .mask(window)
                .blendMode(.plusLighter)
            cracks(b, glowing: false)
                .opacity(b.presence)
                .mask(window)
        }
    }

    // MARK: Layers

    private func silhouette(_ skin: String, _ color: Color) -> some View {
        Image(skin)
            .renderingMode(.template)
            .resizable()
            .foregroundStyle(color)
            .frame(width: side, height: side)
    }

    private func carved(_ b: Beat) -> some View {
        let radius = width * 0.22
        return Image(b.skin)
            .resizable()
            .interpolation(.high)
            .frame(width: side, height: side)
            .colorEffect(
                ShaderLibrary.crestStone(
                    .color(DarkFantasyTheme.crestSlateDark),
                    .color(DarkFantasyTheme.crestSlateMid),
                    .color(DarkFantasyTheme.crestSlateLight),
                    .color(DarkFantasyTheme.crestSoulEmber),
                    .float(0.35 + 0.65 * b.glow)
                )
            )
            .layerEffect(
                ShaderLibrary.crestRelief(.float(1.2), .float(0.9 + 0.9 * b.push)),
                maxSampleOffset: CGSize(width: 2, height: 2)
            )
            .distortionEffect(
                ShaderLibrary.crestBulge(.float2(face), .float(radius), .float(0.07 * b.push)),
                maxSampleOffset: CGSize(width: radius * 0.08, height: radius * 0.08)
            )
    }

    /// A violet glare along the eye line, only where the face is.
    private func eyeGlare(_ b: Beat) -> some View {
        Ellipse()
            .fill(
                RadialGradient(
                    colors: [DarkFantasyTheme.crestSoulEmber, DarkFantasyTheme.crestSoulGlow.opacity(0.5), .clear],
                    center: .center,
                    startRadius: 0,
                    endRadius: width * 0.08
                )
            )
            .frame(width: width * 0.17, height: width * 0.05)
            .position(x: side / 2, y: side * Place.gridEye)
            .frame(width: side, height: side)
            .mask(
                Image(b.skin)
                    .resizable()
                    .frame(width: side, height: side)
            )
    }

    /// The slate window, in the portrait's coordinates, feathered a little.
    private var window: some View {
        Path { p in
            let pts = Place.window.map {
                CGPoint(x: $0.x * width - origin.x, y: $0.y * width - origin.y)
            }
            p.addLines(pts)
            p.closeSubpath()
        }
        .fill(DarkFantasyTheme.bgPrimary)
        .blur(radius: 2)
        .frame(width: side, height: side)
    }

    /// Cracks running out from round the face through the plate. The glowing
    /// pass is the violet light in them; the other the broken edge and the
    /// hot seam.
    private func cracks(_ b: Beat, glowing: Bool) -> some View {
        let paths = Self.crackPaths(visit: b.visit, face: face, unit: width)
        let run = CGFloat(b.run)

        return Canvas { ctx, _ in
            if glowing {
                ctx.addFilter(.blur(radius: 2.2))
                for path in paths {
                    ctx.stroke(
                        path.trimmedPath(from: 0, to: run),
                        with: .color(DarkFantasyTheme.crestCrackGlow),
                        style: StrokeStyle(lineWidth: 4, lineCap: .round, lineJoin: .round)
                    )
                }
            } else {
                for path in paths {
                    let cut = path.trimmedPath(from: 0, to: run)
                    ctx.stroke(cut, with: .color(DarkFantasyTheme.crestCrackInk),
                               style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
                    ctx.stroke(cut, with: .color(DarkFantasyTheme.crestSoulEmber.opacity(b.glow)),
                               style: StrokeStyle(lineWidth: 0.6, lineCap: .round, lineJoin: .round))
                }
            }
        }
        .frame(width: side, height: side)
    }

    /// Eight jagged cracks for this visit, from an oval round the face.
    private static func crackPaths(visit: Int, face: CGPoint, unit: CGFloat) -> [Path] {
        var rng = SplitMix(seed: UInt64(truncatingIfNeeded: visit &* 7919 &+ 17))
        return (0..<8).map { i -> Path in
            var angle = Double(i) * .pi / 4 + rng.uniform(-0.3, 0.3)
            var x = face.x + CGFloat(cos(angle)) * unit * 0.07
            var y = face.y + CGFloat(sin(angle)) * unit * 0.06
            let steps = Int(rng.uniform(5, 9))
            let length = unit * CGFloat(rng.uniform(0.13, 0.22))
            var path = Path()
            path.move(to: CGPoint(x: x, y: y))
            for _ in 0..<steps {
                angle += rng.uniform(-0.6, 0.6)
                x += CGFloat(cos(angle)) * length / CGFloat(steps)
                y += CGFloat(sin(angle)) * length / CGFloat(steps)
                path.addLine(to: CGPoint(x: x, y: y))
            }
            return path
        }
    }
}

/// A small seeded generator: the same visit always cracks the same way.
private struct SplitMix {
    var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func uniform(_ lo: Double, _ hi: Double) -> Double {
        lo + (hi - lo) * Double(next() >> 11) / Double(1 << 53)
    }
}
