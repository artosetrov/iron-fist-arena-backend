import SwiftUI

@MainActor @Observable
final class ArenaViewModel {
    private let appState: AppState
    private let cache: GameDataCache
    private let pvpService: PvPService
    private let characterService: CharacterService
    private let battlePreloader: BattlePreloader

    // Tab
    var selectedTab = 0

    // Data
    var opponents: [Opponent] = []
    var revengeList: [RevengeEntry] = []
    var history: [MatchHistory] = []

    // Opponent deck (2026-12-16): every opponent the server sent sits in one
    // swipe deck; `deckOpponentId` is the card in the middle. The stat
    // comparison is a drawer the player opens on demand.
    var deckOpponentId: String?
    var showComparison = false

    // Loading
    var isLoadingOpponents = false
    var isLoadingRevenge = false
    var isLoadingHistory = false
    var fightingOpponentId: String?
    var isRefreshing = false
    private var tabLoadTask: Task<Void, Never>?

    // Equipment / Loadout
    var equippedItems: [Item] = []

    init(appState: AppState, cache: GameDataCache) {
        self.appState = appState
        self.cache = cache
        self.pvpService = PvPService(appState: appState)
        self.characterService = CharacterService(appState: appState)
        self.battlePreloader = BattlePreloader(appState: appState)
    }

    // MARK: - Character helpers

    var character: Character? { appState.currentCharacter }
    var pvpRating: Int { character?.pvpRating ?? 1000 }
    var playerLevel: Int { character?.level ?? 1 }
    /// Gear score is server-computed; not returned in Character model yet
    var playerGearScore: Int { 0 }
    var rank: PvPRank { PvPLadder.current.rank(for: pvpRating) }
    /// Number of free PvP fights USED today (0..freePvpPerDayLimit)
    var freePvpUsed: Int { character?.freePvpToday ?? 0 }
    /// Daily free PvP limit — source: `/api/game/init` (cache.gameConfig), fallback `AppConstants`.
    var freePvpPerDayLimit: Int { cache.gameConfig?.freePvpPerDay ?? AppConstants.freePvpPerDay }
    /// Number of free PvP fights still REMAINING today
    var freePvpRemaining: Int { freePvpPerDayLimit - freePvpUsed }
    var hasFreePvp: Bool { freePvpUsed < freePvpPerDayLimit }
    var firstWinToday: Bool { character?.firstWinToday ?? false }
    var currentStamina: Int { character?.currentStamina ?? 0 }
    var maxStamina: Int { character?.maxStamina ?? 180 }

    var canFight: Bool {
        // Match backend threshold: 30% of maxHp — use potions to heal
        let hpPct = character?.hpPercentage ?? 1.0
        let hpOK = hpPct >= 0.30
        #if DEBUG
        if let c = character {
            print("[HP-SYNC] canFight: hp=\(c.currentHp)/\(c.maxHp) (\(Int(hpPct * 100))%), hpOK=\(hpOK), stamina=\(currentStamina)")
        }
        #endif
        return hpOK && (hasFreePvp || currentStamina >= AppConstants.pvpStaminaCost)
    }

    var staminaCost: Int {
        hasFreePvp ? 0 : AppConstants.pvpStaminaCost
    }

    // MARK: - Display helpers

    /// The opponent in the middle of the deck (the one FIGHT attacks).
    var deckOpponent: Opponent? {
        opponents.first(where: { $0.id == deckOpponentId }) ?? opponents.first
    }

    /// Puts a set on the table. A new one is read from its first card, also when the
    /// last rival is in it again: he kept the choice from another place in the deck,
    /// and FIGHT went for him under somebody else's portrait (QA 2026-12-29).
    private func deal(_ set: [Opponent]) {
        let isNewSet = set.map(\.id) != opponents.map(\.id)
        opponents = set
        if isNewSet || !set.contains(where: { $0.id == deckOpponentId }) {
            deckOpponentId = set.first?.id
        }
    }

    func toggleComparison() {
        guard deckOpponent != nil else { return }
        showComparison.toggle()
    }

    // MARK: - Load Data

