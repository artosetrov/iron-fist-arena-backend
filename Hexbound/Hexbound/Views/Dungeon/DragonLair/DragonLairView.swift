import SwiftUI

// MARK: - The dragon's lair

/// The Fate Dragon's own place (2026-12-23, Art: "like the adventures, but with
/// one boss, the dragon from the lore; super baroque, super scary; for now only
/// graphics and a Coming Soon sign"; canvas "Hexbound — логово дракона"). The
/// way in is the medallion in the dungeon shaft.
///
/// Nothing here reaches the server and nothing can be played: he wakes, four
/// heroes, one of each class, throw their dice at him, and a sign hangs in
/// front. The clock is `LairScript`, the painting is the `dragonLair` shader.
struct DragonLairView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var start = Date()
    @State private var tappedAt: Double?
    @State private var gaze = LairGaze()
    @State private var isNamed = false
    @State private var isLoreOpen = false

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let layout = LairLayout(
                size: CGSize(width: outer.size.width, height: outer.size.height + insets.top + insets.bottom),
                topInset: insets.top, bottomInset: insets.bottom
            )
            ZStack(alignment: .top) {
                DarkFantasyTheme.lairShade
                LairDragonPainting(start: start, tappedAt: tappedAt, gaze: gaze, layout: layout, isStill: reduceMotion)
                scrims
                LairSign(start: start, tappedAt: tappedAt, layout: layout, isStill: reduceMotion)
                LairFight(start: start, tappedAt: tappedAt, layout: layout, isStill: reduceMotion)
                dragonTouch(layout: layout)
                header(layout: layout)
                if isLoreOpen {
                    DragonLorePanel(layout: layout) { closeLore() }
                        .transition(.opacity)
                }
            }
            .frame(width: layout.size.width, height: layout.size.height)
            .clipped()
            .ignoresSafeArea()
        }
        .background(DarkFantasyTheme.lairShade.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { AmbientManager.shared.setZone(.dungeon) }
        .task { await runCues() }
    }

    private var scrims: some View {
        VStack(spacing: 0) {
            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.lairShade.opacity(0.86), location: 0),
                .init(color: DarkFantasyTheme.lairShade.opacity(0.38), location: 0.6),
                .init(color: DarkFantasyTheme.lairShade.opacity(0), location: 1),
            ], startPoint: .top, endPoint: .bottom)
            .frame(height: 150)
            Spacer(minLength: 0)
            LinearGradient(stops: [
                .init(color: DarkFantasyTheme.lairShade.opacity(0), location: 0),
                .init(color: DarkFantasyTheme.lairShade.opacity(0.72), location: 0.45),
                .init(color: DarkFantasyTheme.lairShade, location: 0.88),
            ], startPoint: .top, endPoint: .bottom)
            .frame(height: 250)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Cues

    /// Sounds and haptics on the clock's beats. Runs once: coming back to the
    /// app does not wake him again.
    private func runCues() async {
        guard !isNamed else { return }
        guard !reduceMotion else {
            isNamed = true
            return
        }
        start = Date()
        func wait(until time: Double) async throws {
            let left = time - Date().timeIntervalSince(start)
            if left > 0 { try await Task.sleep(for: .seconds(left)) }
        }
        do {
            try await wait(until: 1.75)
            HapticManager.light()
            try await wait(until: LairScript.roarAt)
            SFXManager.shared.play(.dragonRoar)
            HapticManager.heavy()
            try await wait(until: LairScript.signAt)
            SFXManager.shared.play(.chainRattle)
            HapticManager.medium()
            withAnimation(.easeOut(duration: MotionConstants.reward)) { isNamed = true }
        } catch {
            // Left before he was awake.
        }
    }

    private func provoke() {
        let time = Date().timeIntervalSince(start)
        guard !reduceMotion, time > 4 else { return }
        // Not over a roar that is still going on.
        guard LairScript.roar(at: time, tappedAt: tappedAt) < 0.05 else { return }
        tappedAt = time
        SFXManager.shared.play(.dragonRoar)
        HapticManager.heavy()
    }

    // MARK: - Touch

    /// He follows the finger, and answers a touch.
    private func dragonTouch(layout: LairLayout) -> some View {
        let top = layout.point(x: 0, y: 180).y
        let bottom = layout.point(x: 0, y: 650).y
        return Rectangle()
            .fill(DarkFantasyTheme.lairShade.opacity(0.001))
            .frame(width: layout.size.width, height: max(0, bottom - top))
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        gaze.aim = CGPoint(
                            x: max(-1, min(1, value.location.x / layout.size.width * 2 - 1)),
                            y: max(-1, min(1, value.location.y / max(1, bottom - top) * 2 - 1))
                        )
                        if value.translation == .zero { provoke() }
                    }
                    .onEnded { _ in gaze.aim = .zero }
            )
            .accessibilityElement()
            .accessibilityLabel("The Fate Dragon, awake. Four heroes throw their dice at him")
            .accessibilityAddTraits(.isImage)
            .offset(y: top)
    }

    // MARK: - Header

    private func header(layout: LairLayout) -> some View {
        ZStack {
            Text("The Dragon's Lair")
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .subtleShadow()
                .padding(.horizontal, LairLayout.headerSide + LayoutConstants.spaceSM)
                .opacity(isNamed ? 1 : 0)
                .accessibilityAddTraits(.isHeader)
            HStack {
                Button {
                    SFXManager.shared.play(.uiTap)
                    if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
                } label: {
                    Image("ui-back-gold")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 24, height: 21)
                }
                .buttonStyle(.forgedIcon(.round, size: LairLayout.headerSide))
                .accessibilityLabel("Go back")

                Spacer()

                Button {
                    SFXManager.shared.play(.uiTap)
                    withAnimation(.easeOut(duration: MotionConstants.fast)) { isLoreOpen = true }
                } label: {
                    LairInfoGlyph()
                        .fill(DarkFantasyTheme.goldBright)
                        .frame(width: 12, height: 24)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                }
                .buttonStyle(.forgedIcon(.round, size: LairLayout.headerSide))
                .accessibilityLabel("About the Fate Dragon")
            }
        }
        .frame(height: LairLayout.headerSide)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, layout.headerTop)
        .accessibilityHidden(isLoreOpen)
    }

    private func closeLore() {
        SFXManager.shared.play(.uiTap)
        withAnimation(.easeOut(duration: MotionConstants.fast)) { isLoreOpen = false }
    }
}

