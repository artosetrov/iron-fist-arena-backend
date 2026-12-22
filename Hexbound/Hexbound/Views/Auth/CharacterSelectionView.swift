import SwiftUI

/// Character selection — "Gate Deck" (2026-10-17 redesign, canvas page
/// "Hero select", concept G = D "The Gate" + F "Hero Deck").
///
/// The runed gate from the title art fills the screen and glows in the
/// selected hero's class colour. Heroes are a swipeable deck of big cards
/// (neighbours peek at the sides, the last card forges a new hero), mirrored
/// by a strip of medallions for quick jumps. ENTER sends the card flying into
/// the gate, then the hub loads. Rename/delete live behind "…" — no trash can
/// on the card any more.
struct CharacterSelectionView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var vm = CharacterSelectionViewModel()
    @State private var heroToDelete: Character?
    @State private var deckPosition: String?
    @State private var entering = false
    /// When ENTER was pressed: drives the rift (`GateRift`).
    @State private var enterStart: Date?
    @State private var gatePulse = false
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
                    if reduceMotion || enterStart == nil {
                        gateFlash
                            .transition(.opacity)
                            .zIndex(10)
                    } else if let enterStart {
                        GatePortalOverlay(start: enterStart, accent: accent)
                        .zIndex(10)
                    }
                }
            }
            .toolbar {
                // Back button — only when no heroes (prevents dead-end).
                if !vm.isLoading && vm.characters.isEmpty {
                    ToolbarItem(placement: .navigationBarLeading) {
                        HubLogoButton {
                            HapticManager.light()
                            appState.logout()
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
                    .buttonStyle(.plain)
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
                "Delete Hero?",
                isPresented: Binding(
                    get: { heroToDelete != nil },
                    set: { if !$0 { heroToDelete = nil } }
                ),
                medal: .skull,
                message: heroToDelete.map { "\"\($0.characterName)\" will be permanently deleted. This cannot be undone." },
                actions: [
                    ForgedDialogAction(title: "Delete Forever", role: .destructive) {
                        guard let hero = heroToDelete else { return }
                        heroToDelete = nil
                        Task {
                            let success = await vm.deleteCharacter(id: hero.id)
                            if success {
                                deckPosition = vm.selectedCharacterId
                            } else {
                                appState.showToast("Failed to delete hero", type: .error)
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

            // Guest with no heroes → skip empty state, go straight to hero creation
            if appState.isGuest && vm.characters.isEmpty && appState.authPath.isEmpty {
                appState.authPath.append(AppRoute.onboarding)
            }
        }
        .onChange(of: appState.authPath.count) { oldCount, newCount in
            // Refresh character list when returning from onboarding (new hero created)
            if newCount == 0 && oldCount > 0 {
                vm.selectedCharacterId = nil
                Task {
                    await vm.loadCharacters(appState: appState)
                    deckPosition = vm.selectedCharacterId
                }
            }
        }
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

    private var gateBackdrop: some View {
        GeometryReader { geo in
          TimelineView(.animation(paused: enterStart == nil)) { timeline in
            let s = enterStart.map { timeline.date.timeIntervalSince($0) } ?? 0
            let center = GateRift.center(in: geo.size)
            ZStack {
                // The crypt sanctum (2026-12-20, Art: "another background, a slot
                // for the card, not so bright — all the focus on the card").
                Image("bg-gate-crypt")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                    .clipped()
                    .overlay(DarkFantasyTheme.bgAbyss.opacity(0.5))

                // Rune glow inside the arch — takes the selected class colour.
                RadialGradient(
                    colors: [accent.opacity(0.3), accent.opacity(0.06), .clear],
                    center: UnitPoint(x: 0.5, y: 0.31),
                    startRadius: 0,
                    endRadius: geo.size.width * 0.55
                )
                .blendMode(.screen)
                .opacity(gatePulse ? 1 : 0.6)
                .animation(
                    reduceMotion ? nil : .easeInOut(duration: 2.8).repeatForever(autoreverses: true),
                    value: gatePulse
                )
                .animation(MotionConstants.smooth, value: accent)

                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.55), location: 0),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.1), location: 0.22),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.35), location: 0.48),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 0.74),
                        .init(color: DarkFantasyTheme.bgAbyss, location: 1)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )

                if !reduceMotion {
                    GateEmbers(color: accent)
                }
            }
            // ENTER: the painting twists around the rift and is pulled in.
            .distortionEffect(
                ShaderLibrary.gateSwirl(
                    .float2(center),
                    .float(Float(GateRift.radius(at: s, size: geo.size))),
                    .float(Float(GateRift.swirl(at: s))),
                    .float2(GateRift.shake(at: s))
                ),
                maxSampleOffset: CGSize(width: geo.size.width, height: geo.size.height),
                isEnabled: enterStart != nil && !reduceMotion
            )
          }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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
            // Height left for the card once the header, medallions, CTA bar,
            // stack gaps and the deck's float padding are placed. On a guest
            // account the "Save your progress" banner takes ~130pt, and with a
            // width-only card the CTA fell off the bottom: no way to enter or
            // forge from here (QA 2026-12-16). The card now shrinks to fit.
            // Header: the skull crest (382:1258) plus the subtitle line.
            let crestHeight = min(370, geo.size.width - LayoutConstants.spaceXS * 2) * Self.crestAspect
            let reserved: CGFloat = crestHeight + 22 + LayoutConstants.touchComfortable * 2
                + LayoutConstants.spaceMD * 6 + LayoutConstants.spaceLG * 2
            let heightCap = max(200, geo.size.height - reserved)
            // No iron slot round the card any more (Art, 2026-12-21: the hero
            // was tiny inside two frames): the card takes the room itself.
            let cardWidth = min(320, geo.size.width * 0.74,
                                (heightCap / GateHeroCard.aspect).rounded(.down))
            let cardHeight = GateHeroCard.height(forWidth: cardWidth)
            VStack(spacing: LayoutConstants.spaceMD) {
                deckHeader
                    .opacity(entering ? 0 : 1)
                    .blur(radius: entering ? 8 : 0)
                Spacer(minLength: 0)
                deck(cardWidth: cardWidth, cardHeight: cardHeight, screenWidth: geo.size.width)
                medallions
                    .opacity(entering ? 0 : 1)
                    .offset(y: entering ? 24 : 0)
                Spacer(minLength: 0)
                bottomBar
                    .opacity(entering ? 0 : 1)
                    .offset(y: entering ? 40 : 0)
            }
        }
    }

    /// Height over width of `gate-title-crest`.
    private static let crestAspect: CGFloat = 382.0 / 1258.0

    private var deckHeader: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            // The skull crest is painted; the title is typeset on its plaque
            // in the Descent's inked gothic (2026-12-19, Art: "something custom").
            Image("gate-title-crest")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 370)
                .overlay(alignment: .top) {
                    GeometryReader { geo in
                        DescentInkedTitle(text: "The Gate Awaits", font: DarkFantasyTheme.gateTitle)
                            // Inside the plaque face: 22–78% of the width, centred at 47% of the height.
                            .frame(width: geo.size.width * 0.56)
                            .position(x: geo.size.width / 2, y: geo.size.height * 0.47)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceXS)
                .accessibilityElement()
                .accessibilityLabel("The Gate Awaits")
            Text(isForgeCardSelected ? "Another race, another class." : "Swipe to choose who walks through")
                .font(DarkFantasyTheme.uiLabel)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .contentTransition(.opacity)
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
                            isEntering: entering && deckPosition == hero.id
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
                            .onTapGesture { select(Self.forgeCardID) }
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

    private var medallions: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ForEach(vm.characters) { hero in
                let on = deckPosition == hero.id
                Button { select(hero.id) } label: {
                    AvatarImageView(skinKey: hero.avatar, characterClass: hero.characterClass, size: on ? 52 : 44)
                        .frame(width: on ? 52 : 44, height: on ? 52 : 44)
                        .clipShape(Circle())
                        .opacity(on ? 1 : 0.8)
                        // A dark socket under each face so it reads over the iron.
                        .background(Circle().fill(DarkFantasyTheme.bgAbyss).padding(-3))
                        .overlay(
                            Circle().stroke(on ? DarkFantasyTheme.goldBright : DarkFantasyTheme.goldDim,
                                            lineWidth: on ? 2 : 1.5)
                        )
                        .shadow(color: on ? DarkFantasyTheme.classColor(for: hero.characterClass).opacity(0.85) : .clear,
                                radius: 8)
                        .frame(width: LayoutConstants.touchComfortable, height: LayoutConstants.touchComfortable)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(hero.characterName), level \(hero.level)")
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            if vm.canCreateNewHero {
                Button { select(Self.forgeCardID) } label: {
                    Image(systemName: "plus")
                        .font(DarkFantasyTheme.iconMedium)
                        .foregroundStyle(DarkFantasyTheme.gold)
                        .frame(width: 44, height: 44)
                        .background(Circle().fill(DarkFantasyTheme.bgAbyss))
                        .overlay(
                            Circle().strokeBorder(DarkFantasyTheme.goldDim,
                                                  style: StrokeStyle(lineWidth: 1.5, dash: [4, 3]))
                        )
                        .frame(width: LayoutConstants.touchComfortable, height: LayoutConstants.touchComfortable)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Forge a new hero")
            }
        }
        // The row sits on a smoked plate of its own (2026-12-20, Art: the faces got
        // lost over the slot's iron).
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceXS)
        .background(ForgedPlate(family: .smoke))
        .animation(MotionConstants.spring, value: deckPosition)
    }

    private var bottomBar: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if let hero = vm.selectedCharacter, !isForgeCardSelected {
                Menu {
                    Button("Delete hero", systemImage: "trash", role: .destructive) {
                        heroToDelete = hero
                    }
                } label: {
                    Image(systemName: "ellipsis")
                        .font(DarkFantasyTheme.iconMedium)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .frame(width: LayoutConstants.touchComfortable, height: LayoutConstants.touchComfortable)
                        .background(
                            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                                .fill(DarkFantasyTheme.bgSecondary.opacity(0.9))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
                        )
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
        if isForgeCardSelected { return "FORGE A HERO" }
        if let hero = vm.selectedCharacter { return "ENTER AS \(hero.characterName.uppercased())" }
        return "SELECT A HERO"
    }

    private func primaryAction() {
        if isForgeCardSelected {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            appState.authPath.append(AppRoute.onboarding)
            return
        }
        guard let charId = vm.selectedCharacterId else { return }
        HapticManager.heavy()
        if reduceMotion {
            SFXManager.shared.play(.uiConfirm)
            withAnimation(.easeIn(duration: 0.2)) { entering = true }
        } else {
            // The rift: chains snap, the arch tears open, the card is sucked
            // in, the camera dives through — and the hero comes back out of
            // the light into the hub (`GateArrivalOverlay`). See `GateRift`.
            let start = Date.now
            enterStart = start
            if let hero = vm.selectedCharacter {
                appState.gateArrival = GateArrival(
                    start: start,
                    name: hero.characterName,
                    characterClass: hero.characterClass,
                    avatar: hero.avatar,
                    level: hero.level,
                    frameKey: hero.portraitFrameKey,
                    accent: accent
                )
            }
            SFXManager.shared.play(.chainBreak)
            withAnimation(.timingCurve(0.6, 0, 0.9, 0.4, duration: GateRift.cardFlight)) { entering = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(250))
                SFXManager.shared.play(.magicShimmer)
                HapticManager.medium()
                try? await Task.sleep(for: .milliseconds(800))
                SFXManager.shared.play(.torchIgnite)
                HapticManager.heavy()
                try? await Task.sleep(for: .milliseconds(380))
                SFXManager.shared.play(.gongHit)
                HapticManager.success()
            }
        }
        Task {
            // Let the rift finish before the hub replaces this screen.
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 250 : GateRift.holdMs))
            await vm.selectAndEnter(characterId: charId, appState: appState, cache: cache)
            // If entering did not happen (the hero vanished from the list),
            // drop the rift and the arrival: they block every touch and would
            // leave the screen stuck in the light.
            if appState.currentScreen != .game {
                appState.gateArrival = nil
                enterStart = nil
                withAnimation(.easeOut(duration: 0.2)) { entering = false }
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
        .accessibilityLabel(Text("\(vm.selectedCharacter?.characterName ?? "Your hero") steps into Hexbound"))
    }

    // MARK: - Empty State

    private var emptyState: some View {
        VStack(spacing: LayoutConstants.sectionGap) {
            Spacer()

            GateForgeCard()
                .frame(width: 260, height: 340)
                .onTapGesture { appState.authPath.append(AppRoute.onboarding) }

            Text("The gate waits for its first hero.")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)

            Button {
                HapticManager.heavy()
                SFXManager.shared.play(.uiConfirm)
                appState.authPath.append(AppRoute.onboarding)
            } label: {
                Text("Forge Your Hero")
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
            Text("Summoning your heroes...")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
        }
    }

    // MARK: - Error State

    private func errorState(_ message: String) -> some View {
        ErrorStateView(
            assetIcon: "rush-ui-combat-skull",
            title: "Failed to Load Heroes",
            message: message,
            retryLabel: "RETRY",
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
    var isEntering: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shine: CGFloat = -0.6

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
            // Below the art: the name band, the stats and the status line. The
            // art keeps the top of the window to itself — no text over the face
            // (Art, 2026-12-21).
            // Bands scale with the card, so a small card still keeps most of
            // its window for the hero (2026-12-21 screenshot: a squeezed card
            // left a sliver of art).
            let nameBand: CGFloat = min(56, max(36, win.height * 0.15))
            let statsH: CGFloat = min(44, max(30, win.height * 0.15))
            let showsStatus = win.height > 250
            let lower: CGFloat = statsH + (showsStatus ? 22 : 0) + LayoutConstants.spaceXS
            let bottomBlock: CGFloat = nameBand + lower
            let artRect = CGRect(x: win.minX, y: win.minY, width: win.width, height: win.height - bottomBlock)

            ZStack(alignment: .topLeading) {
                // 1. Card body under the frame (a little larger than the window so no seam shows).
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(DarkFantasyTheme.bgSecondary)
                    .frame(width: win.width + w * 0.04, height: win.height + w * 0.04)
                    .offset(x: win.minX - w * 0.02, y: win.minY - w * 0.02)

                // 2. The hero, filling the art window.
                ZStack(alignment: .bottom) {
                    RadialGradient(colors: [classColor.opacity(0.55), DarkFantasyTheme.bgAbyss],
                                   center: UnitPoint(x: 0.5, y: 0.4), startRadius: 0, endRadius: artRect.width * 0.8)
                    AvatarImageView(skinKey: character.avatar, characterClass: character.characterClass,
                                    size: max(artRect.width, artRect.height) * 1.08)
                        .frame(width: artRect.width, height: artRect.height, alignment: .top)
                        .clipped()
                    LinearGradient(colors: [.clear, DarkFantasyTheme.bgSecondary],
                                   startPoint: .top, endPoint: .bottom)
                        .frame(height: artRect.height * 0.18)
                }
                .frame(width: artRect.width, height: artRect.height)
                .overlay {
                    if isSelected && !reduceMotion {
                        LinearGradient(
                            colors: [.clear, DarkFantasyTheme.goldBright.opacity(0.16), .clear],
                            startPoint: UnitPoint(x: shine, y: 0.2),
                            endPoint: UnitPoint(x: shine + 0.4, y: 0.8)
                        )
                        .allowsHitTesting(false)
                    }
                }
                .clipped()
                .offset(x: artRect.minX, y: artRect.minY)

                // Class icon, top-right of the art window.
                Image(character.characterClass.iconAsset)
                    .resizable().scaledToFit()
                    .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
                    .offset(x: win.maxX - LayoutConstants.iconXL - LayoutConstants.spaceXS,
                            y: win.minY + LayoutConstants.spaceXS)

                // 3. Name band: name in Pirata, race and class under it.
                VStack(spacing: 0) {
                    Text(character.characterName)
                        .font(DarkFantasyTheme.title)
                        .tracking(0.5)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                        .lineLimit(1)
                        .minimumScaleFactor(0.5)
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Image(character.origin.iconAsset)
                            .resizable().scaledToFit()
                            .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                        Text("\(character.origin.displayName) \(character.characterClass.displayName)")
                            .font(DarkFantasyTheme.uiLabel)
                            .foregroundStyle(classColor)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceXS)
                .frame(width: win.width, height: nameBand)
                .offset(x: win.minX, y: artRect.maxY)

                // 4. Stats + status: fixed slots, never move.
                VStack(spacing: LayoutConstants.spaceXS) {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        statTile(isNewHero ? "New" : "\(character.pvpRating)", "Rating", DarkFantasyTheme.goldBright)
                        statTile("\(character.strength ?? 0)", "Attack", DarkFantasyTheme.danger)
                        statTile("\(character.vitality ?? 0)", "Defense", DarkFantasyTheme.info)
                    }
                    .frame(height: statsH)
                    if showsStatus {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Circle().fill(status.color).frame(width: 6, height: 6)
                            Text(status.text)
                                .font(DarkFantasyTheme.caption)
                                .foregroundStyle(status.color)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                        }
                        .frame(height: 18)
                    }
                }
                .padding(.horizontal, LayoutConstants.spaceXS)
                .frame(width: win.width, height: lower, alignment: .top)
                .offset(x: win.minX, y: artRect.maxY + nameBand)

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
            .shadow(color: isSelected ? classColor.opacity(0.55) : .clear, radius: 22)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 12, y: 8)
            // ENTER: the rift sucks the card in — it spins, shrinks into the
            // arch and burns out in the class colour.
            .brightness(isEntering ? 0.5 : 0)
            .blur(radius: isEntering ? 3 : 0)
            .rotation3DEffect(.degrees(isEntering ? 55 : 0), axis: (x: 1, y: 0, z: 0), perspective: 0.6)
            .rotationEffect(.degrees(isEntering ? 300 : 0))
            .scaleEffect(isEntering ? 0.04 : 1)
            .offset(y: isEntering ? -h * 0.62 : 0)
            .opacity(isEntering ? 0 : 1)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(character.characterName), level \(character.level) \(character.origin.displayName) \(character.characterClass.displayName), \(tier.name) card. \(status.text)"
        )
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 3.2).repeatForever(autoreverses: false)) { shine = 1.3 }
        }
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
            return ("\(points) stat point\(points == 1 ? "" : "s") to spend", DarkFantasyTheme.goldBright)
        }
        let age = character.ageFormatted.isEmpty ? "" : " · hero for \(character.ageFormatted)"
        if character.currentStamina >= character.maxStamina {
            return ("Stamina full\(age)", DarkFantasyTheme.success)
        }
        return ("Stamina \(character.currentStamina)/\(character.maxStamina)\(age)", DarkFantasyTheme.textSecondary)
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
        case .iron: "Iron"
        case .bronze: "Bronze"
        case .silver: "Silver"
        case .gold: "Gold"
        case .mythic: "Mythic"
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
        case .bronze: Geometry(windowL: 0.167, windowR: 0.832, windowT: 0.157, windowB: 0.877, socketX: 0.165, socketY: 0.121, socketR: 0.059)
        case .silver: Geometry(windowL: 0.137, windowR: 0.864, windowT: 0.127, windowB: 0.876, socketX: 0.165, socketY: 0.125, socketR: 0.061)
        case .gold:   Geometry(windowL: 0.116, windowR: 0.883, windowT: 0.140, windowB: 0.885, socketX: 0.148, socketY: 0.114, socketR: 0.066)
        case .mythic: Geometry(windowL: 0.163, windowR: 0.836, windowT: 0.190, windowB: 0.833, socketX: 0.171, socketY: 0.166, socketR: 0.053)
        }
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
            Text("Forge a\nNew Hero")
                .font(DarkFantasyTheme.cardTitle)
                .multilineTextAlignment(.center)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .shadow(color: DarkFantasyTheme.glowEmber.opacity(0.6), radius: 8)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
                .lineLimit(2)
                .minimumScaleFactor(0.6)
            Text("Same gold & gems")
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

    var body: some View {
        // Slow drifting embers read the same at 30 fps.
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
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
    }
}

