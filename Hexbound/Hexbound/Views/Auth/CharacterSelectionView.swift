import SwiftUI

/// Character selection — "Gate Deck" (2026-10-17 redesign, canvas page
/// "Hero select", concept G = D "The Gate" + F "Hero Deck").
///
/// The runed gate from the title art fills the screen and glows in the
/// selected hero's class colour. Heroes are a swipeable deck of big cards
/// (neighbours peek at the sides, the last card forges a new hero), mirrored
/// by a shelf of wooden pieces for quick jumps (`GateRosterShelf`). ENTER sends the card flying into
/// the gate, then the hub loads. Rename/delete live behind "…" — no trash can
/// on the card any more.
struct CharacterSelectionView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var vm = CharacterSelectionViewModel()
    @State private var heroToDelete: Character?
    @State private var showExitConfirm = false
    @State private var deckPosition: String?
    @State private var entering = false
    /// ENTER was pressed and the gate is to open (not with Reduce Motion).
    @State private var gateInPlay = false
    /// The load is taking long enough to say so.
    @State private var gateWaits = false
    /// The city gate behind the deck, and what ENTER has moved of it so far.
    @State private var gate = GateMotion()
    @State private var gateCues: Task<Void, Never>?
    @State private var gatePulse = false
    /// Knocks, rats and onlookers around the shut gate (`liveAtGate`).
    @State private var life = GateLife()
    @AppStorage(GraphicsLoad.weatherKey) private var drawsLife = true
    /// Bumped when a hero settles into the slot: its rim flares.
    @State private var seatTick = 0

    private static let forgeCardID = "forge-new-hero"

    var body: some View {
        @Bindable var state = appState
        NavigationStack(path: $state.authPath) {
            ZStack {
                gateBackdrop

                VStack(spacing: 0) {
                    if appState.isGuest {
                        GuestGateCTA(
                            // Full card when there's no hero yet; one line once
                            // heroes exist, so ENTER stays the only big button.
                            variant: vm.characters.isEmpty ? .prominent : .strip,
                            hasProgress: vm.characters.contains { $0.level >= 2 },
                            onSignUp: {
                                HapticManager.medium()
                                SFXManager.shared.play(.uiTap)
                                appState.authPath.append(AppRoute.register)
                            }
                        )
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.top, LayoutConstants.spaceSM)
                    }

                    contentArea
                }

                if entering {
                    if reduceMotion || !gateInPlay {
                        gateFlash
                            .transition(.opacity)
                            .zIndex(10)
                    } else {
                        GateOpeningOverlay(motion: gate)
                            .zIndex(10)
                    }
                }
            }
            .toolbar {
                // Back to the title screen, with or without heroes (Art,
                // 2026-12-25). It signs out, so with heroes it asks first.
                if !entering && !(vm.isLoading && vm.characters.isEmpty) {
                    ToolbarItem(placement: .navigationBarLeading) {
                        HubLogoButton {
                            HapticManager.light()
                            if vm.characters.isEmpty {
                                appState.logout()
                            } else {
                                showExitConfirm = true
                            }
                        }
                    }
                    .noGlassPlatter()
                }
                ToolbarItem(placement: .navigationBarTrailing) {
                    Button { appState.authPath.append(AppRoute.settings) } label: {
                        Image("icon-settings")
                            .resizable()
                            .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                    }
                    // The round plate, as on the hero screen; a bare 24 pt gear
                    // was under the 48 pt touch floor (audit 2026-12-22).
                    .buttonStyle(.forgedIcon(.round, size: 40))
                    .accessibilityLabel("Settings")
                }
                .noGlassPlatter()
            }
            .toolbarBackground(.hidden, for: .navigationBar)
            .navigationDestination(for: AppRoute.self) { route in
                switch route {
                case .onboarding: OnboardingDetailView()
                case .register: AuthView(initialMode: .signup)
                case .settings: SettingsDetailView()
                case .currencyPurchase(let tab): CurrencyPurchaseView(initialTab: tab)
                default: UnavailableRouteView()
                }
            }
            .forgedDialog(
                tr("Leave the Gate?", "Уйти от ворот?"),
                isPresented: $showExitConfirm,
                medal: .key,
                message: appState.isGuest
                    ? tr("Back to the title screen. Your guest heroes stay on this device: press PLAY to return to them.", "Вернёшься на заставку. Гостевые герои остаются на этом устройстве: нажми «ИГРАТЬ», чтобы вернуться к ним.")
                    : tr("Back to the title screen. You will need to sign in again to return to your heroes.", "Вернёшься на заставку. Чтобы попасть к своим героям, придётся войти заново."),
                actions: [
                    ForgedDialogAction(title: tr("Leave", "Уйти")) { appState.logout() },
                    .cancel(tr("Stay", "Остаться")),
                ]
            )
            .forgedDialog(
                tr("Delete Hero?", "Удалить героя?"),
                isPresented: Binding(
                    get: { heroToDelete != nil },
                    set: { if !$0 { heroToDelete = nil } }
                ),
                medal: .skull,
                message: heroToDelete.map { tr("\"\($0.characterName)\" will be permanently deleted. This cannot be undone.", "Герой «\($0.characterName)» будет удалён навсегда. Вернуть его нельзя.") },
                actions: [
                    ForgedDialogAction(title: tr("Delete Forever", "Удалить навсегда"), role: .destructive) {
                        guard let hero = heroToDelete else { return }
                        heroToDelete = nil
                        Task {
                            let success = await vm.deleteCharacter(id: hero.id, appState: appState)
                            if success {
                                deckPosition = vm.selectedCharacterId
                            } else {
                                appState.showToast(tr("Failed to delete hero", "Героя удалить не удалось"), type: .error)
                            }
                        }
                    },
                    .cancel { heroToDelete = nil },
                ]
            )
        }
        .onAppear {
            AudioManager.shared.playBGM("main-theme.mp3")
            if !reduceMotion { gatePulse = true }
        }
        .task(id: gateIsLively) {
            if gateIsLively { await liveAtGate() }
        }
        // Left for the title screen, not through the gate.
        .onDisappear {
            gateCues?.cancel()
            if appState.gateArrival == nil { GateArt.release() }
        }
        .task {
            async let skinsTask: Void = {
                if await cache.skins.isEmpty {
                    if let response: AppearancesResponse = try? await APIClient.shared.get(APIEndpoints.appearances) {
                        await cache.cacheSkins(response.skins)
                    }
                }
            }()
            async let charsTask: Void = vm.loadCharacters(appState: appState)
            _ = await (skinsTask, charsTask)
            deckPosition = vm.selectedCharacterId
            prepareEntrance()
            #if DEBUG
            DuelPreviewView.enterGate { primaryAction() }
            DuelPreviewView.walkRoster(forge: Self.forgeCardID, select: { select($0) }) { heroes in
                vm.characters = heroes
                vm.selectedCharacterId = heroes.first?.id
                deckPosition = heroes.first?.id
            }
            #endif

            // Guest with no heroes → skip empty state, go straight to hero creation
            if appState.isGuest && vm.characters.isEmpty && appState.authPath.isEmpty {
                appState.authPath.append(AppRoute.onboarding)
            }
        }
        .onChange(of: appState.authPath.count) { oldCount, newCount in
            // Refresh character list when returning from onboarding (new hero created)
            if newCount == 0 && oldCount > 0 {
                vm.selectedCharacterId = nil
                // A guest who has just signed in to an account must not see (or
                // enter as) the guest's hero while the list reloads.
                vm.characters = appState.userCharacters
                Task {
                    await vm.loadCharacters(appState: appState)
                    deckPosition = vm.selectedCharacterId
                    prepareEntrance()
                }
            }
        }
    }

    /// Behind ENTER wait the city gate and the city itself: unpacked in the
    /// background while the player chooses, not while the gate opens.
    private func prepareEntrance() {
        guard !vm.characters.isEmpty else { return }
        if !reduceMotion { GateArt.prewarm() }
        CityArt.prewarm()
    }

    // MARK: - Derived

    private var isForgeCardSelected: Bool { deckPosition == Self.forgeCardID }

    private var accent: Color {
        guard !isForgeCardSelected, let hero = vm.selectedCharacter else { return DarkFantasyTheme.gold }
        return DarkFantasyTheme.classColor(for: hero.characterClass)
    }

    private var deckIDs: [String] {
        vm.characters.map(\.id) + (vm.canCreateNewHero ? [Self.forgeCardID] : [])
    }

    private func select(_ id: String) {
        guard !entering else { return }
        withAnimation(MotionConstants.smooth) { deckPosition = id }
    }

    // MARK: - Backdrop (the gate)

    /// The city gate, shut (2026-12-26, Art: "не каменная стена, а решётка ворот… или
    /// ворота"): `GateScene`. ENTER opens it, beat by beat (`openGate`).
    private var gateBackdrop: some View {
        GeometryReader { geo in
            ZStack {
                GateScene(size: geo.size, motion: gate)
                GateLifeScene(size: geo.size, life: life)
                if !reduceMotion {
                    GateEmbers(color: accent)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Life at the gate

    /// Only over the still deck: not with Reduce Motion or "Weather" off, not under
    /// another page, and never once ENTER is pressed.
    private var gateIsLively: Bool {
        !entering && !reduceMotion && drawsLife && !vm.characters.isEmpty && appState.authPath.isEmpty
    }

    /// A rat along the bottom edge; somebody breaking in, twice three blows, the second
    /// time harder; the lamplighter past the gate, a beast after him; a rest, and again (`GateLife`).
    /// Cancelled by ENTER: it leaves the gate as it found it.
    private func liveAtGate() async {
        defer {
            life = GateLife()
            SFXManager.shared.fadeOut(.gateChaseRight)
            SFXManager.shared.fadeOut(.gateChaseLeft)
        }
        func rest(_ seconds: Double) async -> Bool {
            try? await Task.sleep(for: .seconds(seconds))
            return !Task.isCancelled
        }

        var knocks = 0
        guard await rest(1.5) else { return }
        while true {
            life.shelfRun = GateLife.Run(start: .now, toRight: Bool.random(), pair: Bool.random())
            guard await rest(4) else { return }
            life.shelfRun = nil

            // Heard three times, then only seen: a player may stand here for long.
            for blow in 0..<6 {
                pound(heard: knocks < 3, hard: blow >= 3)
                try? await Task.sleep(for: .milliseconds(60))
                // ENTER starts from a gate at rest, also when it cuts a blow short.
                withAnimation(.interpolatingSpring(stiffness: 700, damping: 14)) {
                    gate.doors = 0
                    gate.jolt = 0
                    gate.kick = 0
                }
                guard await rest(blow == 2 ? 0.6 : 0.17) else { return }
            }
            knocks += 1
            // The grit has to reach the ground.
            guard await rest(GateLifeScene.gritSeconds) else { return }
            life.blow = nil

            let toRight = Bool.random()
            // Steps, fire and growl in one take, panned along with them.
            if knocks <= 3 { SFXManager.shared.play(toRight ? .gateChaseRight : .gateChaseLeft) }
            life.torchRun = GateLife.Run(start: .now, toRight: toRight, pair: false)
            // Longer than the widest phone needs.
            guard await rest(GateRunner.seconds(width: 480)) else { return }
            life.torchRun = nil
            guard await rest(Double.random(in: 4...7)) else { return }
        }
    }

    /// One blow on the doors from the city side: the leaves bulge towards us, the
    /// portcullis in front of them jumps, mortar falls. No haptic: nobody touched it.
    private func pound(heard: Bool, hard: Bool) {
        if heard {
            SFXManager.shared.play(.wallKnock, level: hard ? 0.7 : 0.45)
        }
        life.blow = .now
        withAnimation(.easeOut(duration: 0.05)) {
            gate.doors = hard ? -3.4 : -2
            gate.jolt = hard ? 5 : 3
            if GraphicsLoad.shakes { gate.kick = hard ? 4 : 2 }
        }
    }

    // MARK: - Content Area

    @ViewBuilder
    private var contentArea: some View {
        if vm.isLoading && vm.characters.isEmpty {
            loadingState
        } else if let error = vm.error, vm.characters.isEmpty {
            errorState(error)
        } else if vm.characters.isEmpty {
            emptyState
        } else {
            gateDeck
        }
    }

    // MARK: - Gate deck

    private var gateDeck: some View {
        GeometryReader { geo in
            // The card takes whatever height is really left between the header
            // and the shelf of pieces (Art, 2026-12-22: "on big phones the card can be
            // bigger, too much air"). It used to be sized from a guess of the
            // other rows, which left big phones with a small card. A guest's
            // "Save your progress" banner still shrinks it, so the CTA never
            // falls off the bottom (QA 2026-12-16).
            VStack(spacing: LayoutConstants.spaceMD) {
                deckHeader
                    .opacity(entering ? 0 : 1)
                    .blur(radius: entering ? 8 : 0)
                GeometryReader { slot in
                    let card = Self.cardSize(in: slot.size, screenWidth: geo.size.width)
                    deck(cardWidth: card.width, cardHeight: card.height, screenWidth: geo.size.width)
                        .frame(width: slot.size.width, height: slot.size.height)
                }
                .frame(minHeight: 200)
                roster(compact: geo.size.height < Self.shortScreen)
                    // The pieces stand in the room under the card (the deck's float
                    // padding), not below it: the card keeps its size.
                    .padding(.top, -(LayoutConstants.spaceMD + Self.rosterRise))
                    .opacity(entering ? 0 : 1)
                    .offset(y: entering ? 24 : 0)
                bottomBar
                    .padding(.top, -LayoutConstants.spaceXS)
                    .opacity(entering ? 0 : 1)
                    .offset(y: entering ? 40 : 0)
                    .overlay {
                        if gateWaits {
                            HeroNameRibbon(text: tr("Raising the gate", "Поднимаю ворота"), width: Self.captionWidth)
                                .transition(.opacity)
                        }
                    }
            }
        }
    }

    /// Widest the card is drawn: the frames are 1200 px wide at @3x (upscaled
    /// 2026-12-22), so 400 pt stays sharp; a neighbour card still peeks in.
    private static let cardMaxWidth: CGFloat = 400
    private static let cardScreenShare: CGFloat = 0.8

    /// The biggest card that fits the slot's height (minus the deck's float
    /// padding) and the screen's width.
    static func cardSize(in slot: CGSize, screenWidth: CGFloat) -> CGSize {
        let height = max(160, slot.height - LayoutConstants.spaceLG * 2)
        let width = min(cardMaxWidth, screenWidth * cardScreenShare,
                        (height / GateHeroCard.aspect).rounded(.down))
        return CGSize(width: width, height: GateHeroCard.height(forWidth: width))
    }

    /// Height over width of `gate-title-crest`.
    private static let crestAspect: CGFloat = 382.0 / 1258.0
    /// The caption's ribbon: its width, and how far it is tucked under the crest's
    /// plaque (the crest's lower quarter is filigree and hanging chains).
    private static let captionWidth: CGFloat = 300
    private static let captionTuck: CGFloat = 27
    /// How far the shelf's pieces rise into the deck's float padding.
    private static let rosterRise: CGFloat = 18
    /// Below this height of the deck's area the shelf takes its smaller pieces.
    private static let shortScreen: CGFloat = 660

    private var deckHeader: some View {
        VStack(spacing: 0) {
            // The skull crest is painted; the title is typeset on its plaque
            // in the Descent's inked gothic (2026-12-19, Art: "something custom").
            Image("gate-title-crest")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 370)
                .overlay(alignment: .top) {
                    GeometryReader { geo in
                        DescentInkedTitle(text: tr("The Gate Awaits", "Ворота ждут"), font: DarkFantasyTheme.gateTitle)
                            // Inside the plaque face: 22–78% of the width, centred at 47% of the height.
                            .frame(width: geo.size.width * 0.56)
                            .position(x: geo.size.width / 2, y: geo.size.height * 0.47)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceXS)
                .accessibilityElement()
                .accessibilityLabel("The Gate Awaits")
            // The caption hangs under the crest on the painted iron ribbon, the one a
            // hero's name sits on (2026-12-26, Art: the plain line "looks like a system one").
            HeroNameRibbon(
                text: isForgeCardSelected ? tr("Another race, another class.", "Другая раса, другой класс.") : tr("Swipe to choose who walks through", "Листай и выбирай, кто пройдёт в ворота"),
                width: Self.captionWidth
            )
            .padding(.top, -Self.captionTuck)
            .animation(MotionConstants.snappy, value: isForgeCardSelected)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isHeader)
    }

    private func deck(cardWidth: CGFloat, cardHeight: CGFloat, screenWidth: CGFloat) -> some View {
        Group {
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: LayoutConstants.spaceMD) {
                    ForEach(vm.characters) { hero in
                        GateHeroCard(
                            character: hero,
                            isSelected: deckPosition == hero.id,
                            isGone: gate.cardGone && deckPosition == hero.id
                        )
                        .frame(width: cardWidth, height: cardHeight)
                        .opacity(entering && deckPosition != hero.id ? 0 : 1)
                        .id(hero.id)
                        .onTapGesture { select(hero.id) }
                        .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                            content
                                .scaleEffect(phase.isIdentity ? 1 : 0.84)
                                .rotationEffect(.degrees(phase.value * 6))
                                .opacity(phase.isIdentity ? 1 : 0.35)
                        }
                    }
                    if vm.canCreateNewHero {
                        GateForgeCard()
                            .frame(width: cardWidth, height: cardHeight)
                            .opacity(entering ? 0 : 1)
                            .id(Self.forgeCardID)
                            // One tap, no gold button in between (Art, 2026-12-25).
                            .onTapGesture { openForge() }
                            .accessibilityAddTraits(.isButton)
                            .scrollTransition(.interactive, axis: .horizontal) { content, phase in
                                content
                                    .scaleEffect(phase.isIdentity ? 1 : 0.84)
                                    .rotationEffect(.degrees(phase.value * 6))
                                    .opacity(phase.isIdentity ? 1 : 0.35)
                            }
                    }
                }
                .scrollTargetLayout()
                // Room for the selected card's float, border and glow.
                .padding(.vertical, LayoutConstants.spaceLG)
            }
            .contentMargins(.horizontal, (screenWidth - cardWidth) / 2, for: .scrollContent)
            .scrollTargetBehavior(.viewAligned)
            .scrollPosition(id: $deckPosition)
            .scrollClipDisabled()
            .scrollDisabled(entering)
        }
        .frame(height: cardHeight + LayoutConstants.spaceLG * 2)
        // A pool of the class light on the wall behind the chosen hero, in
        // place of the iron slot.
        .background {
            GateCardGlow(accent: accent, seat: seatTick)
                .frame(width: cardWidth * 1.7, height: cardHeight * 1.35)
                .opacity(entering ? 0 : 1)
                .allowsHitTesting(false)
        }
        .onChange(of: deckPosition) { _, newValue in
            guard let newValue else { return }
            seatTick += 1
            if newValue != Self.forgeCardID {
                vm.selectedCharacterId = newValue
            }
            HapticManager.light()
            SFXManager.shared.play(.uiSlide)
        }
    }

    /// The heroes as wooden pieces on a stone shelf, the way to the forge last
    /// (`GateRosterShelf`; 2026-12-26, in place of the round faces on a smoked plate).
    private func roster(compact: Bool) -> some View {
        GateRosterShelf(
            heroes: vm.characters,
            showsForge: vm.canCreateNewHero,
            selection: deckPosition,
            forgeID: Self.forgeCardID,
            compact: compact,
            onSelect: { select($0) }
        )
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    private var bottomBar: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if let hero = vm.selectedCharacter, !isForgeCardSelected {
                Menu {
                    Button(role: .destructive) {
                        heroToDelete = hero
                    } label: {
                        Label { Text(tr("Delete hero", "Удалить героя")) } icon: { GameIcon.menuIcon("icon-trash") }
                    }
                } label: {
                    GameGlyph("ellipsis")
                        .font(DarkFantasyTheme.iconMedium)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .frame(width: LayoutConstants.touchComfortable, height: LayoutConstants.touchComfortable)
                        // The kit's square iron plate, like the ENTER plate
                        // beside it (audit 2026-12-22: a flat blue square).
                        .background(ForgedIconPlate(kind: .iron))
                }
                .accessibilityLabel("Hero options")
                .disabled(entering)
            }

            Button(action: primaryAction) {
                Text(ctaTitle)
                    .font(DarkFantasyTheme.buttonLabel)
                    .tracking(0.5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(maxWidth: .infinity)
                    .frame(height: LayoutConstants.touchComfortable)
            }
            .buttonStyle(.primary)
            .disabled(entering || (vm.selectedCharacterId == nil && !isForgeCardSelected))
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.bottom, LayoutConstants.spaceMD)
    }

    private var ctaTitle: String {
        if isForgeCardSelected { return tr("FORGE A HERO", "ВЫКОВАТЬ ГЕРОЯ") }
        if let hero = vm.selectedCharacter { return tr("ENTER AS \(hero.characterName.uppercased())", "ВОЙТИ: \(hero.characterName.uppercased())") }
        return tr("SELECT A HERO", "ВЫБЕРИ ГЕРОЯ")
    }

    private func openForge() {
        // A second tap during the push must not open it twice.
        guard !entering, appState.authPath.isEmpty else { return }
        HapticManager.medium()
        SFXManager.shared.play(.uiTap)
        PerfTrace.shared.begin(.openForge)
        appState.authPath.append(AppRoute.onboarding)
    }

    private func primaryAction() {
        if isForgeCardSelected {
            openForge()
            return
        }
        guard let charId = vm.selectedCharacterId else { return }
        prepareEntrance()
        HapticManager.heavy()
        if reduceMotion {
            SFXManager.shared.play(.uiConfirm)
            withAnimation(.easeIn(duration: 0.2)) { entering = true }
        } else {
            // The gate stays shut, the hero in his seat, until the hub's data and
            // paintings are in. Then it opens (`openGate`) and he is seen once
            // more, in the city, on his way to the medallion (`GateArrivalOverlay`).
            // The arrival is up from now on: it takes every touch.
            gateInPlay = true
            if let hero = vm.selectedCharacter {
                appState.gateArrival = GateArrival(
                    name: hero.characterName,
                    characterClass: hero.characterClass,
                    avatar: hero.avatar,
                    level: hero.level,
                    frameKey: hero.portraitFrameKey,
                    accent: accent
                )
            }
            SFXManager.shared.play(.chainRattle)
            withAnimation(.easeOut(duration: 0.26)) { entering = true }
            strainAtGate()
        }
        Task {
            if let load = vm.beginLoading(characterId: charId, appState: appState, cache: cache) {
                if reduceMotion {
                    try? await Task.sleep(for: .milliseconds(250))
                    vm.enter(appState: appState)
                } else if await vm.waitForWorld(load, appState: appState) {
                    let start = Date.now
                    appState.gateArrival?.start = start
                    openGate(from: start)
                    // Let the gate open before the hub replaces this screen.
                    try? await Task.sleep(for: .milliseconds(GateRift.holdMs))
                    vm.enter(appState: appState)
                }
            }
            // If entering did not happen (the hero vanished, the session ended),
            // drop the opening and the arrival: they block every touch and would
            // leave the screen stuck in the light.
            if appState.currentScreen != .game {
                appState.gateArrival = nil
                gateCues?.cancel()
                gate = GateMotion()
                withAnimation(.easeOut(duration: 0.2)) {
                    entering = false
                    gateWaits = false
                }
                gateInPlay = false
            }
        }
    }

    /// The wait: the chains are pulled and the shut portcullis jumps on its lock, over
    /// and over, until `openGate` takes over (it cancels this).
    private func strainAtGate() {
        gateCues?.cancel()
        gateCues = Task { @MainActor in
            var pulls = 0
            while true {
                try? await Task.sleep(for: .milliseconds(pulls == 0 ? 350 : 1000))
                guard !Task.isCancelled else { return }
                if pulls > 0 { SFXManager.shared.play(.chainRattle) }
                withAnimation(.easeOut(duration: 0.08)) { gate.jolt = 4 }
                try? await Task.sleep(for: .milliseconds(90))
                guard !Task.isCancelled else { return }
                withAnimation(.easeIn(duration: 0.09)) { gate.jolt = 0 }
                pulls += 1
                if pulls == 1 { withAnimation(.easeOut(duration: 0.25)) { gateWaits = true } }
            }
        }
    }

    /// ENTER, beat by beat (`GateRift`). Each beat flips a value of `gate` inside
    /// `withAnimation`: the layers are moved by the animation, never by a per-frame body.
    private func openGate(from start: Date) {
        var beats: [GateBeat] = []
        func add(_ at: Double, _ run: @escaping @MainActor () -> Void) {
            beats.append(GateBeat(at: at, run: run))
        }
        // A kick dies on a spring one frame later (`settle`).
        func kick(_ size: CGFloat) {
            guard GraphicsLoad.shakes else { return }
            withAnimation(.linear(duration: 0.03)) { gate.kick = size }
        }
        func settle() {
            withAnimation(.interpolatingSpring(stiffness: 1400, damping: 16)) { gate.kick = 0 }
        }

        // The lock lets go: the portcullis jumps and sits back.
        add(GateRift.jolt) {
            SFXManager.shared.play(.dungeonUnlock)
            HapticManager.medium()
            withAnimation(.easeOut(duration: 0.07)) { gate.jolt = 5 }
        }
        add(GateRift.jolt + 0.07) {
            withAnimation(.easeIn(duration: 0.07)) { gate.jolt = 0 }
        }

        // Hauled up on the ratchet, heave by heave; it catches after each.
        let heave = (GateRift.hauled - GateRift.haul) / Double(GateRift.heaves)
        for i in 0..<GateRift.heaves {
            let from = GateRift.haul + Double(i) * heave
            let caught = from + heave * 0.8
            let height = CGFloat(i + 1) / CGFloat(GateRift.heaves)
            let last = i == GateRift.heaves - 1
            let sparks = i % 2 == 1
            add(from) {
                SFXManager.shared.play(.chainRattle)
                withAnimation(.easeInOut(duration: heave * 0.8)) { gate.rise = height }
            }
            add(caught) {
                SFXManager.shared.play(last ? .dungeonGateClose : .armorClink)
                if last { HapticManager.heavy() } else { HapticManager.light() }
                kick(last ? 4 : 2)
                if sparks {
                    gate.sparksAt = height
                    gate.sparksSpent = false
                    gate.sparksLit = true
                }
            }
            add(caught + 0.03) {
                settle()
            }
            if sparks {
                add(caught + 0.05) {
                    withAnimation(.easeOut(duration: 0.22)) { gate.sparksSpent = true }
                }
            }
        }

        // The doors behind it: off the bar, a blade of light, then inwards.
        let swing = GateRift.swung - GateRift.swing
        add(GateRift.unbar) {
            SFXManager.shared.play(.bossLand)
            HapticManager.heavy()
            gate.glare = 1
            withAnimation(.easeOut(duration: 0.05)) { gate.doors = 1.6 }
        }
        add(GateRift.swing) {
            SFXManager.shared.play(.doorCreak)
            withAnimation(.easeInOut(duration: swing)) { gate.doors = GateRift.doorsOpen }
        }
        // The eye is blinded first, then adjusts: the city stands in the gate.
        add(GateRift.swing + 0.02) {
            withAnimation(.easeOut(duration: 0.45)) { gate.light = 1 }
        }
        add(GateRift.swing + 0.04) {
            withAnimation(.easeInOut(duration: swing * 0.75)) { gate.glare = 0 }
        }
        add(GateRift.swing + 0.06) {
            withAnimation(.easeOut(duration: 0.3)) { gate.rays = 1 }
        }
        add(GateRift.swing + 0.4) {
            withAnimation(.easeInOut(duration: 0.4)) { gate.rays = 0.4 }
        }
        add(GateRift.swung) {
            kick(3)
        }
        add(GateRift.swung + 0.03) {
            settle()
        }

        // The arena is heard, the crows come out over our heads.
        add(GateRift.crows - 0.03) {
            SFXManager.shared.play(.crowdRoar)
        }
        add(GateRift.crows) {
            gate.crowsOut = true
        }
        add(GateRift.crows + 0.55) {
            gate.crowsGone = true
        }

        // We go in, under the spikes, into the light.
        add(GateRift.push - 0.06) {
            SFXManager.shared.play(.warDrums)
        }
        let push = GateRift.flash - GateRift.push
        add(GateRift.push) {
            withAnimation(.timingCurve(0.6, 0, 0.9, 0.4, duration: push)) { gate.push = 1 }
        }
        add(GateRift.push + 0.02) {
            withAnimation(.easeOut(duration: 0.25)) { gate.rays = 0 }
        }
        add(GateRift.push + push * 0.62) {
            withAnimation(.easeIn(duration: push * 0.3)) { gate.gone = true }
        }
        add(GateRift.bloom - 0.12) {
            SFXManager.shared.play(.swingWhoosh)
        }
        add(GateRift.bloom) {
            withAnimation(.easeIn(duration: GateRift.flash - GateRift.bloom)) { gate.bloom = 1 }
        }
        add(GateRift.flash) {
            HapticManager.success()
        }

        let schedule = beats.sorted { $0.at < $1.at }
        gateCues?.cancel()
        gate = GateMotion()
        // Behind shut doors till now: drawn from here on.
        gate.cityShown = true
        // He leaves his seat without a flight: the one flight is in the city (Art,
        // 2026-12-27: he flew into the gate, then came back as another card).
        withAnimation(.easeOut(duration: GateRift.cardFade)) {
            gate.cardGone = true
            gateWaits = false
        }
        gateCues = Task { @MainActor in
            for beat in schedule {
                let wait = beat.at - Date.now.timeIntervalSince(start)
                if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
                guard !Task.isCancelled else { return }
                beat.run()
            }
        }
    }

    // MARK: - Enter flash

    private var gateFlash: some View {
        ZStack {
            RadialGradient(
                colors: [accent.opacity(0.85), DarkFantasyTheme.bgAbyss.opacity(0.96)],
                center: UnitPoint(x: 0.5, y: 0.3),
                startRadius: 0,
                endRadius: 420
            )
            .ignoresSafeArea()

            // Reduce Motion: the hero in his frame, still — the arrival
            // without the flight (portal P2, 2026-12-19).
            if let hero = vm.selectedCharacter {
                HeroDollPortrait(
                    name: hero.characterName,
                    characterClass: hero.characterClass,
                    avatar: hero.avatar,
                    level: hero.level,
                    frameKey: hero.portraitFrameKey,
                    size: GateArrival.cardSize(forWidth: 180)
                ) { EmptyView() }
                .dualShadow(glowColor: accent.opacity(0.5), glowRadius: 24, depth: .elevated)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(vm.selectedCharacter?.characterName ?? "Your hero") steps into Dregmar"))
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: LayoutConstants.sectionGap) {
            Spacer()

            GateForgeCard()
                .frame(width: 260, height: 340)
                .onTapGesture { appState.authPath.append(AppRoute.onboarding) }

            Text(tr("The gate waits for its first hero.", "Ворота ждут первого героя."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)

            Button {
                HapticManager.heavy()
                SFXManager.shared.play(.uiConfirm)
                appState.authPath.append(AppRoute.onboarding)
            } label: {
                Text(tr("Forge Your Hero", "Выкуй героя"))
                    .tracking(1)
                    .frame(maxWidth: 260)
                    .frame(height: 52)
            }
            .buttonStyle(.primary)

            // One way to an account: the guest card at the top (2026-12-19,
            // Art: "why two create-account buttons").

            Spacer()
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - Loading State

    private var loadingState: some View {
        VStack(spacing: LayoutConstants.sectionGap) {
            Spacer()
            HexPulseLoader(.compact)
                .tint(DarkFantasyTheme.gold)
                .scaleEffect(1.2)
            Text(tr("Summoning your heroes...", "Созываю твоих героев..."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
        }
    }

    // MARK: - Error State

    private func errorState(_ message: String) -> some View {
        ErrorStateView(
            assetIcon: "rush-ui-combat-skull",
            title: tr("Failed to Load Heroes", "Герои не загрузились"),
            message: message,
            retryLabel: tr("RETRY", "ЕЩЁ РАЗ"),
            retryAction: {
                Task {
                    await vm.loadCharacters(appState: appState)
                    deckPosition = vm.selectedCharacterId
                }
            },
            retryLayout: .fullWidth,
            showBackButton: false
        )
    }
}

// MARK: - Hero card

/// One hero in the gate deck: full art, level, class, race line and the
/// numbers that matter — rating, attack, defense — plus one reason to play.
struct GateHeroCard: View {
    let character: Character
    let isSelected: Bool
    /// ENTER: the gate is opening, he has left his seat (`GateMotion.cardGone`).
    var isGone = false

    /// Card art is 300×402 pt (generated frames, `CardFrames/card-frame-N`).
    static let aspect: CGFloat = 402.0 / 300.0
    static func height(forWidth w: CGFloat) -> CGFloat { (w * aspect).rounded() }

    private var tier: HeroCardTier { HeroCardTier(level: character.level, prestige: character.prestige ?? 0) }
    private var classColor: Color { DarkFantasyTheme.classColor(for: character.characterClass) }
    private var isNewHero: Bool { character.pvpWins == 0 && character.pvpLosses == 0 }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let g = tier.geometry
            let win = CGRect(x: g.windowL * w, y: g.windowT * h,
                             width: (g.windowR - g.windowL) * w, height: (g.windowB - g.windowT) * h)
            // The hero fills the whole window and fades into the name at the
            // bottom; only level, class and arena rating are shown — attack and
            // defense numbers meant nothing here (Art, 2026-12-21).
            let artRect = win
            let nameTop = win.maxY - win.height * 0.3

            ZStack(alignment: .topLeading) {
                HeroCardWell(tier: tier, width: w, height: h)
                // 1. Card body under the frame (a little larger than the window so no seam shows).
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(DarkFantasyTheme.bgSecondary)
                    .frame(width: win.width + w * 0.04, height: win.height + w * 0.04)
                    .offset(x: win.minX - w * 0.02, y: win.minY - w * 0.02)

                // 2. The hero, big, fading into the dark at the bottom.
                ZStack(alignment: .top) {
                    // His class's painted room, not a flat glow (Art, 2026-12-22:
                    // "скучное свечение… сделай круто"); a hall he wears wins.
                    HeroClassScene(characterClass: character.characterClass, size: artRect.size,
                                   hall: HeroHall.worn(character.heroHall, level: character.level))
                    if isSelected { CardBackLight(size: artRect.size) }
                    AvatarImageView(skinKey: character.avatar, characterClass: character.characterClass,
                                    size: artRect.width * 1.12)
                        .frame(width: artRect.width, height: artRect.height, alignment: .top)
                        .mask(
                            LinearGradient(
                                stops: [.init(color: .black, location: 0),
                                        .init(color: .black, location: 0.6),
                                        .init(color: .clear, location: 0.86)],
                                startPoint: .top, endPoint: .bottom
                            )
                        )
                    LinearGradient(
                        stops: [.init(color: .clear, location: 0.5),
                                .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 0.88),
                                .init(color: DarkFantasyTheme.bgAbyss, location: 1)],
                        startPoint: .top, endPoint: .bottom
                    )
                }
                .frame(width: artRect.width, height: artRect.height)
                .clipped()
                .offset(x: artRect.minX, y: artRect.minY)

                // 3. Name, race and class, arena rating — over the faded foot of the art.
                VStack(spacing: 2) {
                    Text(character.characterName)
                        .font(DarkFantasyTheme.title)
                        .tracking(0.5)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4, y: 1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    Text("\(character.origin.displayName) \(character.characterClass.displayName)")
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(classColor)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                    ForgedTag(
                        text: isNewHero ? tr("New to the Arena", "Новичок арены") : tr("\(character.pvpRating) Arena", "Арена: \(character.pvpRating)"),
                        icon: "icon-pvp-rating",
                        ink: DarkFantasyTheme.goldBright,
                        height: 26
                    )
                    .padding(.top, LayoutConstants.space2XS)
                }
                .padding(.horizontal, LayoutConstants.spaceXS)
                .frame(width: win.width, height: win.maxY - nameTop, alignment: .bottom)
                .padding(.bottom, LayoutConstants.spaceSM)
                .offset(x: win.minX, y: nameTop - LayoutConstants.spaceSM)

                // 4. Class emblem on a round stud, top-right — the level's twin.
                Image(character.characterClass.iconAsset)
                    .resizable().scaledToFit()
                    .padding(g.socketR * w * 0.42)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .background(ForgedIconPlate(kind: .round))
                    .offset(x: w - (g.socketX + g.socketR) * w, y: g.socketY * h - g.socketR * w)
                    .zIndex(2)

                // 5. Level socket backing (shows through the open sockets of tiers 3–5).
                Circle()
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)

                // 5. The frame itself.
                Image(tier.asset)
                    .resizable()
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)

                // 6. Level number in the socket.
                Text("\(character.level)")
                    .font(DarkFantasyTheme.cardTitle.weight(.bold))
                    .foregroundStyle(tier.levelColor)
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            // A dark shadow on the wall, no coloured glow (Art, 2026-12-22).
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 18, y: 10)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 3)
            .opacity(isGone ? 0 : 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            tr("\(character.characterName), level \(character.level) \(character.origin.displayName) \(character.characterClass.displayName), \(tier.name) card. \(status.text)", "\(character.characterName), уровень \(character.level), \(character.origin.displayName) \(character.characterClass.displayName), карта «\(tier.name)». \(status.text)")
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }

    private func statTile(_ value: String, _ label: String, _ color: Color) -> some View {
        VStack(spacing: 0) {
            Text(value)
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.5)
            Text(label)
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        }
        .padding(.horizontal, LayoutConstants.spaceXS)  // text stays off the tile edge
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.6))
        )
    }

    /// One honest reason to pick this hero, from data the list already has.
    private var status: (text: String, color: Color) {
        let points = (character.statPoints ?? 0)
        if points > 0 {
            return (tr("\(points) stat point\(points == 1 ? "" : "s") to spend", "Очков характеристик: \(points)"), DarkFantasyTheme.goldBright)
        }
        let age = character.ageFormatted.isEmpty ? "" : tr(" · hero for \(character.ageFormatted)", " · в игре: \(character.ageFormatted)")
        if character.currentStamina >= character.maxStamina {
            return (tr("Stamina full\(age)", "Выносливость полная\(age)"), DarkFantasyTheme.success)
        }
        return (tr("Stamina \(character.currentStamina)/\(character.maxStamina)\(age)", "Выносливость \(character.currentStamina)/\(character.maxStamina)\(age)"), DarkFantasyTheme.textSecondary)
    }
}