// MARK: - Layout

/// The 402 × 874 drawing on this phone: scaled to cover it, and pulled up on a
/// short one so the party still stands above the sign.
struct LairLayout {
    let size: CGSize
    let topInset: CGFloat
    let bottomInset: CGFloat

    static let headerSide: CGFloat = 48
    /// Where the sign's skull starts in the drawing.
    private static let signLine: CGFloat = 677

    var scale: CGFloat { max(size.width / 402, size.height / 874) }
    var headerTop: CGFloat { max(topInset, LayoutConstants.spaceMD) }

    var signWidth: CGFloat { 320 * min(1.1, size.width / 402) }
    var signHeight: CGFloat { signWidth * 1264 / 2286 }
    var signTop: CGFloat { size.height - max(bottomInset - 14, 12) - signHeight }

    var shift: CGFloat { min(0, signTop - Self.signLine * scale) }

    func point(x: CGFloat, y: CGFloat) -> CGPoint {
        CGPoint(x: size.width / 2 + (x - 201) * scale, y: y * scale + shift)
    }
}

// MARK: - Gaze

/// Where he looks, easing after the finger. A plain class on purpose: only the
/// painting reads it, on its own clock.
@MainActor
final class LairGaze {
    var aim = CGPoint.zero
    private var current = CGPoint.zero

    func step() -> CGPoint {
        current.x += (aim.x - current.x) * 0.12
        current.y += (aim.y - current.y) * 0.12
        return current
    }
}

// MARK: - Painting

private struct LairDragonPainting: View {
    let start: Date
    let tappedAt: Double?
    let gaze: LairGaze
    let layout: LairLayout
    let isStill: Bool

    /// The picture moves slowly; thirty frames are plenty for a full-screen shader.
    private var interval: Double { ProcessInfo.processInfo.isLowPowerModeEnabled ? 1.0 / 20 : 1.0 / 30 }

