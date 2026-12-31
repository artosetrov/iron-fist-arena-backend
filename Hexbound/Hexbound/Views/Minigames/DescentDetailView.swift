import SwiftUI

/// Dungeon Rush v2 — "The Descent". Route: `AppRoute.dungeonRush`.
///
/// Three depths of forking passages. Every room, die and reward is decided by
/// `/api/dungeon-rush/v2/*`; this screen renders the server's snapshot: a HUD,
/// the scene (painted art + code-driven light) and an action panel under the thumb.
struct DescentDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: DescentViewModel?
    @State private var isVisible = false
    /// The quest of the door has been asked about.
    @State private var isDoorKnown = false
    /// It has just opened: it stays on the screen until the hero goes down.
    @State private var isDoorHeld = false

    /// Until the quest is done the way in is the door with a face.
    private var isDoorShut: Bool {
        guard let stage = FaceDoorStore.shared.stage(of: appState.currentCharacter) else { return false }
        return stage != .open
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if let vm {
                content(vm)
                    .transaction { $0.animation = nil }
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            isVisible = true
            Task {
                await FaceDoorStore.shared.load(for: appState.currentCharacter)
                isDoorKnown = true
            }
            if let vm {
                Task { await vm.load() }
            } else {
                let model = DescentViewModel(appState: appState, cache: cache)
                vm = model
                Task { await model.load() }
            }
        }
        .onDisappear {
            isVisible = false
            vm?.onDisappear()
        }
    }

    @ViewBuilder
    private func content(_ vm: DescentViewModel) -> some View {
        switch vm.phase {
        case .loading:
            VStack(spacing: 0) {
                DescentPlainHeader(title: tr("Dungeon Rush", "Спуск"))
                Spacer()
                HexPulseLoader(.standard)
                Spacer()
            }
        case .failed:
            VStack(spacing: 0) {
                DescentPlainHeader(title: tr("Dungeon Rush", "Спуск"))
                ErrorStateView.loadFailed {
                    Task { await vm.load() }
                }
            }
        case .intro:
            if !isDoorKnown {
                HexPulseLoader(.standard)
            } else if isDoorShut || isDoorHeld {
                FaceDoorView(isActive: isVisible, isStarting: vm.isStarting, onOpened: { isDoorHeld = true }) {
                    Task {
                        await vm.start()
                        isDoorHeld = false
                    }
                }
            } else {
                DescentIntroView(vm: vm, isActive: isVisible) {
                    leave()
                }
            }
        case .playing:
            if let snapshot = vm.snapshot {
                DescentRunView(vm: vm, snapshot: snapshot, isActive: isVisible) {
                    leave()
                }
            } else {
                HexPulseLoader(.standard)
            }
        }
    }

    private func leave() {
        SFXManager.shared.play(.uiBack)
        if !appState.mainPath.isEmpty {
            appState.mainPath.removeLast()
        }
    }
}

// MARK: - Header used before a run exists

struct DescentPlainHeader: View {
    let title: String

    var body: some View {
        ZStack {
            Text(title)
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            HStack {
                HubLogoButton()
                Spacer()
            }
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
        .frame(minHeight: LayoutConstants.touchMin)
    }
}

// MARK: - Intro (no active run)

/// The doorway to the mode: the whole descent in one painting (three depths and
/// their guardians, labelled I–III), the title on its dark foot, one call to action.
/// The rules live in a sheet that opens by itself the first time.
private struct DescentIntroView: View {
    @Bindable var vm: DescentViewModel
    let isActive: Bool
    let onLeave: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage("descent.rulesSeen") private var rulesSeen = false
    @State private var showRules = false
    @State private var panelHeight: CGFloat = 260
    @State private var appeared = false

    private var stamina: Int { appState.currentCharacter?.currentStamina ?? 0 }
    private var maxStamina: Int { appState.currentCharacter?.maxStamina ?? 0 }
    /// The quest's free descent is still to be made.
    private var isFree: Bool { FaceDoorStore.shared.quest(of: appState.currentCharacter)?.freeDescent == true }
    private var canAfford: Bool { isFree || stamina >= vm.staminaCost }