// MARK: - Card tiers

/// Card frame by hero level (generated art, `CardFrames/card-frame-N`, 2026-10-17):
/// 1–9 oak & iron · 10–19 bronze · 20–29 runed silver · 30–39 ruby gold · 40+ (or prestige) obsidian mythic.
enum HeroCardTier: Int {
    case iron = 1, bronze, silver, gold, mythic

    init(level: Int, prestige: Int = 0) {
        if prestige > 0 { self = .mythic; return }
        switch level {
        case ..<10: self = .iron
        case 10..<20: self = .bronze
        case 20..<30: self = .silver
        case 30..<40: self = .gold
        default: self = .mythic
        }
    }

    var asset: String { "card-frame-\(rawValue)" }

    var name: String {
        switch self {
        case .iron: tr("Iron", "Железо")
        case .bronze: tr("Bronze", "Бронза")
        case .silver: tr("Silver", "Серебро")
        case .gold: tr("Gold", "Золото")
        case .mythic: tr("Mythic", "Миф")
        }
    }

    var levelColor: Color {
        switch self {
        case .iron, .bronze: DarkFantasyTheme.goldBright
        case .silver: DarkFantasyTheme.textPrimary
        case .gold: DarkFantasyTheme.goldBright
        case .mythic: DarkFantasyTheme.premiumPink
        }
    }

