import SwiftUI

struct CurrentUserSnapshot: Codable {
    let id: String
    /// Changed in place when a guest binds: the next full load is a launch away.
    var email: String?
    let username: String?
    let gold: Int
    let gems: Int
    let premiumUntil: String?
    let role: String?
    let createdAt: String?
    let lastLogin: String?
}

@MainActor @Observable
final class AppState {
    // MARK: - App Screen (onboarding-reordered navigation)
    //
    // W2.D2 R1 — onboarding flow reorder (tutorial BEFORE cinematic):
    //   characterSelect → cinematicOpen → scriptedTutorial → tutorialVictory → game
    //
    // Nothing opens that chain today: a new player goes from the forge to the
    // game. The story is the film shown over the forge before the first hero
    // (`IntroFilmView`, 2026-12-23); the comic after it (`loreIntro`) is gone.
    enum AppScreen: Equatable {
        case auth                              // not logged in → AuthRouterView
        case characterSelect                   // logged in, hero not chosen → CharacterSelectionView
        case cinematicOpen(heroName: String)   // W2.D2 R2 — 10-15s cold-open (typewriter + ambient SFX)
        case scriptedTutorial(heroName: String) // W2.D3 — scripted first fight (guaranteed win)
        case tutorialVictory(heroName: String) // W2.D3 — victory overlay with reward reveal
        case game                              // logged in, hero chosen → MainRouterView
    }

    var currentScreen: AppScreen = .auth {
        didSet {
            // Back at the title or the gate from inside the game: whatever was
            // pushed there before (the forge) is over. Reset here and not on the
            // way in, where the forge popped back to the gate in plain sight.
            let gates: [AppScreen] = [.auth, .characterSelect]
            if gates.contains(currentScreen), !gates.contains(oldValue), !authPath.isEmpty {
                authPath = NavigationPath()
            }
        }
    }

    // MARK: - Auth
    var isAuthenticated: Bool {
        get { currentScreen == .game }
        set {
            // Legacy setter — bridges old code that sets isAuthenticated = true
            if newValue {
                currentScreen = .game
            } else {
                currentScreen = .auth
            }
        }
    }
    var isGuest = false
    /// The gift for binding this guest's hero, or the wall (`BindHeroModal.swift`).
    var guestBind: GuestBindOffer?
    /// The refill the player is being asked about (`StaminaRefillLayer`).
    var staminaRefill: StaminaRefillQuote?
    var pendingConfirmationEmail: String?
    /// What the title screen has to say when it comes up (`WelcomeView`).
    var signInNotice: SignInNotice?
    /// The title screen opens its sheet at once: an account's session has ended.
    var opensSignIn = false
    /// The launch once more, after "No connection". Set by `HexboundApp`.
    @ObservationIgnored var retryLaunch: (() async -> Void)?
    var currentUser: CurrentUserSnapshot?

    /// True if the logged-in user has admin role (used to show dev tools)
    var isAdmin: Bool {
        currentUser?.role == "admin"
    }

    // MARK: - Character
    var currentCharacter: Character? {
        didSet { trackExternalCurrencyChange(from: oldValue) }
    }
    var userCharacters: [Character] = []

    // MARK: - Navigation
    var authPath = NavigationPath()
    var mainPath = NavigationPath()
    /// Where the hero's screen leads back to (`openHero(from:)`).
    var heroPlace: HeroPlace = .city
    /// The tab the hero's screen opens on; it takes it and clears it.
    @ObservationIgnored var heroTabToOpen: HeroTab?
    /// Where the finished quest board leads back to (`openQuests(from:)`).
    var questsPlace: HeroPlace = .city
    /// Where a seal in the Book sends the hero: the world map rides there and clears it.
    var worldGoal: LorePlace?
    /// A page of the Book asked for from anywhere in the game (`MainRouterView`).
    var bookPage: LoreLink?
    /// Goes up when the Book takes the hero somewhere: a sheet it was opened from closes.
    var loreTravels = 0
    var pendingPushRoute: AppRoute?
    /// Code of a duel link the player opened; the hub asks about it (DuelLink.swift).
    var pendingDuelCode: String?

    // MARK: - Combat
    /// Set when a fight pushes CombatDetailView before its data exists;
    /// cleared by that screen's `onDisappear`. Lets the pusher tell "the
    /// player is still on the preparing screen" from "they backed out".
    @ObservationIgnored var combatScreenToken: UUID?
    var combatData: CombatData?
    var combatResult: CombatData?
    /// `combatResult` is a "pvp" fight whose gold and XP are not on the hero
    /// yet: a dice fight (`/pvp/match/complete`), not a classic one, whose
    /// `ArenaViewModel.applyResolveToCharacter` credits before the push. The
    /// result screen credits it optimistically and clears the flag.
    @ObservationIgnored var combatRewardsNeedCredit = false
    /// A dice fight whose `/pvp/match/complete` is still in flight. The result
    /// screen opens right after the killing blow on a provisional `combatResult`
    /// and fills the rewards in when the answer lands (latency pass 2026-12-17).
    var combatSettlingMatchId: String?
    /// The result on screen is that provisional one: the rewards are pending.
    var combatSettling: Bool {
        guard let id = combatSettlingMatchId else { return false }
        return combatResult?.matchId == id
    }
    var pendingLoot: [PendingLootItem] = []
    /// Fights finished since the session summary was last shown. The summary
    /// is on-demand; it opens by itself only when the player leaves combat
    /// after a series of `sessionSummaryAutoThreshold` fights.
    var fightsSinceSessionSummary = 0
    static let sessionSummaryAutoThreshold = 3