    var body: some View {
        ZStack(alignment: .bottom) {
            GeometryReader { geo in
                artLayer(size: geo.size, reserve: panelHeight + geo.safeAreaInsets.bottom)
            }
            .ignoresSafeArea()

            VStack(spacing: 0) {
                HStack {
                    HubLogoButton()
                    Spacer()
                }
                .padding(.horizontal, LayoutConstants.spaceSM)
                .frame(minHeight: LayoutConstants.touchMin)
                Spacer(minLength: 0)
                panel
                    .background(
                        GeometryReader { g in
                            Color.clear.preference(key: DescentIntroPanelKey.self, value: g.size.height)
                        }
                    )
            }
        }
        .onPreferenceChange(DescentIntroPanelKey.self) { panelHeight = $0 }
        .overlay {
            if showRules {
                DescentRulesSheet {
                    rulesSeen = true
                    showRules = false
                }
            }
        }
        .onAppear { appeared = true }
        .task {
            guard !rulesSeen else { return }
            try? await Task.sleep(for: .milliseconds(900))
            if !Task.isCancelled { showRules = true }
        }
    }

    // MARK: Art

    /// The painting, top-anchored and full width; on short screens it shrinks so the
    /// guardians stay above the panel (the lava floor may slide under the title).
    private func artLayer(size: CGSize, reserve: CGFloat) -> some View {
        let aspect = DescentGeometry.keyArtAspect
        let room = max(size.height - reserve + 110, 240)
        let h = min(size.width / aspect, room)
        let w = h * aspect
        let x0 = (size.width - w) / 2
        let edge = min(0.2, 18 / max(w, 1))
        return ZStack(alignment: .topLeading) {
            DarkFantasyTheme.bgAbyss
            if w < size.width - 1 {
                Image("rush2-bg-descent-key")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .blur(radius: 16)
                    .brightness(-0.55)
                    .clipped()
            }
            Image("rush2-bg-descent-key")
                .resizable()
                .frame(width: w, height: h)
                .mask(LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0),
                        .init(color: .black, location: edge),
                        .init(color: .black, location: 1 - edge),
                        .init(color: .clear, location: 1),
                    ],
                    startPoint: .leading, endPoint: .trailing
                ))
                .offset(x: x0)
                .opacity(appeared ? 1 : 0)
                .offset(y: appeared || reduceMotion ? 0 : -18)
                .animation(.easeOut(duration: 1.2), value: appeared)
                .accessibilityLabel("The three depths of the descent and their guardians")
            LinearGradient(
                colors: [DarkFantasyTheme.bgAbyss.opacity(0.55), DarkFantasyTheme.bgAbyss.opacity(0)],
                startPoint: .top, endPoint: .center
            )
            .frame(height: h * 0.28)
            .allowsHitTesting(false)
            TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isActive)) { ctx in
                DescentTorchGlow(
                    center: CGPoint(x: x0 + w * DescentGeometry.keyArtTorch.x, y: h * DescentGeometry.keyArtTorch.y),
                    radius: w * 0.22,
                    t: ctx.date.timeIntervalSinceReferenceDate
                )
            }
            .allowsHitTesting(false)
            ForEach(Array(DescentGeometry.keyArtTiers.enumerated()), id: \.offset) { i, tier in
                DescentTierLabel(roman: tier.roman, name: tier.name)
                    .offset(x: x0 + 12, y: h * tier.y - 17)
                    .opacity(appeared ? 1 : 0)
                    .animation(.easeOut(duration: 0.8).delay(0.5 + Double(i) * 0.25), value: appeared)
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
    }

    // MARK: Panel

    private var panel: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            VStack(spacing: LayoutConstants.space2XS) {
                Text(tr("Dungeon Rush", "Спуск"))
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.gold)
                Text(tr("The Descent", "Спуск"))
                    .font(DarkFantasyTheme.bossNameHero)
                    .tracking(0.5)
                    .foregroundStyle(LinearGradient(
                        colors: [DarkFantasyTheme.rankChallenger, DarkFantasyTheme.goldBright, DarkFantasyTheme.gold],
                        startPoint: .top, endPoint: .bottom
                    ))
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(color: DarkFantasyTheme.goldGlow, radius: 16)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 6, y: 3)
                Text(tr("Three depths. Three guardians. Whatever you carry, you can lose.", "Три глубины. Три стража. Всё, что несёшь, можно потерять."))
                    .font(DarkFantasyTheme.tale)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isHeader)

            Button {
                Task { await vm.start() }
            } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(isFree ? tr("Descend for free", "Спуститься бесплатно") : tr("Descend", "Спуститься"))
                    if !isFree {
                        Image("icon-stamina")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 20, height: 20)
                        Text("\(vm.staminaCost)")
                    }
                }
            }
            .buttonStyle(.primary)
            .disabled(vm.isStarting)
            .accessibilityLabel(isFree ? "Descend, this time for free" : "Descend, costs \(vm.staminaCost) stamina")

            HStack {
                Text(tr("Stamina \(stamina) / \(maxStamina)", "Выносливость \(stamina) / \(maxStamina)"))
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .foregroundStyle(canAfford ? DarkFantasyTheme.textTertiaryAA : DarkFantasyTheme.textDanger)
                Spacer(minLength: LayoutConstants.spaceSM)
                Button {
                    SFXManager.shared.play(.uiOpen)
                    showRules = true
                } label: {
                    Text(tr("How it works", "Как это работает"))
                        .font(DarkFantasyTheme.buttonLabelCompact)
                        .tracking(0.5)
                        .underline()
                        .foregroundStyle(DarkFantasyTheme.gold)
                        .frame(minHeight: LayoutConstants.touchMin)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, 40)
        .padding(.bottom, LayoutConstants.spaceXS)
        .background {
            VStack(spacing: 0) {
                LinearGradient(
                    colors: [DarkFantasyTheme.bgAbyss.opacity(0), DarkFantasyTheme.bgAbyss.opacity(0.82), DarkFantasyTheme.bgAbyss],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: 64)
                DarkFantasyTheme.bgAbyss
            }
            .ignoresSafeArea(edges: .bottom)
        }
    }
}