// MARK: - The rift (ENTER)

/// Timeline of the ENTER sequence, in seconds from the tap. Shared by the
/// painting's swirl (`gateBackdrop`) and the overlay (`GatePortalOverlay`),
/// so the rift sits in the same place in both. Shaders: `GatePortal.metal`.
///
///  0.00  chains on the gate snap (shards fly), embers turn inward
///  0.12  the rift tears open in the arch, the painting starts to twist
///  0.00–1.0  the card spins into the rift
///  1.10  dive: the rift grows past the screen, we fall through it
///  1.42  flash; the hero comes back out of the light (`GateArrivalOverlay`),
///        the hub loads at 1.6 under its veil
enum GateRift {
    static let cardFlight: Double = 1.0
    static let holdMs = 1600

    /// The arch's centre in the title painting, as a fraction of the screen.
    static func center(in size: CGSize) -> CGPoint {
        CGPoint(x: size.width * 0.5, y: size.height * 0.31)
    }

    static func radius(at s: Double, size: CGSize) -> CGFloat {
        let open = easeOutBack(clamp01((s - 0.12) / 0.8))
        let dive = pow(clamp01((s - 1.1) / 0.45), 2.2)
        let diag = hypot(size.width, size.height)
        return size.width * 0.34 * open + diag * 1.3 * dive
    }

