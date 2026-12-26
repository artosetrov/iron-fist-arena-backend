#if DEBUG
import SwiftUI

// MARK: - The mine without a server

/// Opens the living mine straight from the launch and walks it, for the pictures of
/// `.github/workflows/mine-pictures.yml`:
///
///     MINE_PREVIEW=1       the walk; `[tour] <name>` marks a picture
///     MINE_PREVIEW=hand    only the mine, to try it by hand
///
/// No server answers: a haul plays to the end and is then taken back.
struct MinePreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["MINE_PREVIEW"] }
    /// Set by `GoldMineDetailView`.
    static weak var stage: MineStage?
    /// The walk itself says what the tunnels hold.
    static var holdsTunnels = false

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var isReady = false

    var body: some View {
        @Bindable var state = appState
        NavigationStack(path: $state.mainPath) {
            Group {
                if isReady { GoldMineDetailView() } else { DarkFantasyTheme.bgAbyss.ignoresSafeArea() }
            }
            .navigationDestination(for: AppRoute.self) { MainRouterView.destination(for: $0) }
        }
        .task {
            MockData.injectIntoAppState(appState)
            NPCHintManager.shared.markSeen([.goldMine], for: MockData.character.id)
            UserDefaults.standard.removeObject(forKey: "mine.finds")
            fill()
            isReady = true
            if Self.mode == "1" { await walk() }
        }
    }

    private func fill() {
        let iso = ISO8601DateFormatter()
        let now = Date()
        let json: [String: Any] = [
            "slots": [
                ["slotIndex": 0, "status": "mining", "startedAt": iso.string(from: now.addingTimeInterval(-6000)),
                 "endsAt": iso.string(from: now.addingTimeInterval(8400))],
                ["slotIndex": 1, "status": "ready", "reward": 84, "gemReward": 2,
                 "startedAt": iso.string(from: now.addingTimeInterval(-20000)), "endsAt": iso.string(from: now.addingTimeInterval(-5600))],
            ],
            "maxSlots": 2,
            "activeShaft": ["key": "stone", "progress": 3, "total": 5],
            "economy": ["slotLimit": 3, "slotCostGems": 50, "boostCostGems": 15, "boostMultiplier": 2, "runHours": 4,
                        "rewardMin": 40, "rewardMax": 100, "gemChance": 0.1, "gemMin": 1, "gemMax": 3, "chestGold": 150, "chestGems": 2],
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: json),
              let status = try? JSONDecoder().decode(GoldMineStatusResponse.self, from: data) else { return say("broken") }
        cache.cacheGoldMine(status: status)
    }

    private func walk() async {
        for _ in 0..<60 where Self.stage?.isReady != true { try? await Task.sleep(for: .seconds(1)) }
        guard let stage = Self.stage, stage.isReady else { return say("broken") }
        say("the headframe")
        await stop("the mine")
        for index in 0..<3 {
            stage.show(.tunnel(index))
            await stop(GoldMineViewModel.mineName(for: index))
        }
        stage.show(.vault)
        await stop("strongroom")
        for id in ["kings-barrel", "night-shift"] {
            stage.show(.find(id))
            await stop(id)
        }
        stage.close()
        stage.scene.rest(at: CGPoint(x: 500, y: 1500))
        await stop("the lake")
        stage.haul([1])
        try? await Task.sleep(for: .milliseconds(1800))
        say("the cart rolls in")
        try? await Task.sleep(for: .milliseconds(2300))
        say("the cart is up")
        await stop("after the haul")
        Self.holdsTunnels = true
        stage.set([.idle, .idle, .idle])
        try? await Task.sleep(for: .milliseconds(1500))
        say("the boards break")
        await stop("molten forge open")
        say("end")
    }

    private func stop(_ name: String) async {
        // A runner without a GPU draws a few frames a second and photographs late.
        try? await Task.sleep(for: .seconds(4))
        say(name)
        try? await Task.sleep(for: .seconds(7))
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
