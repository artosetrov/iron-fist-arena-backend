import SwiftUI

// MARK: - Hub View

struct HubView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var city = CityStage()
    /// The map of the whole world, over the city and under the header and the circles.
    @State private var atlas = AtlasStage()
    /// Through a door: the screen is dark until the next one is up.
    @State private var isEntering = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Height of the HUD (hero medallion + banners). The city runs under it,
    /// so the floating icons start below this line.
    @State private var hudHeight: CGFloat = 0
    @State private var hubHint: NPCHint?
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    // Onboarding flow state
    @State private var currentOnboardingStep = 0
    /// Latched once on appear — prevents NPC from vanishing mid-sequence
    /// when TutorialManager state changes (e.g. server sync completing).
    @State private var onboardingActive = false
    /// Tutorial quest claims in flight (double-tap guard).
    @State private var claimingTutorialQuestIds: Set<String> = []
    /// Grotmund's talk opened from the right-rail medallion.
    @State private var isQuestTalkOpen = false
    private let onboardingSteps = [
        (title: "Dregmar", message: "This is Dregmar, the last city. The dragon drank the others."),
        (title: "Where to go", message: "Gear is in the shop. Fights are in the arena. Trouble is in the dungeon."),
        (title: "Free gold", message: "The mine digs gold without you. And the daily reward is free, so take it.")
    ]

    private var shouldShowOnboarding: Bool {
        // Use latched state — once onboarding starts, it stays active until
        // the user completes/dismisses all steps. Prevents NPC from vanishing
        // mid-sequence when TutorialManager syncs with server.
        return onboardingActive && currentOnboardingStep < onboardingSteps.count
    }

    // MARK: - Tutorial Quest Banner (NPC Quest Chain)

    /// Builds the TutorialQuestBanner for the first active (incomplete or unclaimed) quest
    /// First quest that isn't fully claimed — drives the rail medallion.
    private var activeTutorialQuest: TutorialQuestState? {
        TutorialManager.shared.tutorialQuests.first { !$0.rewardClaimed }
    }

    /// The talk behind the quest medallion.
    @ViewBuilder
    private var questTalk: some View {
        if let quest = activeTutorialQuest {
            // A finished quest waits for its CLAIM: the keeper's "win 3 more"
            // over a 3/3 bar read wrong (audit 2026-12-22).
            let line = quest.isCompleted
                ? "Well done. Your reward is waiting: claim it below."
                : (questNpcMessage(for: quest.questId) ?? quest.npcMessage ?? "")
            QuestTalk(message: line) {
                tutorialQuestBanner
            }
        } else {
            // Nothing left to say: a clear cover must not stay over the hub.
            Color.clear.onAppear { setQuestTalk(false) }
        }
    }

    @ViewBuilder
    private var tutorialQuestBanner: some View {
        let tutorial = TutorialManager.shared
        let quests = tutorial.tutorialQuests
        // Find the first quest that isn't fully claimed
        if let activeQuest = quests.first(where: { quest in
            !quest.rewardClaimed
        }),
           let title = questTitle(for: activeQuest.questId) ?? activeQuest.title,
           let npcMessage = questNpcMessage(for: activeQuest.questId) ?? activeQuest.npcMessage {
            TutorialQuestBanner(
                questId: activeQuest.questId,
                title: title,
                goal: questGoal(for: activeQuest.questId, target: activeQuest.target) ?? title,
                npcMessage: npcMessage,
                destination: questDestination(for: activeQuest.questId) ?? tr("Go", "Идти"),
                rewardGold: activeQuest.rewards?.gold ?? 0,
                rewardConsumable: activeQuest.rewards?.consumableType,
                rewardConsumableAmount: activeQuest.rewards?.consumableAmount ?? 0,
                progress: activeQuest.progress,
                target: activeQuest.target,
                isCompleted: activeQuest.isCompleted,
                rewardClaimed: activeQuest.rewardClaimed,
                onTap: {
                    setQuestTalk(false)
                    navigateToQuestTarget(activeQuest.questId)
                },
                onClaim: {
                    claimQuestReward(activeQuest.questId)
                    setQuestTalk(false)
                }
            )
        }
    }

    /// The cover itself does not slide: the talk rises inside it.
    private func setQuestTalk(_ isOpen: Bool) {
        withTransaction(.keeperTalk) { isQuestTalkOpen = isOpen }
    }

    /// The quest's goal in a few words, for the compact banner.
    private func questGoal(for questId: String, target: Int) -> String? {
        switch questId {
        case "equip_gear": return tr("Put on a piece of armor", "Надень любую броню")
        case "win_3_pvp": return tr("Win \(target) Arena fights", "Выиграй боёв на арене: \(target)")
        case "first_dungeon": return tr("Clear floor 1 of a dungeon", "Пройди первый этаж подземелья")
        case "start_mining": return tr("Start a dig in the Gold Mine", "Начни копать в Золотой шахте")
        case "try_tavern": return tr("Play a game in the Tavern", "Сыграй в таверне")
        case "explore_endgame": return tr("Open the Battle Pass", "Открой Сезон")
        case "join_guild": return tr("Join a guild", "Вступи в гильдию")
        default: return nil
        }
    }

    /// Where the banner's button goes — named on the button.
    private func questDestination(for questId: String) -> String? {
        switch questId {
        case "equip_gear": return "Shop"
        case "win_3_pvp": return "Arena"
        case "first_dungeon": return tr("Dungeon", "Подземелье")
        case "start_mining": return tr("Mine", "Шахта")
        case "try_tavern": return "Tavern"
        case "explore_endgame": return tr("Pass", "Сезон")
        case "join_guild": return tr("Guild", "Гильдия")
        default: return nil
        }
    }

    /// Navigate to the building associated with a quest
    private func navigateToQuestTarget(_ questId: String) {
        let routeMap: [String: AppRoute] = [
            "equip_gear": .shop,
            "win_3_pvp": .arena,
            "first_dungeon": .dungeonMap,
            "start_mining": .goldMine,
            "try_tavern": .tavern,
            "explore_endgame": .battlePass,
            "join_guild": .guildHall,
        ]
        if let route = routeMap[questId] {
            // Suit Up wants armor: open the Shop on Equipment, not on
            // "All" where weapons and potions come first.
            if questId == "equip_gear" { appState.shopInitialTab = 2 }
            appState.mainPath.append(route)
        }
    }

    /// Claim quest reward via TutorialManager
    private func claimQuestReward(_ questId: String) {
        guard let charId = appState.currentCharacter?.id,
              !claimingTutorialQuestIds.contains(questId) else { return }
        claimingTutorialQuestIds.insert(questId)
        Task {
            defer { claimingTutorialQuestIds.remove(questId) }
            let result = await TutorialManager.shared.claimQuestReward(
                characterId: charId,
                questId: questId
            )
            if let result, let rewardConfig = buildTutorialQuestRewardConfig(from: result, questId: questId) {
                appState.claimRewardConfig = rewardConfig
            } else if result != nil {
                appState.showToast(tr("Quest updated", "Задание обновлено"), type: .info)
            } else {
                appState.showToast(tr("Claim failed", "Забрать не удалось"), subtitle: tr("Try again", "Ещё раз"), type: .error)
            }
            // Refresh character data to update currency
            await appState.reloadCharacter()
        }
    }

    private func buildTutorialQuestRewardConfig(
        from result: TutorialQuestClaimResponse,
        questId: String
    ) -> ClaimRewardConfig? {
        TutorialManager.rewardConfig(from: result, title: questTitle(for: questId) ?? tr("Tutorial Quest", "Учебное задание"))
    }

    /// Fallback quest titles (matches backend TUTORIAL_QUESTS)
    private func questTitle(for questId: String) -> String? {
        let titles: [String: String] = [
            "equip_gear": tr("Suit Up", "Оденься"),
            "win_3_pvp": tr("Battle Hardened", "Закалён в бою"),
            "first_dungeon": tr("Into the Depths", "В глубину"),
            "start_mining": tr("Gold Vein", "Золотая жила"),
            "try_tavern": tr("Try Your Luck", "Испытай удачу"),
            "explore_endgame": tr("Path of Glory", "Путь славы"),
            "join_guild": tr("Brotherhood", "Братство"),
        ]
        return titles[questId]
    }

    /// NPC lines for tutorial quests. Preferred over the server's `npcMessage`:
    /// these are the English lines that have voice-over (the backend shipped
    /// Russian copy here until 2026-10-14). Server text is the fallback for
    /// quest ids the client doesn't know yet.
    private func questNpcMessage(for questId: String) -> String? {
        let messages: [String: String] = [
            "equip_gear": "You have a weapon but no armour. Buy a piece in the shop and put it on.",
            "win_3_pvp": "Win three fights in the arena. Then we will talk about bets.",
            "first_dungeon": "Go down into a dungeon and beat the boss of the first floor. He is the polite one.",
            "start_mining": "The mine digs gold while you sleep. Start a dig.",
            "try_tavern": "They play for gold in my tavern. Have a go.",
            "explore_endgame": "The king has declared a season, with rewards. And the board shows how you compare.",
            "join_guild": "The dragon takes four. Join a guild.",
        ]
        return messages[questId]
    }

    /// The guide lights a building: what floats over it would be cut by the light.
    private var guideLightsCity: Bool { GuideManager.shared.hubFocus != nil }
    /// A talk takes the whole screen: nothing of the hub's lies over the NPC or his bubble.
    private var givesWay: Bool { guideLightsCity || isTalking }
    private var isTalking: Bool { city.isTalking || isQuestTalkOpen }

    var body: some View {
        // The city fills the screen from edge to edge; the HUD floats over it.
        ZStack(alignment: .top) {
            LivingCityView(stage: city, isActive: appState.mainPath.isEmpty && !atlas.isReady,
                           rail: atlas.layout.rail, goals: questGoals, onQuest: follow, onOpen: { building in
                guard let route = building.route, let sign = CityMap.sign(of: building.id) else { return }
                enter(route, through: CGPoint(x: sign.x, y: sign.y - 60))
            }, onGate: leaveCity)
            .tutorialAnchor(.hubCityMap)
            .accessibilityHidden(atlas.isOpen)
            .ignoresSafeArea()

            // The clock and the hero's name read over any sky.
            DarkFantasyTheme.sceneTopFade
                .opacity(0.72)
                .frame(height: LayoutConstants.hubSceneFade)
                .ignoresSafeArea()
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            WorldAtlasView(atlas: atlas, here: .city, goals: questGoals, onQuest: follow) {
                var cut = Transaction()
                cut.disablesAnimations = true
                withTransaction(cut) { appState.mainPath.append(AppRoute.dungeonMap) }
            }
            .ignoresSafeArea()

            // HUD widgets at top
            VStack(spacing: LayoutConstants.spaceMS) {
                // Unified Hero Widget (replaces StaminaBarView + HubCharacterCardWrapper)
                if let char = appState.currentCharacter {
                    UnifiedHeroWidget(
                        character: char,
                        context: .hub,
                        onTap: { appState.openHero() }
                    )
                    .tutorialAnchor(.hubCharacterCard)
                    .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).maxY } action: { atlas.layout.top = $0 }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                }

                // One banner at a time: two of them hid the moon and the roofs
                // (QA 2026-12-24). A rival waiting for an answer goes first, then
                // a reward ready to take, then the day's bonus. Before all of them:
                // a call to a live duel, which rings only while its fuse burns.
                Group {
                    if let call = LiveDuelCenter.shared.call {
                        LiveCallBanner(call: call)
                    } else if !cache.incomingChallenges.isEmpty {
                        BattleInviteBanner()
                    } else if appState.cachedTypedQuests?.contains(where: \.canClaim) == true {
                        QuestRewardWidget()
                    } else if appState.currentCharacter?.firstWinToday == false {
                        FirstWinBonusCard()
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .modifier(GivesWayToGuide(away: givesWay || atlas.isOpen))

                // The NPC quest moved from a full-width banner here to the
                // right-rail medallion (2026-12-17: it covered the city).
            }
            // A banner that comes a second later slides the circles down; they used to jump.
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { height in
                let isFirst = hudHeight == 0 || reduceMotion
                withAnimation(isFirst ? nil : .easeInOut(duration: MotionConstants.normal)) { hudHeight = height }
            }
            .modifier(GivesWayToGuide(away: isTalking))
            .zIndex(ZLayer.hud)

            // Floating action icons
            VStack(spacing: LayoutConstants.spaceSM) {
                if let quest = activeTutorialQuest {
                    QuestMedallionIcon(
                        progress: quest.progress,
                        target: quest.target,
                        isCompleted: quest.isCompleted
                    ) { setQuestTalk(true) }
                }

                HudCircle(icon: "hud-circle-map", label: atlas.isOpen ? tr("Close the world map", "Закрыть карту мира") : tr("World map", "Карта мира"),
                          isOpen: atlas.isOpen, action: toggleAtlas)
                VStack(spacing: LayoutConstants.spaceSM) { HudCommonCircles(isTourStop: true) }
                    .modifier(StepsAway(isAway: atlas.land != nil && atlas.layout.cardMeetsRail))
            }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { atlas.layout.rail = $0 }
            .padding(.top, hudHeight + LayoutConstants.spaceSM)
            .padding(.trailing, LayoutConstants.screenPadding)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .modifier(GivesWayToGuide(away: givesWay))

            // The way out, under the thumb: into the open world. The gate and its
            // sign do the same. Taken away with the circles and asked back (Art,
            // 2026-12-28). It is no part of the map of the world.
            Button(action: leaveCity) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image(decorative: "ui-arrow-down")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                    Text(tr("Adventures", "Приключения"))
                        .font(DarkFantasyTheme.section)
                }
                .frame(width: 200)
                .padding(.horizontal, LayoutConstants.spaceMS)
                .padding(.vertical, LayoutConstants.spaceSM)
            }
            .buttonStyle(.compactPrimary)
            .accessibilityLabel("Go to Adventures")
            .padding(.bottom, LayoutConstants.safeAreaBottom + LayoutConstants.spaceSM)
            .frame(maxHeight: .infinity, alignment: .bottom)
            .modifier(GivesWayToGuide(away: isTalking || atlas.isOpen))

            DarkFantasyTheme.bgAbyss
                .opacity(isEntering ? 1 : 0)
                .ignoresSafeArea()
                .allowsHitTesting(isEntering)
                .accessibilityHidden(true)
                .zIndex(ZLayer.hud + 1)
        }
        .ignoresSafeArea(edges: .bottom)
        .background(DarkFantasyTheme.bgPrimary.ignoresSafeArea())
        .persistentSystemOverlays(.hidden)
        .navigationBarHidden(true)
        .fullScreenCover(isPresented: $isQuestTalkOpen) { questTalk.presentationBackground(.clear) }
        .overlay {
            // W2.D4 — Building unlock ceremony queue. Mounts above the hub
            // and consumes `appState.pendingBuildingUnlocks` one at a time.
            BuildingUnlockCeremonyHost()
                .allowsHitTesting(!appState.pendingBuildingUnlocks.isEmpty)
                .zIndex(ZLayer.ceremony)
        }
        .overlay {
            // Onboarding NPCGuideWidget overlay (first-time visit)
            // NPCGuideOverlay handles full-screen dim + tap-block + bottom placement.
            if shouldShowOnboarding, appState.currentCharacter != nil {
                NPCGuideOverlay(onBackdropTap: { dismissOnboarding() }) {
                    // Grotmund voices the hub tour, so he is the one on screen.
                    NPCGuideWidget(
                        npcTitle: "Grotmund",
                        onDismiss: { dismissOnboarding() },
                        npcImageName: NPCSpeaker.tavern.portrait,
                        plainMessage: onboardingSteps[currentOnboardingStep].message,
                        // His name on the nameplate, the step's title as the first line.
                        heading: onboardingSteps[currentOnboardingStep].title,
                        onContinue: { advanceOnboarding() },
                        messageId: currentOnboardingStep,  // Animate message transitions
                        steps: NPCFrameSteps(index: currentOnboardingStep, count: onboardingSteps.count)
                    )
                }
                .transition(.opacity)
                .zIndex(ZLayer.modal)
            }
        }
        .tutorialOverlay(steps: [.hubStamina, .hubCharacterCard, .hubCityMap, .hubDailyLogin])
        .contextualHint(hubHint, onCTA: {
            if let hint = hubHint {
                switch hint.id {
                case "hub_first_pvp":
                    appState.mainPath.append(AppRoute.arena)
                case "hub_first_dungeon":
                    // Jump straight into the next available dungeon's boss list,
                    // skipping the world map. Falls back to the map if nothing
                    // is currently unlocked (e.g. character too low level).
                    if let nextId = nextAvailableDungeonId(
                        from: cache,
                        characterLevel: appState.currentCharacter?.level ?? 1
                    ) {
                        appState.selectedDungeonId = nextId
                        // A living world is the boss list and the bosses in one.
                        appState.mainPath.append(LivingWorlds.isReady(nextId) ? AppRoute.dungeonTrail : AppRoute.dungeonRoom)
                    } else {
                        appState.mainPath.append(AppRoute.dungeonMap)
                    }
                case "hub_first_mine", "hub_mine_ready":
                    appState.mainPath.append(AppRoute.goldMine)
                case "hub_unclaimed_rewards":
                    appState.openQuests()
                default:
                    break
                }
            }
        }, bottomInset: LayoutConstants.space2XL + LayoutConstants.spaceLG)
        // BUG-53: daily login is no longer polled from Hub. GameInitService
        // enqueues the modal at app/character-select boot and is the single
        // decision point. Hub only mirrors `appState.dailyLoginCanClaim` for
        // the tile badge and routes manual taps through the modal queue.
        .duelLinkPrompt()
        .task { await fetchUnreadMailCount() }
        .onAppear {
            PerfTrace.shared.arriveAtHub()
            #if DEBUG
            WorldPreviewView.atlas = atlas
            #endif
            // Whatever opens the hero from here on leads back to the city.
            appState.heroPlace = .city
            // The 3-step "Welcome" NPC tour is retired: it ran right after the
            // `tutorialOverlay` guide below covered the same ground, so a new
            // player sat through 6 tips in a row and the second tour's body text
            // was stuck on step 1 (QA 2026-12-16). One tour, ≤ 4 tips, skippable.
            updateHubHint()
            // Music and atmosphere both come from the zone.
            AmbientManager.shared.setZone(.hub)
            // A link can pop everything while the dice table lies over a dungeon.
            appState.isLivingDungeonOpen = false
            AudioManager.shared.releaseSceneDucks()
            // A ceremony over the city keeps its own hush.
            if appState.activeModal == nil { AudioManager.shared.restoreBGM(for: .ceremony) }
            // A guest's gift for an account; from the wall's level on, the wall.
            appState.offerBindingInCity()
            // Background prefetches — deferred until the transition settles.
            scheduleHubPrefetch()
        }
    }

    /// Hub prefetch burst. Latency pass (2026-10-15): this ran synchronously
    /// in `onAppear`, i.e. during the pop-to-hub animation, and every response
    /// re-rendered the city map mid-transition. It now starts after the
    /// transition has settled; the guards still make it a no-op when the
    /// caches are fresh.
    private func scheduleHubPrefetch() {
        let scheduledFor = appState.currentCharacter?.id
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(450))
            // The player may have switched hero during the delay.
            guard scheduledFor != nil, appState.currentCharacter?.id == scheduledFor else { return }
            // Reload quests if cache was invalidated (e.g., after PvP/dungeon)
            if appState.cachedTypedQuests == nil {
                Task { await loadQuests() }
            }
            // Background-prefetch opponents so Arena opens instantly
            if cache.cachedOpponents() == nil {
                Task { await prefetchOpponents() }
            }
            // Background-prefetch shop + achievements + dungeons so those screens open instantly
            if cache.cachedShop() == nil {
                Task { await prefetchShop() }
            }
            if cache.cachedAchievements() == nil {
                Task { await prefetchAchievements() }
            }
            if cache.cachedDungeonProgress() == nil {
                Task { await prefetchDungeons() }
            }
            // The paintings of the dungeon the hero is in, if they are not in the app
            LivingPacks.shared.fetchAhead(WorldMap.sorted(cache.dungeonList), progress: cache.dungeonProgress)
            // Background-prefetch battle pass for badge + instant screen open
            if cache.cachedBattlePass() == nil {
                Task { await prefetchBattlePass() }
            }
            // Background-prefetch gold mine so the contextual hint can decide
            // whether there's actually something to do (ready slots / idle
            // slots) instead of nagging the player with a stale "visit the
            // mine" widget when all slots are already productively mining.
            if cache.cachedGoldMine() == nil {
                Task { await prefetchGoldMine() }
            }
            // Background-prefetch social status for Guild Hall badge
            if cache.cachedSocialStatus() == nil {
                Task { await prefetchSocialStatus() }
            }
            // Background-prefetch incoming challenges for battle invite banner
            if cache.cachedIncomingChallenges() == nil {
                Task { await prefetchIncomingChallenges() }
            }
            // The door with a face: its medal hangs on the sign where the next step is
            Task { await FaceDoorStore.shared.load(for: appState.currentCharacter) }
            Task { await StoryStore.shared.load(for: appState.currentCharacter) }
            // Fetch tutorial quest state for NPC quest banner + building indicators
            if let charId = appState.currentCharacter?.id {
                TutorialManager.shared.restoreQuests(characterId: charId)
                Task {
                    // Fallback: if welcome gift was never claimed (tutorialStep == 0), claim it now
                    let tutorial = TutorialManager.shared
                    await tutorial.fetchTutorialState(characterId: charId)
                    if tutorial.serverTutorialStep == 0 && !tutorial.tutorialSkipped {
                        let claimed = await tutorial.initializeTutorial(characterId: charId)
                        if claimed {
                            // Equip the starter weapon right away. It used to sit in the
                            // bag, so the first Arena fight was fought bare-handed
                            // (QA 2026-12-16). Same server path as the EQUIP button.
                            if let weaponId = tutorial.grantedStarterWeaponId {
                                _ = await InventoryService(appState: appState).equip(inventoryId: weaponId, countsForFTUE: false)
                            }
                            // Reload game data to pick up starter weapon + potions
                            let initService = GameInitService(appState: appState, cache: cache)
                            await initService.loadGameData()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Through a door

    /// The camera leans into the door while the screen goes dark, and the next
    /// screen is simply there: no longer than the system's slide would take.
    /// The map circle: up to the whole world, and back down into the city.
    private func toggleAtlas() {
        guard !isEntering else { return }
        HapticManager.selection()
        if atlas.isOpen { return atlas.dive(into: .city) {} }
        SFXManager.shared.play(.uiTap)
        atlas.open(from: .city)
    }

    // MARK: - The quests' places

    private var questGoals: [QuestGoal] {
        let hero = appState.currentCharacter
        let day = appState.cachedTypedQuests ?? cache.cachedDailyQuests()?.quests ?? []
        return QuestGoal.all(hero: hero, day: day, nextDungeon: nextAvailableDungeonId(from: cache, characterLevel: hero?.level ?? 1),
                             language: language)
    }

    /// A tap on a quest's bubble, over the city or on the map of the whole world: the city slides
    /// to the house, or the open world rides to the place.
    private func follow(_ goal: QuestGoal) {
        guard !isEntering else { return }
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        atlas.shut()
        appState.tellJobs(of: goal)
        if let id = goal.building, let sign = CityMap.sign(of: id) {
            city.fly(.init(center: CGPoint(x: sign.x, y: CityMap.size.height / 2), duration: MotionConstants.reward))
        } else {
            appState.worldGoal = goal.place
            leaveCity()
        }
    }

    private func leaveCity() {
        guard !isEntering else { return }
        HapticManager.medium()
        SFXManager.shared.play(.dungeonDoorOpen)
        enter(.dungeonMap, through: CityMap.gate)
    }

    private func enter(_ route: AppRoute, through door: CGPoint) {
        guard !isEntering else { return }
        guard !reduceMotion else {
            appState.mainPath.append(route)
            return
        }
        let seconds = MotionConstants.fast
        city.fly(.init(center: door, zoom: 3.4, duration: seconds * 1.5, isDive: true))
        withAnimation(.easeIn(duration: seconds)) { isEntering = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(seconds))
            var cut = Transaction()
            cut.disablesAnimations = true
            withTransaction(cut) { appState.mainPath.append(route) }
            // Reset under the pushed screen; also the double-tap guard.
            try? await Task.sleep(for: .milliseconds(450))
            city.surface()
            isEntering = false
        }
    }

    // MARK: - Contextual Hint

    private func updateHubHint() {
        guard let char = appState.currentCharacter else { return }
        let totalPvpFights = char.pvpWins + char.pvpLosses
        let totalDungeonClears = cache.lastKnownDungeonProgress()?.values.reduce(0, +)
        let mineCache = cache.cachedGoldMine()
        let hasVisitedMine = mineCache != nil
        // Derive actionable mine state from cached slots. A slot is "ready"
        // once its timer has elapsed server-side, "idle" when unused. We only
        // nudge the player when there's something to do.
        let (readySlots, idleSlots) = Self.mineSlotCounts(from: mineCache)
        let hasUnclaimedRewards = appState.cachedTypedQuests?.contains(where: \.canClaim) ?? false

        // One guide at a time: while the Gate of Trials is open it leads (the
        // Hub's skull quest marker too). The Dungeon Guide popped up over the
        // armor trial (QA 2026-12-21, B64).
        if TutorialManager.shared.shouldShowFTUE {
            hubHint = nil
            return
        }
        hubHint = ContextualHintProvider.hubHint(
            character: char,
            totalPvpFights: totalPvpFights,
            totalDungeonClears: totalDungeonClears,
            hasVisitedMine: hasVisitedMine,
            mineReadySlots: readySlots,
            mineIdleSlots: idleSlots,
            hasUnclaimedQuestRewards: hasUnclaimedRewards
        )
    }

    /// Extract (ready, idle) slot counts from the cached gold-mine payload.
    /// Matches `GoldMineSlotResponse.resolvedStatus()` (the mine screen):
    /// a slot is "ready" if `status == ready` OR it's "mining" with an
    /// elapsed `ends_at` timestamp.
    private static func mineSlotCounts(
        from cache: (slots: [GoldMineSlotResponse], maxSlots: Int)?
    ) -> (ready: Int, idle: Int) {
        guard let cache else { return (0, 0) }
        var ready = 0
        var idle = 0
        for slot in cache.slots {
            let status = slot.resolvedStatus()
            if status == .ready {
                ready += 1
            } else if status == .idle {
                idle += 1
            }
        }
        // Account for unlocked-but-unused slots that may not appear in the
        // slots array (e.g. maxSlots=3 but only 2 entries returned).
        let missing = max(0, cache.maxSlots - cache.slots.count)
        idle += missing
        return (ready, idle)
    }

    private func fetchUnreadMailCount() async {
        guard let charId = appState.currentCharacter?.id else { return }
        let vm = InboxViewModel()
        // Fetch both mail + player message unread counts in parallel
        async let mailTask: () = vm.fetchUnreadCount(characterId: charId)
        async let scrollsTask: () = vm.fetchScrollsUnreadCount(characterId: charId)
        _ = await (mailTask, scrollsTask)
        appState.unreadMailCount = vm.totalUnreadCount
    }

    // BUG-53: `checkDailyLogin` / `checkLogin` were removed. The auto-open
    // decision was moved to `GameInitService.loadGameData()` so it runs once
    // per session at game boot, unaffected by NavigationStack pop-back or any
    // subsequent `.task` re-fire on the Hub view. Tile taps now call
    // `appState.enqueueModal(.dailyLogin)` directly. All login paths
    // (auto-login, manual login, character select, onboarding) are
    // responsible for invoking `GameInitService.loadGameData()` before
    // HubView appears; Hub itself is now a passive consumer of
    // `appState.cachedDailyLogin` / `dailyLoginCanClaim`.

    private func loadQuests() async {
        let service = QuestService(appState: appState)
        // Fire-and-forget refresh — Hub widgets read from appState.cachedTypedQuests,
        // so failure here is silent; the next open will retry.
        _ = try? await service.loadQuests()
    }

    /// A prefetch that lands after a hero switch must not write the previous
    /// hero's data into the (just cleared) cache.
    private func isSameHero(_ heroId: String?) -> Bool {
        heroId != nil && appState.currentCharacter?.id == heroId
    }

    private func prefetchOpponents() async {
        let heroId = appState.currentCharacter?.id
        let pvpService = PvPService(appState: appState)
        let opponents = await pvpService.getOpponents()
        if !opponents.isEmpty, isSameHero(heroId) {
            await MainActor.run { cache.cacheOpponents(opponents) }

            // Phase 2 (2026-04-13): warm BattlePreloader from Hub so
            // tap-to-combat latency drops from ~1.5s to <500ms. The
            // shared PrepareCacheStore means ArenaViewModel and Combat
            // will find the result already cached when the user taps
            // Fight. Fire-and-forget, background priority.
            //
            // Skipped in dice mode (2026-10-15): /pvp/match/start never
            // consumes these tickets, and each one spends the 10/min
            // /pvp/prepare budget that revenge fights still use.
            let dice = cache.interactiveCombatEnabled
                && !appState.interactiveCombatLocallyDisabled
            guard !dice else { return }
            let preloader = BattlePreloader(appState: appState)
            for opponent in opponents.prefix(3) {
                Task(priority: .background) {
                    _ = await preloader.prepare(opponentId: opponent.id, showErrors: false)
                }
            }
        }
    }

    private func prefetchShop() async {
        let heroId = appState.currentCharacter?.id
        let shopService = ShopService(appState: appState)
        guard let items = await shopService.getItems().value, !items.isEmpty, isSameHero(heroId) else { return }
        await MainActor.run { cache.cacheShop(items) }
    }

    private func prefetchAchievements() async {
        let heroId = appState.currentCharacter?.id
        let achievementService = AchievementService(appState: appState)
        // Prefetch only caches a real success — a failed prefetch must never
        // overwrite a good cache with an empty list.
        guard let achievements = await achievementService.loadAchievements().value,
              !achievements.isEmpty, isSameHero(heroId) else { return }
        await MainActor.run { cache.cacheAchievements(achievements) }
    }

    private func prefetchDungeons() async {
        let heroId = appState.currentCharacter?.id
        let dungeonService = DungeonService(appState: appState)
        guard let snapshot = await dungeonService.getProgress(), isSameHero(heroId) else { return }
        let progress = snapshot.progress
        if !progress.isEmpty {
            await MainActor.run { cache.cacheDungeonProgress(progress) }
        }
    }

    private func prefetchBattlePass() async {
        let heroId = appState.currentCharacter?.id
        let bpService = BattlePassService(appState: appState)
        guard let data = await bpService.loadBattlePass(), isSameHero(heroId) else { return }
        cache.cacheBattlePass(data)
    }

    /// Prefetch gold-mine status so the contextual hint has real slot state
    /// (ready / idle / mining) rather than guessing from "cache empty".
    /// Refreshes `hubHint` after the fetch completes.
    private func prefetchGoldMine() async {
        guard let charId = appState.currentCharacter?.id else { return }
        do {
            let data: GoldMineStatusResponse = try await APIClient.shared.get(
                APIEndpoints.goldMineStatus,
                params: ["character_id": charId]
            )
            guard isSameHero(charId) else { return }
            await MainActor.run {
                cache.cacheGoldMine(status: data)
                updateHubHint()
            }
        } catch {
            // Silent — hint stays nil, which is the right default here.
        }
    }

    private func prefetchSocialStatus() async {
        guard let charId = appState.currentCharacter?.id else { return }
        guard let status = await SocialService.shared.getSocialStatus(characterId: charId),
              isSameHero(charId) else { return }
        cache.cacheSocialStatus(status)
    }

    private func prefetchIncomingChallenges() async {
        guard let charId = appState.currentCharacter?.id else { return }
        do {
            let response = try await ChallengeService.shared.getChallenges(characterId: charId)
            guard isSameHero(charId) else { return }
            cache.cacheIncomingChallenges(response.incoming)
        } catch {
            // Silent — banner just won't show
        }
    }

    // MARK: - Onboarding Methods

    private func advanceOnboarding() {
        currentOnboardingStep += 1
        if currentOnboardingStep >= onboardingSteps.count {
            // Mark onboarding as complete by dismissing the hub tutorial
            markOnboardingComplete()
        }
    }

    private func dismissOnboarding() {
        // Mark onboarding as complete immediately if dismissed
        onboardingActive = false
        markOnboardingComplete()
    }

    private func markOnboardingComplete() {
        // Mark all hub onboarding steps as complete
        onboardingActive = false
        TutorialManager.shared.completeHubOnboarding()
    }

    private func useHealthPotion() async {
        // Find the first available health potion from cached inventory
        guard var items = appState.cachedInventory else {
            appState.showToast(tr("Open inventory first", "Сначала открой сумку"), type: .info)
            return
        }

        guard let potion = items.first(where: {
            $0.consumableType?.contains("health_potion") == true && ($0.quantity ?? 0) > 0
        }) else {
            appState.showToast(tr("No health potions", "Нет зелий здоровья"), subtitle: tr("Buy potions at the shop", "Зелья продаются в лавке"), type: .error)
            return
        }

        // Optimistic UI — update cache + HP immediately
        let previousItems = items
        let previousHp = appState.currentCharacter?.currentHp ?? 0
        let maxHp = appState.currentCharacter?.maxHp ?? 1

        if let qty = potion.quantity, qty > 1 {
            items = items.map { existing in
                guard existing.id == potion.id else { return existing }
                var updated = existing
                updated.quantity = qty - 1
                return updated
            }
        } else {
            items.removeAll { $0.id == potion.id }
        }
        appState.cachedInventory = items

        let estimatedHeal = max(Int(Double(maxHp) * 0.3), 50)
        let newHp = min(previousHp + estimatedHeal, maxHp)
        appState.currentCharacter?.currentHp = newHp

        HapticManager.success()
        appState.showToast(tr("Healed! HP: \(newHp)/\(maxHp)", "Здоровье восстановлено: \(newHp)/\(maxHp)"), type: .reward)

        // Fire API in background
        let potionId = potion.id
        let consumableType = potion.consumableType
        let service = InventoryService(appState: appState)
        Task {
            let success = await service.useItem(inventoryId: potionId, consumableType: consumableType)
            if !success {
                await MainActor.run {
                    appState.cachedInventory = previousItems
                    appState.currentCharacter?.currentHp = previousHp
                    appState.showToast(tr("Failed to use potion", "Зелье не сработало"), type: .error)
                }
            }
        }
    }

    private func useStaminaPotion() async {
        guard var items = appState.cachedInventory else {
            appState.showToast(tr("Open inventory first", "Сначала открой сумку"), type: .info)
            return
        }

        guard let potion = items.first(where: {
            $0.consumableType?.contains("stamina_potion") == true && ($0.quantity ?? 0) > 0
        }) else {
            appState.showToast(tr("No stamina potions", "Зелий выносливости нет"), subtitle: tr("Buy potions at the shop", "Зелья продаются в лавке"), type: .error)
            return
        }

        // Optimistic UI — update cache + stamina immediately
        let previousItems = items
        let previousStamina = appState.currentCharacter?.currentStamina ?? 0

        if let qty = potion.quantity, qty > 1 {
            items = items.map { existing in
                guard existing.id == potion.id else { return existing }
                var updated = existing
                updated.quantity = qty - 1
                return updated
            }
        } else {
            items.removeAll { $0.id == potion.id }
        }
        appState.cachedInventory = items

        let maxStamina = appState.currentCharacter?.maxStamina ?? 100
        // Optimistic estimate per potion size, mirroring the server's
        // DEFAULT_STAMINA_RESTORE (small 30 / medium 60 / large full). The
        // old flat 30%-of-max guess promised 54 for a small potion that
        // restores 30; the server then corrected it and the toast read as a
        // lie. The server response remains authoritative.
        let estimatedRestore: Int
        switch potion.consumableType ?? potion.catalogId ?? "" {
        case "stamina_potion_small": estimatedRestore = 30
        case "stamina_potion_medium": estimatedRestore = 60
        case "stamina_potion_large": estimatedRestore = maxStamina
        default: estimatedRestore = max(Int(Double(maxStamina) * 0.3), 20)
        }
        let newStamina = min(previousStamina + estimatedRestore, maxStamina)
        appState.currentCharacter?.currentStamina = newStamina

        HapticManager.success()
        appState.showToast(tr("+\(newStamina - previousStamina) Stamina restored!", "Выносливость +\(newStamina - previousStamina)!"), type: .reward)

        // Fire API in background
        let potionId = potion.id
        let consumableType = potion.consumableType
        let service = InventoryService(appState: appState)
        Task {
            let success = await service.useItem(inventoryId: potionId, consumableType: consumableType)
            if !success {
                await MainActor.run {
                    appState.cachedInventory = previousItems
                    appState.currentCharacter?.currentStamina = previousStamina
                    appState.showToast(tr("Failed to use potion", "Зелье не сработало"), type: .error)
                }
            }
        }
    }
}

/// Steps aside, keeping its place, while the guide lights a building under it.
private struct GivesWayToGuide: ViewModifier {
    let away: Bool

    func body(content: Content) -> some View {
        content
            .opacity(away ? 0 : 1)
            .allowsHitTesting(!away)
            .accessibilityHidden(away)
            .animation(.easeInOut(duration: MotionConstants.normal), value: away)
    }
}