    static func swirl(at s: Double) -> Double {
        1.25 * easeInOut(clamp01(s / 1.1))
    }

    static func shake(at s: Double) -> CGPoint {
        // Two kicks: the chains snapping, then the dive.
        let a = 7 * exp(-s * 6) + 9 * exp(-pow((s - 1.12) / 0.08, 2))
        return CGPoint(x: sin(s * 93) * a, y: cos(s * 71) * a)
    }

    static func clamp01(_ x: Double) -> Double { min(max(x, 0), 1) }
    static func easeInOut(_ x: Double) -> Double { x * x * (3 - 2 * x) }
    static func easeOutCubic(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    static func easeOutBack(_ x: Double) -> Double {
        let c1 = 1.9, c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }
    static func hash(_ i: Int, _ k: Double) -> Double {
        let v = sin(Double(i) * 12.9898 + k * 78.233) * 43758.5453
        return v - floor(v)
    }
}

/// The rift over the gate: vignette, chain shards, sparks pulled inward, a
/// rune ring, the portal shader and the dive flash. What comes after the
/// flash is `GateArrivalOverlay` (the title text went, 2026-12-19).
private struct GatePortalOverlay: View {
    let start: Date
    let accent: Color

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let s = timeline.date.timeIntervalSince(start)
                let size = geo.size
                let c = GateRift.center(in: size)
                let r = GateRift.radius(at: s, size: size)
                let dive = GateRift.clamp01((s - 1.1) / 0.45)
                let flash = exp(-pow((s - 1.42) / 0.09, 2))

