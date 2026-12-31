import SwiftUI

@MainActor @Observable
final class DungeonRoomViewModel {
    let appState: AppState
    private let service: DungeonService
    private let characterService: CharacterService

    // Dungeon data
    var dungeon: DungeonInfo?
    var defeatedCount = 0      // How many bosses beaten on this lap (0–10)
    var selectedBossIndex = 0  // Which boss detail card is shown

    // Run state
    var runId = ""
    /// Whom the open run stands before, where that is known (a free lap turns it).
    private var runFloor: Int?
    var isFighting = false
    var isLoading = false
    var errorMessage: String?

    // Victory overlay
    var showVictory = false
    /// The place of the boss who has just fallen, 1…10.
    private(set) var lastSlainPlace: Int?
    var victoryGold = 0
    var victoryXP = 0
    /// Why it is less than usual; nil when it was paid in full.
    var victoryXPNote: String?
    var victoryItems: [CombatLootItem] = []
    /// Where the reward lies in his room: the living world opens it by hand.
    var victoryRoom: DungeonRoomLoot?
    /// HP fraction after battle (0.0–1.0) for star rating. nil if unknown.
    var hpFractionAfterBattle: Double?
    /// Whether this fight levelled the hero up. Consumed by `DungeonVictoryView`
    /// to run the arena-style XP bar fill + LEVEL UP! flash animation and
    /// defer `triggerLevelUpModal` until the bar finishes filling.
    var victoryLeveledUp = false
    var victoryNewLevel: Int?
    var victoryStatPointsAwarded: Int = 0
    var victoryPassivePointsAwarded: Int = 0

    // Defeat overlay
    var showDefeat = false
    var defeatTotalGold = 0
    var defeatTotalXP = 0
    var defeatFloorsCleared = 0

    // Boss unlock ceremony — shown AFTER the victory screen is dismissed,
    // when defeating a boss unlocks the next one in the dungeon. Same
    // reveal animation as building unlocks on the hub.
    var pendingBossUnlock: BossInfo?

    // XP bar: snapshot taken just before fight to detect level-up
    var preFightLevel: Int = 0
    var preFightXP: Int = 0
    var preFightXPProgress: Double = 0

    private let cache: GameDataCache

    init(appState: AppState, cache: GameDataCache) {
        self.appState = appState
        self.cache = cache
        self.service = DungeonService(appState: appState)
        self.characterService = CharacterService(appState: appState)
    }

    /// Resolve dungeon list: cached server data → fallback hardcoded
    private var allDungeons: [DungeonInfo] {
        // A list past its five minutes still beats the built-in one: that has
        // no drops, and no dungeon after the third.
        cache.dungeonList.isEmpty ? DungeonInfo.fallback : cache.dungeonList
    }

    // MARK: - Computed

    /// The hero picks whom to fight: this dungeon is walked again.
    var picksBoss: Bool { lap?.picksBoss == true }

    /// Who is slain, as places 1…10.
    var slainPlaces: Set<Int> {
        if picksBoss, let lap { return lap.slainPlaces }
        return defeatedCount > 0 ? Set(1...defeatedCount) : []
    }

    /// The next boss; on a free lap the first one alive.
    var currentBossIndex: Int {
        if picksBoss, let dungeon {
            let slain = slainPlaces
            return dungeon.bosses.indices.first { !slain.contains($0 + 1) } ?? dungeon.totalBosses - 1
        }
        return min(defeatedCount, (dungeon?.totalBosses ?? 10) - 1)
    }

    var currentBoss: BossInfo? {
        guard let dungeon, currentBossIndex < dungeon.bosses.count else { return nil }
        return dungeon.bosses[currentBossIndex]
    }

    var selectedBoss: BossInfo? {
        guard let dungeon, selectedBossIndex < dungeon.bosses.count else { return nil }
        return dungeon.bosses[selectedBossIndex]
    }

    var isDungeonComplete: Bool {
        guard let dungeon else { return false }
        return defeatedCount >= dungeon.totalBosses
    }

    var stamina: Int { appState.currentCharacter?.currentStamina ?? 0 }
    var maxStamina: Int { appState.currentCharacter?.maxStamina ?? 180 }

    func bossState(at index: Int) -> BossState {
        if picksBoss { return slainPlaces.contains(index + 1) ? .defeated : .current }
        if index < defeatedCount { return .defeated }
        if index == defeatedCount { return .current }
        return .locked
    }

