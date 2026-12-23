import SwiftUI

// MARK: - One level

/// How a level stands: open, or sealed. `breaking` is the moment between.
enum ShaftSceneState {
    case open, sealed, breaking
}

/// One level of the shaft: the painting, its fires, whoever stands at the
/// gate, and the seal on chains while the level is closed.
struct ShaftSceneView: View {
    let scene: DungeonShaftScene
    let state: ShaftSceneState
    /// The boss at the gate: the next fight, or the last boss as a shadow
    /// while the level is sealed.
    let boss: BossInfo?
    /// On stage: lit, its fires alive. The neighbours sit in the dark.
    let isNear: Bool
    /// The surface: the night sky runs on above the painting.
    let isSurface: Bool
    /// How far the next painting climbs over this one.
    let overlap: CGFloat
    let size: CGSize
    /// Counts up to shake the seal.
    let rattle: Int
    let onSeal: () -> Void

    private var dim: Double {
        switch state {
        case .sealed: return isNear ? 0.2 : 0.62
        case .open, .breaking: return isNear ? 0 : 0.4
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            painting
            ShaftFires(scene: scene, isLit: isNear)
            shade
            if let boss { figure(boss) }
            if state != .open {
                ShaftSeal(light: scene.light, isBroken: state == .breaking, rattle: rattle, onTap: onSeal)
                    .position(x: size.width / 2, y: size.height * scene.sealY)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    private var painting: some View {
        Group {
            if let asset = scene.asset {
                Image(asset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
            } else {
                DarkFantasyTheme.shaftRock
            }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
        // Both edges melt into bare rock, so two paintings meet without a line.
        .overlay(alignment: .top) {
            if !isSurface {
                LinearGradient(colors: [DarkFantasyTheme.shaftRock, DarkFantasyTheme.shaftRock.opacity(0)],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: overlap)
            }
        }
        .overlay(alignment: .bottom) {
            VStack(spacing: 0) {
                LinearGradient(colors: [DarkFantasyTheme.shaftRock.opacity(0), DarkFantasyTheme.shaftRock],
                               startPoint: .top, endPoint: .bottom)
                    .frame(height: overlap)
                DarkFantasyTheme.shaftRock.frame(height: overlap)
            }
        }
        .accessibilityHidden(true)
    }

    /// The dark over a level that isn't on stage. Clear at both edges: the
    /// rock between two levels keeps one tone.
    private var shade: some View {
        LinearGradient(stops: [
            .init(color: DarkFantasyTheme.shaftDim.opacity(0), location: 0.02),
            .init(color: DarkFantasyTheme.shaftDim, location: 0.14),
            .init(color: DarkFantasyTheme.shaftDim, location: 0.84),
            .init(color: DarkFantasyTheme.shaftDim.opacity(0), location: 0.92),
        ], startPoint: .top, endPoint: .bottom)
        .opacity(dim)
        .animation(.easeInOut(duration: MotionConstants.reward), value: dim)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func figure(_ boss: BossInfo) -> some View {
        let isShadow = state != .open
        let height = size.height * (isShadow ? 0.185 : 0.2)
        Group {
            if !isShadow {
                BossArtImage(boss: boss)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 5, y: 4)
                    .modifier(BossIdleMotion(amplitude: 2))
            } else if let asset = EnemyPortraitResolver.fullBodyAsset(boss) {
                Image(asset)
                    .renderingMode(.template)
                    .resizable()
                    .scaledToFit()
                    .foregroundStyle(DarkFantasyTheme.bgAbyss)
                    .shadow(color: scene.light, radius: 1)
                    .shadow(color: scene.light.opacity(0.75), radius: 7)
                    .opacity(state == .breaking ? 0 : 1)
                    .animation(.easeOut(duration: MotionConstants.normal), value: state == .breaking)
            }
        }
        .frame(width: size.width * 0.4, height: height, alignment: .bottom)
        .position(x: size.width / 2, y: size.height * scene.floorY - height / 2)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Fires

/// The scene's lights breathing over the painted flames and lava. Redrawn only
/// while the level is on stage.
struct ShaftFires: View {
    let scene: DungeonShaftScene
    let isLit: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15.0, paused: !isLit || reduceMotion)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for (index, light) in scene.lights.enumerated() {
                    let seed = Double(index) * 1.7
                    let flicker = 0.72 + 0.16 * sin(t * 5.3 + seed) + 0.12 * sin(t * 11.9 + seed * 2.3)
                    let radius = size.width * light.size / 2
                    let center = CGPoint(x: size.width * light.x, y: size.height * light.y)
                    context.opacity = reduceMotion ? 0.72 : flicker
                    context.fill(
                        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                               width: radius * 2, height: radius * 2)),
                        with: .radialGradient(
                            Gradient(colors: [scene.light.opacity(0.5), scene.light.opacity(0)]),
                            center: center, startRadius: 0, endRadius: radius
                        )
                    )
                }
            }
        }
        .blendMode(.screen)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Chain

/// A length of painted chain. The link repeats, it never stretches.
struct ShaftChain: View {
    var width: CGFloat = 28

    /// Height of one repeat ÷ its width (the sprite's own proportions).
    private static let pitch: CGFloat = 42.0 / 28.0

    var body: some View {
        Canvas { context, size in
            let link = context.resolve(Image("shaft-chain"))
            let step = size.width * Self.pitch
            // From the bottom up: the last link always meets what hangs on it.
            var y = size.height - step
            while y > -step {
                context.draw(link, in: CGRect(x: 0, y: y, width: size.width, height: step + 0.5))
                y -= step
            }
        }
        .frame(width: width)
        .accessibilityHidden(true)
    }
}

// MARK: - Seal

/// The iron seal over a closed gate, held by four chains. A tap rattles it;
/// when the way opens the chains let go and it splits in two.
struct ShaftSeal: View {
    let light: Color
    let isBroken: Bool
    let rattle: Int
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let side: CGFloat = 96
    private static let chainLength: CGFloat = 270
    private static let angles: [Double] = [62, 118, 242, 298]

    var body: some View {
        // Read here: the keyframe closures run off the main actor.
        let isStill = reduceMotion
        ZStack {
            flash
            Button(action: onTap) {
                ZStack {
                    half(left: true)
                    half(left: false)
                }
                .frame(width: Self.side, height: Self.side)
                .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .disabled(isBroken)
            .accessibilityLabel("Seal")
            // The chains hang over the painting without taking part in layout.
            .background {
                ForEach(Array(Self.angles.enumerated()), id: \.offset) { index, angle in
                    ShaftChain()
                        .frame(height: Self.chainLength)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 3, y: 3)
                        .rotationEffect(.degrees(angle + (isBroken ? (index.isMultiple(of: 2) ? 24 : -24) : 0)), anchor: .top)
                        .offset(y: Self.chainLength / 2 + (isBroken ? 330 : 0))
                        .opacity(isBroken ? 0 : 1)
                }
                .allowsHitTesting(false)
            }
        }
        .animation(.easeIn(duration: MotionConstants.epic * 0.8), value: isBroken)
        .keyframeAnimator(initialValue: CGFloat(0), trigger: rattle) { content, x in
            content.offset(x: isStill ? 0 : x)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(-6, duration: 0.06)
                LinearKeyframe(6, duration: 0.08)
                LinearKeyframe(-4, duration: 0.08)
                LinearKeyframe(3, duration: 0.07)
                LinearKeyframe(0, duration: 0.07)
            }
        }
    }

    private func half(left: Bool) -> some View {
        Image("gate-seal-locked")
            .resizable()
            .interpolation(.high)
            .clipShape(ShaftSealHalf(left: left))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 5, y: 4)
            .rotationEffect(.degrees(isBroken ? (left ? -46 : 38) : 0))
            .offset(x: isBroken ? (left ? -30 : 30) : 0, y: isBroken ? 330 : 0)
            .opacity(isBroken ? 0 : 1)
    }

    /// One burst of the level's own light as the seal lets go.
    private var flash: some View {
        let burns = isBroken && !reduceMotion
        return Circle()
            .fill(RadialGradient(colors: [DarkFantasyTheme.shaftInk, light, light.opacity(0)],
                                 center: .center, startRadius: 0, endRadius: 210))
            .frame(width: 420, height: 420)
            .keyframeAnimator(initialValue: 0.0, trigger: isBroken) { content, value in
                content.opacity(burns ? value : 0)
            } keyframes: { _ in
                KeyframeTrack {
                    LinearKeyframe(1, duration: 0.14)
                    CubicKeyframe(0, duration: 0.9)
                }
            }
            .blendMode(.screen)
            .allowsHitTesting(false)
            // 420 pt of light must not push the seal around.
            .frame(width: 0, height: 0)
    }
}

/// The seal cracked down its middle.
struct ShaftSealHalf: Shape {
    let left: Bool

