import SwiftUI

/// What the hero steps into (Art, 2026-12-22: the old backdrop was a 768 px
/// landscape blown up 3.4×, "пиксельный и размытый"). A painted scene in
/// layers, native at @3x: the market square before the arena under the skull moon and
/// two braziers. It is the hub's own city (Art, 2026-12-28: "not our arena but some
/// Colosseum… so that it all looks alike"): the eight-sided pit in its bone crater, the
/// red fountain, the shop, the dead god on the horizon. The city gate is behind us by now: the hero select stands
/// before it and ENTER walks through it (`GateScene`, 2026-12-26). Everything
/// that moves or shines is code: the camera, fire, crows, mist, embers, light.
///
/// Equatable: until the veil closes it is handed a clock that stands still, so
/// the rift in front of it does not pay for a scene nobody sees.
struct GateArrivalBackdrop: View, Equatable {
    /// Seconds since the gate started to open (the rift's clock).
    let s: Double
    let veilStart: Double
    /// When the hero touches the dais.
    let land: Double
    let size: CGSize
    let accent: Color

    // Points in the city painting, fractions of the picture.
    private static let imageAspect: CGFloat = 1654.0 / 2940.0
    private static let dais = CGPoint(x: 0.5, y: 0.782)
    private static let moon = CGPoint(x: 0.5, y: 0.128)
    /// Painted fires that flicker: where, and how far they light, in points.
    private static let fires: [(at: CGPoint, reach: CGFloat)] = [
        // The arena's baskets: the far wall, its sides, the two over the gate.
        (CGPoint(x: 0.420, y: 0.297), 20), (CGPoint(x: 0.574, y: 0.297), 20),
        (CGPoint(x: 0.292, y: 0.324), 22), (CGPoint(x: 0.703, y: 0.324), 22),
        (CGPoint(x: 0.263, y: 0.361), 24), (CGPoint(x: 0.735, y: 0.359), 24),
        (CGPoint(x: 0.390, y: 0.401), 32), (CGPoint(x: 0.606, y: 0.401), 32),
        // The torches at its gate.
        (CGPoint(x: 0.427, y: 0.462), 26), (CGPoint(x: 0.569, y: 0.462), 26),
        // The market: the meat stall, the shop's lantern and its forge.
        (CGPoint(x: 0.115, y: 0.560), 34), (CGPoint(x: 0.661, y: 0.609), 30), (CGPoint(x: 0.873, y: 0.621), 38)
    ]

    /// The painting fills the screen, centred. `GateScene` shows it through the gate
    /// in the same place, so nothing jumps when the veil closes.
    static func paintingRect(in size: CGSize) -> CGRect {
        let h = max(size.height, size.width / imageAspect)
        let w = h * imageAspect
        return CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
    }

    /// The middle of the stone dais on the screen: the hero stands here.
    static func daisCentre(in size: CGSize) -> CGPoint {
        let r = paintingRect(in: size)
        return CGPoint(x: r.minX + dais.x * r.width, y: r.minY + dais.y * r.height)
    }