    /// Leave a combat result for the hub — via the session summary when the
    /// player has just played a series. Clears combat state either way.
    func leaveCombatToHub() {
        invalidateCache("quests")
        mainPath = NavigationPath()
        // Clear the fight only after the result screen has slid away:
        // clearing first re-rendered it as "Could not start the battle"
        // during the pop (QA 2026-12-20, B14). Skip if a new fight was
        // pushed in the meantime.
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.5) {
            guard self.mainPath.isEmpty else { return }
            self.combatData = nil
            self.combatResult = nil
        }
        guard fightsSinceSessionSummary >= Self.sessionSummaryAutoThreshold,
              let charId = currentCharacter?.id else { return }
        fightsSinceSessionSummary = 0
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionConstants.navigationDelay) {
            self.mainPath.append(AppRoute.sessionSummary(characterId: charId))
        }
    }
    var resolveResult: ResolveResult?

    // MARK: - Interactive Combat v1 Fallback
    //
    // When /pvp/match/start returns 404 (feature flag on client but endpoint
    // not deployed / rolled back on server), `InteractiveBattleView` sets
    // `interactiveCombatLocallyDisabled = true` for the rest of the session
    // and sets `pendingClassicFightOpponentId` so `ArenaDetailView` re-runs
    // `fight(opponentId:, forceClassic: true)` automatically.
    var interactiveCombatLocallyDisabled = false
    var pendingClassicFightOpponentId: String?
    /// Dice combat in Dungeon Rush: the settled room result, handed from the
    /// battle screen back to `DungeonRushViewModel` when the rush view reappears.
    var pendingRushFightResult: DungeonRushFightResponse?
    /// Dice combat in the Descent: the run after the duel was taken back,
    /// handed from the battle screen to `DescentViewModel` when it reappears.
    var pendingDescentResult: DescentActResponse?
    /// Dice combat against a dungeon boss: the settled match, handed from the
    /// battle screen back to `DungeonRoomViewModel` (victory / defeat overlay
    /// over the dungeon) instead of the arena-style result screen.
    var pendingDungeonBossResult: CombatData?

    // MARK: - Cache
    var cachedInventory: [Item]?
    /// The bag as a grid, as the last inventory answer had it. Nil: a plain list.
    var cachedBag: BagGrid?
    var cachedTypedQuests: [Quest]?
    var cachedDailyLogin: DailyLoginData?
    var cachedBonusClaimedToday = false
    /// Daily all-quests bonus amounts from GET /api/quests/daily (nil until
    /// a backend that sends them answers).
    var cachedDailyBonusReward: DailyBonusReward?

    // MARK: - Dungeon
    var selectedDungeonId: String?

    /// Boss the dungeon trail map asked the room to open on (index into the
    /// dungeon's bosses). Consumed once by `DungeonRoomViewModel.loadState()`.
    var requestedDungeonBossIndex: Int?

    /// Navigation depth of `DungeonTrailView` while it is on the stack, so
    /// the room popped back onto it keeps the dungeon ambience instead of
    /// switching to the hub's.
    var dungeonTrailDepth: Int?

    /// `LivingDungeonView` is on the stack. The dice table over it closes
    /// without a slide: it is dark on both sides.
    var isLivingDungeonOpen = false

    // MARK: - Shop
    var shopInitialTab: Int = 0
    /// The piece whose card the shop opens with (an empty slot's goal).
    var shopInitialItemId: String?

    // MARK: - FTUE
    var shouldCheckFTUE = false  // set true after first login to trigger tutorial check

    // MARK: - Scripted Tutorial (W2.D3)
    /// Rewards payload from the scripted tutorial fight, parked here so
    /// VictoryOverlayView can read it across the screen transition.
    /// Cleared when the player enters the hub.
    var tutorialRewards: TutorialRewardsPayload?
    /// Pending building unlocks queued from level up during tutorial — consumed
    /// by the hub via BuildingUnlockCeremony on first mount.
    var pendingBuildingUnlocks: [String] = []

    /// Pending dungeon unlocks (slugs) — enqueued by `DungeonRoomViewModel`
    /// when the player clears a dungeon and the next one in the sequence
    /// just became available. `OpenWorldView` lifts their mist.
    var pendingDungeonUnlocks: [String] = []

    // MARK: - UI State
    var isLoading = false
    var toasts: [ToastMessage] = []
    /// The locked place whose card is open (hub buildings, dungeons).
    var lockedPlace: LockedPlace?
    var dailyLoginCanClaim = false       // drives the hub widget badge
    var unreadMailCount = 0               // drives the inbox badge on hub

    // MARK: - Rank Up Ceremony
    //
    // Queued like everything else, which matters here: a fight that levels
    // the player up AND promotes them enqueues both, and they play one after
    // the other instead of landing on top of each other.
    var activeRankUp: RankUpData? {
        if case .rankUp(let data) = activeModal { return data }
        return nil
    }

    func presentRankUp(_ data: RankUpData) {
        enqueueModal(.rankUp(data))
    }

    func dismissRankUp() {
        guard activeModal?.kind == .rankUp else { return }
        dismissActiveModal()
    }

    // MARK: - Hero Forge Overlay (BUG-08)
    //
    // Root-level "Forging Your Hero..." loading overlay owned by HexboundApp.
    // Driven by OnboardingViewModel.createCharacter() — raised before the API
    // call, lowered after the destination screen (`.game` / `.characterSelect`)
    // has had a chance to mount its first frame. Lives at root so the loading
    // UI persists across the cross-fade between OnboardingDetailView and the
    // destination view, eliminating the black gap where the old inline overlay
    // used to disappear mid-transition.
    var isForgingHero = false

    // MARK: - Gate arrival (portal P2, 2026-12-19)
    //
    // The second half of ENTER: after the rift's flash the hero comes back out
    // of the light in his frame, lands, then flies into the hub's medallion as
    // the hub shows. Root-owned (`GateArrivalOverlay` in HexboundApp) so it
    // survives the characterSelect → game switch it hides. Set by
    // `CharacterSelectionView.primaryAction`, cleared by the overlay (or by
    // the hero select screen when entering fails).
    var gateArrival: GateArrival?
    /// The arena has shut the curtain on its cards: the duel being pushed opens on
    /// it closed. Whose curtain it was; nil = no curtain hangs yet. Taken (and
    /// cleared) by `InteractiveBattleRouteView`.
    @ObservationIgnored var shutDuelCurtain: CharacterOrigin?
    /// The hub medallion's frame in window space, reported by
    /// `UnifiedHeroWidget` (hub): where the arriving hero flies to. Not
    /// observed — the arrival reads it on every frame anyway.
    @ObservationIgnored var heroMedallionFrame: CGRect?

    // MARK: - Daily Login "shown today" (BUG-53)
    //
    // Persisted in UserDefaults by calendar day so auto-open survives every
    // `.task` re-fire path that exists — NavigationStack pop-back, hot reload,
    // multiple GameInitService calls, etc. The previous `hasAutoShownDailyLogin`
    // bool lived only in memory and was trivially bypassed by any code path
    // that bypassed `checkLogin()`.
    //
    // Decision rule: auto-open once per *local calendar day*. Manual taps on
    // the hub tile also mark "shown today" so a subsequent app relaunch on the
    // same day doesn't reopen automatically.
    private static let dailyLoginShownKey = "dailyLoginAutoShownDate"

    var dailyLoginShownToday: Bool {
        guard let date = UserDefaults.standard.object(forKey: Self.dailyLoginShownKey) as? Date else {
            return false
        }
        return Calendar.current.isDateInToday(date)
    }

    func markDailyLoginShownToday() {
        UserDefaults.standard.set(Date(), forKey: Self.dailyLoginShownKey)
    }

    /// Enqueue the Daily Login modal iff the server says a reward is claimable
    /// AND the player hasn't already been shown the modal today. Single source
    /// of truth for "should we open it?" logic — called from GameInitService
    /// after /game/init populates `cachedDailyLogin`.
    func maybeEnqueueDailyLogin() {
        guard let cached = cachedDailyLogin,
              cached.canClaim else {
            dailyLoginCanClaim = false
            return
        }
        dailyLoginCanClaim = true
        guard !dailyLoginShownToday else { return }
        // A hero who hasn't fought yet goes straight to the first fight — the
        // Tribute stays a badge on the Hub dock instead of the 1st full-screen
        // layer after hero creation (QA 2026-12-16: 5 layers before the Hub).
        if let hero = currentCharacter, hero.pvpWins + hero.pvpLosses == 0 { return }
        markDailyLoginShownToday()
        enqueueModal(.dailyLogin)
    }

    // MARK: - Milestone news (a rare drop, a cleared dungeon)

    /// A milestone goes out on the notification ribbon, like every other piece of
    /// news (it had a banner of its own until 2026-12-18).
    func showCelebration(_ type: CelebrationType, title: String, subtitle: String = "") {
        HapticManager.medium()
        showToast(title, subtitle: subtitle, type: type.toastType)
    }

    // MARK: - Notifications: what flies (coins to and from the wallet)

    /// The «Поток» and «Отказ» channels: coins in flight and the wallet's answers.
    /// The ribbon («Лента») is `showToast`.
    let currencyFlights = CurrencyFlightCenter()

    // MARK: - Push Deep Links

    func handlePushRoute(_ route: AppRoute) {
        if currentScreen == .game {
            mainPath.append(route)
        } else {
            pendingPushRoute = route
        }
    }

    func consumePendingPushRouteIfNeeded() {
        guard currentScreen == .game, let route = pendingPushRoute else { return }
        pendingPushRoute = nil
        mainPath.append(route)
    }

    // MARK: - Session Expired Modal
    var showSessionExpiredModal = false

    // MARK: - Claim Reward Modal (root-level)
    // Used by call sites that have no own VM (e.g. ActiveQuestBanner, Hub cards)
    // so they can surface a CLAIMED ceremony instead of a toast.
    //
    // Still assigned the same way — `appState.claimRewardConfig = cfg` to
    // present, `= nil` to dismiss — but it is backed by the modal queue now,
    // so it can no longer appear on top of a level-up. Screens that own a
    // view model keep their own `claimRewardConfig`; those are in-screen and
    // not part of this race.
    var claimRewardConfig: ClaimRewardConfig? {
        get {
            if case .claimReward(let config) = activeModal { return config }
            return nil
        }
        set {
            if let newValue {
                enqueueModal(.claimReward(newValue))
            } else if activeModal?.kind == .claimReward {
                dismissActiveModal()
            }
        }
    }

    /// Take back a root claim modal that was shown optimistically and then
    /// refused by the server — whether it is on screen or still queued.
    func withdrawClaimReward(_ config: ClaimRewardConfig) {
        if case .claimReward(let active) = activeModal, active == config {
            dismissActiveModal()
            return
        }
        modalQueue.removeAll { queued in
            if case .claimReward(let pending) = queued { return pending == config }
            return false
        }
    }

    /// Read by the root overlay chain in `HexboundApp`. Writes go through
    /// `enqueueModal(.dailyLogin)` / `dismissDailyLoginPopup()`; nothing
    /// outside AppState ever set this flag directly.
    var showDailyLoginPopup: Bool { activeModal?.kind == .dailyLogin }

    // MARK: - Level Up Modal
    var showLevelUpModal: Bool { activeModal?.kind == .levelUp }
    var levelUpNewLevel: Int = 0
    var levelUpStatPoints: Int = 0
    var levelUpPassivePoints: Int = 0
    /// What the level paid the account (levels 10, 12, 15…); nil when it paid nothing.
    var levelUpGift: LevelGift?

    func triggerLevelUpModal(
        newLevel: Int,
        statPoints: Int,
        passivePoints: Int = 0,
        previousLevel: Int? = nil
    ) {
        // An in-screen claim ceremony is playing (it lives outside the modal
        // queue). Park the level-up until it is dismissed, so the two never
        // stack — see `holdLevelUpForCeremony()`.
        if !levelUpHolds.isEmpty {
            heldLevelUp = HeldLevelUp(
                newLevel: max(newLevel, heldLevelUp?.newLevel ?? 0),
                statPoints: statPoints + (heldLevelUp?.statPoints ?? 0),
                passivePoints: passivePoints + (heldLevelUp?.passivePoints ?? 0),
                previousLevel: heldLevelUp?.previousLevel ?? previousLevel
            )
            return
        }
        levelUpNewLevel = newLevel
        levelUpStatPoints = statPoints
        levelUpPassivePoints = passivePoints
        // W2.D4 — enqueue building unlock ceremonies for every threshold
        // crossed between the old level and the new one. We use the character
        // cache's level as the "from" reference because server just returned
        // newLevel and the modal will reload character afterwards.
        let rawFromLevel = previousLevel ?? (currentCharacter?.level ?? (newLevel - 1))
        let fromLevel = min(rawFromLevel, newLevel - 1)
        enqueueBuildingUnlocks(fromLevel: fromLevel, toLevel: newLevel)
        levelUpGift = nil
        enqueueModal(.levelUp)
        Task { await loadLevelGift(fromLevel: fromLevel, toLevel: newLevel) }
    }

    /// 1,000 gold and 20 gems of level 10 used to land in the purse without a word
    /// (QA 2026-12-28). Asked for here, because every way to a level comes through here.
    private func loadLevelGift(fromLevel: Int, toLevel: Int) async {
        guard toLevel >= LevelGift.firstLevel, let heroId = currentCharacter?.id else { return }
        let answer: LevelGift.Answer? = try? await APIClient.shared.get(
            APIEndpoints.milestones,
            params: ["character_id": heroId, "from_level": "\(fromLevel)"]
        )
        guard let gift = answer?.justPaid, gift.gold > 0 || gift.gems > 0,
              currentCharacter?.id == heroId, levelUpNewLevel == toLevel else { return }
        withAnimation(MotionConstants.smooth) { levelUpGift = gift }
    }

    /// W2.D4 — queue building unlock ceremonies for any threshold crossed
    /// between `fromLevel` (exclusive) and `toLevel` (inclusive), deduped
    /// against already-pending. Lv 12 now crosses two thresholds at once
    /// (guild hall + black market), which the queue already handles.
    func enqueueBuildingUnlocks(fromLevel: Int, toLevel: Int) {
        guard toLevel > fromLevel else { return }
        var newUnlocks: [String] = []
        for lvl in (fromLevel + 1)...toLevel {
            // The Descent does not open by itself: Gretta's quest opens it (`FaceDoorQuest`).
            let ids = BuildingUnlockConfig.buildingsUnlocking(at: lvl).filter { $0 != "dungeon" }
            for id in ids where !pendingBuildingUnlocks.contains(id) && !newUnlocks.contains(id) {
                newUnlocks.append(id)
            }
        }
        if !newUnlocks.isEmpty {
            pendingBuildingUnlocks.append(contentsOf: newUnlocks)
        }
    }

    func dismissLevelUpModal() {
        guard activeModal?.kind == .levelUp else { return }
        dismissActiveModal()
    }

    func dismissDailyLoginPopup() {
        guard activeModal?.kind == .dailyLogin else { return }
        dismissActiveModal()
    }

    // MARK: - Optimistic rewards (latency pass 2026-10-15)
    //
    // Claim flows used to build the CLAIMED modal only after the server
    // answered (~1 s on a phone network). Rewards whose amounts the client
    // already knows (quest / achievement / battle-pass / login / mail /
    // gold-mine payouts are all deterministic) are now credited and shown on
    // the tap; the server's absolute totals reconcile on success, and a
    // failure subtracts exactly what was added and dismisses the modal.

    /// What an optimistic change added (or, signed, spent), so it can be
    /// taken back exactly — subtracting deltas, not restoring a snapshot,
    /// keeps any other change made in the meantime.
    struct RewardCredit {
        let gold: Int
        let gems: Int
        let xp: Int
        /// Per-currency generations when the delta was applied.
        let goldGeneration: Int
        let gemsGeneration: Int
        let xpGeneration: Int
        /// Hero the delta was applied to — a revert never touches another.
        let characterId: String?
        let isNone: Bool
        static let none = RewardCredit(
            gold: 0, gems: 0, xp: 0,
            goldGeneration: 0, gemsGeneration: 0, xpGeneration: 0,
            characterId: nil,
            isNone: true
        )
    }

    // Per-currency generations. Bumped whenever gold / gems / xp on
    // `currentCharacter` change by any path OTHER than an optimistic delta
    // (server totals, sells, minigames, refills, a character reload…).
    // Such a write may have replaced the value with server truth, which
    // never contains an unconfirmed optimistic delta — so subtracting that
    // delta on failure could double-subtract. In that case the revert pulls
    // the character from the server instead of doing arithmetic.
    @ObservationIgnored private var goldGeneration = 0
    @ObservationIgnored private var gemsGeneration = 0
    @ObservationIgnored private var xpGeneration = 0
    @ObservationIgnored private var isApplyingOptimisticDelta = false

    private func trackExternalCurrencyChange(from old: Character?) {
        guard !isApplyingOptimisticDelta,
              let old, let new = currentCharacter, old.id == new.id else { return }
        if old.gold != new.gold { goldGeneration &+= 1 }
        if old.gems != new.gems { gemsGeneration &+= 1 }
        if old.experience != new.experience || old.level != new.level { xpGeneration &+= 1 }
    }

    /// Explicit marker for server-absolute writes — covers the case where
    /// the server total happens to equal the value on screen (no change for
    /// `trackExternalCurrencyChange` to see).
    func noteAuthoritativeCurrencyWrite(gold: Bool = true, gems: Bool = true, xp: Bool = true) {
        if gold { goldGeneration &+= 1 }
        if gems { gemsGeneration &+= 1 }
        if xp { xpGeneration &+= 1 }
    }

    /// Credit a reward on the tap (amounts clamped to ≥ 0).
    @discardableResult
    func creditRewardOptimistically(gold: Int, gems: Int, xp: Int) -> RewardCredit {
        applyOptimisticCurrencyDelta(gold: max(0, gold), gems: max(0, gems), xp: max(0, xp))
    }

    /// Signed variant — a purchase passes negative amounts.
    @discardableResult
    func applyOptimisticCurrencyDelta(gold: Int, gems: Int, xp: Int = 0) -> RewardCredit {
        guard var char = currentCharacter else { return .none }
        let credit = RewardCredit(
            gold: gold, gems: gems, xp: xp,
            goldGeneration: goldGeneration,
            gemsGeneration: gemsGeneration,
            xpGeneration: xpGeneration,
            characterId: char.id,
            isNone: false
        )
        char.gold = max(0, char.gold + credit.gold)
        char.gems = max(0, (char.gems ?? 0) + credit.gems)
        char.experience = max(0, (char.experience ?? 0) + credit.xp)
        isApplyingOptimisticDelta = true
        currentCharacter = char
        isApplyingOptimisticDelta = false
        return credit
    }

    /// Take back an optimistic delta the server refused. Per currency: if
    /// nothing else has written it since, subtract exactly the delta;
    /// otherwise the on-screen value may already be server truth, so the
    /// character is re-fetched instead (silently, never blocking).
    func revertRewardCredit(_ credit: RewardCredit) {
        guard !credit.isNone, var char = currentCharacter,
              char.id == credit.characterId else { return }
        var needsServerTruth = false

        if credit.gold != 0 {
            if credit.goldGeneration == goldGeneration {
                char.gold = max(0, char.gold - credit.gold)
            } else {
                needsServerTruth = true
            }
        }
        if credit.gems != 0 {
            if credit.gemsGeneration == gemsGeneration {
                char.gems = max(0, (char.gems ?? 0) - credit.gems)
            } else {
                needsServerTruth = true
            }
        }
        if credit.xp != 0 {
            if credit.xpGeneration == xpGeneration {
                char.experience = max(0, (char.experience ?? 0) - credit.xp)
            } else {
                needsServerTruth = true
            }
        }

        isApplyingOptimisticDelta = true
        currentCharacter = char
        isApplyingOptimisticDelta = false

        if needsServerTruth {
            let characterService = CharacterService(appState: self)
            Task { await characterService.refreshCharacterSilently() }
        }
    }

    // MARK: Level-up hold for in-screen ceremonies

    /// Gold and gems a level pays once per account (backend `milestones.ts`).
    struct LevelGift: Decodable, Equatable {
        let gold: Int
        let gems: Int

        /// No level below it pays anything.
        static let firstLevel = 10

        struct Answer: Decodable { let justPaid: LevelGift? }
    }

    private struct HeldLevelUp {
        let newLevel: Int
        let statPoints: Int
        let passivePoints: Int
        let previousLevel: Int?
    }

    private var levelUpHolds: Set<UUID> = []
    private var heldLevelUp: HeldLevelUp?

    /// Call when an in-screen ceremony (per-screen `claimRewardModal`) opens
    /// before the server has answered. A level-up reported by that answer
    /// waits for `releaseLevelUpHold(_:)` instead of landing on top of the
    /// ceremony. Each hold self-expires after 15 s, so a lost release can
    /// never swallow a level-up.
    @discardableResult
    func holdLevelUpForCeremony() -> UUID {
        let token = UUID()
        levelUpHolds.insert(token)
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(15))
            self?.releaseLevelUpHold(token)
        }
        return token
    }

    func releaseLevelUpHold(_ token: UUID) {
        guard levelUpHolds.remove(token) != nil else { return }
        guard levelUpHolds.isEmpty, let held = heldLevelUp else { return }
        heldLevelUp = nil
        triggerLevelUpModal(
            newLevel: held.newLevel,
            statPoints: held.statPoints,
            passivePoints: held.passivePoints,
            previousLevel: held.previousLevel
        )
    }

    // MARK: - Modal Queue (prevents overlapping modals)
    //
    // One root ceremony at a time. Until 2026-10-14 the queue knew only
    // two of them and decided whether it was busy with the expression
    // `!showLevelUpModal && !showDailyLoginPopup`, written out twice. The
    // boss reveal and the root claim-reward modal had their own stored
    // flags and never consulted it, so either could mount on top of a
    // level-up — two dimmed backdrops and two cards, with the one
    // underneath unreachable.

    enum ModalType {
        case dailyLogin
        case levelUp
        case claimReward(ClaimRewardConfig)
        case rankUp(RankUpData)
        /// The gift for binding a guest's hero, or the wall after it.
        case bindHero

        /// The case without its payload. Both payloads carry closures, so
        /// `ModalType` cannot be `Equatable`; comparing kinds is what the
        /// queue actually needs.
        enum Kind { case dailyLogin, levelUp, claimReward, rankUp, bindHero }

        var kind: Kind {
            switch self {
            case .dailyLogin: .dailyLogin
            case .levelUp: .levelUp
            case .claimReward: .claimReward
            case .rankUp: .rankUp
            case .bindHero: .bindHero
            }
        }

        /// Whether the music steps out while this is on screen. The rank-up
        /// takes the room; a level-up or a claimed reward is
        /// routine and plays over the track like everything else.
        var ducksMusic: Bool {
            switch kind {
            case .rankUp: true
            case .dailyLogin, .levelUp, .claimReward, .bindHero: false
            }
        }

        /// True for the ceremonies that say the same thing every time, so a
        /// second enqueue is the same modal and can be dropped. A second
        /// claimed reward or a second rank is not — each carries its own
        /// payload and has to be shown.
        var isIdempotent: Bool {
            switch kind {
            case .dailyLogin, .levelUp, .bindHero: true
            case .claimReward, .rankUp: false
            }
        }
    }

    /// The ceremony on screen right now, or nil. The single source of truth
    /// for "is a root modal up?".
    var activeModal: ModalType?
    var modalQueue: [ModalType] = []

    func enqueueModal(_ modal: ModalType) {
        if modal.isIdempotent {
            guard activeModal?.kind != modal.kind else { return }
            guard !modalQueue.contains(where: { $0.kind == modal.kind }) else { return }
        }
        modalQueue.append(modal)
        if activeModal == nil {
            presentNextModal()
        }
    }

    func presentNextModal() {
        guard activeModal == nil, !modalQueue.isEmpty else { return }

        let next = modalQueue.removeFirst()
        if next.ducksMusic {
            AudioManager.shared.duckBGM(for: .ceremony)
        }
        switch next.kind {
        case .levelUp:
            HapticManager.rankUp()
            withAnimation(MotionConstants.dramatic) { activeModal = next }
        case .dailyLogin, .bindHero:
            HapticManager.medium()
            withAnimation(MotionConstants.spring) { activeModal = next }
        case .claimReward:
            withAnimation(MotionConstants.snappy) { activeModal = next }
        case .rankUp:
            HapticManager.rankUp()
            withAnimation(MotionConstants.dramatic) { activeModal = next }
        }
    }

    /// Dismiss whatever is on screen and hand over to the next in line after
    /// a beat, so two transitions never overlap.
    func dismissActiveModal() {
        guard let closing = activeModal else { return }
        if closing.ducksMusic {
            AudioManager.shared.restoreBGM(for: .ceremony)
        }
        withAnimation(.easeOut(duration: MotionConstants.overlayFade)) {
            activeModal = nil
        }
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(400))
            self?.presentNextModal()
        }
    }

    // MARK: - Methods

    /// Reload character data from the server (e.g. after gold/XP changes)
    func reloadCharacter() async {
        let charService = CharacterService(appState: self)
        await charService.loadCharacter()
    }

    /// Apply server-authoritative reward / progression values to the cached
    /// character so HUD-level state updates immediately after a claim.
    @discardableResult
    func applyAuthoritativeRewardState(
        gold: Int? = nil,
        gems: Int? = nil,
        xp: Int? = nil,
        leveledUp: Bool? = nil,
        newLevel: Int? = nil,
        statPointsAwarded: Int? = nil,
        passivePointsAwarded: Int? = nil,
        previousLevel: Int? = nil
    ) -> Bool {
        guard var char = currentCharacter else { return false }
        noteAuthoritativeCurrencyWrite(gold: gold != nil, gems: gems != nil, xp: xp != nil || leveledUp == true)

        let levelBefore = previousLevel ?? char.level

        if let gold {
            char.gold = gold
        }
        if let gems {
            char.gems = gems
        }
        if let xp {
            char.experience = xp
        }

        let didLevelUp = leveledUp == true && newLevel != nil

        if didLevelUp, let newLevel {
            char.level = newLevel
        }
        if didLevelUp, let statPointsAwarded, statPointsAwarded > 0 {
            char.statPoints = (char.statPoints ?? 0) + statPointsAwarded
        }
        if didLevelUp, let passivePointsAwarded, passivePointsAwarded > 0 {
            char.passivePointsAvailable = (char.passivePointsAvailable ?? 0) + passivePointsAwarded
        }

        currentCharacter = char

        if didLevelUp, let newLevel {
            triggerLevelUpModal(
                newLevel: newLevel,
                statPoints: statPointsAwarded ?? 0,
                passivePoints: passivePointsAwarded ?? 0,
                previousLevel: levelBefore
            )
        }

        return didLevelUp
    }

    func showToast(_ title: String, subtitle: String = "", type: ToastType = .info, actionLabel: String? = nil, action: (() -> Void)? = nil) {
        // Deduplicate: if a toast with the same (title + type + subtitle) already exists, reset its timer
        if let existingIndex = toasts.firstIndex(where: { $0.title == title && $0.type == type && $0.subtitle == subtitle }) {
            // Remove old toast and re-add with fresh timer (resets auto-dismiss)
            toasts.remove(at: existingIndex)
            let toast = ToastMessage(title: title, subtitle: subtitle, type: type, actionLabel: actionLabel, action: action)
            toasts.append(toast)
            scheduleToastDismissal(toast, duration: action != nil ? 5 : 3)
            return
        }

        let toast = ToastMessage(title: title, subtitle: subtitle, type: type, actionLabel: actionLabel, action: action)

        // Limit: max 1 visible toast — new one replaces old one
        if !toasts.isEmpty {
            toasts.removeAll()
        }
        toasts.append(toast)
        scheduleToastDismissal(toast, duration: action != nil ? 5 : 3)
    }

    func dismissToast(_ id: UUID) {
        toasts.removeAll { $0.id == id }
    }

    private func scheduleToastDismissal(_ toast: ToastMessage, duration: Double) {
        Task { [weak self] in
            try? await Task.sleep(for: .seconds(duration))
            self?.toasts.removeAll { $0.id == toast.id }
        }
    }

    /// Show session expired as a blocking modal instead of a dismissable toast.
    /// Call this from the 401 handler instead of showing a toast.
    func triggerSessionExpired() {
        // Dismiss any existing toasts — session expired takes priority
        toasts.removeAll()
        withAnimation(MotionConstants.spring) {
            showSessionExpiredModal = true
        }
    }

    func dismissSessionExpiredAndLogout() {
        withAnimation(.easeOut(duration: MotionConstants.overlayFade)) {
            showSessionExpiredModal = false
        }
        // A guest comes back by "Continue"; an account has to sign in.
        opensSignIn = !isGuest
        logout()
    }

    /// Switch back to character selection screen (from Settings or after character creation)
    func switchToCharacterSelect() {
        currentCharacter = nil
        // A held level-up belongs to the hero being left.
        levelUpHolds.removeAll()
        heldLevelUp = nil
        // Per-hero caches: the next hero must not flash these.
        cachedInventory = nil
        cachedBag = nil
        cachedTypedQuests = nil
        cachedDailyLogin = nil
        cachedBonusClaimedToday = false
        mainPath = NavigationPath()
        currentScreen = .characterSelect
    }

    /// A real account has just signed in: show its heroes at the gate.
    /// A guest signs in from the gate itself, so `currentScreen` doesn't change
    /// and its `didSet` never drops the login screen: it stayed up over the
    /// account's heroes (Art, 2026-12-25).
    func enterGateAfterSignIn() {
        let alreadyAtGate = currentScreen == .characterSelect
        switchToCharacterSelect()
        // Only here: from the title the pop would show under the cross-fade.
        if alreadyAtGate { authPath = NavigationPath() }
    }

    func logout() {
        if let hero = currentCharacter ?? userCharacters.max(by: { $0.level < $1.level }) {
            LastHero.remember(hero, isGuest: isGuest)
        }
        ChestStore.shared.forget()
        currentScreen = .auth
        isGuest = false
        guestBind = nil
        currentCharacter = nil
        userCharacters = []
        currentUser = nil
        ObservabilityService.setUser(id: nil)
        combatData = nil
        combatResult = nil
        pendingLoot = []
        pendingDungeonBossResult = nil
        pendingRushFightResult = nil
        pendingDescentResult = nil
        resolveResult = nil
        cachedInventory = nil
        cachedBag = nil
        cachedTypedQuests = nil
        cachedDailyLogin = nil
        cachedBonusClaimedToday = false
        // A logout mid-ceremony would otherwise leave the music ducked
        // with nothing left to restore it.
        AudioManager.shared.restoreBGM(for: .ceremony)
        activeModal = nil
        modalQueue.removeAll()
        levelUpHolds.removeAll()
        heldLevelUp = nil
        UserDefaults.standard.removeObject(forKey: Self.dailyLoginShownKey)
        IntroFilm.forget()
        dailyLoginCanClaim = false
        authPath = NavigationPath()
        mainPath = NavigationPath()
        // A purchase made before the next account's /game/init must not carry
        // this account's token: the server would refuse it as ACCOUNT_MISMATCH
        // after Apple has charged.
        StoreKitService.shared.appAccountToken = nil
        StoreKitService.shared.onCredited = nil
        KeychainManager.shared.clearAll()
        // An explicit sign-out: no silent guest restore on the next launch.
        KeychainManager.shared.setGuestOnDevice(false)
    }

    func invalidateCache(_ key: String) {
        switch key {
        case "inventory": cachedInventory = nil
        case "quests": cachedTypedQuests = nil
        case "daily_login": cachedDailyLogin = nil
        // The hero carries the account wallet: after a purchase the shop
        // asks for this, and it used to fall through to `default`, so the
        // player saw the old gem count until the next fight or relaunch.
        case "character":
            Task { await CharacterService(appState: self).refreshCharacterSilently() }
        default: break
        }
    }
}

