import SwiftUI

// MARK: - The candle

/// The light of the Library: the dark closes in round the flame, the flame breathes, and the
/// candlestick on the table can be picked up and put down anywhere.
/// 2026-12-26, Art: no hand under it; cut off by the page it read as a severed arm.
struct LoreCandle: View {
    let flame: CGPoint
    let scale: CGFloat
    let size: CGSize
    let isHeld: Bool
    /// A page is open: the dark keeps off it, letters need more light than spines.
    let isReading: Bool
    let onDrag: (CGSize) -> Void
    let onDrop: () -> Void
    let label: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let stickSize = CGSize(width: 128, height: 140)
    /// The flame inside the candlestick's picture.
    private static let wick = CGPoint(x: 60, y: 30)

    var body: some View {
        ZStack(alignment: .topLeading) {
            dark
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                ZStack(alignment: .topLeading) {
                    glow(t)
                    stick
                }
            }
        }
        // Moved as one, from outside the clock: the flame's own trembling must not cut the glide short.
        .offset(x: flame.x, y: flame.y)
        .animation(isHeld || reduceMotion ? nil : .timingCurve(0.3, 0.7, 0.2, 1, duration: 0.75), value: flame)
    }

    private var dark: some View {
        let side = 2 * max(size.width, size.height) + 200
        return RadialGradient(stops: [
            .init(color: DarkFantasyTheme.loreNight.opacity(0), location: 0),
            .init(color: DarkFantasyTheme.loreNight.opacity(0.05), location: 0.23),
            .init(color: DarkFantasyTheme.loreNight.opacity(0.3), location: 0.57),
            .init(color: DarkFantasyTheme.loreNight.opacity(0.55), location: 1),
        ], center: .center, startRadius: 0, endRadius: 560 * scale)
        .frame(width: side, height: side)
        .opacity(isReading ? 0.45 : 1)
        .animation(.easeOut(duration: MotionConstants.reward), value: isReading)
        .offset(x: -side / 2, y: -side / 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func glow(_ t: Double) -> some View {
        let side = 340 * scale
        // Three waves out of step: a flame, not a lamp on a timer. Every 13 s a draught.
        let slow: Double = 0.09 * sin(t * 2.4)
        let quick: Double = 0.05 * sin(t * 5.3 + 1.0)
        let tremble: Double = 0.03 * sin(t * 11.0)
        let breath: Double = 0.84 + slow + quick + tremble
        let gust = t.truncatingRemainder(dividingBy: 13)
        let draught: Double = reduceMotion || gust > 0.9 ? 1.0 : 0.55 + 0.45 * abs(cos(gust * 9.0))
        return RadialGradient(stops: [
            .init(color: DarkFantasyTheme.loreCandle.opacity(0.5), location: 0),
            .init(color: DarkFantasyTheme.loreCandle.opacity(0.16), location: 0.4),
            .init(color: DarkFantasyTheme.loreCandle.opacity(0), location: 0.68),
        ], center: .center, startRadius: 0, endRadius: side / 2)
        .frame(width: side, height: side)
        .opacity(breath * draught)
        .blendMode(.screen)
        .offset(x: -side / 2, y: -side / 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// It stands: nothing sways but the light. Lifted, it casts a longer shadow.
    private var stick: some View {
        Image("lore-candlestick")
            .resizable()
            .frame(width: Self.stickSize.width * scale, height: Self.stickSize.height * scale)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: isHeld ? 10 : 5, y: isHeld ? 12 : 5)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 4, coordinateSpace: .global)
                    .onChanged { onDrag($0.translation) }
                    .onEnded { _ in onDrop() }
            )
            .offset(x: -Self.wick.x * scale, y: -Self.wick.y * scale)
            .accessibilityElement()
            .accessibilityLabel(label)
    }
}

// MARK: - Who lives on the shelves

