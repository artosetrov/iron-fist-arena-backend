//
//  DiceStrikeFX.swift
//  Hexbound
//
//  The dice duel in the Hearthstone layout (prototype H1, Art 2026-12-11/14):
//  the arched portrait frame, the guard die turned into a shield over its
//  owner's portrait, the throw cue (gold chevrons with a light wave running up)
//  and the AUTO icon — all code, colours from the DarkFantasyTheme dice tokens.
//  What a blow looks like when it lands (the painted bursts, shards and marks,
//  2026-12-18) is in DiceImpactFX.swift.
//

import SwiftUI

// MARK: - Portrait frame

/// An arched top over a flat foot: the top corners are quarter ellipses
/// (48 % of the width across, 36 % of the height down).
struct DicePortraitArchShape: InsettableShape {
    var footRadius: CGFloat = LayoutConstants.radiusLG
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let rx = r.width * 0.48, ry = r.height * 0.36
        let foot = max(0, footRadius - insetAmount)
        let k: CGFloat = 0.5523   // cubic quarter-ellipse handle
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + ry))
        p.addCurve(to: CGPoint(x: r.minX + rx, y: r.minY),
                   control1: CGPoint(x: r.minX, y: r.minY + ry * (1 - k)),
                   control2: CGPoint(x: r.minX + rx * (1 - k), y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - rx, y: r.minY))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.minY + ry),
                   control1: CGPoint(x: r.maxX - rx * (1 - k), y: r.minY),
                   control2: CGPoint(x: r.maxX, y: r.minY + ry * (1 - k)))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: foot)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: foot)
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> DicePortraitArchShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}

// MARK: - Strike effects over a portrait

/// Under a quarter of their HP blood closes in from the portrait's edges: the same
/// line where the HP bar darkens and cracks. The face stays clear.
struct DuelLowHPTint: View {
    let fraction: Double

    private var isLow: Bool { fraction > 0 && fraction < ForgedHPBarStyle.lowFraction }

    var body: some View {
        GeometryReader { geo in
            DicePortraitArchShape()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.danger.opacity(0), DarkFantasyTheme.danger.opacity(0.62)],
                    center: UnitPoint(x: 0.5, y: 0.42),
                    startRadius: geo.size.width * 0.3, endRadius: geo.size.width * 0.72
                ))
        }
        .opacity(isLow ? 1 : 0)
        .animation(.easeInOut(duration: MotionConstants.normal), value: isLow)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// Everything the fight draws over one side's portrait, bottom to top: the light
/// of a lasting status, the marks blows have left, the guard shield, what is landing
/// right now, and in the middle of it the spirits of the runes.
struct DiceStrikeFXOverlay: View {
    let vm: DiceBattleViewModel
    let side: DuelSide
    /// Portrait width.
    let width: CGFloat
    /// How far a blow's number may spill past the portrait's leading edge (the duel
    /// portraits sit at the screen's edge); a wider number grows the other way.
    var leadingRoom: CGFloat = .infinity