    var body: some View {
        let rect = Self.paintingRect(in: size)
        let feet = Self.daisCentre(in: size)
        let anchor = UnitPoint(x: feet.x / size.width, y: feet.y / size.height)
        let age = max(0, s - veilStart)
        // The camera keeps drifting in, slower and slower, around the dais.
        let push = CGFloat(1.0 + 0.09 * (1 - exp(-age * 0.55)))

        ZStack {
            DarkFantasyTheme.bgAbyss

            ZStack {
                GateArt.image("bg-arrival-city")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: rect.width, height: rect.height)
                // Night over the city: the fires and the hero carry the light.
                DarkFantasyTheme.bgAbyss.opacity(0.26)
                Canvas { ctx, _ in drawMoonlight(&ctx, rect: rect) }
                    .blendMode(.plusLighter)
                crows(rect: rect)
                Canvas { ctx, _ in drawMist(&ctx, rect: rect) }
            }
            .frame(width: size.width, height: size.height)
            .scaleEffect(push, anchor: anchor)

            // Dark at the edges, so the light sits on the dais.
            RadialGradient(
                colors: [.clear, .clear, DarkFantasyTheme.bgAbyss.opacity(0.72)],
                center: UnitPoint(x: 0.5, y: 0.56),
                startRadius: 0,
                endRadius: size.height * 0.64
            )

            Canvas { ctx, _ in drawGroundLight(&ctx, at: feet) }
                .blendMode(.plusLighter)

            brazier(side: -1)
            brazier(side: 1)

            Canvas { ctx, _ in drawEmbers(&ctx) }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    // MARK: Fire

    /// Two sines that never line up: a flame's brightness, 0.7…1.
    private func flicker(_ seed: Double) -> Double {
        let a: Double = 0.09 * sin(s * 9.1 + seed)
        let b: Double = 0.06 * sin(s * 15.7 + seed * 2.3)
        return 0.85 + a + b
    }

    private var brazierHeight: CGFloat { size.height * 0.2 }

    /// The coals, in screen space.
    private func coals(side: CGFloat) -> CGPoint {
        let x = size.width * 0.5 + side * min(size.width * 0.38, 260)
        return CGPoint(x: x, y: size.height * 0.965 - brazierHeight * 0.85)
    }

    private func brazier(side: CGFloat) -> some View {
        let h = brazierHeight
        let w = h * 353 / 840
        let coal = coals(side: side)
        let fire = CGSize(width: w * 1.3, height: h * 1.02)
        let glow = flicker(side < 0 ? 0 : 2.6)
        let iron = GateArt.image("arrival-brazier").resizable().interpolation(.high)
        return ZStack {
            iron
                .frame(width: w, height: h)
                .position(x: coal.x, y: coal.y + h * 0.35)
            // The shader paints every pixel of the rectangle (`brazierFire`).
            Rectangle()
                .fill(DarkFantasyTheme.bgAbyss)
                .frame(width: fire.width, height: fire.height)
                .colorEffect(ShaderLibrary.brazierFire(
                    .float2(fire), .float(s), .float(side < 0 ? 1.3 : 6.1)
                ))
                .position(x: coal.x, y: coal.y + h * 0.045 - fire.height * (1 / 1.06 - 0.5))
            // The bowl's near side again, in front of the fire.
            iron
                .frame(width: w, height: h)
                .mask(BrazierNearSide())
                .position(x: coal.x, y: coal.y + h * 0.35)
            RadialGradient(
                colors: [DarkFantasyTheme.gateEmber.opacity(0.34 * glow), DarkFantasyTheme.gateEmber.opacity(0.1 * glow), .clear],
                center: .center, startRadius: 0, endRadius: h * 0.95
            )
            .frame(width: h * 1.9, height: h * 1.9)
            .blendMode(.plusLighter)
            .position(x: coal.x, y: coal.y - h * 0.3)
        }
    }

    // MARK: Sky

    /// Five crows crossing the moon, each on its own beat.
    private func crows(rect: CGRect) -> some View {
        ForEach(0..<5, id: \.self) { i in
            let h1 = GateRift.hash(i, 21), h2 = GateRift.hash(i, 22)
            let t: Double = s * (0.085 + 0.03 * h1) + Double(i) * 0.13 - 0.05
            let beat = Int(s * (7 + 3 * h2) + h1 * 4) % 4 + 1
            let side: CGFloat = 26 + 20 * CGFloat(h2)
            let x = rect.minX + rect.width * CGFloat(0.12 + t * 0.8)
            let bob: Double = 0.006 * sin(s * 2.1 + h1 * 6)
            let y = rect.minY + rect.height * CGFloat(0.09 + 0.13 * h1 - 0.05 * t + bob)
            GateArt.image("arrival-crow-\(beat)")
                .resizable()
                .interpolation(.high)
                .frame(width: side, height: side)
                .position(x: x, y: y)
        }
    }

    private func drawMoonlight(_ ctx: inout GraphicsContext, rect: CGRect) {
        let breath: Double = 0.17 + 0.05 * sin(s * 1.4)
        let blood = DarkFantasyTheme.danger
        let m = CGPoint(x: rect.minX + Self.moon.x * rect.width, y: rect.minY + Self.moon.y * rect.height)
        pool(&ctx, at: m, rx: rect.width * 0.55, ry: rect.width * 0.55, color: blood, alpha: breath)
        for (i, fire) in Self.fires.enumerated() {
            let p = CGPoint(x: rect.minX + fire.at.x * rect.width, y: rect.minY + fire.at.y * rect.height)
            pool(&ctx, at: p, rx: fire.reach, ry: fire.reach, color: DarkFantasyTheme.gateEmber, alpha: 0.5 * flicker(Double(i) * 3 + 1))
        }
    }

    /// Low mist rolling across the square in two bands.
    private func drawMist(_ ctx: inout GraphicsContext, rect: CGRect) {
        for i in 0..<7 {
            let h1 = GateRift.hash(i, 31), h2 = GateRift.hash(i, 32)
            let dir: Double = i.isMultiple(of: 2) ? 1 : -1
            var phase = (h1 + dir * s * (0.02 + 0.02 * h2)).truncatingRemainder(dividingBy: 1)
            if phase < 0 { phase += 1 }
            let x = size.width * CGFloat(phase * 1.8 - 0.4)
            let y = rect.minY + rect.height * CGFloat(0.625 + 0.06 * h2)
            let fade = sin(phase * .pi)
            pool(&ctx, at: CGPoint(x: x, y: y), rx: size.width * CGFloat(0.34 + 0.2 * h1), ry: 26 + 18 * CGFloat(h2),
                 color: DarkFantasyTheme.textSecondary, alpha: 0.16 * fade)
        }
    }

    // MARK: Ground

    /// Firelight on the stones, and the class colour under the hero: a ring
    /// carved in light that turns on the dais once he has landed.
    private func drawGroundLight(_ ctx: inout GraphicsContext, at c: CGPoint) {
        for side in [-1.0, 1.0] {
            let coal = coals(side: CGFloat(side))
            let p = CGPoint(x: coal.x - CGFloat(side) * 30, y: c.y + 30)
            pool(&ctx, at: p, rx: size.width * 0.42, ry: size.height * 0.09,
                 color: DarkFantasyTheme.gateEmber, alpha: 0.24 * flicker(side < 0 ? 0 : 2.6))
        }

        let on = GateRift.easeOutCubic(GateRift.clamp01((s - land) / 0.45))
        guard on > 0 else { return }
        let squash: CGFloat = 0.27
        let pulse: Double = 0.82 + 0.18 * sin((s - land) * 3.2)
        pool(&ctx, at: c, rx: size.width * 0.44, ry: size.width * 0.44 * squash, color: accent, alpha: 0.5 * on * pulse)

        let radius = size.width * 0.33 * CGFloat(0.7 + 0.3 * on)
        func ellipse(_ r: CGFloat) -> Path {
            Path(ellipseIn: CGRect(x: c.x - r, y: c.y - r * squash, width: r * 2, height: r * 2 * squash))
        }
        let ink = GraphicsContext.Shading.color(accent.opacity(0.85 * on * pulse))
        ctx.stroke(ellipse(radius), with: ink, lineWidth: 2.5)
        ctx.stroke(ellipse(radius * 0.8), with: ink, lineWidth: 1.2)
        // Marks between the two rings, turning.
        for i in 0..<24 {
            let a: Double = Double(i) / 24 * 2 * .pi + s * 0.35
            let long = i.isMultiple(of: 3)
            let r0 = radius * (long ? 0.8 : 0.87)
            let r1 = radius * (long ? 1.0 : 0.94)
            let cx = CGFloat(cos(a)), cy = CGFloat(sin(a)) * squash
            var mark = Path()
            mark.move(to: CGPoint(x: c.x + cx * r0, y: c.y + cy * r0))
            mark.addLine(to: CGPoint(x: c.x + cx * r1, y: c.y + cy * r1))
            ctx.stroke(mark, with: ink, style: StrokeStyle(lineWidth: long ? 2.5 : 1.5, lineCap: .round))
        }
    }

    // MARK: Embers

    /// Sparks torn off the two fires: small rounded coals, slightly drawn out.
    private func drawEmbers(_ ctx: inout GraphicsContext) {
        for i in 0..<34 {
            let h1 = GateRift.hash(i, 7), h2 = GateRift.hash(i, 8), h3 = GateRift.hash(i, 9)
            let side: CGFloat = i.isMultiple(of: 2) ? -1 : 1
            let coal = coals(side: side)
            let period: Double = 2.2 + 2.4 * h2
            let phase = (s / period + h3).truncatingRemainder(dividingBy: 1)
            func point(_ q: Double) -> CGPoint {
                let sway: Double = 16 * sin(q * 7 + h1 * 6.28) * q
                let drift = -side * CGFloat(q * (20 + 90 * h1))
                let x = coal.x + CGFloat((h2 - 0.5) * 34 + sway) + drift
                let y = coal.y - size.height * CGFloat(0.06 + q * (0.3 + 0.35 * h3))
                return CGPoint(x: x, y: y)
            }
            var streak = Path()
            streak.move(to: point(max(0, phase - 0.009)))
            streak.addLine(to: point(phase))
            let hot = phase < 0.35
            let color = hot ? DarkFantasyTheme.gateSealLight : DarkFantasyTheme.gateEmber
            ctx.opacity = 0.95 * sin(phase * .pi)
            ctx.stroke(streak, with: .color(color),
                       style: StrokeStyle(lineWidth: CGFloat(0.9 + 1.0 * h3), lineCap: .round))
        }
        ctx.opacity = 1
    }

    /// A soft elliptical pool of light.
    private func pool(_ ctx: inout GraphicsContext, at c: CGPoint, rx: CGFloat, ry: CGFloat, color: Color, alpha: Double) {
        guard rx > 0, ry > 0, alpha > 0 else { return }
        var layer = ctx
        layer.translateBy(x: c.x, y: c.y)
        layer.scaleBy(x: 1, y: ry / rx)
        let gradient = Gradient(colors: [color.opacity(alpha), color.opacity(alpha * 0.35), color.opacity(0)])
        layer.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)),
                   with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: rx))
    }
}

