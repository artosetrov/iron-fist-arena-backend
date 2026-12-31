import SwiftUI

// MARK: - Launch (cold start)
//
// The launch IS the title screen: there is no separate splash. On a cold
// start the system launch screen is plain `launch-background` ink (Info.plist
// UILaunchScreen), the title art comes up out of it, the layered crest
// assembles in the spot it keeps (HexboundCrest), and a loader stands where
// the sign-in actions will be.
// When the session check is done the actions take the loader's place — or,
// with a saved session, the whole screen cross-fades into the game.

/// What the launch is doing. Owned by `HexboundApp`; `nil` once the launch is
/// over — and on every later visit to the title screen (e.g. after logout).
enum BootStage: Equatable {
    case openingGate     // restoring the saved session
    case summoningHero   // a session came back: loading the hero's world
    case ready           // done — the rail fills, then the hand-over

    /// The loader's line. `.ready` lasts a quarter second, so it keeps the
    /// line of the stage before it (see `TitleBootLoader`).
    var label: String {
        switch self {
        case .openingGate, .ready: return tr("Opening the gate", "Открываю ворота")
        case .summoningHero: return tr("Summoning your hero", "Зову твоего героя")
        }
    }
}

private struct BootStageKey: EnvironmentKey {
    static let defaultValue: BootStage? = nil
}

extension EnvironmentValues {
    /// Non-nil while the cold launch is in progress (see `BootStage`).
    var bootStage: BootStage? {
        get { self[BootStageKey.self] }
        set { self[BootStageKey.self] = newValue }
    }
}

// MARK: - Welcome