                ZStack {
                    // The world darkens around the rift.
                    RadialGradient(
                        colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.92)],
                        center: UnitPoint(x: c.x / size.width, y: c.y / size.height),
                        startRadius: r * 1.1,
                        endRadius: max(size.height * 0.75, r * 1.6)
                    )
                    .opacity(0.9 * GateRift.clamp01(s / 0.8))

                    Canvas { ctx, _ in
                        drawChainShards(&ctx, s: s, center: c, size: size)
                        drawSparks(&ctx, s: s, center: c, radius: r, size: size, fade: 1 - dive)
                        drawRuneRing(&ctx, s: s, center: c, radius: r, fade: 1 - dive)
                    }

                    Rectangle()
                        .colorEffect(
                            ShaderLibrary.gatePortal(
                                .float2(c),
                                .float(Float(r)),
                                .float(Float(s)),
                                .color(accent)
                            )
                        )

                    // Through the rift.
                    Color.white.opacity(0.85 * flash)
                    accent.opacity(0.35 * flash).blendMode(.screen)
                }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(true)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The gate opens.")
    }

    /// Links of the gate's chains, burst outward by the snap and falling.
    private func drawChainShards(_ ctx: inout GraphicsContext, s: Double, center: CGPoint, size: CGSize) {
        guard s < 1.2 else { return }
        let span = size.width * 0.36
        for i in 0..<18 {
            let h1 = GateRift.hash(i, 1), h2 = GateRift.hash(i, 2), h3 = GateRift.hash(i, 3)
            // Along the two diagonals of the chained X.
            let u = (h1 * 2 - 1) * span
            let diag = i.isMultiple(of: 2) ? 1.0 : -1.0
            let origin = CGPoint(x: center.x + u * 0.75, y: center.y + u * 0.95 * diag)
            var dir = CGVector(dx: origin.x - center.x, dy: origin.y - center.y)
            let len = max(hypot(dir.dx, dir.dy), 1)
            dir = CGVector(dx: dir.dx / len, dy: dir.dy / len)
            let speed = 260 + 320 * h2
            let t = s
            let x = origin.x + dir.dx * speed * t
            let y = origin.y + (dir.dy * speed - 220) * t + 0.5 * 1400 * t * t
            let alpha = max(0, 1 - t / 1.1)

            var link = ctx
            link.opacity = alpha
            link.translateBy(x: x, y: y)
            link.rotate(by: .radians(h3 * 6.28 + t * (h2 > 0.5 ? 9 : -9)))
            let w = 6 + 4 * h3, hgt = w * 1.9
            let rect = CGRect(x: -w / 2, y: -hgt / 2, width: w, height: hgt)
            let path = Path(roundedRect: rect, cornerRadius: w / 2)
            link.stroke(path, with: .color(Color(white: 0.55)), lineWidth: 2.4)
            link.stroke(path, with: .color(DarkFantasyTheme.goldBright.opacity(0.7)), lineWidth: 0.8)
        }
    }

    /// Embers and motes spiralling into the rift.
    private func drawSparks(_ ctx: inout GraphicsContext, s: Double, center: CGPoint, radius: CGFloat, size: CGSize, fade: Double) {
        let far = hypot(size.width, size.height) * 0.6
        let ramp = GateRift.clamp01(s / 0.35) * fade
        guard ramp > 0 else { return }
        for i in 0..<70 {
            let h1 = GateRift.hash(i, 4), h2 = GateRift.hash(i, 5)
            let period = 0.7 + 0.5 * h2
            func point(_ phase: Double) -> CGPoint {
                let rho = radius * 0.85 + (far * (0.45 + 0.55 * h1)) * pow(1 - phase, 1.6)
                let theta = h1 * 6.283 + phase * 3.2 + s * 0.8
                return CGPoint(x: center.x + CGFloat(cos(theta)) * CGFloat(rho), y: center.y + CGFloat(sin(theta)) * CGFloat(rho))
            }
            let phase = (s / period + h2).truncatingRemainder(dividingBy: 1)
            let a = point(phase), b = point(max(0, phase - 0.06))
            var line = Path()
            line.move(to: b)
            line.addLine(to: a)
            ctx.opacity = ramp * min(1, phase * 4) * 0.9
            ctx.stroke(line, with: .color(i.isMultiple(of: 3) ? DarkFantasyTheme.goldBright : accent),
                       style: StrokeStyle(lineWidth: 1.2 + 1.6 * phase, lineCap: .round))
        }
        ctx.opacity = 1
    }

    /// A ring of rune marks around the rift, drawn on as it opens.
    private func drawRuneRing(_ ctx: inout GraphicsContext, s: Double, center: CGPoint, radius: CGFloat, fade: Double) {
        let appear = GateRift.clamp01((s - 0.1) / 0.45)
        guard appear > 0, fade > 0 else { return }
        let ringR = radius * 1.2 + 10
        let count = 28
        let shown = Int(Double(count) * appear)
        for i in 0..<shown {
            let theta = Double(i) / Double(count) * 6.283 - s * 0.9
            // theta is Double, ringR CGFloat: convert, or cos/sin are ambiguous.
            let p = CGPoint(x: center.x + CGFloat(cos(theta)) * ringR, y: center.y + CGFloat(sin(theta)) * ringR)
            var mark = ctx
            mark.opacity = fade * (0.55 + 0.45 * sin(s * 8 + Double(i)))
            mark.translateBy(x: p.x, y: p.y)
            mark.rotate(by: .radians(theta + .pi / 2))
            var path = Path()
            let k = i % 3
            if k == 0 {
                path.move(to: CGPoint(x: 0, y: -6)); path.addLine(to: CGPoint(x: 0, y: 6))
                path.move(to: CGPoint(x: 0, y: -2)); path.addLine(to: CGPoint(x: 4, y: -6))
            } else if k == 1 {
                path.move(to: CGPoint(x: -3, y: 6)); path.addLine(to: CGPoint(x: 0, y: -6))
                path.addLine(to: CGPoint(x: 3, y: 6))
            } else {
                path.addRoundedRect(in: CGRect(x: -2.5, y: -2.5, width: 5, height: 5), cornerSize: CGSize(width: 1, height: 1))
            }
            mark.stroke(path, with: .color(accent), lineWidth: 1.6)
            mark.stroke(path, with: .color(.white.opacity(0.5)), lineWidth: 0.5)
        }
    }
}

