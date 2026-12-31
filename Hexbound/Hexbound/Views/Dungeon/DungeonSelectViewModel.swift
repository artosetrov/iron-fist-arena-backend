import SwiftUI

@MainActor @Observable
final class DungeonSelectViewModel {
    private let appState: AppState
    private let service: DungeonService

    var dungeons: [DungeonInfo] = []
    var errorMessage: String? = nil

    /// True only when the last refresh failed AND there is nothing to show.
    ///
    /// A failed background refresh over warm cache must not replace a readable
    /// list with a full-screen error — the stale list is more useful. The error
    /// page is for the case where the screen would otherwise be blank.
    // `dungeons` is seeded from DungeonInfo.fallback before the fetch, so it is
    // never empty — including it here would make this screen's error state
    // unreachable all over again. Progress is the thing that is actually
    // missing when the load fails.
    var showsErrorState: Bool { errorMessage != nil && dungeonProgress.isEmpty }

    // Progress: dungeonId → number of bosses defeated
    var dungeonProgress: [String: Int] = [:]

    /// Dungeons with a run left open: its stamina is paid.
    private(set) var underway: Set<String> = []

    /// Beasts hiding at the map's points, by point name.
    var beasts: [String: WorldBeast] = [:]

    /// What the spots' own deeds cost and pay today, by `WorldDeed.id`. nil
    /// while the server pays nobody for them.
    var deeds: [String: WorldDeedOffer]?

    /// What lies about on the land today (`WorldFolk`). Empty while the server pays nobody for it.
    private(set) var finds: [WorldFind] = []
    /// Nobody is asked and nobody pays: a debug build without the server's finds.
    private(set) var findsAreForShow = false

    private let cache: GameDataCache

    init(appState: AppState, cache: GameDataCache) {
        self.appState = appState
        self.cache = cache
        self.service = DungeonService(appState: appState)
    }

    func loadBeasts() async {
        let list = await service.worldBeasts()
        guard !list.isEmpty else { return }
        beasts = Dictionary(list.map { ($0.spot, $0) }, uniquingKeysWith: { first, _ in first })
    }

    func loadDeeds() async {
        guard WorldDeed.isAvailable else { return }
        #if DEBUG
        if WorldPreviewView.mode != nil { return deeds = WorldPreviewView.deeds }
        #endif
        let list = await service.worldDeeds()
        deeds = list.map { offers in
            Dictionary(offers.map { offer in (offer.id, offer) }, uniquingKeysWith: { first, _ in first })
        }
    }

    func loadFinds() async {
        #if DEBUG
        if WorldPreviewView.mode != nil { return showFinds() }
        #endif
        if let list = await service.worldFinds() {
            finds = list
            findsAreForShow = false
        } else {
            #if DEBUG
            showFinds()
            #else
            finds = []
            #endif
        }
    }

    #if DEBUG
    /// Something of every kind, to look at.
    private func showFinds() {
        findsAreForShow = true
        finds = WorldFolkKind.finds.map { WorldFind(id: $0.id + "-0", taken: false) }
            + ["stump", "beetle", "crow"].map { WorldFind(id: $0, taken: false) }
    }
    #endif

    func takeFind(_ id: String) async -> DungeonService.FindTake { await service.takeFind(id) }

    func startDeed(_ id: String, notch: Int?) async -> DungeonService.DeedStart {
        await service.startDeed(id, notch: notch)
    }

    func hunt(_ beast: WorldBeast) {
        guard let hero = appState.currentCharacter else { return }
        appState.mainPath.append(AppRoute.interactiveBattle(
            characterId: hero.id,
            opponentId: beast.id,
            attackerMaxHp: hero.maxHp,
            defenderMaxHp: beast.hp,
            opponentType: .worldBeast
        ))
    }

    var playerLevel: Int { appState.currentCharacter?.level ?? 1 }
    var stamina: Int { appState.currentCharacter?.currentStamina ?? 0 }
    var maxStamina: Int { appState.currentCharacter?.maxStamina ?? 180 }

    // MARK: - Dungeon State