    func loadOpponents() async {
        // Serve cached opponents instantly, then refresh in background
        if let cached = cache.staleOpponents() {
            deal(cached)
        } else {
            isLoadingOpponents = true
        }
        let result = await pvpService.getOpponents()
        isLoadingOpponents = false
        // `getOpponents()` returns [] on failure. Don't let a failed refresh
        // wipe (and cache) a list the player is looking at.
        guard !result.isEmpty || opponents.isEmpty else { return }
        deal(result)
        cache.cacheOpponents(result)

        // Preload battle data for top opponents so Fight tap is instant
        preloadBattleData(for: result)
    }

    /// True when Fight goes to the dice match screen (/pvp/match/start),
    /// which never consumes a /pvp/prepare ticket.
    private var usesInteractiveCombat: Bool {
        !appState.interactiveCombatLocallyDisabled && cache.interactiveCombatEnabled
    }

    /// Preloads /pvp/prepare data for up to 3 opponents in background.
    /// When user taps Fight, BattlePreloader returns from cache instantly.
    ///
    /// Latency pass (2026-10-15): skipped in dice mode. Those tickets were
    /// never used, cost 3 POSTs per arena visit, and ate the 10/min
    /// /pvp/prepare rate limit that revenge fights also need.
    private func preloadBattleData(for opponents: [Opponent]) {
        guard !usesInteractiveCombat else { return }
        guard let _ = appState.currentCharacter?.id else { return }
        for opponent in opponents.prefix(3) {
            Task(priority: .background) {
                _ = await battlePreloader.prepare(opponentId: opponent.id, showErrors: false)
            }
        }
    }

    func loadRevenge() async {
        // Serve cached revenge instantly
        if let cached = cache.staleRevenge() {
            revengeList = cached
        } else {
            isLoadingRevenge = true
        }
        let result = await pvpService.getRevengeList()
        revengeList = result
        cache.cacheRevenge(result)
        isLoadingRevenge = false
    }

    func loadHistory() async {
        // Serve cached history instantly
        if let cached = cache.staleHistory() {
            history = cached
        } else {
            isLoadingHistory = true
        }
        let result = await pvpService.getHistory()
        history = result
        cache.cacheHistory(result)
        isLoadingHistory = false
    }

    func loadAll() async {
        // Parallel load all tabs — no waterfall
        async let opponentsTask: () = loadOpponents()
        async let revengeTask: () = loadRevenge()
        async let historyTask: () = loadHistory()
        _ = await (opponentsTask, revengeTask, historyTask)
    }

    func loadTabData() {
        tabLoadTask?.cancel()
        tabLoadTask = Task {
            guard !Task.isCancelled else { return }
            switch selectedTab {
            case 0: await loadOpponents()
            case 1: await loadRevenge()
            case 2: await loadHistory()
            default: break
            }
        }
    }

    // MARK: - Fight (Instant Battle Flow)

    /// Clear the previous fight and push the combat screen immediately.
    /// Returns a token that stays valid only while that screen is on top
    /// (CombatDetailView clears it on disappear).
    private func pushCombatScreen() -> UUID {
        appState.combatData = nil
        appState.combatResult = nil
        appState.resolveResult = nil
        appState.pendingLoot = []
        appState.mainPath.append(AppRoute.combat)
        let token = UUID()
        appState.combatScreenToken = token
        return token
    }

    /// Is the preparing combat screen from `pushCombatScreen()` still up?
    private func isCombatScreenShowing(_ token: UUID) -> Bool {
        appState.combatScreenToken == token
    }

    /// Pop the preparing screen after a failed prepare — only if it is still
    /// the one on top (never something the player navigated to since).
    private func popCombatScreen(ifShowing token: UUID) {
        guard isCombatScreenShowing(token), !appState.mainPath.isEmpty else { return }
        appState.combatScreenToken = nil
        appState.mainPath.removeLast()
    }

