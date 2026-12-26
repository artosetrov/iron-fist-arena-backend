#if DEBUG
import SwiftUI

// MARK: - The world map without a server

/// Opens the world map straight from the launch for a hero of level 25 and stops at every
/// kind of name plate and card, for the pictures of `.github/workflows/world-pictures.yml`:
///
///     WORLD_PREVIEW=1       the walk; `[tour] <name>` marks a picture
///     WORLD_PREVIEW=hand    only the map, to try it by hand
///
/// No server answers. The dungeons the app does not carry are stand-ins with the server's
/// names and levels and the Forge's bosses: enough for the plates and the cards' layout.
struct WorldPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["WORLD_PREVIEW"] }
    /// Set by `OpenWorldView`.
    static weak var stage: WorldStage?

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var isReady = false

    var body: some View {
        @Bindable var state = appState
        NavigationStack(path: $state.mainPath) {
            Group {
                if isReady { OpenWorldView() } else { DarkFantasyTheme.worldDark.ignoresSafeArea() }
            }
            .navigationDestination(for: AppRoute.self) { MainRouterView.destination(for: $0) }
        }
        .task {
            MockData.injectIntoAppState(appState)
            TutorialManager.shared.skipAll()
            cache.cacheDungeonList(Self.dungeons)
            // One cleared, one under way (the ember plate), the rest closed.
            cache.cacheDungeonProgress(["training_camp": 10, "desecrated_catacombs": 3])
            isReady = true
            if Self.mode == "1" { await walk() }
        }
    }

    private static var dungeons: [DungeonInfo] {
        let later: [(String, String, Int)] = [
            ("fungal_grotto", "Fungal Grotto", 30), ("scorched_mines", "Scorched Mines", 35),
            ("frozen_abyss", "Frozen Abyss", 40), ("realm_of_light", "Realm of Light", 45),
            ("shadow_realm", "Shadow Realm", 50),
        ]
        let forge = DungeonInfo.volcanicForge
        let standIns = later.map { land -> DungeonInfo in
            DungeonInfo(id: land.0, name: land.1, icon: forge.icon, description: forge.description,
                        minLevel: land.2, maxLevel: land.2 + 4, energyCost: DungeonInfo.defaultRunCost,
                        bosses: forge.bosses, themeColor: forge.themeColor, rewardIcons: forge.rewardIcons)
        }
        return DungeonInfo.fallback + standIns
    }

    private func walk() async {
        for _ in 0..<60 where Self.stage == nil { try? await Task.sleep(for: .seconds(1)) }
        guard let stage = Self.stage else { return say("broken") }
        // The first look at the whole world, then the flight down to the hero.
        try? await Task.sleep(for: .seconds(6))
        await stop("at the hero")

        stage.showAll(duration: 0)
        await stop("the whole world")

        // Every state of a name plate, at the everyday zoom.
        for id in ["training_camp", "desecrated_catacombs", "frozen_abyss", "shadow_realm", "clockwork_citadel"] {
            guard let place = WorldMap.place(for: id) else { continue }
            stage.fly(.init(center: place.foot, zoom: 1, duration: 0, cardHeight: 0))
            await stop("plate \(place.name)")
        }
        stage.fly(.init(center: WorldMap.dragon.foot, zoom: 1, duration: 0, cardHeight: 0))
        await stop("plate the dragon")
        if let place = WorldMap.place(for: "frozen_abyss") {
            // Pinched in as far as it goes: the plates stop growing at 1.15.
            stage.fly(.init(center: place.foot, zoom: 2, duration: 0, cardHeight: 0))
            await stop("plate close up")
        }

        // The cards: an open dungeon, a closed one, a thing on the land, a land with no road, the dragon.
        let goals: [(String, LorePlace)] = [
            ("card open dungeon", .dungeon("desecrated_catacombs")), ("card closed dungeon", .dungeon("frozen_abyss")),
            ("card spot", .spot("The Wreck")), ("card no road", .dungeon("clockwork_citadel")), ("card dragon", .dragon),
        ]
        for (name, goal) in goals {
            appState.worldGoal = goal
            await stop(name)
        }
        say("end")
    }

    private func stop(_ name: String) async {
        // A runner without a GPU draws a few frames a second and photographs late.
        try? await Task.sleep(for: .seconds(4))
        say(name)
        try? await Task.sleep(for: .seconds(5))
    }

    private func say(_ name: String) {
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