    var body: some View {
        ZStack {
            DiceStatusTintView(state: side == .player ? vm.match?.p : vm.match?.o)
            DiceStrikeMarksView(marks: vm.strikeMarks[side] ?? [], width: width)
            if let shield = vm.strikeShield, shield.side == side {
                DiceShieldFXView(shield: shield, width: width * shield.art.span)
                    .id(shield.id)
            }
            if let weapon = vm.strikeWeapon, weapon.side == side {
                StrikeWeaponView(weapon: weapon, width: width)
                    .id(weapon.id)
            }
            // The guard's spirit stands behind the one that strikes it.
            let runes = vm.runeMoments.filter { $0.side == side && !$0.isStrike } + vm.runeMoments.filter { $0.side == side && $0.isStrike }
            impacts(.behind)
            ForEach(runes) { rune in
                RuneMomentView(moment: rune, width: width,
                               yields: rune.isStrike && runes.contains { $0.role == .guards && $0.name != nil })
            }
            impacts(.front)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func impacts(_ layer: DiceImpactView.Layer) -> some View {
        ForEach(vm.splats.filter { $0.side == side }) { splat in
            // your die flies up into their portrait, theirs down into yours
            DiceImpactView(layer: layer, splat: splat, width: width, fromBelow: side == .enemy, leadingRoom: leadingRoom)
        }
    }
}

/// What a class raises against a blow (Art, 2026-12-29: "different shields for different
/// classes, and bigger"): a spiked round shield, a tower shield, a ward of violet crystal,
/// crossed daggers over a buckler and a torn cloak. One place for the picture and its measures.
struct GuardShieldArt: Equatable {
    let imageName: String
    /// Height ÷ width of the picture.
    let aspect: CGFloat
    /// Width as a share of the portrait's.
    let span: CGFloat
    /// What it covers, the zone's emblem, as a share of the shield's width: large, over the
    /// shield's own rim (Art, 2026-12-29). The emblem's picture is a third padding.
    let emblem: CGFloat

    init(_ characterClass: CharacterClass) {
        imageName = "duel-shield-\(characterClass.rawValue)"
        let measures: (aspect: CGFloat, span: CGFloat, emblem: CGFloat)
        switch characterClass {
        case .warrior: measures = (1, 1.27, 0.78)
        case .tank: measures = (564 / 354, 1.02, 1)
        case .mage: measures = (480 / 378, 1.12, 0.86)
        case .rogue: measures = (462 / 516, 1.5, 0.54)
        }
        aspect = measures.aspect
        span = measures.span
        emblem = measures.emblem
    }
}

/// What stands on the shield: the thing that covers the zone (Art, 2026-12-29: "show the
/// real item he wears; if there is none, a bare leg, body or head by his race").
enum GuardCover: Equatable {
    case gear(FighterWorn.Piece)
    /// `bare-<race>[-female]-<zone>`.
    case bare(String)
    /// The class's emblem: monsters, bots without a hero, art that has not come yet.
    case emblem(String)

    @MainActor
    init(of fighter: FighterProfile?, zone: DiceZone, emblem: String) {
        guard let fighter, let worn = fighter.worn else { self = .emblem(emblem); return }
        guard let piece = worn.piece(over: zone) else {
            self = .bare("bare-\(fighter.race.rawValue)\(fighter.isFemale ? "-female" : "")-\(zone.rawValue)")
            return
        }
        self = AssetManager.shared.image(forKey: piece.imageKey) == nil ? .emblem(emblem) : .gear(piece)
    }
}

/// The guard die as its owner's painted shield (`GuardShieldArt`): it slams down
/// onto the portrait, rings with sparks and a dent of cracks on a block, and
/// when the strike goes through it cracks white-hot and bursts into iron and
/// enamel shards that tumble away under gravity (Art, 2026-12-21: "классный
/// кастомный щит с анимацией разбивания").
struct DiceShieldFXView: View {
    let shield: DiceBattleViewModel.StrikeShield
    let width: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false
    @State private var clangAt: Date?
    @State private var breakAt: Date?

    private var height: CGFloat { width * shield.art.aspect }

    var body: some View {
        ZStack {
            // Whole shield — until it breaks.
            if breakAt == nil {
                DiceShieldFace(art: shield.art, cover: shield.cover, width: width)
                    .overlay {
                        if let clangAt {
                            DiceShieldClang(start: clangAt, width: width)
                        }
                    }
                    .rotationEffect(.degrees(landed ? 0 : -8))
                    .offset(y: landed ? 0 : -width * 0.55)
                    .opacity(landed && shield.stage != .gone ? 1 : 0)
                    .keyframeAnimator(initialValue: DiceShieldKick(), trigger: clangAt) { content, k in
                        content
                            .rotationEffect(.degrees(k.angle))
                            .offset(x: k.x, y: k.y)
                    } keyframes: { _ in
                        KeyframeTrack(\.angle) {
                            CubicKeyframe(-7, duration: 0.06)
                            CubicKeyframe(5, duration: 0.09)
                            CubicKeyframe(-2, duration: 0.09)
                            SpringKeyframe(0, duration: 0.3, spring: .bouncy)
                        }
                        KeyframeTrack(\.y) {
                            CubicKeyframe(7, duration: 0.05)
                            SpringKeyframe(0, duration: 0.35, spring: .bouncy)
                        }
                        KeyframeTrack(\.x) {
                            CubicKeyframe(-3, duration: 0.05)
                            CubicKeyframe(3, duration: 0.07)
                            SpringKeyframe(0, duration: 0.3, spring: .snappy)
                        }
                    }
                    .animation(.spring(response: 0.2, dampingFraction: 0.6), value: landed)
                    .animation(.easeOut(duration: 0.3), value: shield.stage)
            } else if let breakAt {
                DiceShieldShatter(art: shield.art, cover: shield.cover, width: width, start: breakAt, calm: reduceMotion)
                    .frame(width: width * 3, height: height * 2.8)
            }
        }
        .frame(width: width, height: height)
        .onAppear {
            landed = true
            HapticManager.light()
        }
        .onChange(of: shield.stage) { _, stage in
            switch stage {
            case .clang: clangAt = Date()
            case .broken: breakAt = Date()
            default: break
            }
        }
    }
}

/// The painted shield with the guard die's class emblem set on its field.
private struct DiceShieldFace: View {
    let art: GuardShieldArt
    let cover: GuardCover
    let width: CGFloat

    var body: some View {
        DuelArt.image(art.imageName)
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: width * art.aspect)
            .overlay {
                covering
                    // A light rim: violet cloth on the violet ward would drown.
                    .shadow(color: DarkFantasyTheme.forgedGlowCore.opacity(0.7), radius: 2)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 1.5, y: 1.5)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 6, y: 4)
    }