    /// Says why a fight can't open and returns true. Asked before the arena's
    /// opening plays, so the show never ends in a refusal.
    func refusesFight() -> Bool {
        // Kill switch — mirrors the server-side check in /pvp/match/start.
        if !cache.isKillSwitchOn("pvp_enabled") {
            appState.showToast(tr("Arena closed", "Арена закрыта"), subtitle: tr("Back soon — try a dungeon meanwhile", "Скоро откроется. Сходи пока в подземелье"), type: .info)
            return true
        }

        // Client-side stamina pre-check: avoid "Preparing..." spinner
        // when we already know the fight will fail due to low stamina.
        //
        // A free fight costs no stamina on the server (`pvp/prepare` and
        // `pvp/match/start` both skip the gate while free fights remain), so
        // the check applies only once today's free fights are used. Before
        // this guard, a player at zero stamina with free fights banked was
        // shown a one-tap 50-gem refill for something the server would have
        // given them for free.
        let staminaCost = cache.gameConfig?.pvpStaminaCost ?? 10
        if !hasFreePvp && (appState.currentCharacter?.currentStamina ?? 0) < staminaCost {
            CharacterService.showOutOfStamina(appState: appState)
            return true
        }
        return false
    }

    /// `isCut`: the duel is simply there, with no slide (the arena's opening
    /// has already drawn the curtain, and the duel opens on it).
    func fight(opponentId: String, forceClassic: Bool = false, isCut: Bool = false) async {
        if refusesFight() { return }
        AnalyticsService.shared.track(.pvpFightStart, ["bot": .bool(opponentId.hasPrefix("npc_"))])

        // Interactive Combat v1 routing — when server flag is on
        // (INTERACTIVE_COMBAT_V1 → `cache.interactiveCombatEnabled`, on until
        // a /game/init says otherwise), route
        // the Fight button to the new match-lifecycle screen. Classic flow stays
        // as-is when the flag is off. VM self-handles /match/start; if it returns
        // 404 (rolled-back endpoint), `InteractiveBattleView` flips
        // `appState.interactiveCombatLocallyDisabled = true` and re-runs this
        // method with `forceClassic: true`, which skips the check below.
        if !forceClassic,
           !appState.interactiveCombatLocallyDisabled,
           cache.interactiveCombatEnabled,
           let char = appState.currentCharacter,
           let opponent = opponents.first(where: { $0.id == opponentId }) {
            showComparison = false
            // NPC bots (first 3 onboarding fights) live outside the characters
            // table — server forks on this flag and reads stats from the bot
            // generator instead of a DB row.
            let opponentType: InteractiveOpponentType =
                opponent.id.hasPrefix("npc_") ? .bot : .pvp
            // FIGHT is disabled while fightingOpponentId is set. The dice path
            // never set it, so a fast double tap pushed two battle screens
            // and started two matches. Hold it through the push transition.
            guard fightingOpponentId == nil else { return }
            fightingOpponentId = opponentId
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(800))
                if self?.fightingOpponentId == opponentId { self?.fightingOpponentId = nil }
            }
            var push = Transaction()
            push.disablesAnimations = isCut
            appState.shutDuelCurtain = isCut ? FighterProfile(opponent: opponent).race : nil
            withTransaction(push) {
                appState.mainPath.append(AppRoute.interactiveBattle(
                    characterId: char.id,
                    opponentId: opponent.id,
                    attackerMaxHp: char.maxHp,
                    defenderMaxHp: opponent.maxHp,
                    opponentType: opponentType
                ))
            }
            return
        }

        fightingOpponentId = opponentId
        showComparison = false

        // Classic fallback after the dice screen 404'd: that screen is still
        // popping. Let the pop finish so the two transitions don't collide
        // (the prepare round trip used to separate them).
        if forceClassic {
            try? await Task.sleep(for: .milliseconds(350))
        }

        // Latency pass (2026-10-15): the combat screen is pushed on tap and
        // shows its "preparing" state while /pvp/prepare runs (or resolves
        // instantly from the preload cache). It used to be pushed only after
        // the round trip, leaving 0.3–1 s with the sheet gone and no feedback.
        let combatToken = pushCombatScreen()

        // 1. Prepare battle (get seed + stats from server)
        //    If a background preload is already in-flight, this awaits it.
        //    BattlePreloader shows specific error toasts (e.g. "Not enough stamina").
        guard let prepareData = await battlePreloader.prepare(opponentId: opponentId) else {
            fightingOpponentId = nil
            // BattlePreloader already showed specific error toast — no duplicate needed
            popCombatScreen(ifShowing: combatToken)
            return
        }

        // 2. Sync HP/stamina from server prepare response to client cache.
        //    Fixes stale "full HP" display when server has partial HP from previous fight.
        if var char = appState.currentCharacter {
            if let serverHp = prepareData.serverCurrentHp {
                char.currentHp = serverHp
            }
            char.currentStamina = prepareData.staminaInfo.current
            appState.currentCharacter = char
        }

        fightingOpponentId = nil
        await battlePreloader.invalidatePreparedBattle(opponentId: opponentId)

        // The player backed out of the preparing screen (timeout → back):
        // don't resolve a fight they never saw.
        guard isCombatScreenShowing(combatToken) else { return }

        // 3. Run client-side combat simulation (instant, deterministic)
        let combatData = battlePreloader.simulateCombat(prepareData: prepareData)

        // 4. Deliver combat data — CombatDetailView (already on screen in its
        //    preparing state) picks it up via onChange(of: combatData).
        appState.combatData = combatData

        // 5. Resolve on server asynchronously (fire-and-forget)
        let winnerId = combatData.result.winnerId ?? ""
        let seed = prepareData.battleSeed
        Task {
            let result = await battlePreloader.resolve(
                opponentId: opponentId,
                battleTicketId: prepareData.battleTicketId,
                battleSeed: seed,
                clientWinnerId: winnerId
            )
            appState.resolveResult = result
            applyResolveToCharacter(result)
        }
    }

    func revenge(revengeId: String) async {
        // Dice duel (2026-12-20, Art: "везде должен быть новый бой с 3d
        // кубиками"): a revenge is fought on the dice board like any arena
        // fight. /pvp/match/start spends the entry when the duel opens. The
        // classic path below is the fallback when dice combat is off.
        if !appState.interactiveCombatLocallyDisabled,
           cache.interactiveCombatEnabled,
           let char = appState.currentCharacter,
           let entry = revengeList.first(where: { $0.id == revengeId }) {
            if !cache.isKillSwitchOn("pvp_enabled") {
                appState.showToast(tr("Arena closed", "Арена закрыта"), subtitle: tr("Back soon — try a dungeon meanwhile", "Скоро откроется. Сходи пока в подземелье"), type: .info)
                return
            }
            // A revenge never uses a free fight: it always costs stamina.
            let staminaCost = cache.gameConfig?.pvpStaminaCost ?? 10
            if char.currentStamina < staminaCost {
                CharacterService.showOutOfStamina(appState: appState)
                return
            }
            // One duel per tap (same guard as fight()).
            guard fightingOpponentId == nil else { return }
            fightingOpponentId = revengeId
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .milliseconds(800))
                if self?.fightingOpponentId == revengeId { self?.fightingOpponentId = nil }
            }
            AnalyticsService.shared.track(.pvpFightStart, ["bot": .bool(false)])
            // Spent once the duel opens; the arena reloads the list when it
            // shows again, which puts it back if the duel never started.
            revengeList.removeAll { $0.id == revengeId }
            cache.cacheRevenge(revengeList)
            appState.mainPath.append(AppRoute.interactiveBattle(
                characterId: char.id,
                opponentId: entry.attackerId,
                attackerMaxHp: char.maxHp,
                // Placeholder until /match/start sends the rival's real HP.
                defenderMaxHp: char.maxHp,
                opponentType: .pvp,
                revengeId: revengeId,
                rival: DuelRivalHint(name: entry.attackerName, level: entry.attackerLevel,
                                     characterClass: entry.attackerClass, avatar: nil)
            ))
            return
        }

        fightingOpponentId = revengeId

        // Push first; the combat screen shows "preparing" during the round
        // trip (see fight()).
        let combatToken = pushCombatScreen()

        // 1. Prepare battle (server validates revenge entry + returns seed + stats)
        //    BattlePreloader shows specific error toasts.
        guard let prepareData = await battlePreloader.prepare(revengeId: revengeId) else {
            fightingOpponentId = nil
            // BattlePreloader already showed specific error toast — no duplicate needed
            popCombatScreen(ifShowing: combatToken)
            return
        }

        // 2. Sync HP/stamina from server prepare response to client cache.
        if var char = appState.currentCharacter {
            if let serverHp = prepareData.serverCurrentHp {
                char.currentHp = serverHp
            }
            char.currentStamina = prepareData.staminaInfo.current
            appState.currentCharacter = char
        }

        fightingOpponentId = nil
        await battlePreloader.invalidatePreparedBattle(revengeId: revengeId)

        // Backed out of the preparing screen — don't resolve an unseen fight.
        guard isCombatScreenShowing(combatToken) else { return }

        // 3. Run client-side combat simulation (instant, deterministic)
        let combatData = battlePreloader.simulateCombat(prepareData: prepareData)

        // 4. Deliver combat data to the already-visible combat screen
        appState.combatData = combatData

        // 7. Resolve on server asynchronously (fire-and-forget)
        let winnerId = combatData.result.winnerId ?? ""
        let seed = prepareData.battleSeed
        let opponentId = prepareData.enemyStats.id
        Task {
            let result = await battlePreloader.resolve(
                opponentId: opponentId,
                battleTicketId: prepareData.battleTicketId,
                battleSeed: seed,
                clientWinnerId: winnerId,
                revengeId: revengeId
            )
            appState.resolveResult = result
            applyResolveToCharacter(result)
        }
    }

    /// Apply resolve data to character immediately so UI reflects server-verified state.
    /// Uses a single write-back to avoid @Observable re-entrant exclusive-access violations
    /// (Character is a struct, so repeated `?.prop = value` creates overlapping modify accesses).
    private func applyResolveToCharacter(_ result: ResolveResult?) {
        guard let result else { return }
        guard var char = appState.currentCharacter else { return }

        #if DEBUG
        print("[HP-SYNC] applyResolve: before=\(char.currentHp)/\(char.maxHp), server hpCurrent=\(String(describing: result.hpCurrent))")
        #endif

        // Stamina
        char.currentStamina = result.staminaCurrent
        char.maxStamina = result.staminaMax

        // HP — always sync from server post-combat value (including 0 after death)
        // Previously skipped when hpCurrent == 0, causing stale "full HP" display after losses
        if let hp = result.hpCurrent {
            char.currentHp = hp
            #if DEBUG
            print("[HP-SYNC] applyResolve: updated HP to \(hp)/\(char.maxHp)")
            #endif
        }

        // Gold & XP
        char.gold += result.goldReward
        char.experience = (char.experience ?? 0) + result.xpReward

        // PvP rating
        char.pvpRating += result.ratingChange

        // Win/loss counters
        let isWin = result.serverWinnerId == char.id
        if isWin {
            char.pvpWins += 1
            char.pvpWinStreak = (char.pvpWinStreak ?? 0) + 1
            char.pvpLossStreak = 0
        } else {
            char.pvpLosses += 1
            char.pvpLossStreak = (char.pvpLossStreak ?? 0) + 1
            char.pvpWinStreak = 0
        }

        // Single write-back — triggers one @Observable notification
        appState.currentCharacter = char

        // FTUE: mark first battle complete
        TutorialManager.shared.completeFTUEObjective(.firstBattle)

        // Store loot for display
        if !result.loot.isEmpty {
            appState.pendingLoot = result.loot
        }

        // Notify about broken equipment
        let brokenItems = result.durabilityDegraded.filter {
            $0.durabilityAfter == 0 && $0.durabilityBefore > 0
        }
        for item in brokenItems {
            appState.showToast(tr("\(item.name) broke!", "\(item.name.tr): сломано!"), subtitle: tr("Visit blacksmith to repair", "Почини у кузнеца"), type: .error)
        }

        // Invalidate caches that depend on character state
        cache.invalidateOpponents()
    }

    // MARK: - Refresh

    func refreshOpponents() async {
        guard !isRefreshing else { return }
        isRefreshing = true

        // The deck already shows every opponent the server sent, so a refresh
        // always asks for a fresh set and starts again at the first card.
        showComparison = false
        cache.invalidateOpponents()
        await battlePreloader.invalidateCache()
        async let opponentRefresh: Void = loadOpponents()
        async let charRefresh: Void = characterService.loadCharacter()
        _ = await (opponentRefresh, charRefresh)
        deckOpponentId = opponents.first?.id

        isRefreshing = false
    }
}