// MARK: - Loading

/// What ENTER needs, made ready while the player still looks at the gate (Art,
/// 2026-12-25: "the portal, then the city gate, and the game stutters"). The
/// paintings used to be unpacked on the main thread on their first frame, and the
/// shaders compiled in the middle of the ceremony. The gate's own layers
/// (`CityGate/citygate-*`) are on the screen from the start and need no warming.
@MainActor
enum GateArt {
    private static let names = ["bg-arrival-city", "arrival-brazier",
                                "arrival-crow-1", "arrival-crow-2", "arrival-crow-3", "arrival-crow-4",
                                "fx-ring", "fx-dust-1", "fx-dust-2", "fx-sparks"]
    private static var ready: [String: UIImage] = [:]
    private static var loading: Task<Void, Never>?

    static func prewarm() {
        guard loading == nil else { return }
        loading = Task {
            for name in names {
                guard let image = UIImage(named: name), let unpacked = await image.byPreparingForDisplay() else { continue }
                guard !Task.isCancelled else { return }
                ready[name] = unpacked
            }
            guard #available(iOS 18.0, *) else { return }
            try? await ShaderLibrary.brazierFire(.float2(1, 1), .float(0), .float(0)).compile(as: .colorEffect)
        }
    }

    /// The gate does not open before these are in (`CharacterSelectionViewModel.beginLoading`).
    static func finishLoading() async { await loading?.value }

