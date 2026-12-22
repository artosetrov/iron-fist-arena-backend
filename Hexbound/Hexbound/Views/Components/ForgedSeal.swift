//
//  ForgedSeal.swift
//  Hexbound
//
//  The loading seal (Art, 2026-12-18: "made of parts, everything turning — not
//  just a zoom"). Four painted layers that only turn and light up:
//    • the gear behind the hex frame ticks round one tooth at a time, so its
//      teeth walk along the frame's flats;
//    • the dial in the frame's window turns like a combination lock — a long
//      turn one way, a short one back, a click between;
//    • the core stone turns slowly the other way and breathes light;
//    • the six rivets light up in a running circle.
//  No scale anywhere. With Reduce Motion nothing turns; the stone still breathes.
//
//  Also here: the cog a busy button turns at each end of its plate
//  (`.buttonLoading(_:)`, Art's pick of the three button loaders).
//

import SwiftUI

// MARK: - Seal

struct ForgedSeal: View {
    /// The hex frame, point to point. The view is this size, square.
    var size: CGFloat = 96

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    var body: some View {
        let still = reduceMotion
        // Under ~30 pt the dial and the rivet lights are noise: gear, frame and stone carry it.
        let detailed = size >= 30
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !visible)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            Canvas { context, canvasSize in
                ForgedSealArt.draw(in: &context, size: canvasSize, time: time, still: still, detailed: detailed)
            }
        }
        .frame(width: size, height: size)
        // NavigationStack keeps covered screens alive: stop the clock when off screen.
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .accessibilityHidden(true)
    }
}

/// The seal's drawing and its clockwork. Angles in degrees, clockwise positive.
enum ForgedSealArt {
    /// One tooth every `tick` seconds; a full turn of the gear and one loop of
    /// the dial both take `loop`.
    static let tick: Double = 0.6
    static let loop: Double = 14.4

    static func easeOut(_ x: Double) -> Double { 1 - (1 - x) * (1 - x) }
    static func easeInOut(_ x: Double) -> Double { x < 0.5 ? 2 * x * x : 1 - 2 * (1 - x) * (1 - x) }

    /// The gear: a quick step of one tooth that overshoots and settles, then a hold.
    static func gearAngle(_ time: Double) -> Double {
        let pitch = 360.0 / Double(ForgedKitMetrics.sealGearTeeth)
        let steps = (time / tick).rounded(.down)
        let phase = time / tick - steps
        let local: Double
        if phase < 0.34 {
            local = -(pitch + 2.4) * easeOut(phase / 0.34)
        } else if phase < 0.50 {
            local = -(pitch + 2.4) + 3.1 * ((phase - 0.34) / 0.16)
        } else if phase < 0.64 {
            local = -(pitch - 0.7) - 0.7 * ((phase - 0.50) / 0.14)
        } else {
            local = -pitch
        }
        return -pitch * steps.truncatingRemainder(dividingBy: Double(ForgedKitMetrics.sealGearTeeth)) + local
    }

    /// The dial: 150° forward, a click, 90° back, a click — six times a loop, a full turn in all.
    static func dialAngle(_ time: Double) -> Double {
        let inLoop = time.truncatingRemainder(dividingBy: loop)
        let pair = (inLoop / 2.4).rounded(.down)
        let phase = inLoop - pair * 2.4
        let base = 60 * pair
        if phase < 1.0 { return base + 150 * easeInOut(phase / 1.0) }
        if phase < 1.3 { return base + 150 }
        if phase < 2.0 { return base + 150 - 90 * easeInOut((phase - 1.3) / 0.7) }
        return base + 60
    }

    /// The stone's light: brightest while the dial rests after its long turn.
    static func glow(_ time: Double) -> Double {
        let phase = time.truncatingRemainder(dividingBy: 2.4) / 2.4
        if phase < 0.42 { return 0.3 + 0.7 * easeInOut(phase / 0.42) }
        if phase < 0.54 { return 1 }
        return 1 - 0.7 * easeInOut((phase - 0.54) / 0.46)
    }

    /// How lit rivet `index` (0 = top, clockwise) is: the light runs round once in 1.2 s.
    static func rivetLight(_ index: Int, _ time: Double) -> Double {
        let head = (time / 0.2).truncatingRemainder(dividingBy: 6)
        var behind = head - Double(index)
        if behind < 0 { behind += 6 }
        if behind < 0.25 { return behind / 0.25 }
        if behind < 0.85 { return 1 }
        if behind < 1.6 { return 1 - (behind - 0.85) / 0.75 }
        return 0
    }

