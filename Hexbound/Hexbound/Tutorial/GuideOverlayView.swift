import SwiftUI

// MARK: - Guide overlay (root, over every screen)
//
// The smoke veil with a hole cut where the step's anchor is, the forged
// brackets round the hole, the gauntlet that presses on it (or the arrow
// that points at it), and the speech box with the speaker's face in its
// chained socket and the name on the gold tab. Pieces: `Assets.xcassets/Guide`
// (`scripts/guide_assets.py`). Every moving piece reads one clock; Reduce
// Motion holds them still. Touches pass through the hole only — the hole is
// cut out of the veil's hit shape too (even-odd), so the real button under it
// takes the tap.

struct GuideOverlayView: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        let guide = GuideManager.shared
        if let step = guide.visibleStep, isQuiet {
            // The insets come from the outer reader: inside `.ignoresSafeArea()`
            // they read 0, and SKIP TIPS sat under the Dynamic Island.
            GeometryReader { safe in
            GeometryReader { geo in
                let origin = geo.frame(in: .global).origin
                let hole = step.anchor
                    .flatMap { guide.frames[$0] }
                    .map { $0.offsetBy(dx: -origin.x, dy: -origin.y).padded(step.holePad) }
                GuideStage(
                    step: step,
                    line: step.words(guide.battle, in: language),
                    voice: step.voice?(guide.battle) ?? [step.line(guide.battle)],
                    language: language,
                    hole: hole,
                    size: geo.size,
                    safeTop: safe.safeAreaInsets.top,
                    safeBottom: safe.safeAreaInsets.bottom,
                    missCount: guide.missCount,
                    reduceMotion: reduceMotion
                )
                .task(id: step.id) {
                    await releaseIfUnreachable(step: step, screen: geo.frame(in: .global))
                }
                .modifier(GuideVoice(stepId: step.id, parts: step.voice?(guide.battle) ?? [step.line(guide.battle)], language: language))
            }
            .ignoresSafeArea()
            }
            .transition(.opacity)
        }
    }

    /// Three seconds with the hole off screen and the guide lets go: a new hero
    /// must never be stuck behind the veil (QA 2026-12-22).
    private func releaseIfUnreachable(step: GuideStep, screen: CGRect) async {
        guard step.anchor != nil else { return }
        var secondsLost = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(1))
            guard !Task.isCancelled else { return }
            secondsLost = GuideManager.shared.isHoleReachable(in: screen) ? 0 : secondsLost + 1
            if secondsLost >= 3 {
                GuideManager.shared.holeUnreachable(stepId: step.id)
                return
            }
        }
    }

    /// No guide over a ceremony, a loader or the gate's arrival.
    private var isQuiet: Bool {
        !appState.isLoading
            && appState.gateArrival == nil
            && appState.activeModal == nil
            && appState.claimRewardConfig == nil
            && appState.activeRankUp == nil
    }
}

// MARK: - Voice

/// Reads the step aloud, and stops with it.
private struct GuideVoice: ViewModifier {
    let stepId: String
    let parts: [String]
    let language: GameLanguage

    func body(content: Content) -> some View {
        content
            .task(id: [stepId, language.rawValue] + parts) {
                // The last step's line must not run on over this one.
                NPCVoice.shared.stop()
                NPCVoice.shared.speak(parts, in: language)
            }
            .onDisappear { NPCVoice.shared.stop(parts: parts, in: language) }
    }
}

// MARK: - Stage

private struct GuideStage: View {
    let step: GuideStep
    let line: String
    /// What is said of it: the recordings leave the figures out.
    let voice: [String]
    let language: GameLanguage
    let hole: CGRect?
    let size: CGSize
    let safeTop: CGFloat
    let safeBottom: CGFloat
    let missCount: Int
    let reduceMotion: Bool

    /// The speech box grows with its line; the layout follows.
    @State private var speechHeight: CGFloat = GuideSpeechBox.minHeight