    func path(in rect: CGRect) -> Path {
        let crack: [CGPoint] = [
            .init(x: 0.55, y: 0), .init(x: 0.44, y: 0.28), .init(x: 0.58, y: 0.5),
            .init(x: 0.42, y: 0.74), .init(x: 0.52, y: 1),
        ]
        func point(_ p: CGPoint) -> CGPoint {
            CGPoint(x: rect.minX + p.x * rect.width, y: rect.minY + p.y * rect.height)
        }
        var path = Path()
        path.move(to: CGPoint(x: left ? rect.minX : rect.maxX, y: rect.minY))
        crack.forEach { path.addLine(to: point($0)) }
        path.addLine(to: CGPoint(x: left ? rect.minX : rect.maxX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

// MARK: - The lift

/// The pull of the scroll on the cage: a damped pendulum. A plain class on
/// purpose — the scroll feeds it every frame and must not redraw the screen;
/// only the cage reads it, on its own clock.
@MainActor
final class ShaftPendulum {
    private var angle: Double = 0
    private var velocity: Double = 0
    private var push: Double = 0
    private var lastOffset: CGFloat?
    private var lastTick: Date?

    func scrolled(to offset: CGFloat) {
        if let lastOffset {
            push += Double(max(-30, min(30, lastOffset - offset)))
        }
        lastOffset = offset
    }

    /// Degrees off the vertical at this moment.
    func swing(at date: Date) -> Double {
        let elapsed = min(0.05, max(0, date.timeIntervalSince(lastTick ?? date)))
        lastTick = date
        // Tuned at 60 steps a second; `frames` keeps it the same at 120.
        let frames = elapsed * 60
        velocity += -angle * 0.035 * frames + push * 0.012
        velocity *= pow(0.955, frames)
        angle += velocity * frames
        push = 0
        let idle = sin(date.timeIntervalSinceReferenceDate / 1.3) * 0.7
        return max(-9, min(9, angle + idle))
    }
}

/// The hero in the mine lift, hanging from the header like from a pulley. The
/// lantern lights whatever level is behind it.
struct ShaftCage: View {
    let pendulum: ShaftPendulum
    let chainLength: CGFloat
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 70
    static let height: CGFloat = 138

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { timeline in
            lift.rotationEffect(
                .degrees(reduceMotion ? 0 : pendulum.swing(at: timeline.date)),
                anchor: .top
            )
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var lift: some View {
        VStack(spacing: -8) {
            ShaftChain(width: 18)
                .frame(height: chainLength)
            ZStack(alignment: .bottom) {
                Image("shaft-cage")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: Self.width, height: Self.height)
                Image("rush2-map-hero")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 68)
                    .padding(.bottom, 13)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 7, y: 5)
        }
        .background(alignment: .bottom) {
            Circle()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.shaftLantern.opacity(0.42),
                             DarkFantasyTheme.shaftLantern.opacity(0.14),
                             DarkFantasyTheme.shaftLantern.opacity(0)],
                    center: .center, startRadius: 0, endRadius: 115
                ))
                .frame(width: 330, height: 330)
                .blendMode(.screen)
                .offset(y: 80)
        }
        .frame(width: Self.width)
    }
}

// MARK: - Air

/// Sparks, spores or snow in the level's own light, over the scene and gone
/// before the dock. Nothing is read through them.
struct ShaftMotes: View {
    let color: Color
    let air: DungeonShaftScene.Air

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for index in 0..<26 {
                    let seed = Double(index) * 0.731
                    let period = (air == .drifting ? 16.0 : 8.0) + (seed * 5.3).truncatingRemainder(dividingBy: 5)
                    let phase = (t / period + seed).truncatingRemainder(dividingBy: 1)
                    let travel = air == .falling ? phase : 1 - phase
                    let x = size.width * (seed * 4.7).truncatingRemainder(dividingBy: 1) + sin(t * 0.8 + seed * 7) * 12
                    let y = size.height * travel
                    let twinkle = 0.45 + 0.35 * sin(t * 2.1 + seed * 9)
                    context.opacity = sin(phase * .pi) * twinkle
                    let radius = 0.8 + (seed * 3.1).truncatingRemainder(dividingBy: 1) * 1.7
                    context.fill(
                        Path(ellipseIn: CGRect(x: x - radius, y: y - radius, width: radius * 2, height: radius * 2)),
                        with: .color(color)
                    )
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Depth rail

/// The whole way down at a glance: a stud per level, tap to ride there.
struct ShaftDepthRail: View {
    let dungeons: [DungeonInfo]
    let focusId: String?
    let isOpen: (DungeonInfo) -> Bool
    let onPick: (DungeonInfo) -> Void

    var body: some View {
        VStack(spacing: 0) {
            ForEach(dungeons) { dungeon in
                Button { onPick(dungeon) } label: {
                    stud(dungeon)
                        .frame(width: LayoutConstants.touchMin)
                        // Twelve levels: the studs close up on a short phone.
                        .frame(minHeight: 28, maxHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(isOpen(dungeon) ? dungeon.name : "\(dungeon.name), sealed")
                .accessibilityAddTraits(dungeon.id == focusId ? .isSelected : [])
            }
        }
        .background {
            Rectangle()
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.65))
                .frame(width: 2)
                .padding(.vertical, 22)
        }
    }

    private func stud(_ dungeon: DungeonInfo) -> some View {
        let isHere = dungeon.id == focusId
        let rim = isHere ? DarkFantasyTheme.shaftInk
            : isOpen(dungeon) ? DarkFantasyTheme.gold : DarkFantasyTheme.shaftInkSealed.opacity(0.7)
        let fill = isHere ? DungeonShaftScene.scene(for: dungeon).light
            : isOpen(dungeon) ? DarkFantasyTheme.gold : DarkFantasyTheme.shaftSocket
        let side: CGFloat = isHere ? 15 : 10
        return Rectangle()
            .fill(fill)
            .overlay(Rectangle().strokeBorder(rim, lineWidth: 2))
            .frame(width: side, height: side)
            .rotationEffect(.degrees(45))
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
            .animation(.easeOut(duration: MotionConstants.fast), value: isHere)
    }
}

// MARK: - Boss sockets

/// Ten sockets, one per boss: beaten ones crossed out in blood, the next one
/// ringed in gold, the rest still in the dark.
struct ShaftBossRow: View {
    let bosses: [BossInfo]
    let defeated: Int
    let isSealed: Bool
    var side: CGFloat = 32

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(bosses.enumerated()), id: \.offset) { index, boss in
                if index > 0 { Spacer(minLength: 2) }
                socket(boss, isSlain: !isSealed && index < defeated, isNext: !isSealed && index == defeated)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isSealed ? "\(bosses.count) bosses" : "\(min(defeated, bosses.count)) of \(bosses.count) bosses beaten")
    }

    private func socket(_ boss: BossInfo, isSlain: Bool, isNext: Bool) -> some View {
        ZStack {
            Circle().fill(DarkFantasyTheme.shaftSocket)
            if isSlain || isNext {
                BossArtImage(boss: boss, kind: .portrait, style: isSlain ? .defeated : .lit, contentMode: .fill)
                    .frame(width: side, height: side)
                    .clipShape(Circle())
            }
            if isSlain {
                ShaftCross()
                    .stroke(DarkFantasyTheme.shaftSlain, style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
                    .padding(6)
            }
        }
        .frame(width: side, height: side)
        .overlay(Circle().strokeBorder(isNext ? DarkFantasyTheme.gold : DarkFantasyTheme.shaftSocketRim,
                                       lineWidth: isNext ? 2 : 1))
        .shadow(color: isNext ? DarkFantasyTheme.gold.opacity(0.7) : .clear, radius: 6)
    }
}

private struct ShaftCross: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}
