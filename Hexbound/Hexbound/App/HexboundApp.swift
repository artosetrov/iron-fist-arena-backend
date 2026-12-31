import SwiftUI
import GoogleSignIn

@main
struct HexboundApp: App {
    @UIApplicationDelegateAdaptor(AppDelegate.self) var appDelegate

    @State private var appState = AppState()
    @State private var cache = GameDataCache()
    @State private var pushService = PushNotificationService()
    /// Cold-launch progress. The title screen (WelcomeView) plays the launch
    /// intro and shows it in place of its sign-in actions; `nil` once the
    /// launch has handed over. There is no separate splash screen.
    @State private var bootStage: BootStage? = .openingGate
    @Environment(\.scenePhase) private var scenePhase

    /// The title intro — the scene up from the dark, the camera back, the crest —
    /// takes about this long; the launch never hands over before it has played.
    private static let minimumBootDuration: Duration = .seconds(2.6)

    var body: some Scene {
        WindowGroup {
            // The root chain is cut into steps with `let` (`screens`, `layered`,
            // then the app's wiring). As one expression it was past what the
            // type checker takes — "unable to type-check this expression in
            // reasonable time" (CI, 2026-12-18) — and one more `.overlay`
            // tipped it over. A new root layer joins the step it belongs to.
            let screens = ZStack {
                // `currentScreen` starts at `.auth`, so a cold start opens on
                // the title screen in its launch state.
                switch appState.currentScreen {
                case .auth:
                    #if DEBUG
                    if BattleBenchView.isOn { BattleBenchView() } else if LivingPreviewView.dungeonId != nil { LivingPreviewView() } else if !DuelPreviewView.scenes.isEmpty { DuelPreviewView() } else if DescentPreviewView.path != nil { DescentPreviewView() } else if LibraryPreviewView.mode != nil { LibraryPreviewView() } else if ItemTalePreviewView.path != nil { ItemTalePreviewView() } else if MinePreviewView.mode != nil { MinePreviewView() } else if WeatherPreviewView.mode != nil { WeatherPreviewView() } else if WorldPreviewView.mode != nil { WorldPreviewView() } else if CityPreviewView.mode != nil { CityPreviewView() } else if TavernPreviewView.mode != nil { TavernPreviewView() } else if FaceDoorPreviewView.isOn { FaceDoorPreviewView() } else if QuestBoardPreviewView.isOn { QuestBoardPreviewView() } else if PremiumPreviewView.isOn { PremiumPreviewView() } else { AuthRouterView() }
                    #else
                    AuthRouterView()
                    #endif
                case .characterSelect:
                    CharacterSelectionView()
                case .cinematicOpen(let heroName):
                    CombatColdOpenView(heroName: heroName)
                case .scriptedTutorial(let heroName):
                    TutorialFightView(heroName: heroName)
                case .tutorialVictory(let heroName):
                    VictoryOverlayView(heroName: heroName)
                case .game:
                    MainRouterView()
                }
            }
            // ── Root overlay stack ───────────────────────────────────────
            // Each `.overlay` is its own stacking context, so a `.zIndex`
            // written inside one is compared against nothing. The order
            // these modifiers appear in IS the stacking order — later is on
            // top — and the numbers that used to sit here (150/170/180/200)
            // decided nothing. See `Theme/ZLayer.swift`.
            //
            // Bottom to top:
            //   banners → ceremonies → what flies → the ribbon → blocking overlays
            //
            // Toasts sit above the ceremonies on purpose: a "Claim failed"
            // notice fired while a reward modal is up used to render behind
            // it and never be seen. Blocking overlays stay on top because
            // while one of them is up nothing else is actionable.

            // Banners — passive, never block input
            .overlay(alignment: .top) { OfflineBannerView() }

            // Ceremonies — one at a time, governed by AppState's modal queue
            .overlay { if appState.showLevelUpModal { LevelUpModalView().environment(appState) } }
            // A locked building's or dungeon's card.
            .overlay {
                if let place = appState.lockedPlace {
                    LockedPlaceModal(place: place, playerLevel: appState.currentCharacter?.level ?? 1) {
                        appState.lockedPlace = nil
                    }
                    // VoiceOver stays in the card: the hub's buttons under it
                    // were still read and pressable (audit 2026-12-22).
                    .accessibilityAddTraits(.isModal)
                }
            }
            .animation(.easeOut(duration: MotionConstants.fast), value: appState.lockedPlace)
            .overlay {
                // BUG-53: Daily Login lives at root level so its lifetime is
                // decoupled from HubView's NavigationStack. Pop-backs from
                // Arena/Dungeon no longer re-fire `.task` that used to reopen
                // the modal — there is no `.task` to fire. State is driven
                // purely by `appState.showDailyLoginPopup`, flipped once by
                // `GameInitService.loadGameData()` and only re-flipped on an
                // explicit tile tap in the hub.
                // Waits for the gate arrival to land in the medallion.
                if appState.showDailyLoginPopup && appState.gateArrival == nil {
                    DailyLoginDetailView()
                        .environment(appState)
                        .environment(cache)
                        .accessibilityAddTraits(.isModal)
                        .transition(.opacity.combined(with: .scale(scale: 0.96)))
                }
            }
            .overlay {
                if let rankUp = appState.activeRankUp {
                    RankUpCeremonyView(
                        oldRank: rankUp.oldRank,
                        newRank: rankUp.newRank,
                        newRating: rankUp.newRating,
                        goldReward: rankUp.goldReward,
                        gemReward: rankUp.gemReward,
                        onDismiss: { appState.dismissRankUp() }
                    )
                    .environment(appState)
                    .transition(.opacity)
                }
            }
            .overlay {
                // Above the boss reveal, which is what the old numbers said
                // (180 vs 170) and the old modifier order did not do.
                if let cfg = appState.claimRewardConfig {
                    ClaimRewardModalView(config: cfg) {
                        cfg.onDismiss?()
                        appState.claimRewardConfig = nil
                    }
                    .environment(appState)
                    .transition(.opacity)
                }
            }

            let notified = screens
            // A guest's gift for an account, or the wall. Last of the ceremonies.
            .overlay(alignment: .center) { BindHeroLayer().environment(appState) }
            // "Refill for so many gems?", over whatever screen ran dry.
            .overlay(alignment: .center) { StaminaRefillLayer().environment(appState) }
            // Notifications — what flies (coins to and from the wallet, the
            // wallet's answers) and, over it, the ribbon that drops from under
            // the header (a card at the bottom until 2026-12-18). Above every
            // ceremony, see the note above. `alignment:` is spelled out on
            // purpose: with a bare `.overlay { }` here the build failed twice.
            .overlay(alignment: .top) { NotificationLayersView().environment(appState) }
            // The guided tutorial (2026-12-21): the veil, the lit hole, the
            // gauntlet and the speech box. Over every screen and the ribbon,
            // under the blocking overlays; it hides itself while a ceremony,
            // a loader or the gate's arrival is up.
            .overlay(alignment: .center) { GuideOverlayView().environment(appState) }

            let layered = notified

            // Blocking — nothing underneath is actionable while these are up
            .overlay { if appState.isLoading { LoadingOverlay() } }
            .overlay { if appState.showSessionExpiredModal { SessionExpiredModalView().environment(appState) } }
            .overlay {
                // BUG-08: Hero forge loading overlay owned at root so it
                // survives the `.game` / `.characterSelect` transition.
                // Previously lived inside OnboardingDetailView and was torn
                // down with it mid-cross-fade, leaving a 2–3s black gap
                // while the next screen decoded its backdrop assets.
                if appState.isForgingHero {
                    HeroForgeOverlayView()
                        .transition(.opacity)
                }
            }
            // The gate arrival (portal P2) — over everything: the hero select →
            // hub switch happens under its veil. Its own step, like the others.
            let arrived = layered
            .modifier(StaminaClock(appState: appState, cache: cache, isActive: scenePhase == .active))
            // "I am in the city": whoever calls the hero to a live duel is told here.
            .modifier(LivePresenceClock(appState: appState, cache: cache, isActive: scenePhase == .active))
            .overlay {
                if let arrival = appState.gateArrival {
                    GateArrivalOverlay(arrival: arrival)
                        .transition(.opacity)
                }
            }
            arrived
            // The environment goes on AFTER the overlays, so every overlay
            // inherits it too: an `.environment` written above an `.overlay`
            // reaches only the content it wraps. The reward cards
            // (`RewardCard` → `AvatarImageView`, `CachedAssetImage`) read
            // `GameDataCache`, and the root ceremonies that draw them — level
            // up, rank up, claimed rewards — crashed with "No Observable
            // object of type GameDataCache found" while it sat above them.
            .environment(appState)
            .environment(cache)
            .environment(pushService)
            .environment(\.bootStage, bootStage)
            // Every word in the game stands on a painted piece of a fixed size,
            // and `Font.custom(_:size:)` grows with the phone's "Text Size":
            // one step up and captions leave their plates. The game keeps its
            // own sizes (2026-12-26, with the map plate fix). The two UIKit
            // islands, the world's pins and the city's signs, say the same in
            // `WorldStageController` and `CityStageController`.
            .dynamicTypeSize(.large)
            .animation(.easeInOut(duration: 0.3), value: appState.currentScreen)
            .animation(.easeInOut(duration: 0.3), value: appState.isForgingHero)
            .task {
                #if DEBUG
                // The bench's server knows nothing but its fights: asked for the session, it would sign the player out.
                if BattleBenchView.isOn { return }
                #endif
                // Crash reporting first, so anything that fails below is
                // actually reported. No-op when no DSN is configured.
                ObservabilityService.start()
                PerfTrace.shared.begin(.launch)

                // The road to the game's server is opened now, while the session
                // is being restored elsewhere (APIClient.warmUp).
                Task { await APIClient.shared.warmUp() }

                // Latency pass (2026-10-15): warm the tap sounds and the
                // Taptic Engine while the splash is up, so the first button
                // press in the hub pays no file I/O or engine spin-up.
                SFXManager.shared.preloadUI()
                HapticManager.prepareAll()

                // Wire push service into AppDelegate for token forwarding
                appDelegate.pushService = pushService
                appDelegate.routeHandler = { route in
                    appState.handlePushRoute(route)
                }

                appState.retryLaunch = {
                    withAnimation(.easeOut(duration: MotionConstants.fast)) { bootStage = .openingGate }
                    let result = await checkAutoLogin()
                    bootStage = .ready
                    try? await Task.sleep(for: .seconds(MotionConstants.fast))
                    finishBoot(with: result)
                }

                // Restore the session while the title screen plays its intro.
                let bootStart = ContinuousClock.now
                let result = await checkAutoLogin()

                // Let the intro finish before handing over.
                let remaining = Self.minimumBootDuration - (ContinuousClock.now - bootStart)
                if remaining > .zero {
                    try? await Task.sleep(for: remaining)
                }

                // Fill the loader's rail, then hand over.
                bootStage = .ready
                try? await Task.sleep(for: .seconds(MotionConstants.fast))
                finishBoot(with: result)

                // Parse the baked dice throws off the main thread now, so the
                // first fight doesn't pay for it on the screen's first frame.
                DiceThrowLibrary.shared.prewarm()

                // Boss art for level-30+ dungeons ships as On-Demand Resources;
                // start fetching it a few levels before the hero needs it.
                if let level = appState.currentCharacter?.level {
                    BossArtPacks.shared.prefetch(heroLevel: level)
                }

                // Background asset sync — downloads new/updated assets from Supabase
                // Non-blocking: app works fine with bundle + existing cache while this runs
                Task { await AssetManager.shared.syncWithServer() }
            }
            .onOpenURL { url in
                if let code = DuelLink.code(from: url) {
                    appState.pendingDuelCode = code
                    return
                }
                _ = GoogleSignInHelper.handle(url)
            }
            // The game's own question before the system permission alert.
            // A plain alert for now: the wording and the two-step flow are
            // what matters, the painted version can replace it.
            .forgedDialog(
                tr("Want a Heads-Up?", "Предупредить?"),
                isPresented: Binding(
                    get: { pushService.isSoftPromptPresented },
                    set: { shown in if !shown { pushService.declineSoftPrompt() } }
                ),
                medal: .scroll,
                message: tr("We'll tell you when your stamina is full and your mine cart is ready.", "Скажем, когда восстановится выносливость и наполнится вагонетка."),
                actions: [
                    ForgedDialogAction(title: tr("Notify Me", "Напомнить")) {
                        AnalyticsService.shared.track(.pushPrompt, ["stage": "accepted"])
                        Task { await pushService.acceptSoftPrompt() }
                    },
                    .cancel(tr("Not Now", "Не сейчас")) {
                        AnalyticsService.shared.track(.pushPrompt, ["stage": "declined"])
                        pushService.declineSoftPrompt()
                    },
                ]
            )
            .onChange(of: scenePhase) { _, phase in
                // Don't lose buffered analytics when the app is suspended.
                if phase == .background || phase == .inactive {
                    AnalyticsService.shared.flush()
                }
                // Leaving: remind the player when there is something to come
                // back for. Back: nothing left to remind about.
                if phase == .background {
                    scheduleReminders()
                } else if phase == .active {
                    pushService.cancelReminders()
                    // iOS pauses the players when the app leaves the screen
                    // and nothing else starts them again.
                    AudioManager.shared.resumeAfterSilence()
                }
            }
            .onChange(of: appState.currentCharacter?.pvpWins ?? 0) { oldWins, newWins in
                #if DEBUG
                if BattleBenchView.isOn { return }
                #endif
                // First Arena win → now it's worth asking for notifications.
                if oldWins == 0 && newWins > 0 {
                    Task { await pushService.askAfterFirstWinIfNeeded() }
                }
            }
            .onChange(of: appState.mainPath.count) { _, count in
                if count == 0 { GuideManager.shared.backInCity() }
                // Back in the city after finishing a trial: open the Gate of
                // Trials so the player sees the seal break (2026-12-17).
                guard count == 0, appState.currentScreen == .game,
                      TutorialManager.shared.ftueSealBreakPending else { return }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(700))
                    guard appState.mainPath.isEmpty,
                          TutorialManager.shared.ftueSealBreakPending else { return }
                    appState.mainPath.append(AppRoute.tutorial)
                }
            }
            // The hero can arrive after the screen flips to .game (a freshly
            // forged hero lands a beat later): start chapter I then too, or a
            // new hero never sees the guide (Art, 2026-12-21).
            .onChange(of: appState.currentCharacter?.id) { _, id in
                guard id != nil, appState.currentScreen == .game,
                      let hero = appState.currentCharacter else { return }
                GuideManager.shared.begin(heroId: hero.id, fights: hero.pvpWins + hero.pvpLosses)
            }
            .onChange(of: appState.currentScreen) { oldScreen, screen in
                AnalyticsService.shared.track(.screenView, ["screen": .string(AnalyticsService.screenName(screen))])
                if screen == .game {
                    // Entering game — request push, check tutorial
                    let wins = appState.currentCharacter?.pvpWins ?? 0
                    Task { await pushService.registerOnGameEntry(pvpWins: wins) }
                    if let hero = appState.currentCharacter {
                        GuideManager.shared.begin(heroId: hero.id, fights: hero.pvpWins + hero.pvpLosses)
                    }
                    checkFTUE()
                    appState.consumePendingPushRouteIfNeeded()
                } else if screen == .auth {
                    GuideManager.shared.suspend()
                    // Full logout — unregister push, clear cache
                    Task { await pushService.unregisterToken() }
                    cache.invalidateAll()
                }
                // .characterSelect — keep account-level cache + push, but
                // drop the previous hero's data so screens that now show
                // stale-while-revalidate never flash another hero's state.
                if screen == .characterSelect, oldScreen == .game {
                    GuideManager.shared.suspend()
                    cache.invalidateCharacterScoped()
                }
                _ = oldScreen // suppress unused warning
            }
        }
    }

    /// Show FTUE tutorial screen if the player hasn't completed or dismissed it.
    /// Navigates to .tutorial route with a small delay so the Hub renders first.
    /// Works out when stamina refills and when the next mine cart is ready,
    /// and hands both to the reminder scheduler. Local notifications: no
    /// server and no APNs key involved.
    private func scheduleReminders() {
        guard appState.currentScreen == .game, let hero = appState.currentCharacter else { return }
        let minutesPerPoint = cache.gameConfig?.staminaRegenMinutes ?? 8
        let missing = max(0, hero.maxStamina - hero.currentStamina)
        let staminaFullIn: TimeInterval? = missing > 0 ? TimeInterval(missing * minutesPerPoint * 60) : nil
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let mineReadyAt = cache.goldMineSlots
            .filter { $0.status == .mining }
            .compactMap { slot in slot.endsAt.flatMap { formatter.date(from: $0) } }
            .min()
        Task { await pushService.scheduleReminders(staminaFullIn: staminaFullIn, mineReadyAt: mineReadyAt) }
    }

    private func checkFTUE() {
        let tutorial = TutorialManager.shared
        if let hero = appState.currentCharacter {
            tutorial.loadFTUE(characterId: hero.id, hasFought: hero.pvpWins + hero.pvpLosses > 0)
        }
        // A seal that broke (or the finale) is always shown, past the daily limit.
        let sealPending = tutorial.ftueSealBreakPending
        guard tutorial.shouldShowFTUE || sealPending else { return }
        // The guided tutorial walks a new hero to the first fight itself;
        // the Gate of Trials opens once a seal breaks.
        if GuideManager.shared.isRunning && !sealPending { return }

        // QA 2026-12-16: the full-screen tutorial was pushed on every launch.
        // Auto-open it once a day per hero; the Hub quest banner covers the rest.
        let shownKey = "ftueAutoShownDate.\(appState.currentCharacter?.id ?? "none")"
        if !sealPending,
           let last = UserDefaults.standard.object(forKey: shownKey) as? Date,
           Calendar.current.isDateInToday(last) {
            return
        }

        // Small delay so Hub appears first, then tutorial slides in
        Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(600))
            guard appState.isAuthenticated else { return }
            UserDefaults.standard.set(Date(), forKey: shownKey)
            appState.mainPath.append(AppRoute.tutorial)
        }
    }

    private func checkAutoLogin() async -> AutoLoginResult {
        let first = await raceAutoLogin()
        // A slow or failed first try (cold launch, debugger attach, a blip)
        // keeps the tokens but answers .noTokens, which landed a returning
        // guest on the login screen (QA 2026-12-20, B44). Tokens still there
        // means the session is alive: try once more before showing login.
        if first == .noTokens, KeychainManager.shared.refreshToken != nil {
            let second = await raceAutoLogin()
            if second != .noTokens { return second }
        }
        // The session is gone, but a guest who never signed out can be put
        // back the way PLAY does it (deviceId). Measured on the simulator:
        // the retry alone still landed QATester40 on the login screen.
        if first == .noTokens, KeychainManager.shared.hasGuestOnDevice {
            let authService = AuthService(appState: appState, cache: cache)
            let restored = await authService.restoreGuestSession()
            if restored == .hasCharacter {
                bootStage = .summoningHero
                CityArt.prewarm()
                let initService = GameInitService(appState: appState, cache: cache)
                await initService.loadGameData()
            }
            return restored
        }
        return first
    }

    private func raceAutoLogin() async -> AutoLoginResult {
        // Race: auto-login vs 10s timeout — first to finish wins
        await withTaskGroup(of: AutoLoginResult?.self, returning: AutoLoginResult.self) { group in
            group.addTask { @MainActor in
                let authService = AuthService(appState: appState, cache: cache)
                let loginResult = await authService.tryAutoLogin()
                // If exactly one character, auto-select and load game data
                if loginResult == .hasCharacter {
                    bootStage = .summoningHero
                    CityArt.prewarm()
                    let initService = GameInitService(appState: appState, cache: cache)
                    await initService.loadGameData()
                }
                return loginResult
            }
            group.addTask {
                try? await Task.sleep(for: .seconds(10))
                return nil // signal timeout
            }
            // First to complete wins
            let first = await group.next() ?? nil
            group.cancelAll()
            // If timeout fired first (nil), treat as failure
            return first ?? .noTokens
        }
    }

    /// Leave the title screen for wherever the restored session belongs.
    private func finishBoot(with result: AutoLoginResult) {
        // Only a launch that ends in the hub is a launch → hub time.
        if result != .hasCharacter { PerfTrace.shared.drop(.launch) }
        switch result {
        case .hasCharacter:
            // Single hero — auto-selected, go straight to game
            appState.currentScreen = .game
        case .multipleCharacters, .noCharacter:
            // 2+ heroes, or none yet (empty state with a create CTA)
            appState.currentScreen = .characterSelect
        case .noTokens:
            // Already on the title screen — only the launch state changes.
            break
        }

        if result == .noTokens {
            // The session is still there: it is the server that was not.
            if appState.signInNotice == nil, KeychainManager.shared.refreshToken != nil {
                appState.signInNotice = .offline
            }
            // The sign-in actions rise into the loader's place.
            withAnimation(.easeOut(duration: MotionConstants.fast)) {
                bootStage = nil
            }
        } else {
            // The title screen cross-fades out (0.3 s, see `.animation` on
            // `currentScreen`); clear the launch state only once it has gone,
            // so its sign-in actions never flash in on the way out.
            Task { @MainActor in
                try? await Task.sleep(for: .seconds(MotionConstants.normal))
                bootStage = nil
            }
        }
    }
}

