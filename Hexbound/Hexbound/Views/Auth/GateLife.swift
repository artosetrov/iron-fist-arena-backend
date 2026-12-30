import SwiftUI

// MARK: - The gate is not empty (hero select)

/// What goes on around the shut gate while the player chooses (Art, 2026-12-30): a rat
/// runs along the bottom edge under the buttons, somebody tries to break in from the city
/// side ("тук-тук-тук") and grit falls, a goblin lamplighter flees past with a torch, the
/// gate coming out of the dark only where his fire is, and in the dark behind him
/// something huge gallops after him: a black shape with burning blue eyes.
///
/// `CharacterSelectionView.liveAtGate` directs it, one thing at a time with rests
/// between. Everything here is behind the cards, takes no touches, and costs nothing
/// at rest: a clock runs only while something is on the screen.
struct GateLife: Equatable {
    /// One or two rats on their way.
    struct Run: Equatable {
        let start: Date
        let toRight: Bool
        let pair: Bool
    }

    /// The rat along the bottom edge.
    var shelfRun: Run?
    /// The goblin with the torch, along the bottom edge behind the buttons.
    var torchRun: Run?
    /// The last blow on the doors: grit falls from it.
    var blow: Date?
}

// MARK: - Rats

/// Rats running the width of the lane, feet on its bottom edge. A pure function of the
/// time since `run.start`; halfway the first one stops to sniff.
struct GateRatLane: View {
    let run: GateLife.Run?

    /// `gate-rat-1…6` (`scripts/gate_rat_frames.py`).
    static let rat = CGSize(width: 56, height: 29)
    private static let speed: Double = 165
    /// Points covered by one run cycle of six frames.
    private static let stride: Double = 62
    private static let sniff: Double = 0.55
    private static let gap: Double = 0.5