    @ViewBuilder
    private var covering: some View {
        switch cover {
        case .gear(let piece):
            // Item art comes trimmed, the painted emblems carry their own padding.
            ItemImageView(imageKey: piece.imageKey, imageUrl: piece.imageUrl)
                .frame(width: width * art.emblem * 0.84, height: width * art.emblem * 0.84)
        case .bare(let name), .emblem(let name):
            DuelArt.image(name)
                .resizable()
                .scaledToFit()
                .frame(width: width * art.emblem)
        }
    }
}

private struct DiceShieldKick {
    var angle: Double = 0
    var x: CGFloat = 0
    var y: CGFloat = 0
}

/// A block: a white flash on the enamel, a ring, sparks off the rim and a
/// short star of cracks where the blow hit — the cracks stay while it holds.
private struct DiceShieldClang: View {
    let start: Date
    let width: CGFloat

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                let h = size.height
                let p = CGPoint(x: size.width * 0.5, y: h * 0.42)
                let ink = DarkFantasyTheme.bgAbyss
                // Dent cracks, drawn in over 0.08 s and kept.
                let grow = min(1, t / 0.08)
                var cracks = Path()
                for i in 0..<6 {
                    let a: Double = Double(i) / 6.0 * 2.0 * Double.pi + 0.4
                    let k: CGFloat = CGFloat(0.16 + 0.05 * Double(i % 3))
                    let len: CGFloat = width * k * CGFloat(grow)
                    let half: CGFloat = len * 0.5
                    let mid = CGPoint(x: p.x + CGFloat(Foundation.cos(a + 0.25)) * half,
                                      y: p.y + CGFloat(Foundation.sin(a + 0.25)) * half)
                    let tip = CGPoint(x: p.x + CGFloat(Foundation.cos(a)) * len,
                                      y: p.y + CGFloat(Foundation.sin(a)) * len)
                    cracks.move(to: p)
                    cracks.addLine(to: mid)
                    cracks.addLine(to: tip)
                }
                context.stroke(cracks, with: .color(ink.opacity(0.85)), lineWidth: 2)
                var hot = context
                hot.blendMode = .plusLighter
                hot.opacity = max(0, 1 - t / 0.4)
                hot.stroke(cracks, with: .color(DarkFantasyTheme.forgedGlowCore), lineWidth: 1)

