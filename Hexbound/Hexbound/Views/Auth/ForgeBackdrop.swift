import SwiftUI

// MARK: - Forge Backdrop

/// The place behind the Hero Forge (2026-12-17, Art: "крутой фон для каждого
/// класса и origin… и анимации фона"). Prototype: artifact "Hexbound — создание
/// героя (прототип)".
///
/// Every origin has its own painted scene (`ForgeScenes/forge-scene-<origin>`):
/// human — a castle courtyard, orc — a war camp, skeleton — an ossuary, demon —
/// an obsidian hall, dogfolk — a forest lodge. Over it, in code (ART_STYLE_GUIDE:
/// glow and particles never go into the PNG):
///  • the camera drifts a few points (offset only, the scene's 1.06 zoom is static);
///  • fire, candle and moon light pools that flicker or breathe;
///  • two banks of fog in the origin's colour;
///  • the origin's life: dust, camp-fire sparks, ghost wisps, embers, fireflies;
///  • once a class is chosen, its layer around the hero card: warrior sparks,
///    assassin smoke and blade glints, the mage's turning rune circle, the
///    guardian's shield ward;
///  • on the Origin step, the race's own heroes around the card
///    (`ForgeRaceCrowdView`).
/// Changing the origin cross-fades the scene under a flash of the origin's colour.
///
/// Like `AmbientStormView` it is one `TimelineView` (30 fps, 20 in Low Power) of
/// pure functions of time: nothing is stored between frames, it stops off screen
/// and when the app is inactive, and with Reduce Motion it is a still frame
/// (scene and light, no particles). It is the second exception to "no persistent
/// particles" (Hexbound/CLAUDE.md): nothing on the Forge is read through it.
struct ForgeBackdropView: View {
    let origin: CharacterOrigin
    /// `nil` on the Origin step: no class layer yet.
    let heroClass: CharacterClass?
    /// The hero card, in global coordinates: the class layer gathers around it.
    var cardFrame: CGRect = .zero
    /// The race's heroes around the card (`ForgeRaceCrowdView`), on the Origin
    /// step only: from step 2 the class layer gathers there.
    var showsCrowd = false
    var gender: CharacterGender = .male
    /// Horizontal drag of the card on the Origin step.
    var raceDrag: CGFloat = 0

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date()
    @State private var isVisible = false
    @State private var flash: Double = 0
    @State private var classChangedAt: Date?
    @State private var raceMove: ForgeRaceMove?
    /// The race was chosen while the finger was still down.
    @State private var raceChosenMidDrag = false

    private struct RaceInput: Equatable {
        let origin: CharacterOrigin
        let drag: CGFloat
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let frame = geo.frame(in: .global)
            // The card in this view's own coordinates.
            let card = cardFrame.isEmpty ? .zero : cardFrame.offsetBy(dx: -frame.minX, dy: -frame.minY)
            let scenery = ForgeScenery.of(origin)
            let lowPower = ProcessInfo.processInfo.isLowPowerModeEnabled
            let still = reduceMotion
            let paused = still || !isVisible || scenePhase != .active
            let begun = start
            let changed = classChangedAt
            let cls = heroClass
            let move = raceMove