    /// Measured on the shipped @3x art: the open card window (fractions of
    /// width / height) and the level socket (centre as fractions, radius as a
    /// fraction of width).
    struct Geometry {
        let windowL: CGFloat, windowR: CGFloat, windowT: CGFloat, windowB: CGFloat
        let socketX: CGFloat, socketY: CGFloat, socketR: CGFloat
    }

    var geometry: Geometry {
        switch self {
        case .iron:   Geometry(windowL: 0.194, windowR: 0.804, windowT: 0.159, windowB: 0.842, socketX: 0.169, socketY: 0.134, socketR: 0.069)
        case .bronze: Geometry(windowL: 0.167, windowR: 0.832, windowT: 0.129, windowB: 0.877, socketX: 0.165, socketY: 0.121, socketR: 0.059)
        case .silver: Geometry(windowL: 0.137, windowR: 0.864, windowT: 0.101, windowB: 0.876, socketX: 0.165, socketY: 0.125, socketR: 0.061)
        case .gold:   Geometry(windowL: 0.116, windowR: 0.883, windowT: 0.100, windowB: 0.885, socketX: 0.148, socketY: 0.114, socketR: 0.066)
        case .mythic: Geometry(windowL: 0.163, windowR: 0.836, windowT: 0.167, windowB: 0.833, socketX: 0.171, socketY: 0.166, socketR: 0.053)
        }
    }
}