    var body: some View {
        TimelineView(.animation(minimumInterval: interval, paused: isStill)) { timeline in
            let time = isStill ? LairScript.stillTime : max(0, timeline.date.timeIntervalSince(start))
            let pose = isStill ? .still : LairDragonPose(time: time, tappedAt: tappedAt)
            Rectangle()
                .fill(DarkFantasyTheme.lairShade)
                .colorEffect(shader(time: isStill ? 1 : time, pose: pose, gaze: isStill ? .zero : gaze.step()))
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func shader(time: Double, pose: LairDragonPose, gaze: CGPoint) -> Shader {
        let kick = pose.roar * 5
        return ShaderLibrary.dragonLair(
            .float3(layout.scale, layout.shift, layout.size.width),
            .float(time),
            .float2(pose.eyes),
            .float4(pose.runes, pose.jaw, pose.light, pose.lightning),
            .float2(pose.roar, pose.hit),
            .float2(gaze),
            .float2(sin(time * 61) * kick / 516, cos(time * 53) * kick / 918),
            .image(Image("lair-dragon"))
        )
    }
}

// MARK: - Fight

private struct LairFight: View {
    let start: Date
    let tappedAt: Double?
    let layout: LairLayout
    let isStill: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: isStill)) { timeline in
            let time = isStill ? LairScript.stillTime : max(0, timeline.date.timeIntervalSince(start))
            let roar = isStill ? 0 : LairScript.roar(at: time, tappedAt: tappedAt)
            Canvas { context, _ in
                let origin = layout.point(x: 0, y: 0)
                context.translateBy(x: origin.x, y: origin.y)
                context.scaleBy(x: layout.scale, y: layout.scale)
                DragonLairParty(time: time, roar: roar, isStill: isStill).draw(in: &context)
            }
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Sign

/// The board that comes down on two chains once he has shown himself.
private struct LairSign: View {
    let start: Date
    let tappedAt: Double?
    let layout: LairLayout
    let isStill: Bool

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60, paused: isStill)) { timeline in
            let time = isStill ? LairScript.stillTime : max(0, timeline.date.timeIntervalSince(start))
            hanging
                .drawingGroup()
                .rotationEffect(.degrees(isStill ? 0 : tilt(time)), anchor: .top)
                .offset(y: isStill ? 0 : drop(time))
        }
        .frame(width: layout.size.width, height: layout.size.height, alignment: .top)
        .allowsHitTesting(false)
    }

    private var hanging: some View {
        let width = layout.signWidth
        return VStack(spacing: 0) {
            HStack(spacing: 0) {
                chain
                Spacer(minLength: 0)
                chain
            }
            .frame(width: width * 0.744)
            .frame(height: layout.signTop + layout.signHeight * 0.05)
            // They come out of the dark under the header.
            .mask {
                VStack(spacing: 0) {
                    DarkFantasyTheme.lairShade.opacity(0).frame(height: layout.headerTop + LairLayout.headerSide + 20)
                    LinearGradient(colors: [DarkFantasyTheme.lairShade.opacity(0), DarkFantasyTheme.lairShade],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: 62)
                    DarkFantasyTheme.lairShade
                }
            }
            board
                .padding(.top, -layout.signHeight * 0.05)
        }
    }

    private var chain: some View {
        ShaftChain(width: 18).brightness(-0.08)
    }

    private var board: some View {
        let unit = layout.signWidth / 320
        return Image("lair-sign")
            .resizable()
            .interpolation(.high)
            .frame(width: layout.signWidth, height: layout.signHeight)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 10, y: 8)
            .overlay(alignment: .top) {
                VStack(spacing: 0) {
                    Text("Coming Soon")
                        .font(DarkFantasyTheme.lairSign)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 2)
                    Text("He has never lost a throw")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.shaftInk)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                }
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 250 * unit)
                .padding(.top, 62 * unit)
            }
            .accessibilityElement(children: .combine)
    }

    private func drop(_ time: Double) -> Double {
        let since = time - LairScript.signAt
        let away = Double(layout.size.height) + 40
        guard since > 0 else { return -away }
        var y = -away * exp(-since * 7) * cos(since * 5)
        if since > 0.35 { y += 9 * exp(-(since - 0.35) * 4) * sin((since - 0.35) * 16) }
        return y
    }

    private func tilt(_ time: Double) -> Double {
        let since = max(0, time - LairScript.signAt)
        let roar = LairScript.roar(at: time, tappedAt: tappedAt)
        return 3.4 * exp(-since * 0.8) * sin(since * 3.6) + 0.35 * sin(time * 0.9) + roar * 0.6 * sin(time * 13)
    }
}

// MARK: - Lore

/// Who he is, who it takes, and when.
private struct DragonLorePanel: View {
    let layout: LairLayout
    let onClose: () -> Void

    var body: some View {
        ZStack {
            DarkFantasyTheme.lairShade.opacity(DarkFantasyTheme.opacityOpaque)
                .contentShape(Rectangle())
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)
            ViewThatFits(in: .vertical) {
                content
                ScrollView(.vertical, showsIndicators: false) { content }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, layout.headerTop)
            .padding(.bottom, max(layout.bottomInset, LayoutConstants.spaceMD))
        }
        .accessibilityAddTraits(.isModal)
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            Text("The Fate Dragon")
                .font(DarkFantasyTheme.shaftName)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .frame(maxWidth: .infinity)
                .accessibilityAddTraits(.isHeader)
            line("A god died here. We carved his bones into dice. His last breath became the Hex, and this thing drank it. He has been rotting ever since, and he has never lost a throw. Grothmund played him once. That is where his flesh went.")