            ZStack {
                DarkFantasyTheme.bgAbyss

                // The painting: one per origin, cross-faded.
                TimelineView(.animation(minimumInterval: lowPower ? 1.0 / 20.0 : 1.0 / 30.0, paused: paused)) { timeline in
                    let t: Double = still ? 0 : max(0, timeline.date.timeIntervalSince(begun))
                    ForgeSceneImage(scenery: scenery, cover: ForgeScenery.cover(size), time: t,
                                    slide: sceneSlide(move, at: timeline.date))
                }
                .id(origin)
                .transition(.opacity)

                // The paintings are bright (the skeleton crypt most); the card
                // sank into them (Art, 2026-12-21: "фон слишком светлый"). Dim
                // the room so the card is the brightest thing on screen.
                DarkFantasyTheme.bgAbyss.opacity(0.42)

                TimelineView(.animation(minimumInterval: lowPower ? 1.0 / 20.0 : 1.0 / 30.0, paused: paused)) { timeline in
                    let t: Double = still ? 0 : max(0, timeline.date.timeIntervalSince(begun))
                    let burstAge: Double? = changed.map { timeline.date.timeIntervalSince($0) }
                    let density = lowPower ? 0.6 : 1.0
                    let cover = ForgeScenery.cover(size)

                    ZStack {
                        // Fog, needles, ash, smoke: ordinary paint.
                        Canvas { ctx, canvasSize in
                            ForgeBackdropPainter.paintShade(&ctx, size: canvasSize, time: t, scenery: scenery,
                                                            heroClass: cls, card: card, density: density, still: still)
                        }

                        // Light pools and everything that glows: screened over the scene.
                        Canvas { ctx, canvasSize in
                            ForgeBackdropPainter.paintLight(&ctx, size: canvasSize, time: t, scenery: scenery, cover: cover,
                                                            heroClass: cls, card: card, burstAge: burstAge,
                                                            density: density, still: still)
                        }
                        .blendMode(.screen)
                    }
                }

                // The new origin's colour washes over the cross-fade.
                RadialGradient(colors: [scenery.tint.opacity(0.55 * flash), .clear],
                               center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: size.height * 0.5)
                    .blendMode(.screen)

                // The race itself, between the scene and the card.
                if showsCrowd {
                    ForgeRaceCrowdView(
                        origin: origin,
                        gender: gender,
                        card: card,
                        move: move,
                        drag: raceChosenMidDrag ? 0 : raceDrag,
                        still: still,
                        paused: paused
                    )
                    .transition(.opacity)
                }

                // Legibility: dark under the top bar and the panels.
                LinearGradient(stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.8), location: 0),
                    .init(color: .clear, location: 0.16),
                    .init(color: .clear, location: 0.44),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.62), location: 0.62),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.94), location: 0.86),
                ], startPoint: .top, endPoint: .bottom)
            }
            .animation(.easeInOut(duration: 0.9), value: origin)
            .animation(MotionConstants.smooth, value: showsCrowd)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .onChange(of: origin) { _, _ in
            guard !reduceMotion else { return }
            flash = 1
            withAnimation(.easeOut(duration: 0.9)) { flash = 0 }
        }
        .onChange(of: RaceInput(origin: origin, drag: raceDrag)) { old, new in
            follow(from: old, to: new)
        }
        .task(id: raceMove) {
            // At rest the crowd drops back to its slow clock.
            guard raceMove != nil else { return }
            try? await Task.sleep(for: .seconds(ForgeRaceMove.duration))
            guard !Task.isCancelled else { return }
            raceMove = nil
        }
        .onChange(of: heroClass) { _, new in
            classChangedAt = new == nil || reduceMotion ? nil : Date()
        }
    }

    // MARK: Race change

    /// The new scene drifts in from the side of the change: the slowest layer.
    private func sceneSlide(_ move: ForgeRaceMove?, at date: Date) -> CGFloat {
        guard let move, move.goal == 1 else { return 0 }
        return move.direction * 24 * CGFloat(1 - move.progress(at: date, stiffness: ForgeCrowdLayer.far.stiffness))
    }

    /// Turns taps and swipes into one `ForgeRaceMove`. The gesture's reset and the
    /// new race may arrive together or in either order.
    private func follow(from old: RaceInput, to new: RaceInput) {
        guard !reduceMotion, showsCrowd else {
            raceMove = nil
            raceChosenMidDrag = false
            return
        }
        let now = Date()
        if new.origin != old.origin {
            let swipe = raceChosenMidDrag ? 0 : old.drag
            if swipe != 0, ForgeRaceMove.neighbour(of: old.origin, drag: swipe) == new.origin {
                raceMove = ForgeRaceMove(from: old.origin, to: new.origin, direction: swipe < 0 ? 1 : -1,
                                         start: ForgeRaceMove.progress(drag: swipe), goal: 1, at: now)
            } else if let back = raceMove, back.goal == 0, back.to == new.origin, now.timeIntervalSince(back.at) < 0.25 {
                raceMove = ForgeRaceMove(from: old.origin, to: new.origin, direction: back.direction,
                                         start: back.progress(at: now, stiffness: ForgeCrowdLayer.mid.stiffness),
                                         goal: 1, at: now)
            } else {
                raceMove = ForgeRaceMove(from: old.origin, to: new.origin,
                                         direction: ForgeRaceMove.direction(from: old.origin, to: new.origin),
                                         start: 0, goal: 1, at: now)
            }
            raceChosenMidDrag = new.drag != 0
        } else if old.drag == 0, new.drag != 0 {
            // A new swipe takes over whatever was still settling.
            raceMove = nil
        } else if old.drag != 0, new.drag == 0 {
            if !raceChosenMidDrag {
                raceMove = ForgeRaceMove(from: new.origin, to: ForgeRaceMove.neighbour(of: new.origin, drag: old.drag),
                                         direction: old.drag < 0 ? 1 : -1,
                                         start: ForgeRaceMove.progress(drag: old.drag), goal: 0, at: now)
            }
            raceChosenMidDrag = false
        }
    }
}

// MARK: - Scene image

/// The painted scene, covering the screen, drifting a few points.
private struct ForgeSceneImage: View {
    let scenery: ForgeScenery
    let cover: CGRect
    let time: Double
    /// Points off its place while the race changes.
    var slide: CGFloat = 0

    var body: some View {
        let drift = ForgeScenery.drift(time)
        Image(scenery.asset)
            .resizable()
            .frame(width: cover.width, height: cover.height)
            .scaleEffect(ForgeScenery.zoom) // static: room for the drift, never animated
            .offset(x: drift.width + slide, y: drift.height)
            .position(x: cover.midX, y: cover.midY)
    }
}

// MARK: - Scenery

/// One origin's place: the painting and the light, fog and life over it.
struct ForgeScenery {
    enum Life { case dust, campfire, wisps, embers, fireflies }

    struct Light {
        /// Centre, as fractions of the painting.
        let x: Double
        let y: Double
        /// Diameter, as a fraction of the painting's width.
        let size: Double
        let color: Color
        /// Fire flickers; sky and doorways breathe.
        let flickers: Bool
        let strength: Double
    }

    let asset: String
    let fog: Color
    let tint: Color
    let life: Life
    let lights: [Light]
    /// Where the camp fire burns (orc), as fractions of the painting.
    var fire: (x: Double, y: Double) = (0, 0)