// MARK: - The arrival (ENTER, second half — portal P2)

/// Who comes out of the rift, and when ENTER was tapped (the rift's clock).
struct GateArrival: Equatable {
    let start: Date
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
///  1.32  the veil closes under the rift's flash (1.42 peak, same curve)
///  1.42–2.02  the card spins out of the light: −540° → 0°, ×0.08 → ×1.1
///  2.02  it lands — settles ×1.1 → ×0.97 → ×1 (the slam pattern), ring,
///        dust, sparks, a kick
///  ≥2.9  once the hub is mounted: a 0.6 s flight into the medallion, the
///        veil lifts over its first 0.5 s, a ring flashes on arrival
struct GateArrivalOverlay: View {
    let arrival: GateArrival

    @Environment(AppState.self) private var appState
    @State private var flightStart: Date?

    private enum T {
        static let veil = 1.32
        static let emerge = 1.42
        static let land = 2.02
        static let hold = 2.9
        static let flight = 0.6
        static let lift = 0.5
        static let linger = 0.35
    }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation) { timeline in
                let now = timeline.date
                scene(
                    s: now.timeIntervalSince(arrival.start),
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
        .accessibilityLabel(Text("\(arrival.name) steps into Hexbound"))
        .task { await run() }
    }

    // MARK: Scene

    @ViewBuilder
    private func scene(s: Double, f: Double?, size: CGSize, origin: CGPoint) -> some View {
        let cardW = min(size.width * 0.46, 190)
        let card = GateArrival.cardSize(forWidth: cardW)
        let rift = GateRift.center(in: size)
        let landing = CGPoint(x: size.width / 2, y: size.height * 0.46)

        // Out of the light.
        let e = GateRift.easeOutCubic(GateRift.clamp01((s - T.emerge) / (T.land - T.emerge)))
        let k = GateRift.clamp01((s - T.land) / 0.2)
        let landed = k < 0.5 ? 1.1 - 0.13 * (k / 0.5) : 0.97 + 0.03 * ((k - 0.5) / 0.5)
        let flash = exp(-pow((s - 1.42) / 0.09, 2))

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
            // The veil: inside the light, the hub switching in behind it.
            // Not an empty void any more (Art, 2026-12-21): the city he is
            // stepping into, dim and slowly drawing closer, light rays
            // turning behind him and a rune circle on the ground.
            ZStack {
                DarkFantasyTheme.bgAbyss
                Image("onboarding-city-panorama")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height)
                    .scaleEffect(1.14 - 0.1 * GateRift.clamp01((s - T.veil) / 3))
                    .clipped()
                    .opacity(0.55)
                RadialGradient(
                    colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.55), DarkFantasyTheme.bgAbyss.opacity(0.95)],
                    center: UnitPoint(x: landing.x / size.width, y: landing.y / size.height),
                    startRadius: size.width * 0.2,
                    endRadius: size.height * 0.75
                )
                Canvas { ctx, _ in drawRays(&ctx, s: s, at: landing, size: size) }
                    .blendMode(.plusLighter)
                RadialGradient(
                    colors: [arrival.accent.opacity(0.45), arrival.accent.opacity(0.1), .clear],
                    center: UnitPoint(x: landing.x / size.width, y: landing.y / size.height),
                    startRadius: 0,
                    endRadius: size.width * 0.8
                )
                .blendMode(.plusLighter)
                Image("fx-ring")
                    .resizable()
                    .scaledToFit()
                    .frame(width: card.width * 1.7)
                    .scaleEffect(x: 1, y: 0.32)
                    .rotationEffect(.degrees(s * 18))
                    .opacity(0.7 * GateRift.clamp01((s - T.land) / 0.3))
                    .colorMultiply(arrival.accent)
                    .blendMode(.plusLighter)
                    .position(x: landing.x, y: landing.y + card.height * 0.5)
                Canvas { ctx, _ in drawMotes(&ctx, s: s, size: size) }
            }
            .opacity(veil)

            if f == nil {
                landingFX(t: s - T.land, at: landing, card: card)
            }

            HeroDollPortrait(
                name: arrival.name,
                characterClass: arrival.characterClass,
                avatar: arrival.avatar,
                level: arrival.level,
                frameKey: arrival.frameKey,
                size: card
            ) { EmptyView() }
            .dualShadow(glowColor: arrival.accent.opacity(0.55 * (1 - p)), glowRadius: 26, depth: .elevated)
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

    /// The hub medallion's centre in this overlay's space; a header-ish guess
    /// until the hub has reported it.
    private func medallionCentre(origin: CGPoint, size: CGSize) -> CGPoint {
        guard let frame = appState.heroMedallionFrame else {
            return CGPoint(x: LayoutConstants.screenPadding + LayoutConstants.medallionSize / 2, y: size.height * 0.12)
        }
        return CGPoint(x: frame.midX - origin.x, y: frame.midY - origin.y)
    }

    /// Slow light rays fanning from behind the hero, the accent's colour.
    private func drawRays(_ ctx: inout GraphicsContext, s: Double, at c: CGPoint, size: CGSize) {
        let count = 14
        let reach = max(size.width, size.height) * 0.9
        let fade = GateRift.clamp01((s - T.emerge) / 0.5)
        guard fade > 0 else { return }
        for i in 0..<count {
            let base = Double(i) / Double(count) * 2 * .pi + s * 0.12
            let width = 0.07 + 0.04 * sin(Double(i) * 1.7 + s * 0.8)
            var ray = Path()
            ray.move(to: c)
            ray.addLine(to: CGPoint(x: c.x + reach * cos(base - width), y: c.y + reach * sin(base - width)))
            ray.addLine(to: CGPoint(x: c.x + reach * cos(base + width), y: c.y + reach * sin(base + width)))
            ray.closeSubpath()
            let strength = (0.10 + 0.06 * sin(Double(i) * 2.3 + s * 1.3)) * fade
            ctx.fill(ray, with: .radialGradient(
                Gradient(colors: [arrival.accent.opacity(strength), .clear]),
                center: c, startRadius: 0, endRadius: reach))
        }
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

            Image(decorative: "fx-ring")
                .resizable()
                .scaledToFit()
                .frame(width: card.width * 1.6)
                .scaleEffect(x: ringScale, y: ringScale * 0.35)
                .opacity(1 - ring)
                .position(foot)

            Image(decorative: "fx-dust-1")
                .resizable()
                .scaledToFit()
                .frame(width: card.width * 0.7)
                .scaleEffect(0.6 + 0.7 * GateRift.easeOutCubic(dust))
                .opacity(0.9 * (1 - dust))
                .position(x: foot.x - spread, y: foot.y - rise)

            Image(decorative: "fx-dust-2")
                .resizable()
                .scaledToFit()
                .frame(width: card.width * 0.7)
                .scaleEffect(0.6 + 0.7 * GateRift.easeOutCubic(dust))
                .opacity(0.9 * (1 - dust))
                .position(x: foot.x + spread, y: foot.y - rise)

            Image(decorative: "fx-sparks")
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
            Image(decorative: "fx-ring")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.medallionSize * 1.5)
                .scaleEffect(0.5 + 0.9 * GateRift.easeOutCubic(r))
                .opacity(1 - r)
                .shadow(color: DarkFantasyTheme.goldGlow, radius: 12)
                .position(point)
        }
    }

    /// Motes rising slowly through the light behind the hero.
    private func drawMotes(_ ctx: inout GraphicsContext, s: Double, size: CGSize) {
        for i in 0..<36 {
            let h1 = GateRift.hash(i, 7), h2 = GateRift.hash(i, 8), h3 = GateRift.hash(i, 9)
            let period = 3.5 + 2.5 * h2
            let phase = ((s / period) + h3).truncatingRemainder(dividingBy: 1)
            let x = size.width * CGFloat(h1) + CGFloat(sin(s * 0.8 + h2 * 6.28)) * 14
            let y = size.height * CGFloat(1.05 - 1.1 * phase)
            let r = CGFloat(1.2 + 2.2 * h3)
            ctx.opacity = 0.75 * sin(phase * .pi)
            ctx.fill(Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                     with: .color(i.isMultiple(of: 3) ? DarkFantasyTheme.goldBright : arrival.accent))
        }
        ctx.opacity = 1
    }

    // MARK: Timeline side effects

    private func run() async {
        func wait(until t: Double) async {
            let delay = t - Date.now.timeIntervalSince(arrival.start)
            if delay > 0 { try? await Task.sleep(for: .seconds(delay)) }
        }

        await wait(until: T.land)
        guard !Task.isCancelled else { return }
        SFXManager.shared.play(.sealStamp)
        HapticManager.heavy()

        await wait(until: T.hold)
        // The hub mounts under the veil at 1.6 s (`selectAndEnter`); give its
        // medallion a few frames to report where it is.
        while appState.currentScreen != .game, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
        }
        var frames = 0
        while appState.heroMedallionFrame == nil, frames < 10, !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(50))
            frames += 1
        }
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
            Ellipse()
                .fill(RadialGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), .clear],
                                     center: .center, startRadius: 0, endRadius: 220))
            Ellipse()
                .fill(RadialGradient(colors: [accent.opacity(0.32 + 0.3 * flare), accent.opacity(0.08), .clear],
                                     center: .center, startRadius: 0, endRadius: 240))
                .blendMode(.plusLighter)
        }
        .onChange(of: seat) { _, _ in
            guard !reduceMotion else { return }
            flare = 1
            withAnimation(.easeOut(duration: 0.7)) { flare = 0 }
        }
        .accessibilityHidden(true)
    }
}