                guard t < 0.55 else { return }
                var glow = context
                glow.blendMode = .plusLighter
                // Flash on the face.
                let k = t / 0.55
                glow.opacity = pow(1 - k, 2)
                let r = width * (0.25 + 0.5 * k)
                glow.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                          with: .radialGradient(Gradient(colors: [DarkFantasyTheme.forgedGlowCore, DarkFantasyTheme.info.opacity(0.6), .clear]),
                                                center: p, startRadius: 0, endRadius: r))
                // Ring.
                let ease: Double = 1 - Foundation.pow(1 - k, 3)
                let rr: CGFloat = width * CGFloat(0.2 + 0.75 * ease)
                glow.stroke(Path(ellipseIn: CGRect(x: p.x - rr, y: p.y - rr, width: rr * 2, height: rr * 2)),
                            with: .color(DarkFantasyTheme.info), lineWidth: 4 * (1 - k) + 0.5)
                // Sparks: short hot streaks flung off the face.
                for i in 0..<18 {
                    let a: Double = Double(i) / 18.0 * 2.0 * Double.pi + Double(i % 4) * 0.21
                    let spread: Double = 1.6 + 0.9 * Double((i * 7) % 5) / 4.0
                    let d: CGFloat = width * CGFloat(spread * t)
                    let fall: CGFloat = CGFloat(260 * t * t)
                    let ca = CGFloat(Foundation.cos(a)), sa = CGFloat(Foundation.sin(a))
                    let head = CGPoint(x: p.x + ca * d, y: p.y + sa * d + fall)
                    let tail = CGPoint(x: p.x + ca * d * 0.7, y: p.y + sa * d * 0.7 + fall * 0.5)
                    var streak = Path()
                    streak.move(to: tail)
                    streak.addLine(to: head)
                    glow.stroke(streak, with: .color(i % 3 == 0 ? DarkFantasyTheme.forgedGlowCore : DarkFantasyTheme.goldBright),
                                style: StrokeStyle(lineWidth: 2, lineCap: .round))
                }
            }
        }
        .allowsHitTesting(false)
    }
}

/// The shield breaking: cracks flare white-hot along the cuts, then the shards
/// — cut radially and in rings around the point of impact — fly outward,
/// spin and fall, with a flash and a spray of sparks. ~1 s.
struct DiceShieldShatter: View {
    static let duration: Double = 1.1

    let art: GuardShieldArt
    let cover: GuardCover
    let width: CGFloat
    let start: Date
    var calm: Bool = false

    private struct Shard {
        let poly: [CGPoint]      // unit coords in the shield rect (0…1)
        let centroid: CGPoint
        let vx: Double, vy: Double, spin: Double
    }

    private let shards: [Shard]

