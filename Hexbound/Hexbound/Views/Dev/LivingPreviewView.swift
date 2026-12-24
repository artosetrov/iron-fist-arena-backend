#if DEBUG
import SwiftUI

// MARK: - A living dungeon without a server

/// Opens a living dungeon straight from the launch, with a mock hero, and walks
/// through it by itself: map, whole world, the boss's entrance, the table (dark
/// here), his fall, the reward, the next way. For the pictures of
/// `.github/workflows/living-worlds.yml` and for a look on a simulator:
///
///     LIVING_PREVIEW=training_camp LIVING_SLAIN=3 LIVING_FILM=1
///
/// `LIVING_HAND=1` leaves the walk to a finger: FIGHT lays an empty table, and
/// the buttons on the left edge end that fight.
///
/// Every stop is printed as `[tour] <name>`; the script that watches the
/// console takes a screenshot there.
struct LivingPreviewView: View {
    static var dungeonId: String? { ProcessInfo.processInfo.environment["LIVING_PREVIEW"] }

    /// The stage on screen, set by `LivingStage.open`.
    static weak var stage: LivingStage?
    /// The button of the reward card, set by `LivingDungeonView`.
    static var onward: (() -> Void)?

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var isReady = false
    @State private var isBroken = false

    private var environment: [String: String] { ProcessInfo.processInfo.environment }
    private var slain: Int { Int(environment["LIVING_SLAIN"] ?? "") ?? 3 }
    private var id: String { Self.dungeonId ?? "training_camp" }
    private var isByHand: Bool { environment["LIVING_HAND"] == "1" }

    var body: some View {
        NavigationStack {
            if isBroken {
                Text("The world broke down").foregroundStyle(DarkFantasyTheme.textPrimary)
            } else if isReady {
                LivingDungeonView(dungeonId: id) { isBroken = true }
                    .overlay(alignment: .leading) { if isByHand { hand } }
            }
        }
        .task {
            MockData.injectIntoAppState(appState)
            appState.selectedDungeonId = id
            cache.cacheDungeonProgress([id: slain])
            DungeonRoomViewModel.standInRun = "preview"
            LivingWorlds.setFilmSeen(id, environment["LIVING_FILM"] != "1")
            stop("launch, world ready: \(LivingWorlds.isReady(id))")
            isReady = true
            if !isByHand { await tour() }
        }
    }

    // MARK: By hand

    private var hand: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Button("win") { settle(won: true) }
            Button("lose") { settle(won: false) }
            Button("fps") { Self.stage?.toggleMeter() }
        }
        .font(DarkFantasyTheme.worldPinLine)
        .foregroundStyle(DarkFantasyTheme.worldInk)
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }

    /// The table closes with this result.
    private func settle(won: Bool) {
        guard !appState.mainPath.isEmpty else { return }
        let mock = MockData.combatData
        appState.pendingDungeonBossResult = CombatData(
            player: mock.player, enemy: mock.enemy, combatLog: [],
            result: CombatResultInfo(
                isWin: won, winnerId: won ? MockData.playerId : MockData.enemyId, goldReward: won ? 120 : 0, xpReward: won ? 90 : 0,
                turnsTaken: 5, ratingChange: nil, ratingBefore: nil, ratingAfter: nil, tierChange: nil, firstWinBonus: nil,
                leveledUp: false, newLevel: nil, statPointsAwarded: nil, passivePointsAwarded: nil
            ),
            rewards: CombatRewards(gold: won ? 120 : 0, xp: won ? 90 : 0)
        )
        appState.mainPath.removeLast()
    }

    // MARK: By itself

    private func stop(_ name: String) {
        // Unbuffered: the watcher reads line by line.
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }

    private func wait(_ seconds: Double) async { try? await Task.sleep(for: .seconds(seconds)) }

    /// Waits for a screen, or gives up and says so.
    private func reach(_ name: String, within seconds: Double = 30, _ test: (LivingStage.Screen) -> Bool) async {
        let end = Date().addingTimeInterval(seconds)
        while Date() < end {
            if let stage = Self.stage, test(stage.screen) { return stop(name) }
            if isBroken { return stop("broken") }
            await wait(0.1)
        }
        stop("never reached \(name), still \(String(describing: Self.stage?.screen))")
    }

    private func tour() async {
        await reach("opened", within: 60) { $0 != .loading }
        for moment in 1...4 where environment["LIVING_FILM"] == "1" {
            await wait(1.7)
            stop("film \(moment)")
        }
        await reach("map") { if case .map = $0 { true } else { false } }
        await wait(2.5)
        stop("map settled")
        await wait(1.5)
        Self.stage?.world()
        await wait(2.2)
        stop("whole world")
        await wait(1.5)
        Self.stage?.world()
        await wait(2)
        Self.stage?.go()
        for moment in 1...5 {
            await wait(1.3)
            stop("entrance \(moment)")
        }
        await reach("meet") { if case .meet = $0 { true } else { false } }
        await wait(1.5)
        stop("meet settled")
        await wait(1.5)
        Self.stage?.strike()
        await wait(0.5)
        stop("he comes")
        await wait(1.4)
        stop("only his eyes")
        await wait(1)
        settle(won: true)
        await wait(1)
        stop("he burns")
        await reach("won") { if case .won = $0 { true } else { false } }
        await wait(2.5)
        stop("reward")
        await wait(1.5)
        Self.onward?()
        for moment in 1...6 {
            await wait(1.5)
            stop("way \(moment)")
        }
        await reach("next place") { if case .map = $0 { true } else { false } }
        await wait(2)
        stop("next place settled")
        await wait(2)
        stop("end")
    }
}
#endif