private struct DescentIntroPanelKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) {
        value = max(value, nextValue())
    }
}

/// "I · THE OSSUARY": a numbered medallion with a pennant, pinned to a tier of the key art.
private struct DescentTierLabel: View {
    let roman: String
    let name: String

    var body: some View {
        HStack(spacing: -9) {
            Text(roman)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .frame(width: 34, height: 34)
                .background(
                    Circle().fill(RadialGradient(
                        colors: [DarkFantasyTheme.bgDungeonPurple, DarkFantasyTheme.bgAbyss],
                        center: .center, startRadius: 0, endRadius: 17
                    ))
                )
                .overlay(
                    Circle().strokeBorder(
                        LinearGradient(
                            colors: [DarkFantasyTheme.rankChallenger, DarkFantasyTheme.goldDim, DarkFantasyTheme.gold],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        ),
                        lineWidth: 2
                    )
                )
                .zIndex(1)
            Text(name)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.vfxStunGlow)
                .padding(.leading, 17)
                .padding(.trailing, 18)
                .padding(.vertical, LayoutConstants.space2XS + 2)
                .background(
                    DescentPennantShape().fill(LinearGradient(
                        colors: [DarkFantasyTheme.bgAbyss.opacity(0.94), DarkFantasyTheme.bgAbyss.opacity(0.72)],
                        startPoint: .leading, endPoint: .trailing
                    ))
                )
        }
        .fixedSize()
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 4, y: 2)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Depth \(roman): \(name)")
    }
}

/// The three rules, on the same plates as the choices in a run.
private struct DescentRulesSheet: View {
    let onClose: () -> Void

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgModal
                .ignoresSafeArea()
                .onTapGesture(perform: onClose)
                .accessibilityHidden(true)