/// The title screen (Art, 2026-12-27, canvas "Hexbound: новый вход"): He Who Remembers
/// over the dragon's door and two buttons, PLAY and "I already have a hero". A player
/// who was here before finds his hero on a plate. Everything else is a sheet over the
/// scene (`SignInPanel`).
struct WelcomeView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.bootStage) private var bootStage
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var model: TitleSignIn
    @State private var stage = TitleStage()
    @State private var last: LastHero?
    /// The crest assembles once the scene is up behind it.
    @State private var crestShown = false

    private let isPosed: Bool

    private var isBooting: Bool { bootStage != nil }
    private var isSheetOpen: Bool { model.face != nil }

    /// `model`, `last`: a pose for the walk that takes pictures.
    @MainActor
    init(model: TitleSignIn? = nil, last: LastHero? = nil) {
        _model = State(initialValue: model ?? TitleSignIn())
        _last = State(initialValue: last)
        isPosed = model != nil
    }

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { safe in
                let bottom = safe.safeAreaInsets.bottom
                ZStack {
                    TitleBackdrop(stage: stage, rises: isBooting, isDimmed: isSheetOpen)
                    GeometryReader { screen in
                        titlePage(size: screen.size, bottom: bottom)
                    }
                    .ignoresSafeArea()
                    .opacity(isSheetOpen ? 0 : 1)
                    .allowsHitTesting(!isSheetOpen)
                    .accessibilityHidden(isSheetOpen)
                    .animation(.easeInOut(duration: MotionConstants.normal), value: isSheetOpen)
                }
            }
            // The keyboard moves the sheet, never the scene.
            .ignoresSafeArea(.keyboard)

            if isSheetOpen {
                sheet.transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
        .animation(MotionConstants.smooth, value: model.face)
        .opensSiteInside()
        .navigationBarHidden(true)
        .onAppear {
            if !isPosed {
                model.setup(appState: appState, cache: cache)
                last = LastHero.saved
                if !isBooting { hearLaunch() }
            }
            if isSheetOpen { stage.shot = .face }
            AudioManager.shared.playBGM("main-theme.mp3")
        }
        .task {
            // With the scene, and without it if it takes too long.
            for _ in 0..<16 where isBooting && !stage.isReady && !stage.hasFailed {
                try? await Task.sleep(for: .milliseconds(50))
            }
            // First his face alone.
            if isBooting && !reduceMotion { try? await Task.sleep(for: .seconds(0.45)) }
            crestShown = true
        }
        .onChange(of: last, initial: true) { _, hero in stage.hasPlate = hero != nil }
        .onChange(of: isSheetOpen) { _, isOpen in stage.shot = isOpen ? .face : .whole }
        .onChange(of: model.wait) { _, wait in
            if wait == .play {
                stage.shot = .door
            } else if !isSheetOpen, appState.currentScreen == .auth {
                // Still here: it did not open. On the way in the camera keeps going.
                stage.shot = .whole
            }
        }
        .onChange(of: isBooting) { _, boots in
            if !boots {
                last = LastHero.saved
                hearLaunch()
            }
        }
    }

    /// What the launch, or the session that has just ended, left to say.
    private func hearLaunch() {
        if let notice = appState.signInNotice {
            appState.signInNotice = nil
            model.tell(notice, again: notice == .offline ? appState.retryLaunch : nil)
        } else if appState.opensSignIn {
            appState.opensSignIn = false
            model.open(.ways)
        }
    }

    // MARK: - The title

    private func titlePage(size: CGSize, bottom: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            if crestShown { crest(on: size) }

            // The buttons and the small print stand on the dark, not on the five's legs.
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.72), location: 0.45),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.94), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: 210)
            .allowsHitTesting(false)

            // During the launch the actions keep their place under the loader.
            actions
                .overlay {
                    if let bootStage {
                        TitleBootLoader(stage: bootStage)
                            .transition(.opacity)
                    }
                }
                // Clear of the home indicator, and no more: the scene needs the room.
                .padding(.bottom, bottom > 0 ? 24 : LayoutConstants.spaceMS)
        }
        .frame(width: size.width, height: size.height, alignment: .bottom)
    }

    /// The layered crest on his chest: it assembles on a cold launch and is simply
    /// there on any later visit. Placed by the scene's own measure, 393 points wide.
    private func crest(on size: CGSize) -> some View {
        let unit = size.width / CGFloat(TitleScene.width), width: CGFloat = 300
        // On a short phone the plates below come up to the hands: a smaller crest.
        let isShort = size.height / unit < 780
        let top = 212 * unit, scale = (isShort ? 196 : 221) * unit / width
        return ZStack {
            // His cloak goes dark behind the letters.
            EllipticalGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.72), location: 0.46),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0.74),
                ],
                center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
            )
            .frame(width: 390 * unit, height: 266 * unit)
            .position(x: size.width / 2, y: top + 124 * unit)

            HexboundCrest(width: width, mode: isBooting ? .intro : .still)
                .scaleEffect(scale, anchor: .top)
                .position(x: size.width / 2, y: top + width * HexboundCrest.aspect / 2)
                .accessibilityHidden(true)

            Color.clear
                .frame(width: 221 * unit, height: 221 * unit)
                .position(x: size.width / 2, y: top + 110 * unit)
                .accessibilityElement()
                .accessibilityLabel("Skargath. Forge your fate.")
                .accessibilityAddTraits(.isHeader)
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
    }

    // MARK: - Actions

    private var actions: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            if let last {
                LastHeroPlate(hero: last)
                    .launchReveal(step: 0, hidden: isBooting)
            }
            playButton
                .background(alignment: .top) {
                    TitleRats(isRunning: !isBooting && !isSheetOpen && !model.isWaiting)
                        .padding(.horizontal, -LayoutConstants.screenPadding)
                        .offset(y: 3 - GateRatLane.rat.height)
                }
                .launchReveal(step: 1, hidden: isBooting)
            otherButton
                .disabled(model.isWaiting)
                .opacity(model.isWaiting ? 0.45 : 1)
                .launchReveal(step: 2, hidden: isBooting)
            VStack(spacing: LayoutConstants.spaceXS) {
                legalNotice
                Text("Osetrov Design LLC")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
            }
            .launchReveal(step: 3, hidden: isBooting)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .allowsHitTesting(!isBooting)
        .accessibilityHidden(isBooting)
    }

    /// One tap and in the game: a guest, new or this phone's own. An account's hero
    /// waits for his player to sign in.
    private var playButton: some View {
        Button(model.wait == .play ? tr("Opening the gate", "Открываю ворота") : last == nil ? tr("Play", "Играть") : tr("Continue", "Продолжить")) {
            SFXManager.shared.play(.uiConfirm)
            if let last, !last.isGuest {
                model.open(.ways)
            } else {
                Task { await model.play() }
            }
        }
        .buttonStyle(.primary)
        .buttonLoading(model.wait == .play)
        .disabled(model.isWaiting)
        .accessibilityHint(last == nil ? "No account needed" : "")
    }

    @ViewBuilder
    private var otherButton: some View {
        if let last, !last.isGuest {
            Button(tr("Play as someone else", "Играть за другого")) { Task { await model.play() } }
                .buttonStyle(.ghost)
        } else {
            Button(tr("I already have a hero", "У меня уже есть герой")) { model.open(.ways) }
                .buttonStyle(.ghost)
        }
    }

    /// Clickwrap notice: every way in from this screen accepts the Terms and the
    /// Privacy Policy. Guests never see another consent step, so it is stated here.
    /// `LocalizedStringKey` renders the markdown links.
    private var legalNotice: some View {
        Text(LocalizedStringKey(
            tr("By playing you accept the [Terms](\(AppConstants.termsURL)) and the [Privacy Policy](\(AppConstants.privacyURL)).", "Играя, ты принимаешь [Условия](\(AppConstants.termsURL)) и [Политику конфиденциальности](\(AppConstants.privacyURL)).")
        ))
        .font(DarkFantasyTheme.body)
        .foregroundStyle(DarkFantasyTheme.textSecondary)
        .tint(DarkFantasyTheme.gold)
        .multilineTextAlignment(.center)
        .minimumScaleFactor(0.85)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - The sheet

    private var sheet: some View {
        SignInSheet(panel: SignInPanel(
            model: model,
            onClose: { model.close() },
            onApple: {
                SFXManager.shared.play(.uiTap)
                model.withApple()
            },
            onGoogle: {
                SFXManager.shared.play(.uiTap)
                Task { await model.withGoogle() }
            },
            onEmail: { Task { await model.sendEmail() } }
        ))
    }
}