    private var hard: Bool { step.mode == .hard }
    private var radius: CGFloat { LayoutConstants.radiusLG }

    var body: some View {
        TimelineView(.animation(paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
            ZStack(alignment: .topLeading) {
                veil
                if let scene = step.scene { sceneArt(scene) }
                if let hole {
                    GuideHalo(hole: hole, radius: radius, t: t)
                    GuideBrackets(hole: hole, screen: size, t: t)
                    if step.advance == .tap {
                        // A tap step: the lit thing is shown, not used.
                        Color.clear
                            .contentShape(Rectangle())
                            .frame(width: hole.width, height: hole.height)
                            .offset(x: hole.minX, y: hole.minY)
                            .onTapGesture { GuideManager.shared.tapped(inHole: true) }
                    }
                    if step.presses {
                        GuidePress(hole: hole, t: t)
                    } else {
                        GuidePointer(hole: hole, t: t, safeTop: safeTop)
                    }
                }
                speech
                if !hard { skipButton }
            }
            .frame(width: size.width, height: size.height, alignment: .topLeading)
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: Veil

    @ViewBuilder
    private var veil: some View {
        let shape = GuideHoleShape(hole: hole ?? .zero, radius: radius)
        let art = Image("guide-veil")
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: size.height)
            .clipped()
            .opacity(hard ? 0.9 : (step.keepsAboveClear ? 0.45 : 0.74))
            .mask(shape.fill(style: FillStyle(eoFill: true)))
            .animation(.easeInOut(duration: MotionConstants.normal), value: hole)
        if hard {
            art
                .contentShape(shape, eoFill: true)
                .onTapGesture { GuideManager.shared.tapped(inHole: false) }
        } else if step.scene != nil {
            // A soft introduction still hides the screen behind its painting:
            // a tap past the box pressed a shop tab nobody could see, and the
            // guide lost its item (2026-12-22). Tap anywhere to go on.
            art
                .contentShape(Rectangle())
                .onTapGesture { GuideManager.shared.tapped(inHole: false) }
        } else {
            // Soft: dims, blocks nothing.
            art.allowsHitTesting(false)
        }
    }

    private func sceneArt(_ name: String) -> some View {
        let height = size.height * 0.62
        return Image(name)
            .resizable()
            .scaledToFill()
            .frame(width: size.width, height: height)
            .clipped()
            .overlay {
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.55), location: 0),
                        .init(color: .clear, location: 0.22),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
            // Sinks into the veil: a fade to a flat colour ended on a line.
            .mask {
                LinearGradient(
                    stops: [
                        .init(color: .black, location: 0.7),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: Speech

    /// Opposite the hole: under it when it sits high, over it when low.
    private var speechTop: CGFloat {
        // Never past the home indicator, whatever the line's length.
        let lowest = size.height - safeBottom - speechHeight - 16
        if step.scene != nil { return min(size.height * 0.62 - 24, lowest) }
        guard let hole else { return lowest }
        // Under SKIP TIPS, over the card's picture.
        if step.keepsAboveClear { return safeTop + 60 }
        if hole.midY > size.height * 0.5 {
            return max(safeTop + 24, hole.minY - speechHeight - 104)
        }
        return min(hole.maxY + 104, lowest)
    }

    private var speech: some View {
        GuideSpeechBox(
            speaker: step.speaker,
            name: language.city(step.speaker.name),
            line: NPCLine(line, spoken: voice, language: language),
            hint: language.city(hint),
            art: step.art,
            missCount: missCount,
            onTap: { GuideManager.shared.tapped(inHole: false) }
        )
        .frame(width: min(size.width - 2 * LayoutConstants.spaceSM, 420))
        .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { speechHeight = $0 }
        .position(x: size.width / 2, y: speechTop + speechHeight / 2)
        .animation(.easeInOut(duration: MotionConstants.normal), value: speechTop)
    }

    private var hint: String {
        if let own = step.hint { return own }
        switch step.advance {
        case .tap: return "TAP TO GO ON"
        case .appears, .event: return hole == nil ? "" : "TAP WHERE THE HAND POINTS"
        }
    }

    private var skipButton: some View {
        Button(tr("SKIP TIPS", "ПРОПУСТИТЬ")) { GuideManager.shared.skipTips() }
            .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
            .position(x: step.keepsAboveClear ? 80 : size.width - 80, y: safeTop + 28)
    }
}

private extension CGRect {
    func padded(_ pad: EdgeInsets) -> CGRect {
        CGRect(x: minX - pad.leading, y: minY - pad.top,
               width: width + pad.leading + pad.trailing, height: height + pad.top + pad.bottom)
    }
}

// MARK: - Hole shape (even-odd: the screen minus the lit rect)

struct GuideHoleShape: Shape {
    var hole: CGRect
    var radius: CGFloat

    var animatableData: AnimatablePair<AnimatablePair<CGFloat, CGFloat>, AnimatablePair<CGFloat, CGFloat>> {
        get { .init(.init(hole.origin.x, hole.origin.y), .init(hole.size.width, hole.size.height)) }
        set {
            hole = CGRect(x: newValue.first.first, y: newValue.first.second,
                          width: newValue.second.first, height: newValue.second.second)
        }
    }

    func path(in rect: CGRect) -> Path {
        var path = Path(rect)
        if hole.width > 0, hole.height > 0 {
            path.addRoundedRect(in: hole, cornerSize: CGSize(width: radius, height: radius))
        }
        return path
    }
}

// MARK: - Pieces

/// Gold light round the hole, breathing.
private struct GuideHalo: View {
    let hole: CGRect
    let radius: CGFloat
    let t: Double

    var body: some View {
        let breath = CGFloat(0.5 + 0.5 * sin(t * 2 * .pi / 1.4))
        RoundedRectangle(cornerRadius: radius)
            .stroke(DarkFantasyTheme.goldBright.opacity(Double(0.55 + 0.35 * breath)), lineWidth: 2)
            .shadow(color: DarkFantasyTheme.gold.opacity(Double(0.35 + 0.35 * breath)), radius: 10 + 8 * breath)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 2)
            .frame(width: hole.width, height: hole.height)
            .offset(x: hole.minX, y: hole.minY)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

/// Four forged brackets that pinch in and out round the hole.
private struct GuideBrackets: View {
    let hole: CGRect
    /// The corners stay whole when the hole runs to the screen's edge.
    let screen: CGSize
    let t: Double

    private static let size: CGFloat = 36
    private static let overhang: CGFloat = 12

    var body: some View {
        let pinch = CGFloat(4 * (0.5 + 0.5 * sin(t * 2 * .pi / 1.4)))
        let s = Self.size, o = Self.overhang
        ZStack(alignment: .topLeading) {
            corner("guide-corner-tl", x: hole.minX - o + pinch, y: hole.minY - o + pinch)
            corner("guide-corner-tr", x: hole.maxX - s + o - pinch, y: hole.minY - o + pinch)
            corner("guide-corner-bl", x: hole.minX - o + pinch, y: hole.maxY - s + o - pinch)
            corner("guide-corner-br", x: hole.maxX - s + o - pinch, y: hole.maxY - s + o - pinch)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func corner(_ name: String, x: CGFloat, y: CGFloat) -> some View {
        Image(name)
            .resizable()
            .frame(width: Self.size, height: Self.size)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 3, y: 2)
            .offset(
                x: min(max(x, 2), screen.width - Self.size - 2),
                y: min(max(y, 2), screen.height - Self.size - 2)
            )
    }
}

/// The gauntlet pressing on the hole, and the ring that spreads where it presses.
private struct GuidePress: View {
    let hole: CGRect
    let t: Double

    private static let width: CGFloat = 50
    private static let height: CGFloat = 105
    /// Fingertip, as a fraction of the sprite's width (the finger is off-centre).
    private static let tipX: CGFloat = 0.59

    var body: some View {
        let cycle = CGFloat((t / 1.4).truncatingRemainder(dividingBy: 1))
        // The finger lands on the middle of the target, whatever it is (Art,
        // 2026-12-24: at 82 % of the height it pointed under the button).
        // Down, hold, up: the press is the middle of the cycle.
        let lift: CGFloat = 18 * (1 - max(0, sin(cycle * .pi)))
        let tip = CGPoint(x: hole.midX, y: hole.midY)
        // The ring opens right after the finger touches.
        let ring: CGFloat = max(0, (cycle - 0.5) / 0.5)
        let ringSize: CGFloat = 24 + 56 * ring
        ZStack(alignment: .topLeading) {
            Image("guide-ring")
                .resizable()
                .frame(width: ringSize, height: ringSize)
                .opacity(ring > 0 ? Double(1 - ring) : 0)
                .offset(x: tip.x - ringSize / 2, y: tip.y - ringSize / 2)
            Image("guide-gauntlet")
                .resizable()
                .frame(width: Self.width, height: Self.height)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 6, y: 5)
                .offset(x: tip.x - Self.width * Self.tipX, y: tip.y - Self.height - lift)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The forged arrow over the hole (under it, turned, when the hole sits high).
private struct GuidePointer: View {
    let hole: CGRect
    let t: Double
    let safeTop: CGFloat

    private static let width: CGFloat = 40
    private static let height: CGFloat = 71

    var body: some View {
        let bob = CGFloat(8 * (0.5 + 0.5 * sin(t * 2 * .pi)))
        let below = hole.minY - Self.height - 16 < safeTop + 8
        let y = below ? hole.maxY + 12 + bob : hole.minY - Self.height - 10 - bob
        Image("guide-arrow")
            .resizable()
            .frame(width: Self.width, height: Self.height)
            .rotationEffect(.degrees(below ? 180 : 0))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 5, y: 4)
            .offset(x: hole.midX - Self.width / 2, y: y)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Speech box

private struct GuideSpeechBox: View {
    /// Three lines and the hint. A longer line makes the box taller: at a fixed
    /// 148 pt "TAP TO GO ON" fell onto the frame (QA 2026-12-22).
    static let minHeight: CGFloat = 148

    let speaker: NPCSpeaker
    let name: String
    let line: NPCLine
    let hint: String
    let art: GuideArt?
    let missCount: Int
    let onTap: () -> Void

    @State private var shake: CGFloat = 0
    @State private var typing = NPCTyping()

    var body: some View {
        ZStack(alignment: .topLeading) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                NPCSpokenLine(line: line, typing: typing, size: .remark)
                if let art { GuideArtView(art: art).padding(.top, LayoutConstants.spaceSM) }
                Spacer(minLength: LayoutConstants.spaceXS)
                if !hint.isEmpty {
                    Text(hint)
                        .font(DarkFantasyTheme.guideHint)
                        .tracking(1.5)
                        .foregroundStyle(DarkFantasyTheme.gold)
                }
            }
            .padding(.leading, 74)
            .padding(.trailing, LayoutConstants.spaceMD)
            .padding(.top, 30)
            .padding(.bottom, LayoutConstants.spaceMD)
            .frame(maxWidth: .infinity, minHeight: Self.minHeight - 12, alignment: .topLeading)
            .background { ForgedPanel(small: true) }
            .padding(.leading, 34)
            .padding(.top, 12)

            // The speaker's face in the chained socket.
            ZStack(alignment: .top) {
                Image(speaker.face)
                    .resizable()
                    .scaledToFill()
                    .frame(width: 58, height: 58)
                    .clipShape(Circle())
                    .background(Circle().fill(DarkFantasyTheme.bgAbyss))
                    .padding(.top, 13)
                Image("guide-socket")
                    .resizable()
                    .frame(width: 84, height: 124)
            }
            .frame(width: 84, height: 124, alignment: .top)
            .offset(y: -2)
            .accessibilityHidden(true)

            NPCNamePlate(name: name)
                .offset(x: 96, y: -2)
                .accessibilityHidden(true)
        }
        .fixedSize(horizontal: false, vertical: true)
        .offset(x: shake)
        .contentShape(Rectangle())
        // The first tap lets the speaker finish.
        .onTapGesture {
            if typing.isBusy(with: line) {
                typing.finish(line)
            } else {
                onTap()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(name): \(line.plain)"))
        .accessibilityHint(Text(hint))
        .accessibilityAddTraits(.isButton)
        .onChange(of: missCount) { _, _ in
            withAnimation(.easeInOut(duration: 0.08).repeatCount(4, autoreverses: true)) { shake = 8 }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(340))
                withAnimation(.easeOut(duration: 0.1)) { shake = 0 }
            }
        }
    }
}

// MARK: - The line, shown

enum GuideArt {
    /// The two dice, what each is for, and the throw.
    case dice
    /// The green and the red number of the item card.
    case upgrade
}

private struct GuideArtView: View {
    let art: GuideArt
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// One hold, shake and flick.
    private static let throwTime = 2.4

    var body: some View {
        Group {
            switch art {
            case .dice:
                TimelineView(.animation(paused: reduceMotion)) { context in
                    dice(at: reduceMotion ? 0 : context.date.timeIntervalSinceReferenceDate
                        .truncatingRemainder(dividingBy: Self.throwTime))
                }
            case .upgrade:
                HStack(spacing: LayoutConstants.spaceLG) {
                    change(up: true, words: tr("STRONGER", "СИЛЬНЕЕ"))
                    change(up: false, words: tr("WEAKER", "СЛАБЕЕ"))
                }
            }
        }
        .frame(maxWidth: .infinity)
        // The line already says it.
        .accessibilityHidden(true)
    }

    /// Still until 0.6 s, shaken until 1.4 s, then up and away.
    private func dice(at time: Double) -> some View {
        let shake = (0.6..<1.4).contains(time) ? sin(time * 40) * 5 : 0
        let flight = max(0, min(1, (time - 1.4) / 0.6))
        let fade = time < 0.25 ? time / 0.25 : 1 - flight
        let opacity = reduceMotion ? 1 : fade

        return HStack(alignment: .bottom, spacing: LayoutConstants.spaceMD) {
            die("dice-face-attack", tr("STRIKE", "УДАР"), DarkFantasyTheme.diceSheetAttackText,
                x: shake, y: -flight * 26, opacity: opacity)
            Image("ui-arrow-up")
                .resizable()
                .scaledToFit()
                .frame(width: 28, height: 44)
                .opacity(reduceMotion || time >= 1.4 ? 1 : 0.3)
                .padding(.bottom, LayoutConstants.spaceLG)
            die("dice-face-guard", tr("GUARD", "ЗАЩИТА"), DarkFantasyTheme.diceSheetGuardText,
                x: -shake, y: -flight * 26, opacity: opacity)
        }
        // Room for the flight, so the dice never cross the words above.
        .padding(.top, 26)
    }

    private func die(_ asset: String, _ words: String, _ ink: Color,
                     x: Double, y: Double, opacity: Double) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Image(asset)
                .resizable()
                .scaledToFit()
                .frame(width: 48, height: 48)
                .offset(x: x, y: y)
                .opacity(opacity)
            Text(words)
                .font(DarkFantasyTheme.guideHint)
                .tracking(1.5)
                .foregroundStyle(ink)
        }
    }

    private func change(up: Bool, words: String) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ItemDelta(delta: up ? 2 : -2)
            Text(words)
                .font(DarkFantasyTheme.guideHint)
                .tracking(1.5)
                .foregroundStyle(up ? DarkFantasyTheme.textSuccess : DarkFantasyTheme.itemCardLoss)
        }
    }
}
