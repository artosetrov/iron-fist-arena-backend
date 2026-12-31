import QuartzCore
import SwiftUI

struct ArenaDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: ArenaViewModel?
    /// Path depth while on screen: tells a pop (back to the hub) from a push (a fight).
    @State private var stackDepth: Int?
    @State private var refreshRotation: Double = 0
    @State private var isRefreshingDeck = false
    @State private var isEnteringDuelCode = false
    // confirmation dialog removed — revenge triggers directly
    // NPC guide widget state — persisted so guide only shows on first visit
    @AppStorage(AppConstants.udNPCArenaGuideDismissed) private var arenaGuideDismissed = false
    @State private var showArenaGuide = false
    @State private var showArenaGuideMini = false
    // Low HP NPC widget — shown when character HP < 30%
    @State private var showLowHPGuide = false
    @State private var arenaHint: NPCHint?

    // The living pit (2026-12-24, `Views/Arena/Pit`).
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var stage = ArenaPitStage()
    /// The whole glass, safe areas included.
    @State private var glass = CGSize.zero
    @State private var isDeckOut = false
    @State private var opening: Opening?

    /// The way into a fight: who meets whom, and on what clock.
    private struct Opening {
        var clock: ArenaFightClock
        let hero: FighterProfile
        let rival: FighterProfile
        let card: CGRect
        /// The duel did not open: the curtain parts and the interface is back.
        var isGivenBack = false
    }
    private var isGlassTaken: Bool { opening.map { !$0.isGivenBack } ?? false }

    var body: some View {
        ZStack {
            ArenaPitBackdrop(stage: stage, isDimmed: (vm?.selectedTab ?? 0) != 0, isOpen: isGlassTaken)
                .onGeometryChange(for: CGSize.self) { $0.size } action: { glass = $0 }
                .ignoresSafeArea()

            Group {
            if let vm {
                ZStack {
                    VStack(spacing: 0) {
                        // Tab Switcher — sticky
                        TabSwitcher(
                            tabs: [tr("OPPONENTS", "СОПЕРНИКИ"), tr("REVENGE", "РЕВАНШ"), tr("HISTORY", "ИСТОРИЯ"), tr("FRIENDS", "ДРУЗЬЯ")],
                            selectedIndex: Binding(
                                get: { vm.selectedTab },
                                set: { newValue in
                                    vm.selectedTab = newValue
                                    vm.loadTabData()
                                }
                            )
                        )
                        // No label on the switcher: it overwrote each tab's own
                        // name, so VoiceOver read "Arena tabs" three times.
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.vertical, LayoutConstants.spaceSM)
                        .modifier(ArenaChrome(isHidden: isGlassTaken))

                        if vm.selectedTab == 0 {
                            // Opponents: a fixed screen — deck in the middle,
                            // STATS + FIGHT pinned to the thumb zone.
                            opponentsTab(vm)
                        } else {
                            ScrollView {
                                VStack(spacing: LayoutConstants.sectionGap) {
                                    // Active quest banner
                                    ActiveQuestBanner(questTypes: ["pvp_wins"])
                                        .padding(.horizontal, LayoutConstants.screenPadding)

                                    // Unified Hero Widget
                                    if let char = appState.currentCharacter {
                                        UnifiedHeroWidget(
                                            character: char,
                                            context: .arena,
                                            onTap: { appState.openHero() }
                                        )
                                        .padding(.horizontal, LayoutConstants.screenPadding)
                                    }

                                    // Arena summary strip — rating widget.
                                    arenaSummarySection(vm)

                                    // lowHPBanner removed: duels start at full HP (fight-hp.ts),
                                    // so "Critical HP! Drink a potion" sold a fix for nothing (QA 2026-12-20, B22).

                                    switch vm.selectedTab {
                                    case 1: revengeTab(vm)
                                    case 2: historyTab(vm)
                                    // Here too: the Guild Hall opens only at level 12.
                                    case 3:
                                        DuelFriendCard { isEnteringDuelCode = true }
                                            .padding(.horizontal, LayoutConstants.screenPadding)
                                    default: EmptyView()
                                    }

                                    Spacer().frame(height: LayoutConstants.spaceLG)
                                }
                            }
                        }
                    } // VStack

                    // NPC Guide Widget — player's own avatar as arena coach (hidden when HP is critical)
                    // Presented via NPCGuideOverlay: full-screen dim + taps blocked,
                    // so the coach reads as a modal hint, not inline content.
                    if showArenaGuide, appState.currentCharacter != nil {
                        NPCGuideOverlay(onBackdropTap: {
                            withAnimation(MotionConstants.snappy) {
                                showArenaGuide = false
                            }
                            arenaGuideDismissed = true
                        }) {
                            NPCGuideWidget(
                                npcTitle: "Arena Master",
                                onDismiss: {
                                    withAnimation(MotionConstants.snappy) {
                                        showArenaGuide = false
                                    }
                                    arenaGuideDismissed = true
                                },
                                npcImageName: NPCSpeaker.arena.portrait,
                                plainMessage: "Pick an opponent and fight to climb the ranks."
                            )
                        }
                        .transition(.opacity)
                        .zIndex(ZLayer.modal)
                    }

                    // Collapsed NPC mini avatar (hidden when HP is critical)
                    if showArenaGuideMini, opening == nil, appState.currentCharacter != nil {
                        VStack {
                            Spacer()
                            HStack {
                                // Re-opens the Arena Master's guide — his face, not the hero's.
                                NPCMiniButton(
                                    npcImageName: NPCSpeaker.arena.face,
                                    onTap: {
                                        withAnimation(.easeOut(duration: 0.3)) {
                                            showArenaGuideMini = false
                                            showArenaGuide = true
                                        }
                                    }
                                )
                                .padding(.leading, LayoutConstants.screenPadding)
                                .padding(.bottom, LayoutConstants.spaceMD)
                                Spacer()
                            }
                        }
                        .transition(.scale.combined(with: .opacity))
                    }
                } // ZStack
            } else {
                // Skeleton placeholder — shown only while vm is nil
                VStack(spacing: 0) {
                    ScrollView {
                        VStack(spacing: LayoutConstants.sectionGap) {
                            ForEach(0..<3, id: \.self) { _ in
                                SkeletonOpponentCard()
                            }
                        }
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.top, LayoutConstants.spaceMD)
                    }
                }
            }
            } // Group
            .transaction { $0.animation = nil }

            if let opening {
                ArenaCurtain(clock: opening.clock, race: opening.rival.race, isGivenBack: opening.isGivenBack)
                if !opening.isGivenBack {
                    Button(action: skipOpening) {
                        DarkFantasyTheme.bgAbyss.opacity(0.001).ignoresSafeArea()
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel("Skip to the fight")
                }
            }
        }
        .duelCodeEntry(isPresented: $isEnteringDuelCode)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .npcHint(.arena, isReady: vm != nil)
        .contextualHint(arenaHint, onCTA: {
            if let hint = arenaHint {
                switch hint.id {
                case "arena_low_hp_no_potions":
                    appState.mainPath.append(AppRoute.shop)
                default:
                    break
                }
            }
        })
        .tutorialOverlay(steps: [.arenaOpponent])
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
                    .modifier(ArenaChrome(isHidden: isGlassTaken))
            }
            .noGlassPlatter()
            // In the bar, not under it: the stands get the height (2026-12-24).
            ToolbarItem(placement: .principal) {
                Text("Arena")
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6, y: 2)
                    .accessibilityAddTraits(.isHeader)
                    .modifier(ArenaChrome(isHidden: isGlassTaken))
            }
            .noGlassPlatter()
            ToolbarItem(placement: .navigationBarTrailing) {
                if let vm, vm.selectedTab == 0, !vm.opponents.isEmpty {
                    refreshButton(vm)
                        .modifier(ArenaChrome(isHidden: isGlassTaken))
                }
            }
            .noGlassPlatter()
        }
        // confirmation dialog removed — revenge triggers directly from button
        .onAppear {
            // The zone carries its own track now — see AmbientZone.bgmTrack.
            // Once: this screen never changes its place in the stack. After a
            // duel it appears while the result card is being pushed over it, and
            // reading the depth again then made every next FIGHT think the
            // player had left the arena (QA 2026-12-24).
            if stackDepth == nil { stackDepth = appState.mainPath.count }
            AmbientManager.shared.setZone(.arena)
            SFXManager.shared.play(.crowdRoar)
            // Back from a duel: a revenge may have been spent (or not, if the
            // duel never opened). The first visit loads everything in .task.
            if let vm { Task { await vm.loadRevenge() } }
        }
        .onDisappear {
            // Only when popped back to the city. A fight pushed on top sets
            // its own music; handing the sound to the hub here is what made
            // the hub's track play through every duel (QA 2026-12-21).
            if appState.mainPath.count < (stackDepth ?? 0) {
                AmbientManager.shared.setZone(.hub)
            }
        }
        .onChange(of: isLowHP) { _, _ in
            updateArenaHint()
        }
        // Interactive Combat v1 → classic fallback. When
        // `InteractiveBattleView` hits a 404 from /pvp/match/start, it flips
        // `appState.interactiveCombatLocallyDisabled` and sets this pending id
        // after popping back to the arena. We consume it here and re-run the
        // Fight in classic mode for the same opponent — seamless to the user.
        .onChange(of: appState.pendingClassicFightOpponentId) { _, newValue in
            guard let opponentId = newValue, let vm else { return }
            appState.pendingClassicFightOpponentId = nil
            Task { await vm.fight(opponentId: opponentId, forceClassic: true) }
        }
        .task {
            stage.isStill = reduceMotion
            await stage.load()
        }
        .onChange(of: reduceMotion) { _, still in stage.isStill = still }
        .onChange(of: vm?.selectedTab) { _, tab in stage.isPaused = (tab ?? 0) != 0 }
        // The first set comes out once there is a skull for it to come out of.
        .task(id: canBringOut) {
            if canBringOut, !isDeckOut { await bringOut() }
        }
        .task {
            // One coach on the first visit: the Arena Master hint (.npcHint
            // .arena) covers it. This guide card used to open as soon as that
            // hint closed — two stacked tips, two taps (QA 2026-12-16). It
            // stays one tap away on the mini avatar.
            if !arenaGuideDismissed {
                showArenaGuideMini = true
            }
            if vm == nil {
                vm = ArenaViewModel(appState: appState, cache: cache)
            }

            // Ensure inventory is cached so LowHP banner can check for
            // potions — in parallel with the arena data, not before it
            // (it used to add a full round trip ahead of the opponent list).
            async let inventoryWarm: Void = warmInventoryIfNeeded()
            await vm?.loadAll()
            _ = await inventoryWarm
            updateArenaHint()
        }
    }

    private func warmInventoryIfNeeded() async {
        guard appState.cachedInventory == nil else { return }
        _ = await InventoryService(appState: appState).loadInventory()
    }

    // MARK: - HP Helpers

    /// True when character HP is critically low (< 30%) and fighting should be blocked
    private var isLowHP: Bool {
        guard let char = appState.currentCharacter else { return false }
        return LowHPPotionBanner.shouldShow(character: char)
    }

    // MARK: - Contextual Hint

    private func updateArenaHint() {
        guard let char = appState.currentCharacter else { return }
        let potionCount = appState.cachedInventory?.filter {
            $0.consumableType?.contains("health_potion") == true && ($0.quantity ?? 0) > 0
        }.count ?? 0
        let totalPvpFights = char.pvpWins + char.pvpLosses
        // Loss streak not tracked client-side yet — use 0 as default
        let currentLossStreak = 0

        arenaHint = ContextualHintProvider.arenaHint(
            character: char,
            potionCount: potionCount,
            totalPvpFights: totalPvpFights,
            currentLossStreak: currentLossStreak,
            staminaCostPerFight: vm?.staminaCost ?? AppConstants.pvpStaminaCost
        )
    }

    // MARK: - Potion Helpers

    /// Whether the player has at least one health potion in cached inventory
    private var hasHealthPotion: Bool {
        appState.cachedInventory?.contains(where: {
            $0.consumableType?.contains("health_potion") == true && ($0.quantity ?? 0) > 0
        }) ?? false
    }

    // MARK: - Health Potion Handler

    private func useHealthPotion() async {
        // Find the first available health potion from cached inventory
        guard let items = appState.cachedInventory else {
            appState.showToast(tr("No potions found", "Зелий нет"), subtitle: tr("Visit the shop", "Загляни в лавку"), type: .info)
            return
        }

        guard let potion = items.first(where: {
            $0.consumableType?.contains("health_potion") == true && ($0.quantity ?? 0) > 0
        }) else {
            appState.showToast(tr("No health potions", "Нет зелий здоровья"), subtitle: tr("Buy potions at the shop", "Зелья продаются в лавке"), type: .error)
            return
        }

        // Optimistic UI — update inventory cache immediately
        let previousItems = items
        if let qty = potion.quantity, qty > 1 {
            appState.cachedInventory = items.map { existing in
                guard existing.id == potion.id else { return existing }
                var updated = existing
                updated.quantity = qty - 1
                return updated
            }
        } else {
            appState.cachedInventory = items.filter { $0.id != potion.id }
        }

        // Optimistic HP update — estimate healing amount (30% of maxHP)
        let maxHp = appState.currentCharacter?.maxHp ?? 1
        let currentHp = appState.currentCharacter?.currentHp ?? 0
        let estimatedHeal = InventoryService.estimatedHpRestore(consumableType: potion.consumableType, maxHp: maxHp)
        let newHp = min(currentHp + estimatedHeal, maxHp)
        appState.currentCharacter?.currentHp = newHp

        HapticManager.success()
        appState.showToast(tr("Healed! HP: \(newHp)/\(maxHp)", "Здоровье восстановлено: \(newHp)/\(maxHp)"), type: .reward)

        // Fire API in background — server returns actual values
        let potionId = potion.id
        let consumableType = potion.consumableType
        let previousHp = currentHp
        let service = InventoryService(appState: appState)
        Task {
            let success = await service.useItem(
                inventoryId: potionId,
                consumableType: consumableType
            )
            if !success {
                // Revert on failure
                await MainActor.run {
                    appState.cachedInventory = previousItems
                    appState.currentCharacter?.currentHp = previousHp
                    appState.showToast(tr("Failed to use potion", "Зелье не сработало"), type: .error)
                }
            }
        }
    }

    // MARK: - PvP Stats Bar

    // MARK: - Arena summary strip

    @ViewBuilder
    private func arenaSummarySection(_ vm: ArenaViewModel) -> some View {
        if let char = vm.character {
            VStack(spacing: LayoutConstants.spaceSM) {
                Button {
                    appState.mainPath.append(AppRoute.leaderboard)
                } label: {
                    PvPStatsWidget(.compact, data: char)
                }
                .buttonStyle(.plain)
                .padding(.horizontal, LayoutConstants.screenPadding)
                // 2026-10-14: COMBAT STANCE button removed from Arena (stance block no longer shown here)
            }
        }
    }

    // MARK: - Low HP banner

    @ViewBuilder
    private var lowHPBanner: some View {
        if let currentChar = appState.currentCharacter,
           LowHPPotionBanner.shouldShow(character: currentChar) {
            LowHPPotionBanner(
                character: currentChar,
                hasHealthPotion: hasHealthPotion,
                onDrinkPotion: {
                    Task { await useHealthPotion() }
                },
                onGoToShop: {
                    appState.shopInitialTab = 3 // Potions tab
                    appState.mainPath.append(AppRoute.shop)
                }
            )
            .padding(.horizontal, LayoutConstants.screenPadding)
            .transition(.opacity.combined(with: .move(edge: .top)))
        }
    }

    // MARK: - Opponents Tab (swipe deck, 2026-12-16)

    @ViewBuilder
    private func opponentsTab(_ vm: ArenaViewModel) -> some View {
        // 2026-12-17: one airy header row (rank crest · rating · quest seal ·
        // streak) instead of quest strip + stats panel + HP capsule, so the
        // opponent deck gets the screen. HP moved down next to FIGHT.
        VStack(spacing: LayoutConstants.sectionGap) {
            if let char = vm.character {
                ArenaRankMedallion(character: char) {
                    appState.mainPath.append(AppRoute.leaderboard)
                }
                .padding(.horizontal, LayoutConstants.screenPadding + LayoutConstants.spaceXS)
                .padding(.top, LayoutConstants.spaceXS)
                .modifier(ArenaChrome(isHidden: isGlassTaken))
            }

            if vm.isLoadingOpponents && vm.opponents.isEmpty {
                HStack(spacing: LayoutConstants.arenaCardGap) {
                    ForEach(0..<2, id: \.self) { _ in
                        SkeletonOpponentCard()
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                Spacer(minLength: 0)
            } else if vm.opponents.isEmpty {
                emptyState(icon: GameIcon.battle, message: tr("No opponents available.", "Соперников нет.")) {
                    Button {
                        Task { await vm.refreshOpponents() }
                    } label: {
                        Text(tr("Find Opponents", "Искать соперников"))
                    }
                    .buttonStyle(.secondary)
                    .padding(.horizontal, LayoutConstants.screenPadding)
                }
                Spacer(minLength: 0)
            } else if let char = vm.character {
                ZStack(alignment: .bottom) {
                    VStack(spacing: LayoutConstants.spaceXS) {
                        ArenaOpponentDeck(
                            opponents: vm.opponents,
                            character: char,
                            position: deckPosition(vm),
                            stage: stage,
                            isOut: isDeckOut,
                            onTapCurrent: {
                                stage.jeer()
                                toggleComparison(vm)
                            }
                        )
                        .tutorialAnchor(.arenaOpponent)
                        .animation(MotionConstants.spring, value: vm.deckOpponentId)
                        .opacity(isGlassTaken ? 0 : 1)
                        .overlay { pitFront }

                        ArenaDeckPager(opponents: vm.opponents, position: deckPosition(vm))
                            .opacity(isRefreshingDeck ? 0 : 1)
                            .animation(MotionConstants.snappy, value: isRefreshingDeck)
                            .modifier(ArenaChrome(isHidden: isGlassTaken))
                    }

                    if vm.showComparison, let opponent = vm.deckOpponent {
                        ArenaVersusPanel(
                            character: char,
                            opponent: opponent,
                            winChance: ArenaOdds.winChance(char: char, opponent: opponent),
                            onClose: { toggleComparison(vm) },
                            onOpenRival: opponent.id.hasPrefix("npc_") ? nil : {
                                openProfile(id: opponent.id, name: opponent.characterName)
                            }
                        )
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                    }
                }
                .animation(MotionConstants.sheetSpring, value: vm.showComparison)
                .onChange(of: vm.deckOpponentId) { old, new in
                    guard old != nil, new != nil else { return }
                    HapticManager.light()
                    SFXManager.shared.play(.uiSlide)
                    guard isDeckOut, let page = vm.opponents.firstIndex(where: { $0.id == new }) else { return }
                    stage.expect(page: page, chance: ArenaOdds.winChance(char: char, opponent: vm.opponents[page]))
                }

                VStack(spacing: LayoutConstants.spaceMS) {
                    arenaReadiness(vm)
                    fightBar(vm)
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.spaceSM)
                .modifier(ArenaChrome(isHidden: isGlassTaken))
            } else {
                Spacer(minLength: 0)
            }
        }
    }

    // MARK: - The pit

    /// In front of the cards, as wide as the glass: the opening's two cards, the
    /// bone heap and all that flies. The pager and the buttons lie over it.
    private var pitFront: some View {
        GeometryReader { geo in
            let corner = geo.frame(in: .global).origin
            ZStack {
                if let opening {
                    ArenaFightCards(clock: opening.clock, hero: opening.hero, rival: opening.rival, card: opening.card)
                }
                if !stage.hasFailed {
                    ArenaPitLayer(stage: stage, isFront: true)
                }
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0.77),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.62), location: 0.84),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.93), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .opacity(isGlassTaken ? 0.5 : 1)
            }
            .frame(width: glass.width, height: glass.height)
            .offset(x: -corner.x, y: -corner.y)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var canBringOut: Bool {
        (stage.isReady || stage.hasFailed) && !(vm?.opponents.isEmpty ?? true)
    }

    /// The set flies out of the skull's mouth and lands.
    private func bringOut() async {
        if let vm, let char = vm.character, let first = vm.deckOpponent {
            stage.face(chance: ArenaOdds.winChance(char: char, opponent: first))
        }
        isDeckOut = true
        guard !reduceMotion else { return }
        try? await Task.sleep(for: .milliseconds(380))
        stage.enter()
    }

    // MARK: - The way into a fight

    private func startFight(_ vm: ArenaViewModel, _ opponent: Opponent) {
        guard opening == nil, !vm.refusesFight() else { return }
        HapticManager.heavy()
        // The guided first fight keeps its own pace.
        guard !reduceMotion, stage.isReady, !GuideManager.shared.isRunning,
              let char = vm.character, stage.scene.card.height > 0
        else {
            Task { await vm.fight(opponentId: opponent.id) }
            return
        }
        vm.showComparison = false
        SFXManager.shared.play(.gongHit)
        let clock = ArenaFightClock(start: CACurrentMediaTime(), isShort: !ArenaOpeningLog.takeFull(for: char.id))
        stage.open(clock)
        opening = Opening(clock: clock, hero: FighterProfile(character: char),
                          rival: FighterProfile(opponent: opponent), card: stage.scene.card)
        Task { await playOpening(vm, against: opponent.id) }
    }

    private func playOpening(_ vm: ArenaViewModel, against id: String) async {
        func beat() -> Double { opening?.clock.beat(at: CACurrentMediaTime()) ?? ArenaFightClock.over }
        while beat() < ArenaFightClock.covered - 0.02 {
            try? await Task.sleep(for: .milliseconds(12))
        }
        // Gone from the arena meanwhile: no fight out of nowhere.
        if appState.mainPath.count == stackDepth {
            await vm.fight(opponentId: id, isCut: true)
        }
        // If the duel could not open, the curtain gives the arena back.
        if appState.mainPath.count == stackDepth { opening?.isGivenBack = true }
        while beat() < ArenaFightClock.over {
            try? await Task.sleep(for: .milliseconds(30))
        }
        opening = nil
        stage.open(nil)
    }

    private func skipOpening() {
        opening?.clock.skip(at: CACurrentMediaTime())
        if let opening { stage.open(opening.clock) }
    }

    private func deckPosition(_ vm: ArenaViewModel) -> Binding<String?> {
        Binding(
            get: { vm.deckOpponentId },
            // scrollPosition can report nil mid-swipe; keep the last card
            // rather than letting FIGHT fall back to the first opponent.
            set: { if let id = $0 { vm.deckOpponentId = id } }
        )
    }

    private func toggleComparison(_ vm: ArenaViewModel) {
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        vm.toggleComparison()
    }

    // MARK: - Fight bar

    /// "Can I fight right now, and what will it cost?" — answered on screen.
    /// The Arena Master tip talks about HP > 10% and free fights; neither was
    /// visible here before (QA 2026-12-16).
    @ViewBuilder
    private func arenaReadiness(_ vm: ArenaViewModel) -> some View {
        if vm.character != nil {
            HStack(spacing: LayoutConstants.spaceMS) {
                // No HP bar here: a duel always starts at full HP, so the
                // stored HP told the player something false (QA 2026-12-20, B22).
                // Cost of the next fight
                Group {
                    if vm.hasFreePvp {
                        Text(tr("\(vm.freePvpRemaining) of \(vm.freePvpPerDayLimit) free today", "Бесплатных сегодня: \(vm.freePvpRemaining) из \(vm.freePvpPerDayLimit)"))
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    } else {
                        Text(tr("\(vm.staminaCost) stamina / fight", "\(vm.staminaCost) выносливости за бой"))
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                    }
                }
                .font(DarkFantasyTheme.body.weight(.semibold))
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .fixedSize()
            }
            .padding(.horizontal, LayoutConstants.spaceXS)
        }
    }

    private func fightBar(_ vm: ArenaViewModel) -> some View {
        let opponent = vm.deckOpponent
        let isFighting = opponent.map { vm.fightingOpponentId == $0.id } ?? false
        return HStack(spacing: LayoutConstants.spaceSM) {
            Button { toggleComparison(vm) } label: {
                VStack(spacing: LayoutConstants.space2XS) {
                    Image(vm.showComparison ? "ui-arrow-down" : "ui-arrow-up")
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                    Text(tr("Stats", "Характеристики"))
                        .font(DarkFantasyTheme.buttonLabelCompact)
                        .foregroundStyle(DarkFantasyTheme.gold)
                }
            }
            // The kit's square plate (audit 2026-12-22: a flat rounded
            // rectangle with a 1.5 pt stroke beside the painted FIGHT plate).
            .buttonStyle(.forgedIcon(.iron, size: LayoutConstants.buttonHeightLG))
            .accessibilityLabel(vm.showComparison ? "Hide stat comparison" : "Compare stats")

            Button {
                guard let opponent else { return }
                startFight(vm, opponent)
            } label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    if isFighting {
                        ForgedCogLoader()
                            .tint(.textPrimary)
                    } else {
                        Text(tr("Fight", "В бой"))
                        if vm.staminaCost > 0 {
                            Text(tr("(\(vm.staminaCost) STA)", "(\(vm.staminaCost) ВЫН)"))
                                .font(DarkFantasyTheme.body)
                        } else {
                            Text(tr("Free", "Бесплатно"))
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.goldBright)
                                .padding(.horizontal, LayoutConstants.spaceSM)
                                .padding(.vertical, LayoutConstants.space2XS)
                                .background(DarkFantasyTheme.bgDarkPanel)
                                .clipShape(Capsule())
                        }
                    }
                }
            }
            .buttonStyle(.fight)
            // Not before the cards are on the sand: the pit takes a moment to load.
            .disabled(opponent == nil || !isDeckOut || opening != nil || vm.fightingOpponentId != nil || !vm.canFight)
            .accessibilityLabel(opponent.map { "Fight \($0.characterName)" } ?? "Fight")
            .guideAnchor(GuideAnchorID.arenaFight)
        }
    }

    // MARK: - Refresh Button

    @ViewBuilder
    private func refreshButton(_ vm: ArenaViewModel) -> some View {
        Button {
            withAnimation(.linear(duration: 0.5)) {
                refreshRotation += 360
            }
            Task { await animatedRefresh(vm) }
        } label: {
            GameGlyph("arrow.clockwise")
                .font(DarkFantasyTheme.iconMedium)
                .foregroundStyle(DarkFantasyTheme.gold)
                .rotationEffect(.degrees(refreshRotation))
        }
        .buttonStyle(.forgedIcon(.round))
        .disabled(vm.isRefreshing)
        .accessibilityLabel("Find new opponents")
    }

    /// New opponents: the skull swallows the set, a fresh one loads and flies out.
    private func animatedRefresh(_ vm: ArenaViewModel) async {
        guard !isRefreshingDeck else { return }
        isRefreshingDeck = true
        stage.swallow()
        isDeckOut = false
        try? await Task.sleep(for: .milliseconds(320))
        await vm.refreshOpponents()
        isRefreshingDeck = false
        await bringOut()
    }

    /// A hero from the lists of past fights.
    private func openProfile(id: String, name: String) {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        appState.mainPath.append(AppRoute.characterProfile(characterId: id, characterName: name))
    }

    // MARK: - Revenge Tab

    @ViewBuilder
    private func revengeTab(_ vm: ArenaViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if vm.isLoadingRevenge && vm.revengeList.isEmpty {
                ForEach(0..<3, id: \.self) { _ in
                    SkeletonRevengeCard()
                        .padding(.horizontal, LayoutConstants.screenPadding)
                }
            } else if vm.revengeList.isEmpty {
                // 72h = revengeQueue expiresAt in pvp/match/complete. The gold
                // bonus is live-tunable (gold_rewards.revenge_multiplier), so
                // the copy names no number.
                EmptyStateScene(
                    art: "empty-revenge",
                    title: tr("No one has attacked you", "На тебя никто не нападал"),
                    message: tr("If a warrior beats you, they wait here for 72 hours. Win the rematch for bonus gold.", "Если боец тебя побьёт, он ждёт здесь 72 часа. Выиграй реванш и получи золото сверху."),
                    actionLabel: tr("Find Opponents", "Искать соперников"),
                    action: {
                        vm.selectedTab = 0
                        vm.loadTabData()
                    },
                    hint: tr("You're safe… for now.", "Пока ты в безопасности…")
                )
            } else {
                ForEach(vm.revengeList) { entry in
                    revengeCard(entry, vm: vm)
                        .padding(.horizontal, LayoutConstants.screenPadding)
                }
            }
        }
    }

    @ViewBuilder
    private func revengeCard(_ entry: RevengeEntry, vm: ArenaViewModel) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            // Who he is opens his profile; the plate at the end is the fight.
            Button {
                openProfile(id: entry.attackerId, name: entry.attackerName)
            } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image(entry.attackerClass.iconAsset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 28, height: 28)
                        .frame(width: 46, height: 46)
                        .background(ForgedIconPlate(kind: .round))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 1) {
                        Text(entry.attackerName)
                            .font(DarkFantasyTheme.cardTitle)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                            .lineLimit(1)
                            .minimumScaleFactor(0.7)

                        HStack(spacing: LayoutConstants.spaceXS) {
                            Text(tr("Lv. \(entry.attackerLevel)", "Ур. \(entry.attackerLevel)"))
                                .foregroundStyle(DarkFantasyTheme.textSecondary)
                            // Only a real loss: "-0 rating" used to show on every row
                            // and wrap onto two lines.
                            if entry.ratingLost > 0 {
                                Text(tr("−\(entry.ratingLost) rating", "−\(entry.ratingLost) рейтинга"))
                                    .foregroundStyle(DarkFantasyTheme.textDanger)
                            }
                            Text("· \(entry.timeAgo)")
                                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                        }
                        .font(DarkFantasyTheme.uiLabel)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                    }

                    Spacer(minLength: LayoutConstants.spaceXS)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityHint("Opens the hero's profile")

            // Revenge button — triggers fight directly
            Button {
                Task { await vm.revenge(revengeId: entry.id) }
            } label: {
                HStack(spacing: LayoutConstants.spaceXS) {
                    GameGlyph(GameIcon.battle)
                        .font(DarkFantasyTheme.body)
                    Text(tr("Revenge", "Реванш"))
                }
            }
            .buttonStyle(.dangerCompact)
            // The caption stays and the kit's cogs turn (the kit's busy rule).
            .buttonLoading(vm.fightingOpponentId == entry.id)
            .disabled(!vm.canFight)
            .accessibilityLabel("Fight \(entry.attackerName) for revenge")
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .forgedWell(tint: DarkFantasyTheme.danger)
    }

    // MARK: - History Tab

    @ViewBuilder
    private func historyTab(_ vm: ArenaViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if vm.isLoadingHistory && vm.history.isEmpty {
                ForEach(0..<5, id: \.self) { _ in
                    SkeletonHistoryRow()
                        .padding(.horizontal, LayoutConstants.screenPadding)
                }
            } else if vm.history.isEmpty {
                EmptyStateScene(
                    art: "empty-battles",
                    title: tr("No fights yet", "Боёв пока не было"),
                    message: tr("Every arena fight is written down here: who you met, how it ended, what it paid.", "Здесь записан каждый бой на арене: с кем, чем кончился, сколько заплатили."),
                    actionLabel: tr("Find Opponents", "Искать соперников"),
                    action: {
                        vm.selectedTab = 0
                        vm.loadTabData()
                    }
                )
            } else {
                ForEach(vm.history) { match in
                    Group {
                        if match.isBotOpponent {
                            // A starter bot has no hero behind it: nothing to open.
                            historyRow(match)
                        } else {
                            Button {
                                openProfile(id: match.opponent.id, name: match.opponentName)
                            } label: {
                                historyRow(match).contentShape(Rectangle())
                            }
                            .buttonStyle(.plain)
                            .accessibilityHint("Opens the hero's profile")
                        }
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                }
            }
        }
    }

    /// One past fight on a forged plate (Art, 2026-12-22: the flat red and
    /// green rows read as a template): the rival's face with a win or loss
    /// seal on its corner, the name in Pirata, then rating and gold.
    private func historyRow(_ match: MatchHistory) -> some View {
        let ink = match.isWin ? DarkFantasyTheme.success : DarkFantasyTheme.textDanger
        return HStack(spacing: LayoutConstants.spaceMS) {
            rivalTile(
                skinKey: match.opponent.avatar,
                characterClass: match.opponentClass,
                seed: match.opponent.id,
                rim: ink
            )
            .overlay(alignment: .bottomTrailing) {
                resultSeal(isWin: match.isWin).offset(x: 7, y: 5)
            }

            VStack(alignment: .leading, spacing: 1) {
                Text(match.opponentName)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                rivalLine(match.opponentClass, level: match.opponentLevel, timeAgo: match.timeAgo)
                if let courage = match.courage {
                    Text(courage.pastTitle)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                }
            }

            Spacer(minLength: LayoutConstants.spaceXS)

            VStack(alignment: .trailing, spacing: LayoutConstants.space2XS) {
                ForgedTag(text: signed(match.ratingChange), ink: ink, height: 26)
                if let gold = match.goldReward, gold > 0 {
                    HStack(spacing: LayoutConstants.space2XS) {
                        Text("+\(gold)")
                            .font(DarkFantasyTheme.numeral)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .monospacedDigit()
                        Image("icon-gold")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 18, height: 18)
                    }
                }
            }
            .lineLimit(1)
            .fixedSize()
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .forgedWell(tint: ink)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(
            tr("\(match.isWin ? "Won" : "Lost") against \(match.opponentName), level \(match.opponentLevel) \(match.opponentClass.displayName), \(match.timeAgo). Rating \(signed(match.ratingChange)). \(match.goldReward ?? 0) gold.\(match.courage.map { " \($0.pastTitle)." } ?? "")", "\(match.isWin ? "Победа" : "Поражение") в бою с \(match.opponentName), уровень \(match.opponentLevel), \(match.opponentClass.displayName), \(match.timeAgo). Рейтинг \(signed(match.ratingChange)). Золото: \(match.goldReward ?? 0).\(match.courage.map { " \($0.pastTitle)." } ?? "")")
        )
    }

    /// +24, −21, 0 — with a real minus sign.
    private func signed(_ value: Int) -> String {
        value > 0 ? "+\(value)" : value < 0 ? "−\(abs(value))" : "0"
    }

    /// A rival's face in a small framed window.
    private func rivalTile(skinKey: String?, characterClass: CharacterClass, seed: String, rim: Color) -> some View {
        AvatarImageView(skinKey: skinKey, characterClass: characterClass, size: 46, deterministicSeed: seed)
            .frame(width: 46, height: 46)
            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                    .strokeBorder(rim.opacity(0.7), lineWidth: 1.5)
            )
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 3, y: 2)
            .accessibilityHidden(true)
    }

    /// The painted cup or broken shield, the game's win and loss marks.
    private func resultSeal(isWin: Bool) -> some View {
        Image(isWin ? "icon-wins" : "icon-losses")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: 26, height: 26)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
            .accessibilityHidden(true)
    }

    /// Class emblem, level, time.
    private func rivalLine(_ characterClass: CharacterClass, level: Int, timeAgo: String) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(characterClass.iconAsset)
                .resizable()
                .scaledToFit()
                .frame(width: 18, height: 18)
                .accessibilityHidden(true)
            Text(tr("Lv. \(level)", "Ур. \(level)"))
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Text("· \(timeAgo)")
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
        }
        .font(DarkFantasyTheme.uiLabel)
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    // MARK: - Empty State

    @ViewBuilder
    private func emptyState<CTA: View>(icon: String, message: String, @ViewBuilder cta: () -> CTA = { EmptyView() }) -> some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            GameGlyph(icon)
                .font(DarkFantasyTheme.cinematicTitle)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
            Text(message)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .multilineTextAlignment(.center)
            cta()
        }
        .padding(.top, LayoutConstants.spaceXL)
    }
}

/// The interface steps aside while the opening has the glass.
private struct ArenaChrome: ViewModifier {
    let isHidden: Bool

    func body(content: Content) -> some View {
        content
            .opacity(isHidden ? 0 : 1)
            .animation(.easeOut(duration: MotionConstants.fast), value: isHidden)
            .allowsHitTesting(!isHidden)
            .accessibilityHidden(isHidden)
    }
}