    /// A run is open (or being opened): its price is paid.
    var hasActiveRun: Bool { !runId.isEmpty || runStartTask != nil }

    /// Energy the next fight takes: the run, unless it is open, and from the
    /// second lap on the boss himself.
    var fightCost: Int {
        (hasActiveRun ? 0 : dungeon?.energyCost ?? DungeonInfo.defaultRunCost) + (lap?.bossStamina ?? 0)
    }

    var canFightSelectedBoss: Bool {
        guard dungeon != nil else { return false }
        let state = bossState(at: selectedBossIndex)
        return state == .current && stamina >= fightCost
    }

    var progressFraction: Double {
        guard let dungeon, dungeon.totalBosses > 0 else { return 0 }
        return Double(defeatedCount) / Double(dungeon.totalBosses)
    }

    private static func pendingLootItem(_ item: CombatLootItem) -> PendingLootItem {
        PendingLootItem(item)
    }

    // MARK: - Load State

    func loadState() async {
        errorMessage = nil

        // The trail map can open the room on a specific boss; take the
        // request once so a later reload snaps back to the current boss.
        let requestedIndex = appState.requestedDungeonBossIndex
        appState.requestedDungeonBossIndex = nil

        // ── Cache-first: resolve dungeon immediately from local data ──
        // The dungeon list is already in GameDataCache / fallback. No need to wait for network.
        let selectedId = appState.selectedDungeonId
        if let selectedId, dungeon?.id != selectedId {
            dungeon = allDungeons.first { $0.id == selectedId }
            // Past the three starters, dungeons live only on the server. When
            // the list isn't warm yet, fetch it rather than fall back to
            // Training Camp (that put the wrong bosses on screen).
            if dungeon == nil {
                isLoading = true
                if let serverList = await service.listDungeons(), !serverList.isEmpty {
                    cache.cacheDungeonList(serverList)
                    dungeon = serverList.first { $0.id == selectedId }
                }
                isLoading = false
                guard dungeon != nil else {
                    errorMessage = tr("Couldn't load this dungeon. Check your connection and try again.", "Подземелье не загрузилось. Проверь связь и попробуй ещё раз.")
                    return
                }
            }
        }
        // Show default dungeon instantly if nothing selected yet
        if dungeon == nil {
            dungeon = DungeonInfo.trainingCamp
        }
        // Cache-first progress too: wins are written to the shared map, so
        // the right boss is up before the server answers.
        if let id = dungeon?.id, let cached = cache.dungeonLaps[id]?.slain ?? cache.dungeonProgress[id] {
            defeatedCount = max(defeatedCount, cached)
        }
        snapSelection(requested: requestedIndex) // snap immediately

        // ── Background refresh: fetch active run + saved progress from server ──
        // Only show spinner if we truly have zero dungeon data (first-ever open)
        isLoading = false // always keep UI interactive; API runs in background

        // The three starters are built into the app, so nothing above asks the
        // server for them: without this their cards have no drops.
        let needsDrops = cache.cachedDungeonList() == nil
        async let served: [DungeonInfo]? = needsDrops ? service.listDungeons() : nil
        async let progress = service.getProgress()
        if let list = await served, !list.isEmpty {
            cache.cacheDungeonList(list)
            if let id = dungeon?.id { dungeon = list.first { $0.id == id } ?? dungeon }
        }
        let snapshot = await progress

        guard snapshot != nil else {
            // Non-blocking error — dungeon is already shown from cache
            if dungeon == nil {
                errorMessage = tr("Failed to load dungeon data. Check your connection and try again.", "Подземелье не загрузилось. Проверь связь и попробуй ещё раз.")
            }
            return
        }

        // Apply selected dungeon from server data if we didn't have one
        if let selectedId, dungeon?.id != selectedId {
            dungeon = allDungeons.first { $0.id == selectedId } ?? dungeon
        }

        // Check for active run
        if let run = snapshot?.activeRun {
            let runDungeonId = run.dungeonId
            runId = run.id
            let floor = run.currentFloor
            runFloor = floor

            // If we didn't have a selected dungeon, use the run's dungeon
            if dungeon == nil, !runDungeonId.isEmpty {
                dungeon = allDungeons.first { $0.id == runDungeonId }
            }

            // If run's dungeon matches our selected dungeon, use its floor
            if runDungeonId == dungeon?.id {
                defeatedCount = max(floor - 1, 0)
            } else {
                // Run is for a different dungeon — ignore it
                runId = ""
            }
        }

        if let laps = snapshot?.laps { cache.cacheDungeonLaps(laps) }
        if let finds = snapshot?.finds { cache.cacheDungeonFinds(finds) }

        // Load saved progress for our dungeon
        if let d = dungeon, let lap = cache.dungeonLaps[d.id], snapshot?.laps != nil {
            // The server knows this very lap: another phone may have begun a new one.
            defeatedCount = lap.slain
        } else if let progress = snapshot?.progress,
           let d = dungeon,
           let defeated = progress[d.id] {
            // Use saved progress if greater than what active run says
            defeatedCount = max(defeatedCount, defeated)
        }

        // Default dungeon if nothing resolved
        if dungeon == nil {
            dungeon = DungeonInfo.trainingCamp
            defeatedCount = 0
        }

        // Re-snap after fresh data arrives
        snapSelection(requested: requestedIndex)
        if let serverProgress = snapshot?.progress {
            storeProgress(serverProgress)
        }
        // The living world plays its waking; the old screens are simply awake.
        if !opensTableInTheDark, lap?.wakesFreely() == true { _ = await wake(.free) }
    }