    /// The paintings are 1520 × 2688.
    static let aspect: CGFloat = 1520.0 / 2688.0
    static let zoom: CGFloat = 1.06

    static func of(_ origin: CharacterOrigin) -> ForgeScenery {
        let fire = DarkFantasyTheme.forgeFireLight
        switch origin {
        case .human:
            return ForgeScenery(asset: "forge-scene-human", fog: DarkFantasyTheme.forgeFogHuman, tint: DarkFantasyTheme.gold, life: .dust, lights: [
                Light(x: 0.22, y: 0.60, size: 0.34, color: fire, flickers: true, strength: 0.55),
                Light(x: 0.74, y: 0.60, size: 0.34, color: fire, flickers: true, strength: 0.55),
                Light(x: 0.50, y: 0.32, size: 0.70, color: DarkFantasyTheme.forgeColdLight, flickers: false, strength: 0.16),
            ])
        case .orc:
            return ForgeScenery(asset: "forge-scene-orc", fog: DarkFantasyTheme.forgeFogOrc, tint: DarkFantasyTheme.forgeTintOrc, life: .campfire, lights: [
                Light(x: 0.76, y: 0.655, size: 0.50, color: DarkFantasyTheme.glowEmber, flickers: true, strength: 0.62),
                Light(x: 0.18, y: 0.55, size: 0.30, color: DarkFantasyTheme.glowEmber, flickers: true, strength: 0.2),
            ], fire: (x: 0.76, y: 0.655))
        case .skeleton:
            let ghost = DarkFantasyTheme.forgeGhostLight
            return ForgeScenery(asset: "forge-scene-skeleton", fog: DarkFantasyTheme.forgeFogSkeleton, tint: DarkFantasyTheme.forgeTintSkeleton, life: .wisps, lights: [
                Light(x: 0.08, y: 0.42, size: 0.22, color: ghost, flickers: true, strength: 0.5),
                Light(x: 0.95, y: 0.44, size: 0.22, color: ghost, flickers: true, strength: 0.5),
                Light(x: 0.50, y: 0.47, size: 0.36, color: ghost, flickers: false, strength: 0.35),
            ])
        case .demon:
            let lava = DarkFantasyTheme.forgeLavaLight
            return ForgeScenery(asset: "forge-scene-demon", fog: DarkFantasyTheme.forgeFogDemon, tint: DarkFantasyTheme.forgeTintDemon, life: .embers, lights: [
                Light(x: 0.07, y: 0.62, size: 0.30, color: lava, flickers: true, strength: 0.6),
                Light(x: 0.93, y: 0.62, size: 0.30, color: lava, flickers: true, strength: 0.6),
                Light(x: 0.50, y: 0.42, size: 0.55, color: DarkFantasyTheme.forgeCrimsonLight, flickers: false, strength: 0.28),
                Light(x: 0.50, y: 1.00, size: 1.10, color: lava, flickers: false, strength: 0.3),
            ])
        case .dogfolk:
            return ForgeScenery(asset: "forge-scene-dogfolk", fog: DarkFantasyTheme.forgeFogDogfolk, tint: DarkFantasyTheme.forgeTintDogfolk, life: .fireflies, lights: [
                Light(x: 0.775, y: 0.072, size: 0.30, color: DarkFantasyTheme.forgeMoonLight, flickers: false, strength: 0.4),
                Light(x: 0.23, y: 0.43, size: 0.12, color: fire, flickers: true, strength: 0.6),
                Light(x: 0.80, y: 0.43, size: 0.12, color: fire, flickers: true, strength: 0.6),
                Light(x: 0.52, y: 0.52, size: 0.30, color: fire, flickers: true, strength: 0.3),
            ])
        }
    }

    /// The painting's frame when it covers `size`: centred, cropped at the sides.
    static func cover(_ size: CGSize) -> CGRect {
        guard size.width > 0, size.height > 0 else { return .zero }
        let w = max(size.width, size.height * aspect)
        let h = w / aspect
        return CGRect(x: (size.width - w) / 2, y: (size.height - h) / 2, width: w, height: h)
    }

    /// The camera's slow wander, in points.
    static func drift(_ t: Double) -> CGSize {
        CGSize(width: sin(t * 0.045) * 10, height: sin(t * 0.031 + 1.3) * 6)
    }

    /// A point of the painting (fractions) on screen, following zoom and drift.
    static func point(_ fx: Double, _ fy: Double, cover: CGRect, time t: Double) -> CGPoint {
        let d = drift(t)
        let z = Double(zoom)
        let midX = Double(cover.midX), midY = Double(cover.midY)
        let x = midX + (Double(cover.minX) + fx * Double(cover.width) - midX) * z + Double(d.width)
        let y = midY + (Double(cover.minY) + fy * Double(cover.height) - midY) * z + Double(d.height)
        return CGPoint(x: x, y: y)
    }
}

// MARK: - Painter

private enum ForgeBackdropPainter {

    // MARK: Shade layer (normal blending)