/// The dark behind a card's face, over the whole opening of its frame. The face
/// stops at `windowB` so that the name clears the lower ornament, but from
/// bronze up the frame's opening runs on below it: without this the screen
/// showed through a slit there (2026-12-23).
struct HeroCardWell: View {
    let tier: HeroCardTier
    let width: CGFloat
    let height: CGFloat
    /// The card's back is the frame turned over.
    var mirrored = false

    /// Where the opening ends (measured on the @3x art, fraction of the height).
    private var bottom: CGFloat {
        switch tier {
        case .iron: 0.844
        case .bronze: 0.879
        case .silver: 0.906
        case .gold: 0.910
        case .mythic: 0.876
        }
    }

    var body: some View {
        let g = tier.geometry
        let left = mirrored ? 1 - g.windowR : g.windowL
        let bleed = width * 0.012
        Rectangle()
            .fill(DarkFantasyTheme.bgAbyss)
            .frame(width: (g.windowR - g.windowL) * width + bleed * 2,
                   height: (bottom - g.windowT) * height + bleed * 2)
            .offset(x: left * width - bleed, y: g.windowT * height - bleed)
            .accessibilityHidden(true)
    }
}

// MARK: - Forge card

/// The last card of the deck: forge another hero. Painted like the hero cards
/// (2026-12-17, Art: "пустую карточку героя нужно сделать кастом как и другие
/// карточки персонажей, а не шаблонный элемент"): the oak-and-iron frame of a
/// level-1 hero, and in its window an anvil before the hooded shape of a hero not
/// yet forged (`ForgeScenes/forge-card-anvil`). The forge light, the embers and a
/// hammer strike every few seconds are code (`GateForgeLife`). Still with Reduce
/// Motion; stops off screen.
struct GateForgeCard: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.scenePhase) private var scenePhase
    @State private var start = Date()
    @State private var isVisible = false

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let g = HeroCardTier.iron.geometry
            let win = CGRect(x: g.windowL * w, y: g.windowT * h,
                             width: (g.windowR - g.windowL) * w, height: (g.windowB - g.windowT) * h)
            let still = reduceMotion
            let paused = still || !isVisible || scenePhase != .active
            let begun = start

            ZStack(alignment: .topLeading) {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(DarkFantasyTheme.bgSecondary)
                    .frame(width: win.width + w * 0.04, height: win.height + w * 0.04)
                    .offset(x: win.minX - w * 0.02, y: win.minY - w * 0.02)

                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: paused)) { timeline in
                    let t: Double = still ? 0 : max(0, timeline.date.timeIntervalSince(begun))
                    let strike = GateForgeLife.strike(at: t)
                    ZStack {
                        Image("forge-card-anvil")
                            .resizable()
                            .scaledToFill()
                            .frame(width: win.width, height: win.height)
                            .clipped()
                            .offset(x: CGFloat(strike.shake))
                        Canvas { ctx, size in
                            GateForgeLife.paint(&ctx, size: size, time: t, still: still)
                        }
                        .blendMode(.screen)
                    }
                }
                .frame(width: win.width, height: win.height)
                .overlay(alignment: .bottom) { plate }
                .clipped()
                .offset(x: win.minX, y: win.minY)

                // Level socket: a "+" where the level will be.
                Circle()
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)
                Image(HeroCardTier.iron.asset)
                    .resizable()
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)
                Text("+")
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .shadow(color: DarkFantasyTheme.glowEmber.opacity(0.8), radius: 6)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .shadow(color: DarkFantasyTheme.glowEmber.opacity(0.35), radius: 18)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 12, y: 8)
        }
        .contentShape(Rectangle())
        .onAppear { isVisible = true }
        .onDisappear { isVisible = false }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Forge a new hero")
        .accessibilityHint("Another race, another class. Same gold and gems.")
        .accessibilityAddTraits(.isButton)
    }

    private var plate: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            // Two short lines: one line ran to "FORGE A NE…" on the deck's
            // card, and "Same gold…" under it (QA 2026-12-21).
            Text(tr("Forge a\nNew Hero", "Выковать\nнового героя"))
                .font(DarkFantasyTheme.cardTitle)
                .multilineTextAlignment(.center)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .shadow(color: DarkFantasyTheme.glowEmber.opacity(0.6), radius: 8)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text(tr("Same gold & gems", "Золото и камни общие"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.55)
                .allowsTightening(true)
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
        .padding(.top, LayoutConstants.spaceLG)
        .padding(.bottom, LayoutConstants.spaceSM)
        .frame(maxWidth: .infinity)
        .background(
            LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.9)],
                           startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.45))
        )
    }
}