struct GateCardSlot: View {
    let accent: Color
    let seat: Int

    /// Painted art: height ÷ width, the void's rect as shares of the image, and
    /// the slot's width per card width (the void a little wider than the card).
    static let aspect: CGFloat = SlotArt.aspect
    static let voidCenterY: CGFloat = (SlotArt.voidTop + SlotArt.voidBottom) / 2
    /// The card covers the void's inner bevel a little: a slimmer frame around it.
    static let widthPerCard: CGFloat = 1.0 / (SlotArt.voidRight - SlotArt.voidLeft)
    /// Room the slot needs, top to bottom, per card width (its void centred on the card).
    static let heightPerCard: CGFloat = widthPerCard * aspect * (1 + 2 * abs(0.5 - voidCenterY))

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flare: Double = 0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let void = CGRect(x: SlotArt.voidLeft * w, y: SlotArt.voidTop * h,
                              width: (SlotArt.voidRight - SlotArt.voidLeft) * w,
                              height: (SlotArt.voidBottom - SlotArt.voidTop) * h)
            ZStack(alignment: .topLeading) {
                Image("gate-card-slot")
                    .resizable()
                    .frame(width: w, height: h)
                    // Dimmed: the card carries the light, not the wall.
                    // A darkening that keeps the frame's own silhouette (an overlay
                    // would paint the transparent corners into a box).
                    .colorMultiply(Color(white: 0.72))
                // The class light leaking round the card's edges.
                RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                    .stroke(accent, lineWidth: 6)
                    .blur(radius: 10)
                    .opacity(0.35 + 0.65 * flare)
                    .frame(width: void.width, height: void.height)
                    .offset(x: void.minX, y: void.minY)
            }
            .frame(width: w, height: h, alignment: .topLeading)
        }
        .onChange(of: seat) { _, _ in
            guard !reduceMotion else { return }
            flare = 1
            withAnimation(.easeOut(duration: 0.7)) { flare = 0 }
        }
        .accessibilityHidden(true)
    }
}

/// Measured from `gate-card-slot` (2026-12-20): the image's height ÷ width and
/// the dark void's edges as shares of the image.
private enum SlotArt {
    static let aspect: CGFloat = 1.4365
    static let voidLeft: CGFloat = 0.1350
    static let voidRight: CGFloat = 0.8380
    static let voidTop: CGFloat = 0.1995
    static let voidBottom: CGFloat = 0.8493
}