    /// About 40 MB unpacked: gone as soon as the hero is in the city.
    static func release() {
        loading?.cancel()
        loading = nil
        ready = [:]
    }

    static func image(_ name: String) -> Image {
        ready[name].map { Image(uiImage: $0) } ?? Image(decorative: name)
    }
}

/// The part of `arrival-brazier` nearer than the coals: everything under the
/// front lip of the bowl.
private struct BrazierNearSide: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let lip = rect.minY + rect.height * 0.12
        p.move(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: lip))
        // The lip is a flat half ellipse, 9 % of the height deep.
        for i in 0...24 {
            let a: Double = Double(i) / 24 * .pi
            let x = rect.midX - rect.width / 2 * CGFloat(cos(a))
            let y = lip + rect.height * 0.092 * CGFloat(sin(a))
            p.addLine(to: CGPoint(x: x, y: y))
        }
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.closeSubpath()
        return p
    }
}

// MARK: - The city gate (hero select, and ENTER)

/// Everything of the gate that ENTER moves (`CharacterSelectionView.openGate`). Each
/// beat flips a value here inside `withAnimation`: nothing is computed per frame.
struct GateMotion: Equatable {
    /// The portcullis: 0 on the threshold, 1 where it is painted, up in its slot.
    var rise: CGFloat = 0
    /// The lock letting go, in points.
    var jolt: CGFloat = 0
    /// The door leaves, degrees inwards.
    var doors: Double = 0
    /// The dark of the hero select lifting as the light comes through.
    var light: Double = 0
    /// What the eye gets first between the leaves, before it can see the city.
    var glare: Double = 0
    var rays: Double = 0
    /// The hero's card has left its seat.
    var cardGone = false
    /// The city is behind shut doors until ENTER: drawn only from then on.
    var cityShown = false
    /// The camera going through the arch, and the arch gone past it.
    var push: CGFloat = 0
    var gone = false
    var bloom: Double = 0
    /// The gate shaking, in points.
    var kick: CGFloat = 0
    /// Sparks where the portcullis catches on the jambs: at which height (a share of
    /// the way up), on the screen at all, and burnt out.
    var sparksAt: CGFloat = 0
    var sparksLit = false
    var sparksSpent = true
    var crowsOut = false
    var crowsGone = false
}