/// The forge card's light and life: torch, anvil glow, the hooded shape breathing,
/// embers, and a hammer strike every 2.6 s (flash, sparks, a shudder). Pure
/// functions of time, like `ForgeBackdropView`. Positions are fractions of the art.
enum GateForgeLife {
    static let strikePeriod = 2.6
    static let anvil = (x: 0.5, y: 0.58)
    static let torch = (x: 0.13, y: 0.22)

    /// Seconds since the last strike, its flash (1 → 0) and the art's sideways shudder.
    static func strike(at t: Double) -> (age: Double, flash: Double, shake: Double) {
        guard t > 1.2 else { return (age: 9, flash: 0, shake: 0) }
        let age = (t - 1.2).truncatingRemainder(dividingBy: strikePeriod)
        let flash = max(0, 1 - age / 0.5)
        let shake = age < 0.32 ? sin(age * 60) * 2 * (1 - age / 0.32) : 0
        return (age: age, flash: flash, shake: shake)
    }

    static func paint(_ ctx: inout GraphicsContext, size: CGSize, time t: Double, still: Bool) {
        let w = Double(size.width), h = Double(size.height)
        guard w > 0, h > 0 else { return }
        let fire = DarkFantasyTheme.forgeFireLight
        let flicker = still ? 0.85 : 0.78 + 0.12 * sin(t * 7.3) + 0.1 * sin(t * 13.1 + 1.7)

        // Torch.
        glowPool(ctx, x: torch.x * w, y: torch.y * h, rx: w * 0.3, ry: w * 0.3, color: fire, alpha: 0.6 * flicker)
        // Anvil glow, and the flash of a strike over it.
        glowPool(ctx, x: anvil.x * w, y: anvil.y * h, rx: w * 0.46, ry: h * 0.24, color: DarkFantasyTheme.glowEmber,
                 alpha: 0.6 * (still ? 0.85 : 0.8 + 0.2 * sin(t * 5.1)))
        // The hooded shape breathes.
        let breath = still ? 0.7 : 0.4 + 0.6 * (0.5 + 0.5 * sin(t * 1.6))
        glowPool(ctx, x: 0.52 * w, y: 0.3 * h, rx: w * 0.18, ry: h * 0.3, color: fire, alpha: 0.16 * breath)
        guard !still else { return }

        let s = strike(at: t)
        if s.flash > 0 {
            glowPool(ctx, x: anvil.x * w, y: (anvil.y - 0.02) * h, rx: w * 0.5, ry: h * 0.3,
                     color: DarkFantasyTheme.forgeDust, alpha: 0.95 * s.flash)
        }

        // Embers off the anvil.
        for i in 0..<18 {
            var rng = ForgeRandom(seed: 0xA4F1 &+ UInt64(i))
            let life = rng.range(1.4, 3.0)
            let u = (t + rng.range(0, life)).truncatingRemainder(dividingBy: life) / life
            let x = w * rng.range(0.32, 0.68) + sin(t * 2 + Double(i)) * 4
            let y = h * anvil.y - rng.range(16, 40) * u * life
            let a = min(u / 0.15, 1) * min((1 - u) / 0.4, 1)
            dot(ctx, x: x, y: y, r: rng.range(0.6, 1.6), color: DarkFantasyTheme.glowWarm, alpha: a)
        }

        // The strike's sparks, thrown up and falling back.
        if s.age < 1.1 {
            var rng = ForgeRandom(seed: UInt64(max(0, t - 1.2) / strikePeriod) &* 131 &+ 5)
            for _ in 0..<26 {
                let a = rng.range(.pi * 1.1, .pi * 1.9)
                let v = rng.range(40, 130)
                let x = w * anvil.x + rng.range(-10, 10) + cos(a) * v * s.age
                let y = h * (anvil.y - 0.02) + sin(a) * v * s.age + 0.5 * 180 * s.age * s.age
                dot(ctx, x: x, y: y, r: rng.range(0.7, 1.8), color: DarkFantasyTheme.glowWarm, alpha: 1 - s.age / 1.1)
            }
        }
    }