    // MARK: - Walking it again

    /// This time through the dungeon. nil: never entered, or an older server.
    var lap: DungeonLap? { dungeon.flatMap { cache.dungeonLaps[$0.id] } }

    private(set) var isWaking = false

    func wakeOffer() async -> DungeonWakeOffer? {
        #if DEBUG
        if Self.standInRun != nil, let id = dungeon?.id { return LivingPreviewView.offer(of: id) }
        #endif
        guard let id = dungeon?.id, let offer = await service.wakeOffer(dungeonId: id) else { return nil }
        cache.updateDungeonLap(offer.lap)
        return offer
    }

    /// Everyone in a cleared dungeon stands up again. True when they do.
    func wake(_ pay: DungeonWakePay) async -> Bool {
        guard let id = dungeon?.id, !isWaking else { return false }
        isWaking = true
        defer { isWaking = false }
        do {
            #if DEBUG
            let isStandIn = Self.standInRun != nil
            let answer = isStandIn ? LivingPreviewView.answer(of: id) : try await service.wake(dungeonId: id, pay: pay)
            #else
            let answer = try await service.wake(dungeonId: id, pay: pay)
            #endif
            if var hero = appState.currentCharacter {
                hero.gold = answer.gold
                hero.gems = answer.gems
                appState.currentCharacter = hero
            }
            cache.updateDungeonLap(answer.lap)
            if let things = answer.things { cache.updateDungeonFinds(id, things) }
            // A finished lap closed its run. One woken with some left alive may
            // still have it open: it is paid for.
            if isDungeonComplete { runId = "" }
            runFloor = nil
            defeatedCount = answer.lap.slain
            selectedBossIndex = currentBossIndex
            // A new lap raises the chances: the cards say what the wake sheet said.
            Task {
                guard let list = await service.listDungeons() else { return }
                cache.cacheDungeonList(list)
                dungeon = list.first { $0.id == id } ?? dungeon
            }
            return true
        } catch {
            // The free one comes by itself: the player has not asked for anything.
            guard pay != .free else { return false }
            HapticManager.error()
            if error.localizedDescription.lowercased().contains("not enough") {
                appState.showToast(tr("Not enough \(pay.rawValue)", "Не хватает: \(pay.rawValue.tr)"), type: .error, actionLabel: tr("Get More", "Взять ещё")) { [weak appState] in
                    appState?.mainPath.append(AppRoute.currencyPurchase(initialTab: pay == .gems ? 1 : 0))
                }
            } else {
                appState.showToast(tr("They would not wake", "Они не проснулись"), subtitle: error.localizedDescription, type: .error)
            }
            return false
        }
    }

    // MARK: - Hidden things

    /// What still lies at the ten places; empty from an older server.
    var finds: [String?] { dungeon.flatMap { cache.dungeonFinds[$0.id] } ?? [] }