    init(art: GuardShieldArt, cover: GuardCover, width: CGFloat, start: Date, calm: Bool = false) {
        self.art = art
        self.cover = cover
        self.width = width
        self.start = start
        self.calm = calm
        let impact = CGPoint(x: 0.5, y: 0.42)
        let spokes = 9
        var angles: [Double] = []
        for i in 0..<spokes {
            let jitter = (Double((i * 37) % 11) / 11 - 0.5) * 0.45
            angles.append((Double(i) + jitter) / Double(spokes) * 2 * .pi)
        }
        let rings: [Double] = [0, 0.17, 0.36, 1.2]
        var out: [Shard] = []
        for i in 0..<spokes {
            let a0 = angles[i], a1 = i + 1 < spokes ? angles[i + 1] : angles[0] + 2 * .pi
            for r in 0..<(rings.count - 1) {
                let wobble = { (k: Int) -> Double in 1 + (Double((i * 13 + k * 7) % 9) / 9 - 0.5) * 0.25 }
                let rIn = rings[r] * wobble(r), rOut = rings[r + 1] * wobble(r + 1)
                func pt(_ a: Double, _ rad: Double) -> CGPoint {
                    let dx: Double = Foundation.cos(a) * rad
                    let dy: Double = Foundation.sin(a) * rad
                    return CGPoint(x: Double(impact.x) + dx, y: Double(impact.y) + dy)
                }
                var poly: [CGPoint] = []
                if rIn == 0 { poly.append(impact) } else {
                    poly.append(pt(a0, rIn)); poly.append(pt((a0 + a1) / 2, rIn * 1.03)); poly.append(pt(a1, rIn))
                }
                poly.append(pt(a1, rOut)); poly.append(pt((a0 + a1) / 2, rOut * 0.97)); poly.append(pt(a0, rOut))
                let cx = poly.map(\.x).reduce(0, +) / Double(poly.count)
                let cy = poly.map(\.y).reduce(0, +) / Double(poly.count)
                let dir = atan2(cy - impact.y, cx - impact.x)
                let seed = Double((i * 31 + r * 17) % 23) / 23
                let speed = (r == 0 ? 2.2 : r == 1 ? 1.7 : 1.25) * (0.8 + 0.4 * seed)
                out.append(Shard(poly: poly, centroid: CGPoint(x: cx, y: cy),
                                 vx: cos(dir) * speed, vy: sin(dir) * speed - 0.9 - 0.5 * seed,
                                 spin: (seed - 0.5) * 14))
            }
        }
        shards = out
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                draw(t: t, in: &context, size: size)
            } symbols: {
                DiceShieldFace(art: art, cover: cover, width: width)
                    .tag(0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(t: Double, in context: inout GraphicsContext, size: CGSize) {
        guard t < Self.duration, let face = context.resolveSymbol(id: 0) else { return }
        let w = width, h = width * art.aspect
        let origin = CGPoint(x: (size.width - w) / 2, y: (size.height - h) / 2)
        func world(_ u: CGPoint) -> CGPoint { CGPoint(x: origin.x + u.x * w, y: origin.y + u.y * h) }
        let impact = world(CGPoint(x: 0.5, y: 0.42))

        let crackPhase = 0.07          // cracks flare before it bursts
        let ft = max(0, t - crackPhase)
        let gravity = 3.2              // in shield widths / s²
        let fade = max(0, min(1, (Self.duration - t) / 0.35))

        for shard in shards {
            let poly = shard.poly.map(world)
            var path = Path()
            path.addLines(poly)
            path.closeSubpath()
            let c = world(shard.centroid)
            let dx = calm ? 0 : shard.vx * w * ft
            let dy = calm ? ft * w * 0.6 : (shard.vy * ft + 0.5 * gravity * ft * ft) * w
            let angle = calm ? 0 : shard.spin * ft

            var layer = context
            layer.opacity = calm ? fade * (1 - ft) : fade
            layer.translateBy(x: c.x + dx, y: c.y + dy)
            layer.rotate(by: .radians(angle))
            layer.translateBy(x: -c.x, y: -c.y)
            var clipped = layer
            clipped.clip(to: path)
            clipped.draw(face, at: CGPoint(x: origin.x + w / 2, y: origin.y + h / 2))
            // Cut edges: ink, and a hot rim that cools as it flies.
            layer.stroke(path, with: .color(DarkFantasyTheme.bgAbyss.opacity(0.9)), lineWidth: 1.5)
            var hot = layer
            hot.blendMode = .plusLighter
            hot.opacity = max(0, 1 - t / 0.45) * fade
            hot.stroke(path, with: .color(DarkFantasyTheme.forgedGlowCore), lineWidth: 1.2)
        }

        var glow = context
        glow.blendMode = .plusLighter
        // Flash out of the break.
        if t < 0.35 {
            let k = t / 0.35
            let r = w * (0.3 + 1.1 * k)
            glow.opacity = pow(1 - k, 2)
            glow.fill(Path(ellipseIn: CGRect(x: impact.x - r, y: impact.y - r, width: r * 2, height: r * 2)),
                      with: .radialGradient(Gradient(colors: [DarkFantasyTheme.forgedGlowCore, DarkFantasyTheme.danger.opacity(0.7), .clear]),
                                            center: impact, startRadius: 0, endRadius: r))
        }
        // Sparks.
        if !calm, t < 0.8 {
            glow.opacity = max(0, 1 - t / 0.8)
            for i in 0..<28 {
                let a = Double(i) / 28 * 2 * .pi + Double((i * 5) % 7) * 0.13
                let speed = w * (2.2 + 1.6 * Double((i * 11) % 7) / 6)
                let d = speed * t
                let fall = w * 2.2 * t * t
                let head = CGPoint(x: impact.x + cos(a) * d, y: impact.y + sin(a) * d + fall)
                let tail = CGPoint(x: impact.x + cos(a) * d * 0.75, y: impact.y + sin(a) * d * 0.75 + fall * 0.6)
                var streak = Path()
                streak.move(to: tail)
                streak.addLine(to: head)
                glow.stroke(streak, with: .color(i % 3 == 0 ? DarkFantasyTheme.forgedGlowCore : DarkFantasyTheme.goldBright),
                            style: StrokeStyle(lineWidth: 2.2, lineCap: .round))
            }
        }
    }
}

// MARK: - Throw cue

/// Three big gold chevrons that stay put while a light wave runs up them
/// (bottom first) and the stack bobs — no position jumps at the loop seam —
/// over a FLICK ribbon. Pinned by its bottom edge above your dice; on the table the
/// ribbon comes first and says it all (`says`), in the middle of the mat.
struct DiceThrowCue: View {
    static let height: CGFloat = 126

    private static let period = 1.3
    private static let chevron = CGSize(width: 52, height: 26)

    var says: String? = nil

    var body: some View {
        VStack(spacing: 22) {
            if let says { DiceForgedRibbon(text: says, textColor: DarkFantasyTheme.goldBright) }
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                VStack(spacing: -3) {
                    ForEach(0..<3, id: \.self) { i in
                        DiceChevronShape()
                            .stroke(LinearGradient(colors: [DarkFantasyTheme.diceForgeGoldLight, DarkFantasyTheme.gold],
                                                   startPoint: .top, endPoint: .bottom),
                                    style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                            .frame(width: Self.chevron.width, height: Self.chevron.height)
                            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1.5, y: 2)
                            .shadow(color: DarkFantasyTheme.goldBright.opacity(0.55), radius: 8)
                            .opacity(Self.light(t, index: i))
                    }
                }
                .offset(y: -1 + 6 * sin(2 * .pi * t / (Self.period * 2)))
            }
            if says == nil { DiceForgedRibbon(text: tr("Flick", "Бросок"), textColor: DarkFantasyTheme.goldBright) }
        }
        .frame(height: Self.height, alignment: .bottom)
        .accessibilityHidden(true)
    }

    /// 0.45…1: the bottom chevron (index 2) peaks first, each one above it 0.25 s later.
    private static func light(_ t: TimeInterval, index: Int) -> Double {
        let lag = Double(2 - index) * 0.25
        return 0.45 + 0.55 * (0.5 + 0.5 * cos(2 * .pi * (t - lag) / period))
    }
}

/// An upward chevron as an open polyline.
struct DiceChevronShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: 4, dy: 4)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        return p
    }
}