    static func paintShade(_ ctx: inout GraphicsContext, size: CGSize, time t: Double, scenery: ForgeScenery,
                           heroClass: CharacterClass?, card: CGRect, density: Double, still: Bool) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0 else { return }
        drawFog(ctx, w: w, h: h, t: t, color: scenery.fog)
        guard !still else { return }
        switch scenery.life {
        case .fireflies: drawNeedles(ctx, w: w, h: h, t: t, density: density)
        case .campfire, .embers: drawAsh(ctx, w: w, h: h, t: t, density: density)
        default: break
        }
        if heroClass == .rogue, !card.isEmpty { drawSmoke(ctx, w: w, card: card, t: t) }
    }

    // MARK: Light layer (screen blending)

    static func paintLight(_ ctx: inout GraphicsContext, size: CGSize, time t: Double, scenery: ForgeScenery, cover: CGRect,
                           heroClass: CharacterClass?, card: CGRect, burstAge: Double?, density: Double, still: Bool) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0 else { return }
        drawLights(ctx, scenery: scenery, cover: cover, t: t)

        if !still {
            switch scenery.life {
            case .dust: drawDust(ctx, w: w, h: h, t: t, density: density)
            case .campfire:
                let p = ForgeScenery.point(scenery.fire.x, scenery.fire.y, cover: cover, time: t)
                drawCampfire(ctx, source: p, t: t, density: density)
            case .wisps: drawWisps(ctx, w: w, h: h, t: t, density: density)
            case .embers: drawEmbers(ctx, w: w, h: h, t: t, density: density)
            case .fireflies: drawFireflies(ctx, w: w, h: h, t: t, density: density)
            }
        }

        guard let heroClass, !card.isEmpty else { return }
        switch heroClass {
        case .warrior: if !still { drawWarrior(ctx, card: card, t: t, density: density) }
        case .rogue: if !still { drawSlashes(ctx, card: card, t: t) }
        case .mage: drawRuneCircle(ctx, card: card, t: t, still: still)
        case .tank: drawWard(ctx, card: card, t: t, still: still)
        }
        if let age = burstAge, age < 1.1, !still {
            drawBurst(ctx, center: CGPoint(x: card.midX, y: card.maxY - card.height * 0.1), age: age,
                      seed: 0xC1A55, count: 40, speed: 240, color: DarkFantasyTheme.classColor(for: heroClass))
        }
    }

    // MARK: Light pools

    private static func drawLights(_ ctx: GraphicsContext, scenery: ForgeScenery, cover: CGRect, t: Double) {
        for (i, light) in scenery.lights.enumerated() {
            let k = Double(i)
            let level = light.flickers
                ? 0.78 + 0.12 * sin(t * 7.1 + k * 1.7) + 0.10 * sin(t * 12.9 + k * 3.1)
                : 0.82 + 0.18 * sin(t * 0.6 + k)
            let p = ForgeScenery.point(light.x, light.y, cover: cover, time: t)
            let px = Double(p.x), py = Double(p.y)
            let r = light.size * Double(cover.width) * Double(ForgeScenery.zoom) * 0.5
            let gradient = Gradient(stops: [
                .init(color: light.color.opacity(light.strength * level), location: 0),
                .init(color: light.color.opacity(light.strength * level * 0.4), location: 0.4),
                .init(color: light.color.opacity(0), location: 0.68),
            ])
            ctx.fill(Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(gradient, center: p, startRadius: 0, endRadius: CGFloat(r)))
        }
    }

    // MARK: Fog

    private static func drawFog(_ ctx: GraphicsContext, w: Double, h: Double, t: Double, color: Color) {
        let banks: [(y: Double, speed: Double, alpha: Double, phase: Double)] = [
            (0.50, 7, 0.13, 0.0), (0.68, -5, 0.17, 2.1),
        ]
        for bank in banks {
            let r = w * 1.1
            let x = w * 0.5 + sin(t * 0.02 * bank.speed + bank.phase) * w * 0.22
            var c = ctx
            c.translateBy(x: CGFloat(x), y: CGFloat(h * bank.y))
            c.scaleBy(x: 1, y: 0.3)
            let gradient = Gradient(stops: [
                .init(color: color.opacity(bank.alpha), location: 0),
                .init(color: color.opacity(bank.alpha * 0.5), location: 0.5),
                .init(color: color.opacity(0), location: 1),
            ])
            c.fill(Path(ellipseIn: CGRect(x: -r, y: -r, width: 2 * r, height: 2 * r)),
                   with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: CGFloat(r)))
        }
    }

    // MARK: Glowing dot

    private static func glow(_ ctx: GraphicsContext, _ p: CGPoint, radius r: Double, color: Color, alpha a: Double, halo: Double = 4) {
        guard a > 0.02 else { return }
        let px = Double(p.x), py = Double(p.y)
        let hr = r * halo
        let haloGradient = Gradient(colors: [color.opacity(0.4 * a), color.opacity(0)])
        ctx.fill(Path(ellipseIn: CGRect(x: px - hr, y: py - hr, width: hr * 2, height: hr * 2)),
                 with: .radialGradient(haloGradient, center: p, startRadius: 0, endRadius: CGFloat(hr)))
        ctx.fill(Path(ellipseIn: CGRect(x: px - r, y: py - r, width: r * 2, height: r * 2)),
                 with: .color(color.opacity(a)))
    }

    /// 0 → 1 → 0 over a life, quick in, slow out.
    private static func lifeFade(_ u: Double, rise: Double = 0.15, fall: Double = 0.4) -> Double {
        min(u / rise, 1) * min((1 - u) / fall, 1)
    }

    // MARK: Origin life

    private struct Mote { let x, y, speed, bob, rate, size, phase: Double }
    private static let dust: [Mote] = {
        var rng = ForgeRandom(seed: 0xD057)
        return (0..<40).map { _ in
            Mote(x: rng.unit(), y: rng.range(0.12, 0.9), speed: rng.range(6, 14), bob: rng.range(4, 10),
                 rate: rng.range(0.4, 1.1), size: rng.range(0.6, 1.8), phase: rng.range(0, 6.28))
        }
    }()

    private static func drawDust(_ ctx: GraphicsContext, w: Double, h: Double, t: Double, density: Double) {
        let span = w + 20
        for m in dust.prefix(Int(Double(dust.count) * density)) {
            var x = (m.x * span + m.speed * t).truncatingRemainder(dividingBy: span)
            if x < 0 { x += span }
            let y = m.y * h + sin(t * m.rate + m.phase) * m.bob
            let a = 0.25 + 0.3 * (0.5 + 0.5 * sin(t * m.rate * 2 + m.phase))
            glow(ctx, CGPoint(x: x - 10, y: y), radius: m.size, color: DarkFantasyTheme.forgeDust, alpha: a, halo: 3)
        }
    }

    private struct Rising { let x, life, phase, rise, sway, swayRate, size, heat: Double }

    private static let sparks: [Rising] = {
        var rng = ForgeRandom(seed: 0xF12E)
        return (0..<40).map { _ in
            let life = rng.range(1.0, 2.4)
            return Rising(x: rng.range(-24, 24), life: life, phase: rng.range(0, life), rise: rng.range(90, 260),
                          sway: rng.range(4, 12), swayRate: rng.range(2, 4), size: rng.range(0.8, 2.0), heat: rng.unit())
        }
    }()

    private static func drawCampfire(_ ctx: GraphicsContext, source p: CGPoint, t: Double, density: Double) {
        let px = Double(p.x), py = Double(p.y)
        for s in sparks.prefix(Int(Double(sparks.count) * density)) {
            let u = (t + s.phase).truncatingRemainder(dividingBy: s.life) / s.life
            let x = px + s.x + sin(t * s.swayRate + s.phase) * s.sway * u
            let y = py - 6 - s.rise * u
            let heat = s.heat * (1 - u)
            glow(ctx, CGPoint(x: x, y: y), radius: s.size * (1 - 0.4 * u),
                 color: heat > 0.45 ? DarkFantasyTheme.glowWarm : DarkFantasyTheme.glowEmber, alpha: lifeFade(u, rise: 0.08))
        }
    }

    private static let embers: [Rising] = {
        var rng = ForgeRandom(seed: 0xE4B3)
        return (0..<60).map { _ in
            let life = rng.range(2.0, 4.5)
            return Rising(x: rng.unit(), life: life, phase: rng.range(0, life), rise: rng.range(0.45, 0.95),
                          sway: rng.range(6, 16), swayRate: rng.range(0.8, 1.8), size: rng.range(0.8, 2.4), heat: rng.unit())
        }
    }()

    private static func drawEmbers(_ ctx: GraphicsContext, w: Double, h: Double, t: Double, density: Double) {
        for e in embers.prefix(Int(Double(embers.count) * density)) {
            let u = (t + e.phase).truncatingRemainder(dividingBy: e.life) / e.life
            let x = e.x * w + sin(t * e.swayRate + e.phase) * e.sway
            let y = h * (1.02 - e.rise * u)
            let heat = e.heat * (1 - u)
            glow(ctx, CGPoint(x: x, y: y), radius: e.size * (1 - 0.4 * u),
                 color: heat > 0.4 ? DarkFantasyTheme.glowWarm : DarkFantasyTheme.forgeLavaLight, alpha: lifeFade(u, rise: 0.1))
        }
    }

    private static let wisps: [Rising] = {
        var rng = ForgeRandom(seed: 0x6057)
        return (0..<16).map { _ in
            let life = rng.range(5, 8)
            return Rising(x: rng.range(0.1, 0.9), life: life, phase: rng.range(0, life), rise: rng.range(0.25, 0.45),
                          sway: rng.range(6, 18), swayRate: rng.range(0.3, 0.7), size: rng.range(10, 26), heat: rng.range(0.08, 0.16))
        }
    }()

    private static func drawWisps(_ ctx: GraphicsContext, w: Double, h: Double, t: Double, density: Double) {
        let color = DarkFantasyTheme.forgeGhostLight
        for (i, s) in wisps.prefix(Int(Double(wisps.count) * density)).enumerated() {
            let u = (t + s.phase).truncatingRemainder(dividingBy: s.life) / s.life
            let x = s.x * w + sin(t * s.swayRate + s.phase) * s.sway
            let y = h * (0.95 - s.rise * u)
            let a = s.heat * lifeFade(u, rise: 0.2, fall: 0.5)
            let r = s.size * (0.8 + 0.4 * u)
            let gradient = Gradient(colors: [color.opacity(a), color.opacity(0)])
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(gradient, center: CGPoint(x: x, y: y), startRadius: 0, endRadius: CGFloat(r)))
            // A bright mote rides every other wisp.
            if i % 2 == 0 {
                glow(ctx, CGPoint(x: x + sin(t * 2 + s.phase) * 4, y: y), radius: 1.2, color: color, alpha: a * 4)
            }
        }
    }

    private struct Firefly { let cx, cy, ax, ay, rx, ry, blink, phase, size: Double }
    private static let fireflies: [Firefly] = {
        var rng = ForgeRandom(seed: 0xF1F1)
        return (0..<26).map { _ in
            Firefly(cx: rng.range(0.05, 0.95), cy: rng.range(0.38, 0.85), ax: rng.range(20, 50), ay: rng.range(10, 30),
                    rx: rng.range(0.2, 0.5), ry: rng.range(0.25, 0.6), blink: rng.range(1.5, 3.5), phase: rng.range(0, 6.28),
                    size: rng.range(1.2, 2.2))
        }
    }()

    private static func drawFireflies(_ ctx: GraphicsContext, w: Double, h: Double, t: Double, density: Double) {
        for f in fireflies.prefix(Int(Double(fireflies.count) * density)) {
            let x = f.cx * w + sin(t * f.rx + f.phase) * f.ax
            let y = f.cy * h + sin(t * f.ry + f.phase * 1.7) * f.ay
            let on = max(0, sin(t * f.blink + f.phase))
            glow(ctx, CGPoint(x: x, y: y), radius: f.size, color: DarkFantasyTheme.forgeFirefly, alpha: on * on, halo: 5)
        }
    }

    private struct Falling { let x, speed, drift, phase, size, spin: Double }
    private static let needles: [Falling] = {
        var rng = ForgeRandom(seed: 0x9EED)
        return (0..<16).map { _ in
            Falling(x: rng.unit(), speed: rng.range(20, 34), drift: rng.range(4, 14), phase: rng.unit(),
                    size: rng.range(4, 7), spin: rng.range(-2, 2))
        }
    }()

    private static func drawNeedles(_ ctx: GraphicsContext, w: Double, h: Double, t: Double, density: Double) {
        for n in needles.prefix(Int(Double(needles.count) * density)) {
            let period = (h + 20) / n.speed
            let age = (t + n.phase * period).truncatingRemainder(dividingBy: period)
            let x = (n.x * w + n.drift * age).truncatingRemainder(dividingBy: w)
            let y = age * n.speed - 10
            let a = n.spin * t
            var path = Path()
            path.move(to: CGPoint(x: x - cos(a) * n.size, y: y - sin(a) * n.size))
            path.addLine(to: CGPoint(x: x + cos(a) * n.size, y: y + sin(a) * n.size))
            ctx.stroke(path, with: .color(DarkFantasyTheme.forgeNeedle.opacity(0.7)), lineWidth: 1.4)
        }
    }

    private static let ash: [Falling] = {
        var rng = ForgeRandom(seed: 0xA5A5)
        return (0..<20).map { _ in
            Falling(x: rng.unit(), speed: rng.range(8, 18), drift: rng.range(-4, 4), phase: rng.unit(),
                    size: rng.range(0.8, 1.6), spin: rng.range(0.5, 1.5))
        }
    }()

    private static func drawAsh(_ ctx: GraphicsContext, w: Double, h: Double, t: Double, density: Double) {
        for a in ash.prefix(Int(Double(ash.count) * density)) {
            let period = (h + 10) / a.speed
            let age = (t + a.phase * period).truncatingRemainder(dividingBy: period)
            var x = (a.x * w + a.drift * age + sin(t * a.spin + a.phase * 6) * 6).truncatingRemainder(dividingBy: w)
            if x < 0 { x += w }
            let y = age * a.speed - 4
            ctx.fill(Path(ellipseIn: CGRect(x: x - a.size, y: y - a.size, width: a.size * 2, height: a.size * 2)),
                     with: .color(DarkFantasyTheme.forgeAsh.opacity(0.45)))
        }
    }

    // MARK: Class layer

    private static let warriorSparks: [Rising] = {
        var rng = ForgeRandom(seed: 0x3A12)
        return (0..<34).map { _ in
            let life = rng.range(0.8, 1.8)
            return Rising(x: rng.range(0.05, 0.95), life: life, phase: rng.range(0, life), rise: rng.range(60, 140),
                          sway: rng.range(2, 6), swayRate: rng.range(2, 4), size: rng.range(0.8, 2.0), heat: rng.unit())
        }
    }()

    private static func drawWarrior(_ ctx: GraphicsContext, card c: CGRect, t: Double, density: Double) {
        let color = DarkFantasyTheme.classColor(for: .warrior)
        let left = Double(c.minX), width = Double(c.width), bottom = Double(c.maxY)
        for s in warriorSparks.prefix(Int(Double(warriorSparks.count) * density)) {
            let u = (t + s.phase).truncatingRemainder(dividingBy: s.life) / s.life
            let x = left + s.x * width + sin(t * s.swayRate + s.phase) * s.sway
            let y = bottom - 6 - s.rise * u
            glow(ctx, CGPoint(x: x, y: y), radius: s.size, color: s.heat > 0.5 ? DarkFantasyTheme.glowWarm : color,
                 alpha: lifeFade(u, rise: 0.1))
        }
        // A clang every 2.2 s: sparks fly off the bottom of the card.
        let period = 2.2
        let age = t.truncatingRemainder(dividingBy: period)
        drawBurst(ctx, center: CGPoint(x: c.midX, y: c.maxY - c.height * 0.08), age: age,
                  seed: UInt64(t / period) &* 31 &+ 7, count: 26, speed: 220, color: DarkFantasyTheme.glowWarm)
    }

    private static func drawSmoke(_ ctx: GraphicsContext, w: Double, card c: CGRect, t: Double) {
        let color = DarkFantasyTheme.forgeRogueSmoke
        for i in 0..<10 {
            var rng = ForgeRandom(seed: 0x5A0E &+ UInt64(i))
            let life = rng.range(4, 6)
            let u = (t + rng.range(0, life)).truncatingRemainder(dividingBy: life) / life
            let fromLeft = i % 2 == 0
            let travel = rng.range(120, 200)
            let x = fromLeft ? -40 + travel * u : w + 40 - travel * u
            let y = Double(c.minY) + Double(c.height) * rng.range(0.2, 1.1) + rng.range(-6, 2) * u * 10
            let r = rng.range(40, 80) * (0.8 + 0.4 * u)
            let a = 0.45 * lifeFade(u, rise: 0.25, fall: 0.5)
            let gradient = Gradient(colors: [color.opacity(a), color.opacity(0)])
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(gradient, center: CGPoint(x: x, y: y), startRadius: 0, endRadius: CGFloat(r)))
        }
    }

    private static func drawSlashes(_ ctx: GraphicsContext, card c: CGRect, t: Double) {
        let period = 1.6, length = 0.35
        let age = t.truncatingRemainder(dividingBy: period)
        guard age < length else { return }
        var rng = ForgeRandom(seed: UInt64(t / period) &* 977 &+ 3)
        let y0 = Double(c.minY) + Double(c.height) * rng.range(0.2, 0.8)
        let rise = rng.range(40, 90)
        let q = min(1, age / (length * 0.5))
        let a = 1 - age / length
        let from = CGPoint(x: Double(c.minX) - 40, y: y0)
        let to = CGPoint(x: Double(c.minX) - 40 + (Double(c.width) + 80) * q, y: y0 - rise * q)
        var path = Path()
        path.move(to: from)
        path.addLine(to: to)
        let color = DarkFantasyTheme.classColor(for: .rogue)
        ctx.stroke(path, with: .color(color.opacity(0.3 * a)), style: StrokeStyle(lineWidth: 8, lineCap: .round))
        ctx.stroke(path, with: .color(color.opacity(a)), style: StrokeStyle(lineWidth: 2.5, lineCap: .round))
    }

    private static func drawRuneCircle(_ ctx: GraphicsContext, card c: CGRect, t: Double, still: Bool) {
        let color = DarkFantasyTheme.forgeMageMote
        let cx = Double(c.midX), cy = Double(c.midY)
        let r = Double(max(c.width, c.height)) * 0.62
        let spin = t * (2 * .pi / 40)

        var outer = Path()
        outer.addEllipse(in: CGRect(x: cx - r, y: cy - r, width: r * 2, height: r * 2))
        outer.addEllipse(in: CGRect(x: cx - r * 0.85, y: cy - r * 0.85, width: r * 1.7, height: r * 1.7))
        for i in 0..<48 {
            let a = Double(i) / 48 * 2 * .pi + spin
            let inner = r * 0.85, len = i % 4 == 0 ? r * 0.96 : r * 0.9
            outer.move(to: CGPoint(x: cx + cos(a) * inner, y: cy + sin(a) * inner))
            outer.addLine(to: CGPoint(x: cx + cos(a) * len, y: cy + sin(a) * len))
        }
        for i in 0..<8 {
            // A rune mark: a small chevron with a crossbar, turned to face out.
            let a = Double(i) / 8 * 2 * .pi + spin
            let px = cx + cos(a) * r * 0.76, py = cy + sin(a) * r * 0.76
            let ux = cos(a), uy = sin(a), vx = -uy, vy = ux, s = 7.0
            outer.move(to: CGPoint(x: px - vx * s - ux * s, y: py - vy * s - uy * s))
            outer.addLine(to: CGPoint(x: px + ux * s, y: py + uy * s))
            outer.addLine(to: CGPoint(x: px + vx * s - ux * s, y: py + vy * s - uy * s))
            outer.move(to: CGPoint(x: px - vx * s * 0.8, y: py - vy * s * 0.8))
            outer.addLine(to: CGPoint(x: px + vx * s * 0.8, y: py + vy * s * 0.8))
        }
        var inner = Path()
        let ri = r * 0.66, back = -t * (2 * .pi / 26)
        for k in 0..<2 {
            for i in 0...3 {
                let a = Double(i) / 3 * 2 * .pi + back + Double(k) * .pi / 3
                let p = CGPoint(x: cx + cos(a) * ri, y: cy + sin(a) * ri)
                if i == 0 { inner.move(to: p) } else { inner.addLine(to: p) }
            }
        }
        let pulse = still ? 0.8 : 0.75 + 0.25 * sin(t * 1.6)
        for path in [outer, inner] {
            ctx.stroke(path, with: .color(color.opacity(0.22 * pulse)), lineWidth: 7)
            ctx.stroke(path, with: .color(color.opacity(0.9 * pulse)), lineWidth: 1.8)
        }
        var dashed = Path()
        dashed.addEllipse(in: CGRect(x: cx - ri * 1.45, y: cy - ri * 1.45, width: ri * 2.9, height: ri * 2.9))
        ctx.stroke(dashed, with: .color(color.opacity(0.6 * pulse)),
                   style: StrokeStyle(lineWidth: 1.5, dash: [4, 7], dashPhase: CGFloat(back * 40)))

        guard !still else { return }
        for i in 0..<36 {
            var rng = ForgeRandom(seed: 0x0B17 &+ UInt64(i))
            let a0 = rng.range(0, 2 * .pi), rate = rng.range(0.5, 1.1)
            let rr = Double(c.width) * rng.range(0.55, 0.8)
            let a = a0 + t * rate
            let p = CGPoint(x: cx + cos(a) * rr, y: cy + sin(a) * rr * 0.42 + sin(t + a0) * 6)
            let twinkle = 0.55 + 0.45 * sin(t * 3 + a0 * 5)
            glow(ctx, p, radius: rng.range(1.2, 2.6), color: color, alpha: twinkle)
        }
    }

    private static func hexagon(cx: Double, cy: Double, radius r: Double, turn: Double = 0) -> Path {
        var path = Path()
        for i in 0...6 {
            let a = Double(i) / 6 * 2 * .pi - .pi / 2 + turn
            let p = CGPoint(x: cx + cos(a) * r, y: cy + sin(a) * r)
            if i == 0 { path.move(to: p) } else { path.addLine(to: p) }
        }
        return path
    }

    private static func drawWard(_ ctx: GraphicsContext, card c: CGRect, t: Double, still: Bool) {
        let cx = Double(c.midX), cy = Double(c.midY)
        let r = Double(max(c.width, c.height)) * 0.6
        let period = 2.6
        let age = t.truncatingRemainder(dividingBy: period)
        let impact = still ? 0 : max(0, 1 - age / 0.3)
        let pulse = still ? 0.7 : 0.45 + 0.45 * (0.5 + 0.5 * sin(t * 2 * .pi / period)) + 0.4 * impact
        let light = DarkFantasyTheme.forgeWardLight
        let steel = DarkFantasyTheme.classColor(for: .tank)
        let big = hexagon(cx: cx, cy: cy, radius: r)
        let small = hexagon(cx: cx, cy: cy, radius: r * 0.88)
        ctx.stroke(big, with: .color(light.opacity(0.22 * pulse)), lineWidth: 9)
        ctx.stroke(big, with: .color(light.opacity(min(1, pulse))), lineWidth: 3)
        ctx.stroke(small, with: .color(steel.opacity(0.7 * pulse)), lineWidth: 1.4)
        let turn = t * (2 * .pi / 40)
        for i in 0..<6 {
            let a = Double(i) / 6 * 2 * .pi + turn
            let hx = cx + cos(a) * r * 0.72, hy = cy + sin(a) * r * 0.72
            ctx.stroke(hexagon(cx: hx, cy: hy, radius: 20, turn: a), with: .color(steel.opacity(0.5)), lineWidth: 1.2)
        }
        guard !still else { return }
        for i in 0..<24 {
            var rng = ForgeRandom(seed: 0x7A4C &+ UInt64(i))
            let speed = rng.range(20, 40), span = Double(c.height) * 2.4
            let period = span / speed
            let fall = (t + rng.range(0, period)).truncatingRemainder(dividingBy: period) * speed
            let x = Double(c.minX) - Double(c.width) * 0.5 + rng.unit() * Double(c.width) * 2
            let y = Double(c.minY) - Double(c.height) * 0.6 + fall
            glow(ctx, CGPoint(x: x, y: y), radius: rng.range(0.8, 1.8), color: light, alpha: 0.5, halo: 2)
        }
        drawBurst(ctx, center: CGPoint(x: c.midX, y: c.maxY), age: age, seed: UInt64(t / period) &* 13 &+ 1,
                  count: 16, speed: 140, color: light)
    }

    /// Sparks thrown up and out from `center`, falling back under gravity.
    private static func drawBurst(_ ctx: GraphicsContext, center: CGPoint, age: Double, seed: UInt64,
                                  count: Int, speed: Double, color: Color) {
        let life = 1.1
        guard age >= 0, age < life else { return }
        var rng = ForgeRandom(seed: seed)
        let cx = Double(center.x), cy = Double(center.y)
        for _ in 0..<count {
            let a = rng.range(.pi * 1.05, .pi * 1.95)
            let v = rng.range(speed * 0.4, speed)
            let jitter = rng.range(-30, 30)
            let x = cx + jitter + cos(a) * v * age
            let y = cy + sin(a) * v * age + 0.5 * 160 * age * age
            glow(ctx, CGPoint(x: x, y: y), radius: rng.range(0.8, 2.2), color: color, alpha: 1 - age / life)
        }
    }
}

// MARK: - Random

/// SplitMix64: the same seed gives the same scene every frame. Shared with `GateForgeCard`.
struct ForgeRandom {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    mutating func unit() -> Double { Double(next() >> 11) * 0x1.0p-53 }

    mutating func range(_ lo: Double, _ hi: Double) -> Double { lo + (hi - lo) * unit() }
}