// MARK: - Toast

struct ToastMessage: Identifiable {
    let id = UUID()
    let title: String
    let subtitle: String
    let type: ToastType
    var actionLabel: String? = nil
    var action: (() -> Void)? = nil
}

// MARK: - Milestones

/// What kind of milestone `showCelebration` announces.
enum CelebrationType {
    case achievement
    case levelUp
    case rankUp
    case questComplete
    case rareDrop
    case dungeonClear

    /// The ribbon it goes out on.
    var toastType: ToastType {
        switch self {
        case .achievement: .achievement
        case .levelUp: .levelUp
        case .rankUp: .rankUp
        case .questComplete: .quest
        case .rareDrop: .reward
        case .dungeonClear: .quest
        }
    }
}

enum ToastType {
    case achievement, levelUp, rankUp, quest, reward, success, info, error

    var color: Color {
        switch self {
        case .achievement: DarkFantasyTheme.toastAchievement
        case .levelUp: DarkFantasyTheme.toastLevelUp
        case .rankUp: DarkFantasyTheme.toastRankUp
        case .quest: DarkFantasyTheme.toastQuest
        case .reward: DarkFantasyTheme.toastReward
        case .success: DarkFantasyTheme.success
        case .info: DarkFantasyTheme.toastInfo
        case .error: DarkFantasyTheme.toastError
        }
    }

    /// SF Symbol icon for each toast type — replaces the 8px colored dot for better a11y (color + icon + text)
    var icon: String {
        switch self {
        case .achievement: "trophy.fill"
        case .levelUp: "arrow.up.circle.fill"
        case .rankUp: "crown.fill"
        case .quest: "scroll.fill"
        case .reward: "gift.fill"
        case .success: "checkmark.circle.fill"
        case .info: "info.circle.fill"
        case .error: "exclamationmark.triangle.fill"
        }
    }
}