// MARK: - The fight's news

/// One line in the middle of the table (their hidden reroll, a rune you asked about):
/// on the iron ribbon, or on a panel when it is too long for one (Art, 2026-12-25: out
/// of your own column, "in the centre on a beautiful plate").
struct DuelNewsRibbon: View {
    let text: String

    var body: some View {
        ViewThatFits(in: .horizontal) {
            DiceForgedRibbon(text: text, textColor: DarkFantasyTheme.goldBright)
            Text(text)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.horizontal, LayoutConstants.spaceLG)
                .padding(.vertical, LayoutConstants.spaceMD)
                .forgedPanel(small: true)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(text))
    }
}

// MARK: - AUTO icon

/// A die inside a turning arrow — the AUTO toggle, icon only.
struct DiceAutoIcon: View {
    let active: Bool

    var body: some View {
        ZStack {
            DiceCycleArrowShape()
                .stroke(active ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.gold,
                        style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            Image("ui-dice")
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }
}

/// Most of a circle, clockwise, ending in an arrowhead.
struct DiceCycleArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2 - 2
        let end = Angle.degrees(215)
        var p = Path()
        // Screen coordinates (y down): increasing angles run clockwise.
        p.addArc(center: c, radius: radius, startAngle: .degrees(-55), endAngle: end, clockwise: false)
        let a = CGFloat(end.radians)
        let tip = CGPoint(x: c.x + radius * cos(a), y: c.y + radius * sin(a))
        let along = CGPoint(x: -sin(a), y: cos(a))    // direction of travel at the tip
        let out = CGPoint(x: cos(a), y: sin(a))
        let s = radius * 0.5
        p.move(to: CGPoint(x: tip.x - along.x * s + out.x * s * 0.6, y: tip.y - along.y * s + out.y * s * 0.6))
        p.addLine(to: CGPoint(x: tip.x + along.x * s * 0.15, y: tip.y + along.y * s * 0.15))
        p.addLine(to: CGPoint(x: tip.x - along.x * s - out.x * s * 0.6, y: tip.y - along.y * s - out.y * s * 0.6))
        return p
    }
}