    private static func glowPool(_ ctx: GraphicsContext, x: Double, y: Double, rx: Double, ry: Double,
                                 color: Color, alpha: Double) {
        var c = ctx
        c.translateBy(x: CGFloat(x), y: CGFloat(y))
        c.scaleBy(x: 1, y: CGFloat(ry / rx))
        let gradient = Gradient(colors: [color.opacity(alpha), color.opacity(alpha * 0.35), color.opacity(0)])
        c.fill(Path(ellipseIn: CGRect(x: -rx, y: -rx, width: rx * 2, height: rx * 2)),
               with: .radialGradient(gradient, center: .zero, startRadius: 0, endRadius: CGFloat(rx)))
    }

    private static func dot(_ ctx: GraphicsContext, x: Double, y: Double, r: Double, color: Color, alpha: Double) {
        guard alpha > 0.02 else { return }
        let halo = r * 4
        ctx.fill(Path(ellipseIn: CGRect(x: x - halo, y: y - halo, width: halo * 2, height: halo * 2)),
                 with: .radialGradient(Gradient(colors: [color.opacity(0.4 * alpha), color.opacity(0)]),
                                       center: CGPoint(x: x, y: y), startRadius: 0, endRadius: CGFloat(halo)))
        ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)), with: .color(color.opacity(alpha)))
    }
}

// MARK: - Embers

/// Embers rising from the gate floor, tinted with the selected class colour.
private struct GateEmbers: View {
    let color: Color

    @AppStorage(GraphicsLoad.weatherKey) private var drawsWeather = true