            ForgedDivider(showsBoss: false).padding(.vertical, LayoutConstants.spaceSM)
            heading("The final trial")
            line("Four players, one of each class. Nobody beats him alone.")
            HStack(spacing: 0) {
                ForEach(LairScript.Hero.allCases, id: \.self) { hero in
                    VStack(spacing: 0) {
                        Image(hero.sprite)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .accessibilityHidden(true)
                        Text(hero.characterClass.displayName)
                            .font(DarkFantasyTheme.shaftLevel)
                            .foregroundStyle(DarkFantasyTheme.shaftInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .frame(maxWidth: .infinity)
                }
            }

            ForgedDivider(showsBoss: false).padding(.vertical, LayoutConstants.spaceSM)
            heading("When it opens")
            line("Coming soon. Until then: slay the lord of every dungeon, reach the highest level and fill your dice with runes.")

            Button("Close", action: onClose)
                .buttonStyle(.secondary)
                .padding(.top, LayoutConstants.spaceSM)
        }
        .padding(.top, 46)
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.bottom, LayoutConstants.spaceLG)
        .forgedPanel()
        .overlay(alignment: .top) {
            Image("lair-medallion")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 96)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 5)
                .offset(y: -50)
                .accessibilityHidden(true)
        }
        .padding(.top, 52)
    }

    private func heading(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.lairHeading)
            .foregroundStyle(DarkFantasyTheme.goldBright)
            .accessibilityAddTraits(.isHeader)
    }

    private func line(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.shaftInk)
            .fixedSize(horizontal: false, vertical: true)
    }
}

/// The «i» of the round plate, cut like the title face.
private struct LairInfoGlyph: Shape {
    func path(in rect: CGRect) -> Path {
        let points: [[CGPoint]] = [
            [.init(x: 6, y: 0), .init(x: 9.6, y: 3.6), .init(x: 6, y: 7.2), .init(x: 2.4, y: 3.6)],
            [.init(x: 1, y: 9.4), .init(x: 9, y: 9.4), .init(x: 9, y: 20.4), .init(x: 11.6, y: 20.4),
             .init(x: 11.6, y: 24), .init(x: 0.6, y: 24), .init(x: 0.6, y: 20.4), .init(x: 3.4, y: 20.4),
             .init(x: 3.4, y: 13), .init(x: 1, y: 13)],
        ]
        var path = Path()
        for shape in points {
            path.addLines(shape.map {
                CGPoint(x: rect.minX + $0.x * rect.width / 12, y: rect.minY + $0.y * rect.height / 24)
            })
            path.closeSubpath()
        }
        return path
    }
}

// MARK: - The way in

/// The dragon's face on an iron medallion, hanging in the shaft. His eyes burn.
struct DragonLairMedallion: View {
    let side: CGFloat
    /// The name must not grow with the face when the camera dives in.
    var isOpening = false
    let onTap: () -> Void
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: onTap) {
            VStack(spacing: LayoutConstants.space2XS) {
                Image("lair-medallion")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: side, height: side)
                    .shadow(color: DarkFantasyTheme.lairHex.opacity(0.5), radius: 12)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 6, y: 5)
                    .overlay { eyes }
                Text("Dragon's Lair")
                    .font(DarkFantasyTheme.lairLabel)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 5)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                    .fixedSize()
                    .opacity(isOpening ? 0 : 1)
                    .animation(.easeOut(duration: MotionConstants.fast * 0.5), value: isOpening)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("The Dragon's Lair")
        .accessibilityHint("Coming soon")
    }

    private var eyes: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 15, paused: reduceMotion)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                context.opacity = reduceMotion ? 0.7 : 0.62 + 0.38 * sin(t * 1.7)
                for x in [0.41, 0.59] {
                    let center = CGPoint(x: size.width * x, y: size.height * 0.465)
                    let radius = size.width * 0.12
                    context.fill(
                        Path(ellipseIn: CGRect(x: center.x - radius, y: center.y - radius,
                                               width: radius * 2, height: radius * 2)),
                        with: .radialGradient(
                            Gradient(colors: [DarkFantasyTheme.lairSpark, DarkFantasyTheme.lairHex.opacity(0.6),
                                              DarkFantasyTheme.lairHex.opacity(0)]),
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