/// Where the city gate's layers lie on the screen (the Gate of Trials has its own
/// `GateLayout`, in `TutorialView`). The painting is 1530×2720 px and is
/// drawn as tall as the screen, centred; the numbers are printed by
/// `scripts/gate_portcullis_assets.py`.
struct CityGateLayout {
    let size: CGSize
    /// Points per pixel of the painting.
    private let unit: CGFloat
    private let origin: CGPoint

    init(size: CGSize) {
        self.size = size
        let height = max(size.height, size.width * 2720 / 1530)
        unit = height / 2720
        origin = CGPoint(x: (size.width - 1530 * unit) / 2, y: (size.height - height) / 2)
    }

    private func rect(_ x: CGFloat, _ y: CGFloat, _ width: CGFloat, _ height: CGFloat) -> CGRect {
        CGRect(x: origin.x + x * unit, y: origin.y + y * unit, width: width * unit, height: height * unit)
    }

    var arch: CGRect { rect(0, 0, 1530, 2720) }
    var soffit: CGRect { rect(300, 240, 930, 500) }
    /// Lowered. Raised it hangs `travel` higher, where it was painted.
    var portcullis: CGRect { rect(287, 140, 955, 2550) }
    var travel: CGFloat { 2112 * unit }
    /// The leaves are wider than the doorway: their hinge side stands behind the jamb.
    var leftLeaf: CGRect { rect(221, 286, 543, 2434) }
    var rightLeaf: CGRect { rect(764, 286, 543, 2434) }
    /// Where the hinge is across a leaf, from its outer edge: at the jamb's own edge.
    static let hinge: CGFloat = 0.2
    /// The middle of the doorway: where the light comes from.
    var doorway: CGPoint { CGPoint(x: origin.x + 764.5 * unit, y: origin.y + 1300 * unit) }
}

/// The city gate the hero select stands before (Art, 2026-12-26: "не каменная стена, а
/// решётка ворот… или ворота"; it replaced the crypt wall and the rift): the arch the
/// arrival used to walk through, now shut — door leaves and a portcullis painted for
/// it, the arch's soffit, the stonework in front. ENTER hauls the portcullis up and swings the
/// leaves in (`GateMotion`); behind them is the arrival's own square, in the same
/// place, so the gate we stand before is the gate we come out of. No shader and no
/// per-frame drawing: painted layers moved by offset, rotation, scale and opacity.
struct GateScene: View {
    let size: CGSize
    let motion: GateMotion