            VStack(spacing: LayoutConstants.spaceMS) {
                HStack {
                    Text(tr("How the Descent Works", "Как устроен Спуск"))
                        .font(DarkFantasyTheme.section)
                        .tracking(0.5)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .accessibilityAddTraits(.isHeader)
                    Spacer(minLength: LayoutConstants.spaceSM)
                    Button(action: onClose) {
                        GameGlyph("xmark")
                    }
                    .buttonStyle(.closeButton)
                    .accessibilityLabel("Close the rules")
                }
                ScrollView(.vertical, showsIndicators: false) {
                    VStack(spacing: LayoutConstants.spaceMS) {
                        DescentInfoPlate(
                            title: tr("Pick your path", "Выбирай путь"),
                            text: tr("Listen at every fork. Light a torch to see what waits in the dark.", "Слушай на каждой развилке. Зажги факел, и увидишь, что ждёт в темноте."),
                            accent: DarkFantasyTheme.glowWarm
                        ) {
                            DescentRowIcon(asset: "rush2-icon-torch", size: 40)
                        }
                        DescentInfoPlate(
                            title: tr("Potions on your belt", "Зелья на поясе"),
                            text: tr("Tap the flask any time, even mid-fight.", "Жми на флягу когда угодно, хоть посреди боя."),
                            accent: DarkFantasyTheme.danger
                        ) {
                            DescentRowIcon(asset: "rush2-icon-potion", size: 40)
                        }
                        DescentInfoPlate(
                            title: tr("Your bag is at risk", "Сумка под риском"),
                            text: tr("Fall, and you lose {-half your bag-}. Stash it at a campfire to keep it all, or {+climb out+} after a guardian.", "Упадёшь, и потеряешь {-половину сумки-}. Спрячь её у костра, чтобы сохранить всё, или {+вылезай+} после стража."),
                            accent: DarkFantasyTheme.glowTreasure
                        ) {
                            DescentRowIcon(asset: "rush2-icon-goldpouch", size: 40)
                        }
                    }
                    .padding(.vertical, LayoutConstants.spaceXS)
                }
                Button(tr("Got it", "Понятно"), action: onClose)
                    .buttonStyle(.primary)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.spaceMD)
        }
    }
}

// MARK: - A run in progress

struct DescentRunView: View {
    @Bindable var vm: DescentViewModel
    let snapshot: DescentSnapshot
    let isActive: Bool
    let onLeave: () -> Void

    var body: some View {
        runScreen
            // The end of the run is a reward card over the whole screen. It fades in
            // a beat late, so the last blow's numbers, coins and flash play first.
            .overlay {
                if snapshot.isOver, let result = snapshot.result {
                    DescentResultCard(
                        result: result,
                        depthKey: snapshot.depthKey,
                        depthRoman: snapshot.depthRoman,
                        staminaCost: vm.staminaCost,
                        isStarting: vm.isStarting,
                        onAgain: { Task { await vm.start() } },
                        onLeave: onLeave
                    )
                }
            }
    }