    var body: some View {
        // Slow drifting embers read the same at 30 fps.
        TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: !drawsWeather)) { timeline in
            Canvas { context, size in
                let t = timeline.date.timeIntervalSinceReferenceDate
                for i in 0..<16 {
                    let seed = Double(i) * 0.613
                    let period = 3.2 + (seed * 1.7).truncatingRemainder(dividingBy: 1.4)
                    let phase = ((t / period) + seed).truncatingRemainder(dividingBy: 1)
                    let x = size.width * ((seed * 5.3).truncatingRemainder(dividingBy: 1))
                        + sin(t * 1.5 + seed * 9) * 8
                    let y = size.height * (0.92 - 0.6 * phase)
                    let alpha = phase < 0.12 ? phase / 0.12 : (1 - phase)
                    let r = 1.2 + 1.6 * (1 - phase)
                    context.opacity = alpha * 0.9
                    context.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                                 with: .color(color))
                }
            }
        }
        .opacity(drawsWeather ? 1 : 0)
    }
}

// MARK: - The gate opens (ENTER)

/// Timeline of ENTER, in seconds from the moment the gate starts to open. That is not
/// the tap: from the tap until everything the hub shows is loaded the gate stays shut
/// and the hero in his seat (`strainAtGate`, `waitForWorld`). (`CharacterSelectionView.openGate` plays
/// it on `GateMotion`; the layers are `GateScene` and `GateOpeningOverlay`).
///
///  0.00  the hero's card fades from its seat, the gate is clear
///  0.10  the lock lets go, the portcullis jumps and sits back
///  0.28–1.14  it is hauled up on the ratchet, four heaves; sparks where it catches
///  0.56  the doors behind it come off the bar: a blade of light between the leaves
///  0.66–1.40  they swing inwards; the light blinds, then settles, and the city is there
///  0.98  crows burst out over our heads
///  1.26  the camera goes in, under the spikes
///  1.88  the light, and the picture is held on it: the hub is built now, behind the
///        light, where a busy main thread has nothing to freeze. Then the hero
///        comes back out of it (`GateArrivalOverlay`)
enum GateRift {
    static let cardFade: Double = 0.28
    static let jolt: Double = 0.10
    static let haul: Double = 0.28
    static let hauled: Double = 1.14
    static let heaves = 4
    static let unbar: Double = 0.56
    static let swing: Double = 0.66
    static let swung: Double = 1.40
    static let doorsOpen: Double = 82
    static let crows: Double = 0.98
    static let push: Double = 1.26
    static let bloom: Double = 1.64
    static let flash: Double = 1.88
    /// A few frames past the flash: the light is on the screen before the hub loads.
    static let holdMs = 1930

    /// Where the hero comes back out of the light, as a fraction of the screen.
    static func center(in size: CGSize) -> CGPoint {
        CGPoint(x: size.width * 0.5, y: size.height * 0.31)
    }

    static func clamp01(_ x: Double) -> Double { min(max(x, 0), 1) }
    static func easeInOut(_ x: Double) -> Double { x * x * (3 - 2 * x) }
    static func easeOutCubic(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    static func hash(_ i: Int, _ k: Double) -> Double {
        let v = sin(Double(i) * 12.9898 + k * 78.233) * 43758.5453
        return v - floor(v)
    }
}

/// One beat of ENTER: when, in seconds on `GateRift`'s clock, and what it flips.
private struct GateBeat {
    let at: Double
    let run: @MainActor () -> Void
}

// MARK: - The arrival (ENTER, second half — portal P2)

/// Who comes out of the light, and when the gate started to open (`GateRift`'s clock).
struct GateArrival: Equatable {
    /// Nil while the gate is shut and the hub's data is loading.
    var start: Date?
    let name: String
    let characterClass: CharacterClass
    let avatar: String?
    let level: Int
    let frameKey: String?
    let accent: Color

    /// The hero in his frame (`HeroDollPortrait`): headroom, window, ribbon,
    /// class line, no info row.
    static func cardSize(forWidth w: CGFloat) -> CGSize {
        CGSize(width: w, height: (w * 1.05 + 60).rounded())
    }

    /// How far the frame's window centre sits below the card's centre.
    static func windowDrop(forWidth w: CGFloat) -> CGFloat {
        let window = w * LayoutConstants.heroFrameWindow
        let centre = window * (LayoutConstants.heroFrameHeadroom + LayoutConstants.heroFrameWindowAspect / 2)
        return centre - cardSize(forWidth: w).height / 2
    }
}

/// Portal P2 (2026-12-19, Art's pick on the canvas "кит v2 и экраны") in place
/// of THE GATE OPENS: the hero, in the frame he wears, flies back out of the
/// rift's light and lands with a ring, dust and sparks; once the hub is up
/// under the veil, he flies into the hub's medallion while the veil lifts.
/// Root-owned (HexboundApp): the hero select → hub switch happens under it.
///
/// Seconds from `GateRift.flash` (1.88 s after the gate starts to open):
///  −0.1  the veil closes under the flash: the square past the gate
///        (`GateArrivalBackdrop`)
///  0–0.6  the card spins out of the light: −540° → 0°, ×0.08 → ×1.1
///  0     the clock stops on the flash until the hub is mounted and the main
///        thread is free again; every beat below is counted from there
///  0.6   it lands — settles ×1.1 → ×0.97 → ×1 (the slam pattern), ring,
///        dust, sparks, a kick
///  1.18  a 0.6 s flight into the medallion, the veil lifts over its first
///        0.5 s, a ring flashes on arrival
struct GateArrivalOverlay: View {
    let arrival: GateArrival

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var flightStart: Date?
    /// When the hero stepped out of the flash; nil = the clock stands on it.
    @State private var emergedAt: Date?
    /// The hero in his frame drawn once, shadow baked in: it spins, grows and
    /// flies as a picture, not as a dozen live layers with a blur under them.
    @State private var heroImage: UIImage?