    var body: some View {
        let layout = CityGateLayout(size: size)
        ZStack {
            DarkFantasyTheme.bgAbyss

            // Far away, the city does not grow as we walk up to the arch: it stays
            // where `GateArrivalBackdrop` takes it over.
            if motion.cityShown { beyond }

            ZStack {
                leaf("citygate-leaf-left", layout.leftLeaf, isLeft: true)
                leaf("citygate-leaf-right", layout.rightLeaf, isLeft: false)
                piece("citygate-soffit", layout.soffit)
                // Iron in its slot: darker than the stone it hangs in.
                piece("citygate-portcullis", layout.portcullis)
                    .colorMultiply(Color(white: 0.8))
                    .offset(y: -(motion.rise * layout.travel + motion.jolt))
                piece("citygate-arch", layout.arch)
                sparks(layout)
            }
            .frame(width: size.width, height: size.height)
            // The arch slides past the camera as we walk in.
            .scaleEffect(1 + 2.6 * motion.push, anchor: UnitPoint(x: 0.5, y: 0.62))
            .opacity(motion.gone ? 0 : 1)

            // The hero select's dark ("not so bright — all the focus on the card",
            // Art, 2026-12-20), lifting as the light comes through the gate.
            DarkFantasyTheme.bgAbyss.opacity(0.5 * (1 - 0.8 * motion.light))
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.55), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.1), location: 0.22),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.35), location: 0.48),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 0.74),
                    .init(color: DarkFantasyTheme.bgAbyss, location: 1)
                ],
                startPoint: .top,
                endPoint: .bottom
            )
            .opacity(1 - 0.75 * motion.light)

            light(layout)
        }
        .frame(width: size.width, height: size.height)
        .offset(x: motion.kick * 0.6, y: motion.kick)
        .clipped()
    }

    /// One painted layer in its place.
    private func piece(_ name: String, _ rect: CGRect) -> some View {
        Image(decorative: name)
            .resizable()
            .interpolation(.high)
            .frame(width: rect.width, height: rect.height)
            .position(x: rect.midX, y: rect.midY)
    }

    /// One leaf on its hinge; it swings away from the viewer and into shadow
    /// (as the Gate of Trials' doors do, `TutorialView.leaf`). The hinge is at the
    /// jamb, not at the leaf's edge: open, the leaf is seen edge-on along the passage.
    private func leaf(_ name: String, _ rect: CGRect, isLeft: Bool) -> some View {
        Image(decorative: name)
            .resizable()
            .interpolation(.high)
            .frame(width: rect.width, height: rect.height)
            .brightness(-0.3 * motion.doors / GateRift.doorsOpen)
            .rotation3DEffect(.degrees(isLeft ? motion.doors : -motion.doors),
                              axis: (x: 0, y: 1, z: 0),
                              anchor: UnitPoint(x: isLeft ? CityGateLayout.hinge : 1 - CityGateLayout.hinge, y: 0.5),
                              perspective: 0.55)
            .position(x: rect.midX, y: rect.midY)
    }

    /// The square behind the doors, where `GateArrivalBackdrop` will show it, under
    /// the light that blinds before the eye can see it.
    private var beyond: some View {
        let rect = GateArrivalBackdrop.paintingRect(in: size)
        return ZStack {
            GateArt.image("bg-arrival-city")
                .resizable()
                .interpolation(.high)
                .frame(width: rect.width, height: rect.height)
                .position(x: rect.midX, y: rect.midY)
            DarkFantasyTheme.bgAbyss.opacity(0.26)
            RadialGradient(
                colors: [DarkFantasyTheme.gateSealLight, DarkFantasyTheme.gateEmber, DarkFantasyTheme.danger.opacity(0.9)],
                center: UnitPoint(x: 0.5, y: 0.4),
                startRadius: 0,
                endRadius: size.height * 0.62
            )
            .opacity(motion.glare)
        }
        .frame(width: size.width, height: size.height)
    }

    /// What the open gate throws into the air in front of it.
    @ViewBuilder
    private func light(_ layout: CityGateLayout) -> some View {
        let side = size.height * 0.9
        RadialGradient(
            colors: [DarkFantasyTheme.gateSealLight.opacity(0.5), DarkFantasyTheme.gateEmber.opacity(0.18), .clear],
            center: UnitPoint(x: 0.5, y: layout.doorway.y / max(size.height, 1)),
            startRadius: 0,
            endRadius: size.height * 0.5
        )
        .blendMode(.plusLighter)
        .opacity(motion.rays)
        GateRays(side: side)
            .frame(width: side, height: side)
            .position(x: size.width / 2, y: layout.doorway.y - size.height * 0.1)
            .blendMode(.plusLighter)
            .opacity(0.5 * motion.rays)
    }

    /// Iron on stone: a spark at each jamb where the frame catches.
    @ViewBuilder
    private func sparks(_ layout: CityGateLayout) -> some View {
        if motion.sparksLit {
            let grille = layout.portcullis
            let y = max(grille.maxY - motion.sparksAt * layout.travel - grille.width * 0.2, layout.soffit.maxY)
            ForEach([-1.0, 1.0], id: \.self) { side in
                GateArt.image("fx-sparks")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 44, height: 44)
                    .scaleEffect(motion.sparksSpent ? 1.3 : 0.4)
                    .opacity(motion.sparksSpent ? 0 : 1)
                    .position(x: grille.midX + CGFloat(side) * grille.width * 0.47, y: y)
            }
        }
    }
}