/// A spider on its thread, a web in the draught, a cockroach, a mouse, dust in the light.
/// Drawn on one clock in the stage's own units (390 × 844); gone with Reduce Motion.
struct LoreLife: View {
    let scale: CGFloat
    /// The stage's left edge on the screen.
    let left: CGFloat
    let isPaused: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: isPaused)) { context in
            Canvas { canvas, _ in
                canvas.translateBy(x: left, y: 0)
                canvas.scaleBy(x: scale, y: scale)
                let t = context.date.timeIntervalSinceReferenceDate
                drawWeb(t, in: canvas)
                drawSpider(t, in: canvas)
                drawRoach(t, in: canvas)
                drawMouse(t, in: canvas)
                drawDust(t, in: canvas)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// The value at `t` of a loop `seconds` long, straight between its keys.
    private func value(_ t: Double, _ seconds: Double, _ keys: [(at: Double, value: Double)]) -> CGFloat {
        let p = t.truncatingRemainder(dividingBy: seconds) / seconds
        for (a, b) in zip(keys, keys.dropFirst()) where p <= b.at {
            let share = b.at > a.at ? (p - a.at) / (b.at - a.at) : 1
            return CGFloat(a.value + (b.value - a.value) * share)
        }
        return CGFloat(keys.last?.value ?? 0)
    }

    private func drawWeb(_ t: Double, in context: GraphicsContext) {
        var web = context
        web.translateBy(x: 360, y: 372)
        let phase: Double = t * 2.0 * Double.pi / 5.5
        let lean: Double = 0.8 * cos(phase) - 0.8
        web.rotate(by: .degrees(lean))
        var path = Path()
        for end in [(-74, 8), (-64, 34), (-38, 56), (-12, 62)] {
            path.move(to: .zero)
            path.addLine(to: CGPoint(x: end.0, y: end.1))
        }
        for ring in [[(-16, 2), (-18, 16), (-12, 30), (-6, 38)],
                     [(-34, 4), (-36, 24), (-24, 42), (-14, 50)],
                     [(-52, 6), (-50, 30), (-32, 52)]] {
            path.addLines(ring.map { CGPoint(x: $0.0, y: $0.1) })
        }
        web.stroke(path, with: .color(DarkFantasyTheme.loreWeb.opacity(0.38)), lineWidth: 0.8)
    }

    private func drawSpider(_ t: Double, in context: GraphicsContext) {
        let drop = value(t, 34, [(0, 0), (0.12, 0), (0.38, 96), (0.58, 96), (0.64, 88), (0.70, 100), (0.78, 100), (1, 0)])
        var spider = context
        spider.translateBy(x: 234, y: 170)
        var thread = Path()
        thread.move(to: .zero)
        thread.addLine(to: CGPoint(x: 0, y: 16 + drop))
        spider.stroke(thread, with: .color(DarkFantasyTheme.loreWeb.opacity(0.5)), lineWidth: 0.8)
        spider.translateBy(x: 0, y: 16 + drop)
        let ink = GraphicsContext.Shading.color(DarkFantasyTheme.loreVermin)
        var legs = Path()
        for side in [-1.0, 1.0] {
            for leg in [(3.0, 3.0, 8.0, 0.0), (3.0, 5.0, 9.0, 5.0), (3.0, 7.0, 8.0, 10.0), (2.0, 2.0, 5.0, -2.0)] {
                legs.move(to: CGPoint(x: side * leg.0, y: leg.1))
                legs.addLine(to: CGPoint(x: side * leg.2, y: leg.3))
            }
        }
        spider.stroke(legs, with: ink, style: StrokeStyle(lineWidth: 1.1, lineCap: .round))
        spider.fill(Path(ellipseIn: CGRect(x: -3.4, y: 1, width: 6.8, height: 8)), with: ink)
        spider.fill(Path(ellipseIn: CGRect(x: -2, y: -1.6, width: 4, height: 4)), with: ink)
    }

    private func drawRoach(_ t: Double, in context: GraphicsContext) {
        let p = t.truncatingRemainder(dividingBy: 19) / 19
        guard p > 0.82 else { return }
        let x = value(t, 19, [(0, 0), (0.82, 0), (0.86, 90), (0.875, 96), (0.91, 215), (0.92, 215), (0.95, 320), (1, 320)])
        guard x < 312 else { return }
        var roach = context
        roach.translateBy(x: 40 + x, y: 537)
        let ink = GraphicsContext.Shading.color(DarkFantasyTheme.loreVermin)
        roach.fill(Path(ellipseIn: CGRect(x: 2.4, y: -2.3, width: 9.2, height: 4.6)), with: ink)
        var legs = Path()
        for leg in [(4, -2, 3, -4), (7, -2, 7, -4), (9, -2, 10, -4), (4, 2, 3, 4), (7, 2, 7, 4), (9, 2, 10, 4), (11, -1, 14, -3), (11, 1, 14, 3)] {
            legs.move(to: CGPoint(x: leg.0, y: leg.1))
            legs.addLine(to: CGPoint(x: leg.2, y: leg.3))
        }
        roach.stroke(legs, with: ink, lineWidth: 0.7)
    }

    private func drawMouse(_ t: Double, in context: GraphicsContext) {
        let x = value(t + 18, 31, [(0, 0), (0.9, 0), (0.93, -170), (0.94, -175), (0.98, -450), (1, -450)])
        guard x < 0, x > -448 else { return }
        var mouse = context
        mouse.translateBy(x: 400 + x, y: 626)
        let ink = GraphicsContext.Shading.color(DarkFantasyTheme.loreVermin)
        var body = Path()
        body.move(to: CGPoint(x: 0, y: 10))
        body.addQuadCurve(to: CGPoint(x: 13, y: 2), control: CGPoint(x: 3, y: 3))
        body.addQuadCurve(to: CGPoint(x: 22, y: 10), control: CGPoint(x: 21, y: 2))
        body.closeSubpath()
        body.addEllipse(in: CGRect(x: 2.4, y: 2.4, width: 5.2, height: 5.2))
        mouse.fill(body, with: ink)
        var tail = Path()
        tail.move(to: CGPoint(x: 21, y: 9))
        tail.addQuadCurve(to: CGPoint(x: 33, y: 8), control: CGPoint(x: 27, y: 11))
        mouse.stroke(tail, with: ink, style: StrokeStyle(lineWidth: 1.2, lineCap: .round))
    }

    private func drawDust(_ t: Double, in context: GraphicsContext) {
        for (index, start) in [(40.0, 710.0), (86.0, 730.0), (120.0, 690.0), (62.0, 670.0)].enumerated() {
            let shifted: Double = t + Double(index) * 4.0
            let p: Double = shifted.truncatingRemainder(dividingBy: 15.0) / 15.0
            let fading: Double = 1.0 - (p - 0.15) / 0.85
            let light: Double = p < 0.15 ? p / 0.15 * 0.7 : 0.7 * fading
            let side: Double = index == 2 ? 3.0 : 2.0
            let speck = CGRect(x: start.0 + 26.0 * p, y: start.1 - 120.0 * p, width: side, height: side)
            context.fill(Path(ellipseIn: speck),
                         with: .color(DarkFantasyTheme.loreCandle.opacity(light)))
        }
    }
}