    /// Picks up the thing hidden at a place. nil when it could not be taken: it
    /// lies there again.
    func pickUp(at place: Int) async -> DungeonFindResponse? {
        guard let id = dungeon?.id, let kind = finds[safe: place - 1] ?? nil else { return nil }
        // Gone at the tap. Only this place is written back, others may be on their way.
        mark(nil, at: place, in: id)
        do {
            #if DEBUG
            let isStandIn = Self.standInRun != nil
            let answer = isStandIn ? LivingPreviewView.found(kind) : try await service.find(dungeonId: id, place: place)
            #else
            let answer = try await service.find(dungeonId: id, place: place)
            #endif
            if var hero = appState.currentCharacter {
                hero.gold = answer.gold
                hero.gems = answer.gems
                appState.currentCharacter = hero
            }
            return answer
        } catch let error as APIError {
            // Taken already on another phone: nothing to put back, nothing to say.
            if case .clientError(409, _, _) = error { return nil }
            mark(kind, at: place, in: id)
        } catch {
            mark(kind, at: place, in: id)
        }
        appState.showToast(tr("It slipped out of your fingers", "Выскользнуло из пальцев"), subtitle: tr("Check the connection and try again", "Проверь связь и попробуй ещё раз"), type: .error)
        return nil
    }

    private func mark(_ kind: String?, at place: Int, in id: String) {
        guard var things = cache.dungeonFinds[id], things.indices.contains(place - 1) else { return }
        things[place - 1] = kind
        cache.updateDungeonFinds(id, things)
    }

    /// Put the requested boss on the stage when it is open to the player,
    /// otherwise the current one.
    private func snapSelection(requested: Int?) {
        if let requested, let dungeon, dungeon.bosses.indices.contains(requested),
           picksBoss || requested <= currentBossIndex {
            selectedBossIndex = requested
        } else {
            selectedBossIndex = currentBossIndex
        }
    }

    /// After a fresh fetch: share the server's progress map, with this
    /// dungeon's count (which may include an open run) folded in, so the
    /// trail map and the overland map show it without another fetch.
    private func storeProgress(_ serverProgress: [String: Int]) {
        var progress = serverProgress
        if let id = dungeon?.id {
            progress[id] = max(progress[id] ?? 0, defeatedCount)
        }
        cache.cacheDungeonProgress(progress)
    }

    // MARK: - Fight

    /// Set by the living world: his room goes dark before the dice table opens,
    /// so the table is simply there, without a slide.
    var opensTableInTheDark = false

    /// Health and energy for the next fight. When one is short, says so with the
    /// way out, and the answer is no.
    func isFit() -> Bool {
        // The server refuses a fight under 30% HP. Soft client check (HP may
        // lag a regen tick) so the player gets a potion, not a dead intro.
        if let char = appState.currentCharacter,
           char.currentHp < Int((Double(char.maxHp) * 0.3).rounded(.up)) {
            HapticManager.error()
            appState.showToast(
                tr("Not enough health", "Мало здоровья"),
                subtitle: tr("Heal to 30% HP to fight", "Подлечись до 30% здоровья, чтобы драться"),
                type: .error,
                actionLabel: tr("Use potion", "Выпить зелье")
            ) {
                Task { await self.useHealthPotion() }
            }
            return false
        }
        guard stamina >= fightCost else {
            HapticManager.error()
            CharacterService.showOutOfStamina(appState: appState)
            return false
        }
        return true
    }