    /// Where the scene's visible part ends (the panel's top), in the run's space.
    @State private var sceneBottom: CGFloat = 0
    /// The living rooms' stage, kept from room to room; nil until the first one, or without Metal.
    @State private var scene: DescentScene?
    @State private var isFalling = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityVoiceOverEnabled) private var voiceOver
    private static let sceneFade: CGFloat = 72

    /// Hold, look and grab need eyes and a steady hand: with Reduce Motion or
    /// VoiceOver the same rooms are played on the plain panel.
    private var livesHere: Bool {
        !reduceMotion && !voiceOver && DescentScene.kind(of: snapshot) != nil
    }

    private var runScreen: some View {
        Group {
            if livesHere, let scene {
                DescentLivingRun(vm: vm, scene: scene, snapshot: snapshot, isActive: isActive)
            } else {
                paintedScreen
            }
        }
        .onAppear { if scene == nil, livesHere { scene = DescentScene() } }
        .onChange(of: livesHere) { _, lives in
            if lives, scene == nil { scene = DescentScene() }
            if !lives { scene?.rest() }
        }
        .onDisappear { scene?.rest() }
        .overlay {
            if isFalling { DescentFall { isFalling = false }.transition(.opacity) }
        }
        .onChange(of: snapshot.depth) { old, new in
            if new > old, old == 0, !reduceMotion, snapshot.screenKind == .depthCard { isFalling = true }
        }
        .modifier(DescentRunSheets(vm: vm, snapshot: snapshot))
    }

    private var paintedScreen: some View {
        GeometryReader { geo in
            ZStack(alignment: .top) {
                // The room runs edge to edge — up under the HUD and down past
                // the panel's top, where it fades into it — instead of a boxed
                // picture between two bars (Art, 2026-12-21).
                ZStack {
                    stage
                    DescentAmbientDust(isActive: isActive)
                    DescentFloatersLayer(floaters: vm.floaters)
                    DescentCoinRain(token: vm.coinRainToken, count: vm.coinRainCount)
                    DescentFlashLayer(hurtToken: vm.hurtFlashToken, critToken: vm.critFlashToken)
                    if let banner = vm.banner {
                        DescentBanner(text: banner)
                    }
                }
                .frame(width: geo.size.width, height: max(0, sceneBottom + geo.safeAreaInsets.top + Self.sceneFade))
                .overlay(alignment: .top) {
                    // The HUD reads over the painting.
                    LinearGradient(
                        colors: [DarkFantasyTheme.bgAbyss.opacity(0.9), DarkFantasyTheme.bgAbyss.opacity(0)],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: geo.safeAreaInsets.top + 110)
                    .allowsHitTesting(false)
                }
                .overlay(alignment: .bottom) {
                    LinearGradient(
                        colors: [DarkFantasyTheme.bgPrimary.opacity(0), DarkFantasyTheme.bgPrimary.opacity(0.85), DarkFantasyTheme.bgPrimary],
                        startPoint: .top, endPoint: .bottom
                    )
                    .frame(height: Self.sceneFade * 1.6)
                    .allowsHitTesting(false)
                }
                .clipped()
                .descentShake(vm.shakeToken)
                .ignoresSafeArea(edges: .top)

                VStack(spacing: 0) {
                    DescentHUD(
                        snapshot: snapshot,
                        canDrink: vm.canDrink,
                        onMap: { vm.showMap = true; SFXManager.shared.play(.scrollUnfurl) },
                        onBag: { vm.showBag = true; SFXManager.shared.play(.uiOpen) },
                        onDrink: { vm.perform(.drink) }
                    )

                    // The scene's window: nothing on it may push the buttons off.
                    Color.clear
                        .frame(minWidth: 0, maxWidth: .infinity, minHeight: 0, maxHeight: .infinity)
                        .onGeometryChange(for: CGFloat.self) { $0.frame(in: .named("descentRun")).maxY } action: {
                            sceneBottom = $0
                        }
                        .allowsHitTesting(false)

                    // Up to 58% of the screen: on a small phone a fork's two cards or the
                    // spoils fit above their button; taller (a merchant, relic picks), the
                    // panel scrolls and the buttons stay put.
                    DescentPanel(maxHeight: geo.size.height * 0.58, seamless: true) {
                        DescentRunPanel(vm: vm, snapshot: snapshot)
                    } footer: {
                        DescentRunActions(vm: vm, snapshot: snapshot, onLeave: onLeave)
                    }
                    .background(DarkFantasyTheme.bgPrimary.ignoresSafeArea(edges: .bottom))
                }
                // Exactly the screen, never the stack's own height: over a short
                // panel (one line and one button) the room's painting is taller
                // than the screen, stretched this column, moved its own bottom
                // edge down with it, and grew forever — a frozen app, again on
                // every return to the run (QA 2026-12-24).
                .frame(width: geo.size.width, height: geo.size.height)
            }
            .coordinateSpace(.named("descentRun"))
        }
    }

    @ViewBuilder
    private var stage: some View {
        let s = snapshot
        switch s.screenKind {
        case .depthCard:
            DescentGateStage(
                depthKey: s.depthKey,
                roman: s.depthRoman,
                name: s.depthName,
                guardian: s.guardianName,
                guardianKey: s.guardian,
                isActive: isActive && !vm.showMap && !vm.showBag
            )
        case .fork:
            if let fork = s.fork {
                DescentForkScene(
                    snapshot: s,
                    fork: fork,
                    selectedId: vm.selectedNodeId,
                    revealedId: vm.revealedNodeId,
                    revealToken: vm.revealToken,
                    isActive: isActive && !vm.showMap && !vm.showBag && vm.walk == nil
                ) { option in
                    vm.select(option)
                }
            }
        case .combat:
            if let combat = s.combat {
                DescentCombatStage(combat: combat, hitToken: vm.enemyHitToken, isActive: isActive) {
                    vm.perform(.flee)
                }
            }
        case .spoils:
            ZStack {
                DescentBackdrop(asset: s.spoils?.bg ?? "rush2-bg-\(s.depthKey)-hall")
                DescentVignette()
            }
        case .chest:
            if let chest = s.chest {
                DescentChestStage(chest: chest, openToken: vm.chestOpenToken, isActive: isActive)
            }
        case .event:
            if let event = s.event {
                DescentEventStage(event: event, isActive: isActive) { i in
                    vm.perform(.choose(i))
                }
            }
        case .camp:
            DescentCampStage(rested: s.camp?.done == true && s.camp?.choice == "rest", isActive: isActive)
        case .merchant:
            DescentMerchantStage(isActive: isActive)
        case .relic:
            ZStack {
                DescentBackdrop(asset: "rush2-bg-\(s.depthKey)-arena", dim: 0.2)
                DescentVignette()
            }
        case .depthClear:
            DescentDepthClearStage(depthKey: s.depthKey, roman: s.depthRoman)
        case .result:
            // The room the result card fades in over (`DescentResultCard`).
            DescentBackdrop(
                asset: DescentResultCard.sceneAsset(outcome: s.result?.outcome ?? "dead", depthKey: s.depthKey),
                dim: 0.3
            )
        case .unknown:
            DescentBackdrop(asset: "rush2-bg-\(s.depthKey)-hall")
        }
    }
}

