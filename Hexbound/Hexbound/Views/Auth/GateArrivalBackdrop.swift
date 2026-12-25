import SwiftUI

/// What the hero steps into (Art, 2026-12-22: the old backdrop was a 768 px
/// landscape blown up 3.4×, "пиксельный и размытый"). A painted scene in
/// layers, native at @3x: the avenue to the coliseum under the blood moon,
/// the city gate the camera walks through, and two braziers. Everything that
/// moves or shines is code: the camera, fire, crows, mist, embers, light.
///
/// Equatable: until the veil closes it is handed a clock that stands still, so
/// the rift in front of it does not pay for a scene nobody sees.
struct GateArrivalBackdrop: View, Equatable {
    /// Seconds since ENTER (the rift's clock).
    let s: Double
    let veilStart: Double
    /// When the hero touches the dais.
    let land: Double
    let size: CGSize
    let accent: Color

    // Points in the city painting, fractions of the picture.
    private static let imageAspect: CGFloat = 1654.0 / 2940.0
    private static let dais = CGPoint(x: 0.5, y: 0.782)
    private static let moon = CGPoint(x: 0.5, y: 0.262)
    private static let lanterns = [CGPoint(x: 0.364, y: 0.577), CGPoint(x: 0.604, y: 0.568)]

    /// The painting fills the screen, centred.
    private static func paintingRect(in size: CGSize) -> CGRect {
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

            // The arch is painted wider than the screen. Pinned to the screen's
            // size so it can't widen the stack: while it showed, every layer
            // drawn in screen points (the class ring, the braziers, the embers)
            // sat half that overflow to the left of the hero (Art, 2026-12-22).
            gate(age: age)
                .frame(width: size.width, height: size.height)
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

    // MARK: The gate

    /// The arch slides past the camera as the hero walks in.
    @ViewBuilder
    private func gate(age: Double) -> some View {
        let p = GateRift.clamp01(age / 1.9)
        if p < 1 {
            let h = max(size.height, size.width * 2720 / 1530)
            GateArt.image("arrival-gate-arch")
                .resizable()
                .interpolation(.high)
                .frame(width: h * 1530 / 2720, height: h)
                .scaleEffect(CGFloat(1 + 1.15 * p * p), anchor: UnitPoint(x: 0.5, y: 0.62))
                .brightness(-0.12 - 0.3 * p)
                .opacity(1 - GateRift.clamp01((p - 0.82) / 0.18))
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
            let y = rect.minY + rect.height * CGFloat(0.17 + 0.13 * h1 - 0.05 * t + bob)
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
        for (i, l) in Self.lanterns.enumerated() {
            let p = CGPoint(x: rect.minX + l.x * rect.width, y: rect.minY + l.y * rect.height)
            pool(&ctx, at: p, rx: 44, ry: 44, color: DarkFantasyTheme.gateEmber, alpha: 0.55 * flicker(Double(i) * 3 + 1))
        }
    }

    /// Low mist rolling across the avenue in two bands.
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
/// shaders compiled in the middle of the rift.
@MainActor
enum GateArt {
    private static let names = ["bg-arrival-city", "arrival-gate-arch", "arrival-brazier",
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
            let color = DarkFantasyTheme.gold
            try? await ShaderLibrary.gatePortal(.float2(0, 0), .float(1), .float(0), .color(color)).compile(as: .colorEffect)
            try? await ShaderLibrary.gateSwirl(.float2(0, 0), .float(1), .float(0), .float2(0, 0)).compile(as: .distortionEffect)
            try? await ShaderLibrary.brazierFire(.float2(1, 1), .float(0), .float(0)).compile(as: .colorEffect)
        }
    }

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