    func useHealthPotion() async {
        // Straight from the tutorial into a dungeon the bag isn't loaded yet;
        // "Use potion" silently did nothing (QA 2026-12-16). Load it first.
        if appState.cachedInventory == nil {
            _ = await InventoryService(appState: appState).loadInventory()
        }
        guard var items = appState.cachedInventory else {
            appState.showToast(tr("Couldn't open your bag", "Сумка не открылась"), subtitle: tr("Check connection and try again", "Проверь связь и попробуй ещё раз"), type: .error)
            return
        }
        guard let potion = items.first(where: { $0.consumableType?.contains("health_potion") == true }) else {
            appState.showToast(tr("No health potions available", "Зелий здоровья нет"), type: .error)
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
        // No success toast — haptic provides feedback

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

    /// In-flight run start kicked off by `prewarmRunIfNeeded()`.
    private var runStartTask: Task<Void, Never>?

    /// Latency pass (2026-10-15): start the dungeon run while the BOSS FIGHT
    /// slam plays, so `fight()` finds a `runId` instead of paying that round
    /// trip after the animation. Safe to call repeatedly.
    func prewarmRunIfNeeded() {
        guard needsStart, runStartTask == nil, canFightSelectedBoss else { return }
        runStartTask = Task { [weak self] in
            guard let self else { return }
            await self.startRunIfNeeded()
            self.runStartTask = nil
        }
    }

    #if DEBUG
    /// A run without a server, for `LivingPreviewView`.
    static var standInRun: String?
    #endif

    /// No run yet, or on a free lap an open one that may stand before somebody else.
    private var needsStart: Bool { runId.isEmpty || (picksBoss && runFloor != selectedBossIndex + 1) }

    private func startRunIfNeeded() async {
        guard needsStart else { return }
        #if DEBUG
        if let run = Self.standInRun {
            runId = run
            runFloor = selectedBossIndex + 1
            return
        }
        print("[DUNGEON-COMBAT] no runId, starting new run for dungeon=\(dungeon?.id ?? "nil")")
        #endif
        let isNew = runId.isEmpty
        let startResult = await service.start(dungeonId: dungeon?.id ?? "", difficulty: "normal",
                                              floor: picksBoss ? selectedBossIndex + 1 : nil)
        if let result = startResult {
            runId = result.runId
            runFloor = result.currentFloor
            guard isNew else { return }
            AnalyticsService.shared.track(.dungeonRunStart, ["dungeon": .string(dungeon?.id ?? "")])
        }
    }

    func fight() async {
        guard !isFighting else { return } // prevent double-tap
        guard canFightSelectedBoss else {
            appState.showToast(tr("Can't start this fight", "Этот бой не начать"), subtitle: tr("Check your stamina and try again", "Проверь выносливость и попробуй ещё раз"), type: .error)
            return
        }
        isFighting = true
        // Capture XP snapshot before fight to detect level-up on victory screen
        preFightLevel = appState.currentCharacter?.level ?? 0
        preFightXP = appState.currentCharacter?.experience ?? 0
        preFightXPProgress = appState.currentCharacter?.xpPercentage ?? 0

        #if DEBUG
        print("[DUNGEON-COMBAT] fight(): hp=\(appState.currentCharacter?.currentHp ?? -1)/\(appState.currentCharacter?.maxHp ?? -1), stamina=\(stamina), bossIdx=\(selectedBossIndex)")
        #endif

        // Start a run if we don't have one — usually already done by
        // `prewarmRunIfNeeded()` during the slam; await it if still in flight.
        if let pending = runStartTask {
            await pending.value
        }
        await startRunIfNeeded()

        guard !needsStart else {
            isFighting = false
            // `DungeonService.start` has said why, with the way out on its ribbon; a second
            // ribbon here covered both a second later (QA 2026-12-29).
            return
        }

        // Interactive Combat v1 — when the feature is on, route the dungeon
        // boss through the match-lifecycle screen so the player picks stances
        // round by round. Server extends /pvp/match/start to load the boss
        // from the active DungeonRun and advance the floor on victory.
        if !appState.interactiveCombatLocallyDisabled,
           cache.interactiveCombatEnabled,
           let char = appState.currentCharacter,
           let boss = selectedBoss {
            isFighting = false
            let bossMaxHp = boss.hp > 0 ? boss.hp : char.maxHp
            var push = Transaction()
            push.disablesAnimations = opensTableInTheDark
            withTransaction(push) {
                appState.mainPath.append(AppRoute.interactiveBattle(
                    characterId: char.id,
                    opponentId: EnemyPortraitResolver.opponentId(for: boss),
                    attackerMaxHp: char.maxHp,
                    defenderMaxHp: bossMaxHp,
                    opponentType: .dungeonBoss,
                    dungeonRunId: runId
                ))
            }
            return
        }

        #if DEBUG
        print("[DUNGEON-COMBAT] fight(): calling service.fight(runId: \(runId))")
        #endif

        let result = await service.fight(runId: runId)
        isFighting = false
        guard let result else {
            #if DEBUG
            print("[DUNGEON-COMBAT] fight(): service.fight returned nil")
            #endif
            return
        }

        #if DEBUG
        print("[DUNGEON-COMBAT] fight(): hasPlayer=true, turns=\(result.combatLog.count), victory=\(result.victory)")
        #endif

        // Store loot
        let lootItems = result.loot ?? []
        appState.pendingLoot = lootItems.map(Self.pendingLootItem)

        // Try to navigate to combat animation
        let combatData = result.combatData
        if !combatData.combatLog.isEmpty {
            #if DEBUG
            print("[DUNGEON-COMBAT] fight(): typed combatData OK — navigating to combat screen")
            #endif
            appState.combatData = combatData
            // Store pending result to apply after combat animation
            pendingFightResult = result
            appState.mainPath.append(AppRoute.combat)
        } else {
            #if DEBUG
            print("[DUNGEON-COMBAT] fight(): empty combat log — applying result directly (no combat animation)")
            #endif
            // No animation — apply directly
            applyFightResult(result)
        }
    }

    var pendingFightResult: DungeonFightResponse?

    func applyPendingResult() {
        // Dice combat hands its settled match over through AppState.
        if let data = appState.pendingDungeonBossResult {
            appState.pendingDungeonBossResult = nil
            applyDiceResult(data)
            return
        }
        guard let result = pendingFightResult else { return }
        pendingFightResult = nil
        applyFightResult(result)
    }

    /// Dice combat (`/pvp/match/complete` for a dungeon boss) → the same
    /// victory / defeat overlays as the classic dungeon fight.
    private func applyDiceResult(_ data: CombatData) {
        appState.fightsSinceSessionSummary += 1
        let res = data.result
        let postFightHp = data.postCombatHp?.player

        if res.isWin {
            let hpFraction: Double? = postFightHp.map {
                Double($0) / Double(max(data.player.maxHp, 1))
            }
            applyVictory(
                gold: data.rewards?.gold ?? res.goldReward ?? 0,
                xp: data.rewards?.xp ?? res.xpReward ?? 0,
                items: data.loot ?? [],
                leveledUp: res.leveledUp ?? false,
                newLevel: res.newLevel,
                statPoints: res.statPointsAwarded ?? 3,
                passivePoints: res.passivePointsAwarded ?? 0,
                hpFraction: hpFraction,
                postFightHp: postFightHp,
                serverFloorCleared: data.dungeon?.floorCleared,
                serverDungeonComplete: data.dungeon?.dungeonComplete ?? false,
                room: data.dungeon?.room,
                xpNote: data.dungeon?.trainingDr?.note
            )
        } else {
            // Defeat — the server deleted the run; saved progress stays.
            runId = ""
            runFloor = nil
            if let postFightHp, var char = appState.currentCharacter {
                char.currentHp = postFightHp
                appState.currentCharacter = char
            }
            defeatTotalGold = 0
            defeatTotalXP = 0
            defeatFloorsCleared = defeatedCount
            showDefeat = true
            Task { [characterService] in
                await characterService.loadCharacter()
            }
        }
    }

    /// Shared by the classic and the dice fight: fill the victory overlay,
    /// update the hero optimistically, advance the dungeon.
    private func applyVictory(gold: Int,
                              xp: Int,
                              items: [CombatLootItem],
                              leveledUp: Bool,
                              newLevel: Int?,
                              statPoints: Int,
                              passivePoints: Int,
                              hpFraction: Double?,
                              postFightHp: Int? = nil,
                              serverFloorCleared: Int? = nil,
                              serverDungeonComplete: Bool,
                              room: DungeonRoomLoot? = nil,
                              xpNote: String? = nil) {
        victoryGold = gold
        victoryXP = xp
        victoryXPNote = xpNote
        victoryItems = items
        victoryRoom = room

        // Level-up metadata — consumed by DungeonVictoryView to animate the
        // XP bar and trigger the level-up modal in sync with the bar
        // finishing its fill (mirrors arena/pvp flow).
        victoryLeveledUp = leveledUp
        victoryNewLevel = newLevel
        victoryStatPointsAwarded = leveledUp ? statPoints : 0
        victoryPassivePointsAwarded = leveledUp ? passivePoints : 0

        // HP fraction for the star rating; fall back to the hero's HP.
        if let hpFraction {
            hpFractionAfterBattle = hpFraction
        } else if let char = appState.currentCharacter {
            hpFractionAfterBattle = Double(char.currentHp) / Double(max(char.maxHp, 1))
        }

        // Optimistic character update so DungeonVictoryView can snapshot
        // the XP transition. Single write-back (struct) to avoid @Observable
        // re-entrant exclusive-access violations. Background loadCharacter()
        // below reconciles against authoritative server state afterwards.
        if var char = appState.currentCharacter {
            if let postFightHp {
                char.currentHp = postFightHp
            }
            if victoryXP > 0 {
                char.experience = (char.experience ?? 0) + victoryXP
            }
            if victoryGold > 0 {
                char.gold += victoryGold
            }
            if let gems = room?.gems, gems > 0 {
                char.gems = (char.gems ?? 0) + gems
            }
            if leveledUp, let newLvl = newLevel {
                let prevXpNeeded = Self.xpNeededForLevel(newLvl - 1)
                char.level = newLvl
                let totalXp = char.experience ?? 0
                if totalXp >= prevXpNeeded {
                    char.experience = totalXp - prevXpNeeded
                }
                if statPoints > 0 {
                    char.statPoints = (char.statPoints ?? 0) + statPoints
                }
                if passivePoints > 0 {
                    char.passivePointsAvailable = (char.passivePointsAvailable ?? 0) + passivePoints
                }
            }
            appState.currentCharacter = char
        }

        // The server's cleared floor is the new defeated count; fall back to
        // counting locally (classic fight responses don't carry it).
        let floor = serverFloorCleared.flatMap { $0 > 0 ? $0 : nil } ?? (picksBoss ? selectedBossIndex : defeatedCount) + 1
        lastSlainPlace = floor
        // The run goes on to somebody the server picks.
        runFloor = nil
        // On a free lap the floor is not the count.
        let freeLap = picksBoss ? lap?.afterWin(floor: floor, isCleared: serverDungeonComplete) : nil
        defeatedCount = freeLap?.slain ?? floor
        // The trail map shows the win the moment the player walks back.
        if let id = dungeon?.id {
            cache.updateDungeonProgress(id, defeated: defeatedCount)
            let before = lap ?? room.map {
                DungeonLap(dungeonId: id, lap: $0.lap, slain: 0, isAsleep: false, wakesFree: false, wakesAt: nil, paidWakeUsed: false)
            }
            if let next = freeLap ?? before?.afterWin(floor: floor, isCleared: isDungeonComplete || serverDungeonComplete) {
                cache.updateDungeonLap(next)
            }
        }
        showVictory = true
        // A level closes the gap to every boss still ahead: their doors are asked anew.
        if leveledUp { Task { await reloadDoors() } }

        // Celebrate epic+ drops; common/uncommon show on the victory screen.
        // In the living world they are still shut in his grave and his chest.
        if room == nil || !opensTableInTheDark, let first = victoryItems.first {
            let rarity = first.rarity ?? "common"
            let rarityEnum = ItemRarity(rawValue: rarity) ?? .common
            if rarityEnum == .epic || rarityEnum == .legendary {
                let subtitle = victoryItems.count > 1 ? tr("+\(victoryItems.count - 1) more!", "и ещё +\(victoryItems.count - 1)!") : tr("Rare drop!", "Редкая добыча!")
                appState.showCelebration(.rareDrop, title: "\(rarity.capitalized) \(first.displayName)", subtitle: subtitle)
            }
        }

        // Gate of Trials, seal III asks for floor 1, not the whole dungeon: any
        // boss beaten counts (QA 2026-12-21; it waited for all ten floors).
        TutorialManager.shared.completeFTUEObjective(.exploreDungeon)
        if isDungeonComplete || serverDungeonComplete {
            runId = ""
        }

        // Refresh character data (gold, xp, level may have changed).
        // The level-up modal waits for DungeonVictoryView's XP bar.
        Task { [characterService] in
            await characterService.loadCharacter()
        }
    }

    private func applyFightResult(_ result: DungeonFightResponse) {
        let won = result.victory

        if won {
            applyVictory(
                gold: result.rewards?.gold ?? result.result.goldReward ?? 0,
                xp: result.rewards?.xp ?? result.result.xpReward ?? 0,
                items: result.loot ?? [],
                leveledUp: result.result.leveledUp ?? false,
                newLevel: result.result.newLevel,
                statPoints: result.result.statPointsAwarded ?? 3,
                passivePoints: result.result.passivePointsAwarded ?? 0,
                hpFraction: result.playerHpPercent ?? result.rewards?.hpPercent,
                serverDungeonComplete: result.dungeonComplete ?? false
            )
        } else {
            // Defeat — run is deleted server-side
            runId = ""

            // Extract total progress earned during the run
            defeatTotalGold = result.rewards?.gold ?? 0
            defeatTotalXP = result.rewards?.xp ?? 0
            defeatFloorsCleared = result.rewards?.floorsCleared ?? 0

            showDefeat = true
            HapticManager.error()

            // Refresh character data (HP, stamina may have changed)
            Task { [characterService] in
                await characterService.loadCharacter()
            }
        }
    }

    // MARK: - Victory Actions

    private func reloadDoors() async {
        guard let id = dungeon?.id, let list = await service.listDungeons() else { return }
        cache.cacheDungeonList(list)
        dungeon = list.first { $0.id == id } ?? dungeon
    }

    func dismissVictory() {
        showVictory = false
        if isDungeonComplete {
            // Go back to dungeon select
            celebrateClear()
            // Queue a "next dungeon unsealed" ceremony on the dungeon map,
            // if the player's clear unlocked the following dungeon in the
            // sequence. Played by `OpenWorldView`.
            queueNextDungeonUnlockIfAny()
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
        } else {
            // Select next boss
            selectedBossIndex = currentBossIndex
            queueBossUnlockIfAny()
        }
    }

    func celebrateClear() {
        appState.showCelebration(.dungeonClear, title: tr("Dungeon Complete!", "Подземелье пройдено!"), subtitle: tr("All bosses defeated", "Все боссы побеждены"))
        appState.invalidateCache("quests")
    }

    /// The living world: the card closes, and what follows is played there.
    /// Nothing is popped; the next dungeon is queued at once, in case the player
    /// leaves before the last scene is over.
    func closeVictoryInWorld() {
        showVictory = false
        selectedBossIndex = currentBossIndex
        if isDungeonComplete { queueNextDungeonUnlockIfAny() }
    }

    /// Close the victory overlay and put the next boss on the stage.
    /// `ceremony: false` when the player goes straight into the next fight —
    /// the victory screen already revealed that boss.
    func proceedToNextBoss(ceremony: Bool = true) {
        showVictory = false
        selectedBossIndex = currentBossIndex
        if ceremony { queueBossUnlockIfAny() }
    }

    /// Trigger the boss unlock ceremony if a new boss just became available.
    /// Called after the victory overlay closes so the player sees rewards
    /// first, then the "next challenger awakens" reveal.
    private func queueBossUnlockIfAny() {
        guard !isDungeonComplete, let boss = currentBoss else { return }
        pendingBossUnlock = boss
    }

    /// Queue the "mist lifts" ceremony when the player clears the current
    /// dungeon and opens the next one. Played by `OpenWorldView`.
    private func queueNextDungeonUnlockIfAny() {
        // Open since the first lap.
        guard let currentId = dungeon?.id, (lap?.lap ?? 1) == 1 else { return }
        let all = WorldMap.sorted(cache.dungeonList.isEmpty ? DungeonInfo.fallback : cache.dungeonList)
        guard let idx = all.firstIndex(where: { $0.id == currentId }),
              idx + 1 < all.count else { return }
        let nextId = all[idx + 1].id
        if !appState.pendingDungeonUnlocks.contains(nextId) {
            appState.pendingDungeonUnlocks.append(nextId)
        }
    }

    func dismissBossUnlock() {
        pendingBossUnlock = nil
    }

    /// TRY AGAIN: close the overlay and stay in the dungeon with the same
    /// boss on the stage (it used to leave the dungeon).
    func dismissDefeat() {
        showDefeat = false
        selectedBossIndex = currentBossIndex
    }

    // MARK: - Navigation

    func goBack() {
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
    }

    func selectBoss(at index: Int) {
        selectedBossIndex = index
    }

    // MARK: - XP Curve

    /// XP required to finish `level` (i.e. reach `level + 1`). Mirrors the
    /// formula used by `CombatResultDetailView.xpNeededForLevel(_:)` and the
    /// backend `xpRequired()` helper. Kept in one place so the dungeon
    /// victory animation and the optimistic level-up update agree.
    static func xpNeededForLevel(_ level: Int) -> Int {
        Character.xpToNextLevel(level)
    }
}