    var body: some View {
        GeometryReader { geo in
            if let run {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    let t = timeline.date.timeIntervalSince(run.start)
                    ZStack(alignment: .bottomLeading) {
                        rat(run, t: t, width: geo.size.width, stops: true, scale: 1)
                        if run.pair {
                            rat(run, t: t - Self.gap, width: geo.size.width, stops: false, scale: 0.78)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .bottomLeading)
                }
            }
        }
        .frame(height: Self.rat.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func rat(_ run: GateLife.Run, t: Double, width: CGFloat, stops: Bool, scale: CGFloat) -> some View {
        let whole = Double(width + Self.rat.width)
        let halfway = whole * 0.46 / Self.speed
        let sniffing = stops && t > halfway && t < halfway + Self.sniff
        let ran = stops && t > halfway ? max(halfway, t - Self.sniff) : t
        let way = ran * Self.speed
        if way > 0, way < whole {
            let frame = sniffing ? 0 : Int(way / Self.stride * 6) % 6
            let x = run.toRight ? CGFloat(way) - Self.rat.width : width - CGFloat(way)
            Image(decorative: "gate-rat-\(frame + 1)")
                .resizable()
                .interpolation(.high)
                .frame(width: Self.rat.width * scale, height: Self.rat.height * scale)
                // Mirrored, not scaled: painted running to the right.
                .scaleEffect(x: run.toRight ? 1 : -1)
                .offset(x: x)
        }
    }
}

// MARK: - The lamplighter

/// Where the goblin with the torch is at a moment. A pure function of the time since
/// `run.start`: he comes from behind one edge of the screen and goes behind the other,
/// his light well ahead of him, and the run is over when the beast at his heels is gone.
/// The sound of it is mixed from these numbers: `scripts/sfx/gate_chase.py`.
struct GateRunner {
    /// `gate-runner-1…5` (`scripts/gate_runner_frames.py`), one step.
    static let body = CGSize(width: 162, height: 168)
    /// The flame in the picture, as he is painted: running to the right.
    private static let flame = UnitPoint(x: 0.92, y: 0.13)
    private static let speed: Double = 260
    /// Points covered by one step of five frames.
    private static let stride: Double = 110
    /// How far behind the edge he starts: his light must not pop in.
    private static let lead: CGFloat = 400
    /// His feet above the bottom edge. He runs behind the buttons, and is tall enough for
    /// his face and torch to show over them and his feet under them.
    private static let ground: CGFloat = 4

    static func seconds(width: CGFloat) -> Double {
        Double(width + lead + body.width + GateBeast.gap + GateBeast.body.width) / speed
    }

    let frame: Int
    let center: CGPoint
    let torch: CGPoint
    /// The fire is never still.
    let flicker: Double
    let beast: GateBeast

    init?(run: GateLife.Run, at date: Date, in size: CGSize) {
        let t = date.timeIntervalSince(run.start)
        guard t >= 0, t < Self.seconds(width: size.width) else { return nil }
        let way = t * Self.speed
        frame = Int(way / Self.stride * 5) % 5 + 1
        let along = CGFloat(way) - Self.lead - Self.body.width / 2
        center = CGPoint(x: run.toRight ? along : size.width - along,
                         y: size.height - Self.ground - Self.body.height / 2)
        let reach = (Self.flame.x - 0.5) * Self.body.width
        torch = CGPoint(x: center.x + (run.toRight ? reach : -reach),
                        y: center.y + (Self.flame.y - 0.5) * Self.body.height)
        flicker = 0.9 + 0.06 * sin(t * 17) + 0.04 * sin(t * 41 + 1)
        let behind = along - Self.body.width / 2 - GateBeast.gap - GateBeast.body.width / 2
        beast = GateBeast(way: way, x: run.toRight ? behind : size.width - behind, height: size.height)
    }
}

/// What hunts him. Taller than he is and as long as the screen is wide, it keeps to the
/// dark, seen by the faint blue light of its own blood.
struct GateBeast {
    /// `gate-beast-1…6` and `gate-beast-glow-1…6` (`scripts/gate_beast_frames.py`, which
    /// prints these numbers), one gallop.
    static let body = CGSize(width: 392, height: 230)
    static let glow = CGRect(x: 311, y: 48, width: 61, height: 103)
    /// Between his heels and its muzzle.
    static let gap: CGFloat = 120
    private static let eyeX: CGFloat = 337
    private static let eyeY: [CGFloat] = [62, 60, 55, 56, 64, 65]
    /// Points covered by one gallop.
    private static let stride: Double = 190

    let frame: Int
    let center: CGPoint
    /// The big eye, in the picture.
    let eye: UnitPoint

    init(way: Double, x: CGFloat, height: CGFloat) {
        let index = Int(way / Self.stride * 6) % 6
        frame = index + 1
        center = CGPoint(x: x, y: height - 2 - Self.body.height / 2)
        eye = UnitPoint(x: Self.eyeX / Self.body.width, y: Self.eyeY[index] / Self.body.height)
    }
}

// MARK: - Behind the cards

/// The part of `GateLife` that belongs to the gate itself, laid over `GateScene`.
struct GateLifeScene: View {
    let size: CGSize
    let life: GateLife

    /// Where the grit has fallen out of sight.
    static let gritSeconds: Double = 1.6

    var body: some View {
        let layout = CityGateLayout(size: size)
        ZStack {
            // Along the bottom edge, under the buttons.
            GateRatLane(run: life.shelfRun)
                .frame(width: size.width)
                .clipped()
                .colorMultiply(Color(white: 0.8))
                .position(x: size.width / 2, y: size.height - GateRatLane.rat.height / 2)

            if let run = life.torchRun { torchbearer(run, layout) }
            if let blow = life.blow { grit(layout, since: blow) }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    /// The beast: a dim shape in the faint blue light it gives off itself, its muzzle in
    /// the last of the torchlight, its eyes and blood burning.
    private func beast(_ him: GateRunner, toRight: Bool) -> some View {
        let beast = him.beast
        let side: CGFloat = toRight ? 1 : -1
        // The torch in the picture's own space, where the beast always runs to the right.
        let torch = UnitPoint(
            x: 0.5 + side * (him.torch.x - beast.center.x) / GateBeast.body.width,
            y: 0.5 + (him.torch.y - beast.center.y) / GateBeast.body.height
        )
        let painted = Image(decorative: "gate-beast-\(beast.frame)").resizable().interpolation(.high)
        return ZStack {
            // A breath of light round it: the gate behind shows its outline.
            EllipticalGradient(
                stops: [.init(color: DarkFantasyTheme.cyan.opacity(0.11), location: 0),
                        .init(color: DarkFantasyTheme.cyan.opacity(0.07), location: 0.5),
                        .init(color: .clear, location: 1)],
                center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
            )
            .frame(width: GateBeast.body.width * 1.35, height: GateBeast.body.height * 1.6)
            .blendMode(.plusLighter)
            painted.colorMultiply(DarkFantasyTheme.gateBeastDark)
            painted
                .colorMultiply(DarkFantasyTheme.gateDoorLight)
                .mask {
                    RadialGradient(
                        stops: [.init(color: .black.opacity(0.8), location: 0.45),
                                .init(color: .black.opacity(0.3), location: 0.68),
                                .init(color: .clear, location: 1)],
                        center: torch, startRadius: 0, endRadius: 270
                    )
                }
                .opacity(him.flicker)
            Image(decorative: "gate-beast-glow-\(beast.frame)")
                .resizable()
                .interpolation(.high)
                .frame(width: GateBeast.glow.width, height: GateBeast.glow.height)
                .position(x: GateBeast.glow.midX, y: GateBeast.glow.midY)
            RadialGradient(
                stops: [.init(color: .white, location: 0),
                        .init(color: DarkFantasyTheme.cyan.opacity(0.85), location: 0.1),
                        .init(color: DarkFantasyTheme.cyan.opacity(0.28), location: 0.3),
                        .init(color: .clear, location: 1)],
                center: beast.eye, startRadius: 0, endRadius: 42
            )
            .blendMode(.plusLighter)
        }
        .frame(width: GateBeast.body.width, height: GateBeast.body.height)
        // Mirrored, not scaled: painted running to the right.
        .scaleEffect(x: side)
        .position(beast.center)
    }

    /// He runs past, and the gate behind him shows in the light of his torch: the same
    /// painted layers as `GateScene`, without its dark, seen through a round of light.
    private func torchbearer(_ run: GateLife.Run, _ layout: CityGateLayout) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            if let him = GateRunner(run: run, at: timeline.date, in: size) {
                let radius = size.width * 0.9
                let at = UnitPoint(x: him.torch.x / size.width, y: him.torch.y / size.height)
                ZStack {
                    litGate(layout)
                        .mask {
                            RadialGradient(
                                stops: [.init(color: .black, location: 0),
                                        .init(color: .black.opacity(0.75), location: 0.3),
                                        .init(color: .black.opacity(0.28), location: 0.65),
                                        .init(color: .clear, location: 1)],
                                center: at, startRadius: 0, endRadius: radius
                            )
                        }
                        .opacity(him.flicker)
                    RadialGradient(
                        colors: [DarkFantasyTheme.forgeFireLight.opacity(0.34 * him.flicker), .clear],
                        center: at, startRadius: 0, endRadius: radius * 0.42
                    )
                    .blendMode(.plusLighter)
                    beast(him, toRight: run.toRight)
                    Image(decorative: "gate-runner-\(him.frame)")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: GateRunner.body.width, height: GateRunner.body.height)
                        // Mirrored, not scaled: painted running to the right.
                        .scaleEffect(x: run.toRight ? 1 : -1)
                        .position(him.center)
                }
            }
        }
    }

    private func litGate(_ layout: CityGateLayout) -> some View {
        ZStack {
            piece("citygate-leaf-left", layout.leftLeaf)
            piece("citygate-leaf-right", layout.rightLeaf)
            piece("citygate-soffit", layout.soffit)
            piece("citygate-portcullis", layout.portcullis)
                .colorMultiply(Color(white: 0.8))
            piece("citygate-arch", layout.arch)
        }
        .frame(width: size.width, height: size.height)
        // Stone and iron take the colour of the fire.
        .colorMultiply(DarkFantasyTheme.gateDoorLight)
    }

    private func piece(_ name: String, _ rect: CGRect) -> some View {
        Image(decorative: name)
            .resizable()
            .interpolation(.high)
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
    }

    /// Crumbs of mortar shaken out of the arch.
    private func grit(_ layout: CityGateLayout, since blow: Date) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            Canvas { ctx, _ in
                let t = timeline.date.timeIntervalSince(blow)
                guard t > 0, t < Self.gritSeconds else { return }
                let arch = layout.soffit
                for i in 0..<34 {
                    let h1 = GateRift.hash(i, 61), h2 = GateRift.hash(i, 62), h3 = GateRift.hash(i, 63)
                    let age = t - 0.25 * h3
                    guard age > 0 else { continue }
                    let across = h1 * 2 - 1
                    // The arch is lower at its sides.
                    let from = arch.minY + arch.height * CGFloat(0.1 + 0.75 * across * across)
                    let x = arch.midX + arch.width * 0.44 * CGFloat(across) + CGFloat(age * (h2 - 0.5) * 24)
                    let y = from + CGFloat(20 * age + 0.5 * 420 * age * age)
                    let r = CGFloat(0.8 + 1.8 * h2)
                    ctx.opacity = 0.7 * max(0, 1 - age / 1.3)
                    ctx.fill(Path(CGRect(x: x - r, y: y - r, width: r * 2, height: r * 1.6)),
                             with: .color(DarkFantasyTheme.textSecondary))
                }
            }
        }
    }
}