/// What opens over a run, whichever way its room is drawn: the map, the bag, the
/// guardian's entrance, the walk and the abandon question.
private struct DescentRunSheets: ViewModifier {
    @Bindable var vm: DescentViewModel
    let snapshot: DescentSnapshot

    func body(content: Content) -> some View {
        content
        .overlay {
            if vm.showMap {
                DescentMapSheet(snapshot: snapshot) { vm.showMap = false }
            }
        }
        .overlay {
            if vm.showBag {
                DescentBagSheet(snapshot: snapshot, onClose: { vm.showBag = false }) {
                    vm.showAbandonConfirm = true
                }
            }
        }
        // A guardian fight opens on its entrance; then the duel.
        .overlay {
            if let intro = vm.guardianIntro {
                DescentGuardianIntro(
                    guardianKey: intro.key,
                    guardianName: intro.name,
                    depthKey: intro.depthKey,
                    depthName: intro.depthName,
                    isActive: vm.walk == nil
                ) { vm.finishGuardianIntro() }
                .transition(.opacity)
            }
        }
        // "Take this path": the map, the hero walking there; the room shows once he arrives.
        .overlay {
            if let walk = vm.walk {
                DescentWalkOverlay(walk: walk, snapshot: snapshot) { vm.skipWalk() }
                    .transition(.opacity)
            }
        }
        .animation(.easeInOut(duration: DescentWalk.lead), value: vm.walk == nil)
        .forgedDialog(
            tr("Abandon the Descent?", "Бросить Спуск?"),
            isPresented: $vm.showAbandonConfirm,
            medal: .skull,
            message: tr("You climb out, but half of your bag stays in the dark. Stashed loot and experience are safe.", "Ты вылезешь, но половина сумки останется в темноте. Спрятанное и опыт в безопасности."),
            actions: [
                ForgedDialogAction(title: tr("Abandon", "Бросить"), role: .destructive) { vm.confirmAbandon() },
                .cancel(tr("Keep Going", "Идти дальше")),
            ]
        )
    }
}