/// The panel at the foot of the screen, over the keyboard when there is one. Scrolls
/// only where a small phone and a keyboard leave too little room.
struct SignInSheet: View {
    let panel: SignInPanel

    var body: some View {
        ScrollView(showsIndicators: false) {
            panel
                .padding(.top, panel.room + LayoutConstants.spaceLG)
                .padding(.bottom, LayoutConstants.spaceSM)
                .frame(maxWidth: .infinity)
        }
        .defaultScrollAnchor(.bottom)
        .scrollBounceBehavior(.basedOnSize)
        .scrollDismissesKeyboard(.interactively)
    }
}

// MARK: - Who was here last

/// The last hero's figurine, name and level, on the kit's outline plate.
private struct LastHeroPlate: View {
    let hero: LastHero

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            Image(decorative: hero.figurine)
                .resizable()
                .scaledToFit()
                .frame(height: 84)
                .padding(.top, -28)
            // By their ink: as line boxes the lower one stood on the rim.
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                Text(hero.name)
                    .font(DarkFantasyTheme.buttonLabel)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .minimumScaleFactor(0.7)
                    .inkLine(21 * DarkFantasyTheme.displayCapHeight)
                Text(tr("Level \(hero.level) · \(hero.kind)", "Уровень \(hero.level) · \(hero.kind)"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .minimumScaleFactor(0.8)
                    .inkLine(16 * DarkFantasyTheme.bodyCapHeight)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LayoutConstants.spaceLG)
        .frame(height: 68)
        .background {
            ZStack {
                ForgedPlate(family: .smoke)
                // The outline plate is glass: the scene behind it would be read with the name.
                GeometryReader { geo in
                    let height = geo.size.height
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(DarkFantasyTheme.bgAbyss.opacity(0.78))
                        .padding(.vertical, height * ForgedKitMetrics.plateFaceTop)
                        .padding(.horizontal, height * ForgedKitMetrics.plateFaceSide)
                }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Rats

/// The gate's rats, along the upper edge of the big plate, now and then.
private struct TitleRats: View {
    let isRunning: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GraphicsLoad.weatherKey) private var drawsLife = true
    @State private var run: GateLife.Run?

    var body: some View {
        let isLively = isRunning && drawsLife && !reduceMotion
        GateRatLane(run: run)
            .task(id: isLively) {
                run = nil
                guard isLively else { return }
                try? await Task.sleep(for: .seconds(2.5))
                while !Task.isCancelled {
                    run = GateLife.Run(start: .now, toRight: Bool.random(), pair: Bool.random())
                    try? await Task.sleep(for: .seconds(4.5))
                    guard !Task.isCancelled else { return }
                    run = nil
                    try? await Task.sleep(for: .seconds(Double.random(in: 3...7)))
                }
            }
    }
}

// MARK: - Launch loader

/// Stands where the sign-in actions will be: the forged seal at work, what the
/// launch is doing, and the painted bar for how far along it is.
private struct TitleBootLoader: View {
    let stage: BootStage

    @State private var progress: CGFloat = 0
    @State private var isShown = false
    /// The last stage that was real work; `.ready` keeps its line.
    @State private var lineStage: BootStage = .openingGate

    /// Between real milestones the rail creeps, so a slow network still shows
    /// motion without pretending to be done. Not UI motion tiers — just how
    /// long the creep is stretched over.
    private static let sessionCreepSeconds: Double = 6
    private static let worldCreepSeconds: Double = 8

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            ForgedSeal(size: 72)

            ZStack {
                Text(lineStage.label)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .textCase(nil) // Pirata One: title case, never capitals (2026-12-21)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .id(lineStage)
                    // Old line out first, new line in after — never both at once.
                    .transition(.asymmetric(
                        insertion: .opacity.animation(.easeIn(duration: MotionConstants.fast).delay(MotionConstants.fast)),
                        removal: .opacity.animation(.easeOut(duration: MotionConstants.fast))
                    ))
            }

            ForgedProgressBar(fraction: Double(progress), height: 18)
                .frame(width: 240)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .opacity(isShown ? 1 : 0)
        .onAppear {
            if stage != .ready { lineStage = stage }
            // Comes in once the title art is up, not over the dark.
            withAnimation(.easeOut(duration: MotionConstants.normal).delay(MotionConstants.ceremonyPhase3)) {
                isShown = true
            }
        }
        .onChange(of: stage) { _, newStage in
            guard newStage != .ready else { return }
            withAnimation { lineStage = newStage }
        }
        .task(id: stage) { await advance(for: stage) }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(lineStage.label)
        .accessibilityAddTraits(.updatesFrequently)
    }

    private func advance(for stage: BootStage) async {
        switch stage {
        case .openingGate:
            withAnimation(.easeOut(duration: MotionConstants.reward)) { progress = max(progress, 0.3) }
            try? await Task.sleep(for: .seconds(MotionConstants.reward))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: Self.sessionCreepSeconds)) { progress = max(progress, 0.6) }
        case .summoningHero:
            withAnimation(.easeOut(duration: MotionConstants.normal)) { progress = max(progress, 0.7) }
            try? await Task.sleep(for: .seconds(MotionConstants.normal))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: Self.worldCreepSeconds)) { progress = max(progress, 0.95) }
        case .ready:
            withAnimation(.easeOut(duration: MotionConstants.fast)) { progress = 1 }
        }
    }
}

private extension View {
    /// Hidden under the launch loader; on hand-over it rises into place,
    /// one step after another.
    func launchReveal(step: Int, hidden: Bool) -> some View {
        self
            .opacity(hidden ? 0 : 1)
            .offset(y: hidden ? MotionConstants.cardSlideDistance : 0)
            .animation(
                .easeOut(duration: MotionConstants.fast)
                    .delay(hidden ? 0 : Double(step) * MotionConstants.cardStagger * 1.5),
                value: hidden
            )
    }
}