    private enum T {
        static let veil = GateRift.flash - 0.1
        static let emerge = GateRift.flash
        static let land = GateRift.flash + 0.6
        static let hold = GateRift.flash + 1.18
        static let flight = 0.6
        static let lift = 0.5
        static let linger = 0.35
    }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let now = timeline.date
                scene(
                    s: clock(now),
                    f: flightStart.map { now.timeIntervalSince($0) },
                    size: geo.size,
                    origin: geo.frame(in: .global).origin
                )
            }
        }
        .ignoresSafeArea()
        // Blocks the screen while the hero is in the light; the hub takes
        // touches again as he flies into the medallion.
        .allowsHitTesting(flightStart == nil)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(arrival.name) steps into Dregmar"))
        .task { await run() }
        .onDisappear { GateArt.release() }
    }

    /// Seconds on the rift's clock, which waits on the flash for the hub.
    private func clock(_ now: Date) -> Double {
        if let emergedAt { return T.emerge + now.timeIntervalSince(emergedAt) }
        guard let start = arrival.start else { return 0 }
        return min(now.timeIntervalSince(start), T.emerge)
    }

    // MARK: Scene

    @ViewBuilder
    private func scene(s: Double, f: Double?, size: CGSize, origin: CGPoint) -> some View {
        let cardW = min(size.width * 0.46, 190)
        let card = GateArrival.cardSize(forWidth: cardW)
        let rift = GateRift.center(in: size)
        // His frame stands on the painted dais.
        let dais = GateArrivalBackdrop.daisCentre(in: size)
        let landing = CGPoint(x: dais.x, y: dais.y - card.height * 0.47)

        // Out of the light.
        let e = GateRift.easeOutCubic(GateRift.clamp01((s - T.emerge) / (T.land - T.emerge)))
        let k = GateRift.clamp01((s - T.land) / 0.2)
        let landed = k < 0.5 ? 1.1 - 0.13 * (k / 0.5) : 0.97 + 0.03 * ((k - 0.5) / 0.5)
        let flash = exp(-pow((s - GateRift.flash) / 0.09, 2))

        // Into the medallion: the frame's window comes to rest on it.
        let p: Double = f.map { GateRift.easeInOut(GateRift.clamp01($0 / T.flight)) } ?? 0
        let target = medallionCentre(origin: origin, size: size)
        let targetScale = Double(70 / (cardW * LayoutConstants.heroFrameWindow))
        let drop = GateArrival.windowDrop(forWidth: cardW)

        let scale: Double = f != nil ? 1 + (targetScale - 1) * p
            : (s < T.land ? 0.08 + 1.02 * e : landed)
        let spin: Double = f != nil ? -10 * sin(p * .pi) : -540 * (1 - e)
        let flightEnd = CGPoint(x: target.x, y: target.y - drop * CGFloat(targetScale))
        let pc = CGFloat(p), ec = CGFloat(e)
        let pos: CGPoint = f != nil
            ? CGPoint(x: landing.x + (flightEnd.x - landing.x) * pc + 36 * CGFloat(sin(p * .pi)),
                      y: landing.y + (flightEnd.y - landing.y) * pc)
            : CGPoint(x: rift.x + (landing.x - rift.x) * ec, y: rift.y + (landing.y - rift.y) * ec)
        let cardOpacity = f.map { 1 - GateRift.clamp01(($0 - T.flight * 0.72) / (T.flight * 0.28)) }
            ?? GateRift.clamp01((s - T.emerge) / 0.12)
        let veil = f.map { 1 - GateRift.easeInOut(GateRift.clamp01($0 / T.lift)) }
            ?? GateRift.clamp01((s - T.veil) / 0.1)
        let kick = landingKick(t: s - T.land)

        ZStack {
            // The veil: the hub switches in behind it while the hero stands
            // on the dais in front of the arena.
            if f == nil || veil > 0 {
                ZStack {
                    GateArrivalBackdrop(s: max(s, T.veil), veilStart: T.veil, land: T.land, size: size, accent: arrival.accent)
                        .equatable()
                    RadialGradient(
                        colors: [arrival.accent.opacity(0.34), arrival.accent.opacity(0.08), .clear],
                        center: UnitPoint(x: landing.x / size.width, y: landing.y / size.height),
                        startRadius: 0,
                        endRadius: size.width * 0.62
                    )
                    .blendMode(.plusLighter)
                }
                .opacity(veil)
            }

            if f == nil {
                landingFX(t: s - T.land, at: landing, card: card)
            }

            Group {
                if let heroImage {
                    Image(uiImage: heroImage)
                } else if emergedAt != nil {
                    heroCard(card)
                }
            }
            .scaleEffect(scale)
            .rotationEffect(.degrees(spin))
            .opacity(cardOpacity)
            .position(x: pos.x + kick.x, y: pos.y + kick.y)

            if let f {
                arrivalFlash(t: f - T.flight * 0.85, at: target)
            }

            Color.white.opacity(0.85 * flash)
            arrival.accent.opacity(0.35 * flash).blendMode(.screen)
        }
        .frame(width: size.width, height: size.height)
    }

    private func heroCard(_ size: CGSize) -> some View {
        HeroDollPortrait(
            name: arrival.name,
            characterClass: arrival.characterClass,
            avatar: arrival.avatar,
            level: arrival.level,
            frameKey: arrival.frameKey,
            size: size
        ) { EmptyView() }
        .dualShadow(glowColor: arrival.accent.opacity(0.55), glowRadius: 26, depth: .elevated)
    }

    /// Called on the flash, while the picture stands still.
    private func drawHero(_ size: CGSize) {
        // Room for the glow, or its edge shows as a square.
        let renderer = ImageRenderer(content: heroCard(size).padding(70).environment(cache).environment(appState))
        renderer.scale = UIScreen.main.scale
        heroImage = renderer.uiImage
    }

    /// The hub medallion's centre in this overlay's space; a header-ish guess
    /// until the hub has reported it.
    private func medallionCentre(origin: CGPoint, size: CGSize) -> CGPoint {
        guard let frame = appState.heroMedallionFrame else {
            return CGPoint(x: LayoutConstants.screenPadding + LayoutConstants.medallionSize / 2, y: size.height * 0.12)
        }
        return CGPoint(x: frame.midX - origin.x, y: frame.midY - origin.y)
    }

    /// The landing's kick, dying in a quarter second.
    private func landingKick(t: Double) -> CGPoint {
        guard t >= 0 else { return .zero }
        let a = 5 * exp(-t * 14)
        return CGPoint(x: sin(t * 90) * a, y: cos(t * 70) * a)
    }

    /// Ring on the ground, a puff of dust each side, sparks over the frame.
    @ViewBuilder
    private func landingFX(t: Double, at landing: CGPoint, card: CGSize) -> some View {
        if t >= 0 && t < 0.8 {
            let foot = CGPoint(x: landing.x, y: landing.y + card.height * 0.42)
            let ring = GateRift.clamp01(t / 0.5)
            let dust = GateRift.clamp01(t / 0.7)
            let spark = GateRift.clamp01(t / 0.35)
            let ringScale = CGFloat(0.4 + 1.4 * GateRift.easeOutCubic(ring))
            let spread = card.width * 0.35 + 50 * CGFloat(GateRift.easeOutCubic(dust))
            let rise = 6 + 14 * CGFloat(dust)

            GateArt.image("fx-ring")
                .resizable()
                .scaledToFit()
                .frame(width: card.width * 1.6)
                .scaleEffect(x: ringScale, y: ringScale * 0.35)
                .opacity(1 - ring)
                .position(foot)

            GateArt.image("fx-dust-1")
                .resizable()
                .scaledToFit()
                .frame(width: card.width * 0.7)
                .scaleEffect(0.6 + 0.7 * GateRift.easeOutCubic(dust))
                .opacity(0.9 * (1 - dust))
                .position(x: foot.x - spread, y: foot.y - rise)

            GateArt.image("fx-dust-2")
                .resizable()
                .scaledToFit()
                .frame(width: card.width * 0.7)
                .scaleEffect(0.6 + 0.7 * GateRift.easeOutCubic(dust))
                .opacity(0.9 * (1 - dust))
                .position(x: foot.x + spread, y: foot.y - rise)

            GateArt.image("fx-sparks")
                .resizable()
                .scaledToFit()
                .frame(width: card.width * 1.2)
                .scaleEffect(0.5 + 0.8 * GateRift.easeOutCubic(spark))
                .opacity(1 - spark)
                .position(x: landing.x, y: landing.y - card.height * 0.32)
        }
    }

    /// A gold ring where the hero lands in the medallion.
    @ViewBuilder
    private func arrivalFlash(t: Double, at point: CGPoint) -> some View {
        if t >= 0 && t < 0.5 {
            let r = GateRift.clamp01(t / 0.5)
            GateArt.image("fx-ring")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.medallionSize * 1.5)
                .scaleEffect(0.5 + 0.9 * GateRift.easeOutCubic(r))
                .opacity(1 - r)
                .shadow(color: DarkFantasyTheme.goldGlow, radius: 12)
                .position(point)
        }
    }

    // MARK: Timeline side effects

    private func run() async {
        // The gate is shut until the hub's data is in. Read off `appState`: this
        // task keeps the `arrival` it started with.
        while appState.gateArrival?.start == nil, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(16))
        }
        guard !Task.isCancelled, let start = appState.gateArrival?.start else { return }

        func wait(until t: Double) async {
            let delay = t - Date.now.timeIntervalSince(emergedAt ?? start)
                - (emergedAt == nil ? 0 : T.emerge)
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
        }

        // The light holds while the hub is built (`CharacterSelectionViewModel.enter`). It used to be
        // built at 1.6 s, with the hero spinning in the air: the main thread was
        // gone for a third of a second and he hung there.
        await wait(until: T.emerge)
        while appState.currentScreen != .game, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(16))
        }
        guard !Task.isCancelled else { return }
        drawHero(GateArrival.cardSize(forWidth: min(UIScreen.main.bounds.width * 0.46, 190)))
        await PerfTrace.waitForCalmMainThread(maxWait: 0.8)
        guard !Task.isCancelled else { return }
        emergedAt = .now

        await wait(until: T.land)
        guard !Task.isCancelled else { return }
        SFXManager.shared.play(.stampSlam)
        HapticManager.heavy()

        await wait(until: T.hold)
        // The hub's medallion may need a few frames to report where it is.
        var frames = 0
        while appState.heroMedallionFrame == nil, frames < 10, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(50))
            frames += 1
        }
        // The server's answers land in the hub about now: don't take off into one.
        await PerfTrace.waitForCalmMainThread(maxWait: 0.4)
        guard !Task.isCancelled else { return }

        SFXManager.shared.play(.magicSpark)
        flightStart = .now
        try? await Task.sleep(for: .seconds(T.flight))
        guard !Task.isCancelled else { return }
        SFXManager.shared.play(.enchantGlow)
        HapticManager.success()
        try? await Task.sleep(for: .seconds(T.linger))
        appState.gateArrival = nil
    }
}

// MARK: - The slot in the wall

/// An empty card socket in the crypt wall: forged iron, claw clamps, the
/// horned skull above and a rune lock below (`gate-card-slot`, 2026-12-20).
/// The selected hero card sits in its void; when a new hero settles in, the
/// rim flares in the class colour.
/// The class light behind the chosen card: a soft pool on the wall that
/// flares when a new hero takes the seat.
struct GateCardGlow: View {
    let accent: Color
    let seat: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flare: Double = 0

    var body: some View {
        ZStack {
            // Only the shadow pool now: the class-coloured light round the card
            // read as a cheap glow (Art, 2026-12-22). A new hero taking the seat
            // still darkens it for a beat.
            Ellipse()
                .fill(RadialGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.85 + 0.15 * flare), .clear],
                                     center: .center, startRadius: 0, endRadius: 220))
        }
        .onChange(of: seat) { _, _ in
            guard !reduceMotion else { return }
            flare = 1
            withAnimation(.easeOut(duration: 0.7)) { flare = 0 }
        }
        .accessibilityHidden(true)
    }
}