    func stateFor(_ dungeon: DungeonInfo) -> DungeonState {
        // Sequential unlock: previous dungeon must be completed
        // Completing the previous dungeon is the PRIMARY unlock condition.
        // Level requirement is only enforced for the very first dungeon (no predecessor).
        if let idx = dungeons.firstIndex(where: { $0.id == dungeon.id }), idx > 0 {
            let prev = dungeons[idx - 1]
            let prevDefeated = dungeonProgress[prev.id] ?? 0
            if prevDefeated < prev.totalBosses {
                return .locked(requirement: tr("Complete \(prev.name) first", "Сначала пройди: \(prev.name.tr)"))
            }
            // Previous dungeon completed → this one is unlocked regardless of level
        } else {
            // First dungeon in the list — use level requirement as gate
            if playerLevel < dungeon.minLevel {
                return .locked(requirement: tr("Reach Level \(dungeon.minLevel)", "Дойди до уровня \(dungeon.minLevel)"))
            }
        }

        let defeated = dungeonProgress[dungeon.id] ?? 0
        if defeated >= dungeon.totalBosses {
            return .completed
        }
        return .inProgress(defeated: defeated)
    }

    func defeatedCount(for dungeon: DungeonInfo) -> Int {
        dungeonProgress[dungeon.id] ?? 0
    }

    /// Who stands again in a dungeon cleared before, as places 1…10; empty while they all lie.
    /// The map said "Cleared" over nine bosses waiting with their trophies (QA 2026-12-29).
    func risen(in dungeon: DungeonInfo) -> Set<Int> {
        guard dungeon.totalBosses > 0, defeatedCount(for: dungeon) >= dungeon.totalBosses,
              let lap = cache.dungeonLaps[dungeon.id] else { return [] }
        let all = Set(1...dungeon.totalBosses)
        if lap.wakesFreely() { return all }
        return lap.isAsleep ? [] : all.subtracting(lap.slainPlaces)
    }

    func isUnlocked(_ dungeon: DungeonInfo) -> Bool {
        switch stateFor(dungeon) {
        case .locked: return false
        default: return true
        }
    }

    /// The level to land on: the first open one with bosses left, or the
    /// deepest open one once everything is cleared.
    var nextDungeonId: String? {
        let open = dungeons.filter(isUnlocked)
        let next = open.first { dungeon in
            if case .completed = stateFor(dungeon) { return false }
            return true
        }
        return (next ?? open.last ?? dungeons.first)?.id
    }

    // MARK: - Load Progress

    /// Whatever is in memory, without waiting: the screen opens on it. Age
    /// doesn't matter here, `loadProgress` refreshes right after, and a boss
    /// beaten a second ago is already patched into this map.
    func primeFromCache() {
        dungeons = WorldMap.sorted(cache.dungeonList.isEmpty ? DungeonInfo.fallback : cache.dungeonList)
        if !cache.dungeonProgress.isEmpty { dungeonProgress = cache.dungeonProgress }
    }

    func loadProgress() async {
        errorMessage = nil

        primeFromCache()

        // Fetch dungeon list from server in parallel with progress
        async let serverDungeons = service.listDungeons()
        async let progressData = service.getProgress()

        // Process dungeon list
        if let serverDungeonList = await serverDungeons, !serverDungeonList.isEmpty {
                dungeons = WorldMap.sorted(serverDungeonList)
                cache.cacheDungeonList(dungeons)
        }

        // Process progress
        let data = await progressData
        if let snapshot = data {
            dungeonProgress = snapshot.progress
            underway = Set((snapshot.activeRuns ?? [snapshot.activeRun].compactMap { $0 }).map(\.dungeonId))
            if let laps = snapshot.laps { cache.cacheDungeonLaps(laps) }
            // Cache only a real result. Caching whatever is in memory after a
            // failed refresh is how an empty list became permanent.
            cache.cacheDungeonProgress(dungeonProgress)
        } else {
            // The screen has an ErrorStateView that was unreachable because
            // nothing ever assigned errorMessage. Keep any warm data visible
            // and say the refresh failed.
            errorMessage = tr("Couldn't load your dungeon progress. Check your connection.", "Прогресс подземелий не загрузился. Проверь связь.")
        }

    }

    // MARK: - Enter Dungeon

    func enterDungeon(_ dungeon: DungeonInfo) {
        appState.selectedDungeonId = dungeon.id
        let route: AppRoute = DungeonTrailConfig.config(for: dungeon.id) != nil ? .dungeonTrail : .dungeonRoom
        appState.mainPath.append(route)
    }

    func goBack() {
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
    }
}