/// Shafts of light through the gate: one angular gradient under a round mask. Still.
private struct GateRays: View {
    let side: CGFloat

    private static let stops: [Gradient.Stop] = {
        var stops: [Gradient.Stop] = []
        let count = 22
        let step = 1.0 / Double(count)
        for i in 0..<count {
            let from = Double(i) * step
            let width = 0.25 + 0.5 * GateRift.hash(i, 51)
            let strength = 0.35 + 0.65 * GateRift.hash(i, 52)
            stops.append(Gradient.Stop(color: .clear, location: from))
            stops.append(Gradient.Stop(color: DarkFantasyTheme.gateSealLight.opacity(strength), location: from + step * width * 0.5))
            stops.append(Gradient.Stop(color: .clear, location: from + step * width))
        }
        stops.append(Gradient.Stop(color: .clear, location: 1))
        return stops
    }()

    var body: some View {
        AngularGradient(gradient: Gradient(stops: Self.stops), center: .center)
            .mask(
                RadialGradient(
                    stops: [
                        Gradient.Stop(color: .clear, location: 0),
                        Gradient.Stop(color: .white, location: 0.22),
                        Gradient.Stop(color: .clear, location: 1)
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: side / 2
                )
            )
    }
}

/// What ENTER puts in front of the hero: the crows that burst out of the gate over
/// our heads, and the light we walk into. Blocks the screen while the gate opens.
struct GateOpeningOverlay: View {
    let motion: GateMotion

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let nest = CGPoint(x: size.width / 2, y: CityGateLayout(size: size).doorway.y - size.height * 0.1)
            ZStack {
                ForEach(0..<7, id: \.self) { index in
                    crow(index, from: nest)
                }
                RadialGradient(
                    colors: [.white, DarkFantasyTheme.gateSealLight, DarkFantasyTheme.gateEmber.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: size.height * 0.75
                )
                .opacity(motion.bloom)
            }
            .frame(width: size.width, height: size.height)
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .allowsHitTesting(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The gate opens.")
    }

    /// One crow: out of the doorway, fanning up and past the camera, bigger all the way.
    private func crow(_ index: Int, from nest: CGPoint) -> some View {
        let h1 = GateRift.hash(index, 31), h2 = GateRift.hash(index, 32)
        let angle: Double = (-165 + 150 * Double(index) / 6 + (h1 - 0.5) * 16) * .pi / 180
        let reach: Double = motion.crowsOut ? 670 : 30
        let grown: CGFloat = motion.crowsOut ? 5.5 : 0.28
        let x = nest.x + CGFloat(cos(angle) * reach)
        let y = nest.y + CGFloat((h2 - 0.5) * 60 + sin(angle) * reach * 0.8)
        let delay = Double(index) * 0.045
        let seen = motion.crowsOut && !motion.crowsGone
        // The 60 pt frames are drawn bigger than they were painted only in the last
        // moments, fading, right at the camera: the size the prototype was approved at.
        return GateCrow(index: index, flying: seen)
            .frame(width: 60, height: 60)
            .scaleEffect(x: cos(angle) < 0 ? -grown : grown, y: grown)
            .position(x: x, y: y)
            .animation(.timingCurve(0.55, 0, 0.9, 0.5, duration: 0.8).delay(delay), value: motion.crowsOut)
            // In at once, out slowly: not on the flight's curve.
            .opacity(seen ? 1 : 0)
            .animation(seen ? Animation.easeOut(duration: 0.08).delay(delay) : Animation.easeIn(duration: 0.22).delay(delay), value: seen)
    }
}

/// A crow beating its wings, dark against the light (the arrival's own four frames).
private struct GateCrow: View {
    let index: Int
    /// The wings beat only while the crow is on the screen.
    let flying: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 12, paused: !flying)) { timeline in
            let beat = Int(timeline.date.timeIntervalSinceReferenceDate * 12) + index
            GateArt.image("arrival-crow-\(beat % 4 + 1)")
                .resizable()
                .interpolation(.high)
                .colorMultiply(Color(white: 0.5))
        }
    }
}