/// A point of stamina the moment it comes. The number stood still until the hero was
/// loaded again, so the bar looked dead (QA 2026-12-28).
private struct StaminaClock: ViewModifier {
    let appState: AppState
    let cache: GameDataCache
    let isActive: Bool

    private struct Tick: Equatable {
        let heroId: String?
        let stamina: Int?
        let since: String?
        let isActive: Bool
    }

    private var tick: Tick {
        let hero = appState.currentCharacter
        return Tick(heroId: hero?.id, stamina: hero?.currentStamina, since: hero?.lastStaminaUpdate, isActive: isActive)
    }

    private var serverNow: Date { Date().addingTimeInterval(-cache.serverTimeDelta) }

    func body(content: Content) -> some View {
        content
            .onChange(of: tick) { old, new in
                // Spent out of a full bar: the next point counts from now.
                guard let hero = appState.currentCharacter, old.heroId == new.heroId, old.since == new.since,
                      let before = old.stamina, before >= hero.maxStamina, hero.currentStamina < hero.maxStamina else { return }
                appState.currentCharacter?.staminaSince = serverNow
            }
            .task(id: tick) { await waitForPoint() }
    }

    /// Sleeps until the next point is due and adds it; the changed number starts the next wait.
    private func waitForPoint() async {
        guard isActive, let hero = appState.currentCharacter, hero.currentStamina < hero.maxStamina,
              let since = hero.staminaSince else { return }
        let minutes = cache.gameConfig?.staminaRegenMinutes ?? AppConstants.staminaRegenMinutes
        let perPoint = TimeInterval(max(1, minutes) * 60)
        let wait = perPoint - serverNow.timeIntervalSince(since)
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        guard !Task.isCancelled else { return }
        appState.currentCharacter?.regainStamina(now: serverNow, secondsPerPoint: perPoint)
    }
}