    static func draw(in context: inout GraphicsContext, size: CGSize, time: Double, still: Bool, detailed: Bool) {
        let side = min(size.width, size.height)
        guard side > 0 else { return }
        let centre = CGPoint(x: size.width / 2, y: size.height / 2)

        sprite("fk-seal-gear", ratio: ForgedKitMetrics.sealGear, angle: still ? 0 : gearAngle(time), side: side, centre: centre, in: &context)
        if detailed {
            sprite("fk-seal-dial", ratio: ForgedKitMetrics.sealDial, angle: still ? 0 : dialAngle(time), side: side, centre: centre, in: &context)
        }
        sprite("fk-seal-frame", ratio: ForgedKitMetrics.sealFrame, angle: 0, side: side, centre: centre, in: &context)

        // The stone's light on the dial and the frame's window.
        let level = glow(still ? time / 2 : time)
        light(at: centre, radius: side * 0.31, level: level * 0.75,
              colors: [DarkFantasyTheme.forgedGlowAmber.opacity(0.75), DarkFantasyTheme.forgedGlowEmber.opacity(0.38), DarkFantasyTheme.forgedGlowEmber.opacity(0)],
              in: &context)
        sprite("fk-seal-core", ratio: ForgedKitMetrics.sealCore, angle: still ? 0 : -time.truncatingRemainder(dividingBy: loop * 2) / (loop * 2) * 360, side: side, centre: centre, in: &context)
        // … and the spark in the stone itself.
        let core = side * ForgedKitMetrics.sealCore
        light(at: CGPoint(x: centre.x - core * 0.07, y: centre.y - core * 0.1), radius: core * 0.45, level: level,
              colors: [DarkFantasyTheme.forgedGlowCore.opacity(0.95), DarkFantasyTheme.forgedGlowAmber.opacity(0.5), DarkFantasyTheme.forgedGlowAmber.opacity(0)],
              in: &context)

        guard detailed, !still else { return }
        let ring = side * ForgedKitMetrics.sealRivetRadius
        let dot = max(1.5, side * 0.06)
        for index in 0..<6 {
            let lit = rivetLight(index, time)
            guard lit > 0.01 else { continue }
            let angle = Double(index) * 60 * Double.pi / 180
            let point = CGPoint(x: centre.x + ring * CGFloat(sin(angle)), y: centre.y - ring * CGFloat(cos(angle)))
            light(at: point, radius: dot, level: lit,
                  colors: [DarkFantasyTheme.forgedGlowCore, DarkFantasyTheme.forgedGlowAmber.opacity(0.85), DarkFantasyTheme.forgedGlowEmber.opacity(0)],
                  in: &context)
        }
    }

    /// A square sprite turned about the seal's centre.
    static func sprite(_ name: String, ratio: CGFloat, angle: Double, side: CGFloat, centre: CGPoint, in context: inout GraphicsContext) {
        let width = side * ratio
        var layer = context
        layer.translateBy(x: centre.x, y: centre.y)
        if angle != 0 { layer.rotate(by: .degrees(angle)) }
        layer.draw(layer.resolve(Image(name)), in: CGRect(x: -width / 2, y: -width / 2, width: width, height: width))
    }

    /// A soft additive light.
    static func light(at point: CGPoint, radius: CGFloat, level: Double, colors: [Color], in context: inout GraphicsContext) {
        guard level > 0, radius > 0 else { return }
        var layer = context
        layer.blendMode = .screen
        layer.opacity = level
        layer.fill(
            Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)),
            with: .radialGradient(Gradient(colors: colors), center: point, startRadius: 0, endRadius: radius)
        )
    }
}

// MARK: - Cog

/// One turning cog — the seal's gear on its own. A busy button carries two.
struct ForgedCog: View {
    var diameter: CGFloat
    var clockwise: Bool = true
    /// Degrees ahead of the clock — half a tooth (7.5) meshes it with a neighbour.
    var phase: Double = 0
    /// The seal's stone in the cog's eye.
    var showsCore: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var visible = false

    var body: some View {
        let still = reduceMotion
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !visible || still)) { timeline in
            let turn = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 5) / 5 * 360
            Canvas { context, size in
                let side = min(size.width, size.height)
                let centre = CGPoint(x: size.width / 2, y: size.height / 2)
                ForgedSealArt.sprite("fk-seal-gear", ratio: 1, angle: phase + (still ? 0 : (clockwise ? turn : -turn)), side: side, centre: centre, in: &context)
                if showsCore {
                    ForgedSealArt.sprite("fk-seal-core", ratio: 0.56, angle: 0, side: side, centre: centre, in: &context)
                }
            }
        }
        .frame(width: diameter, height: diameter)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 1, y: 1)
        .onAppear { visible = true }
        .onDisappear { visible = false }
        .accessibilityHidden(true)
    }
}

/// Two meshed cogs: the loader for a spot too small for the seal — a button
/// that still swaps its caption for a loader. New code keeps the caption and
/// uses `.buttonLoading(_:)` instead.
struct ForgedCogLoader: View {
    var height: CGFloat = 26

    var body: some View {
        HStack(spacing: -height * 0.055) {
            ForgedCog(diameter: height, clockwise: true)
            ForgedCog(diameter: height, clockwise: false, phase: 7.5)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Loading"))
    }
}

// MARK: - Busy buttons

private struct ForgedLoadingKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Set by `.buttonLoading(_:)`; the painted button styles read it.
    var forgedLoading: Bool {
        get { self[ForgedLoadingKey.self] }
        set { self[ForgedLoadingKey.self] = newValue }
    }
}

extension View {
    /// Marks a button as busy. Its caption stays where it is, a cog turns at
    /// each end of the plate, and taps are ignored until the work is done.
    /// Works with every painted style in `ButtonStyles.swift`:
    ///
    ///     Button("Save") { save() }
    ///         .buttonStyle(.primary)
    ///         .buttonLoading(vm.isSaving)
    func buttonLoading(_ isLoading: Bool) -> some View {
        environment(\.forgedLoading, isLoading)
            .allowsHitTesting(!isLoading)
            .accessibilityValue(Text(isLoading ? "Loading" : ""))
    }
}
