#if DEBUG
import SwiftUI

// MARK: - The world map without a server

/// Opens the world map straight from the launch for a hero of level 25 and stops at every
/// kind of name plate and card, for the pictures of `.github/workflows/world-pictures.yml`:
///
///     WORLD_PREVIEW=1       the walk; `[tour] <name>` marks a picture
///     WORLD_PREVIEW=quests  the short walk past the quests' bubbles, on the land and in the city
///     WORLD_PREVIEW=hand    only the map, to try it by hand
///
/// No server answers. The dungeons the app does not carry are stand-ins with the server's
/// names and levels and the Forge's bosses: enough for the plates and the cards' layout.
struct WorldPreviewView: View {
    static var mode: String? { ProcessInfo.processInfo.environment["WORLD_PREVIEW"] }
    /// Set by `OpenWorldView`.
    static weak var stage: WorldStage?
    /// Set by `OpenWorldView` and `HubView`.
    static weak var atlas: AtlasStage?
    /// A finger's stead on the map, set by `OpenWorldView`: a point of the land, the journal.
    static var poke: ((CGPoint) -> Bool)?
    static var openJournal: (() -> Void)?
    static var closeJournal: (() -> Void)?

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var isReady = false
    @State private var isInCity = false

    var body: some View {
        @Bindable var state = appState
        NavigationStack(path: $state.mainPath) {
            Group {
                if isInCity { HubView() } else if isReady { OpenWorldView() } else { DarkFantasyTheme.worldDark.ignoresSafeArea() }
            }
            .navigationDestination(for: AppRoute.self) { MainRouterView.destination(for: $0) }
        }
        .task {
            MockData.injectIntoAppState(appState)
            TutorialManager.shared.skipAll()
            cache.cacheDungeonList(LivingPreviewView.underLevel(Self.dungeons))
            // One cleared, one under way (the ember plate), the rest closed.
            cache.cacheDungeonProgress(["training_camp": 10, "desecrated_catacombs": 3])
            if Self.mode == "quests" { Self.giveQuests(to: appState) }
            isReady = true
            if Self.mode == "1" { await walk() }
            if Self.mode == "quests" { await walkQuests() }
        }
    }

    /// Two lands of the story and two jobs of the day: every kind of bubble at once.
    private static func giveQuests(to appState: AppState) {
        StoryStore.shared.pretend(StoryProgress(
            done: [], current: .init(id: "who_went_before", act: 1, level: 5, open: true, have: 0, need: 2),
            acts: [], heard: []), for: appState.currentCharacter)
        func job(_ type: String, _ title: String, _ task: String, _ have: Int, of need: Int) -> Quest {
            Quest(id: type, type: type, title: title, description: task, icon: "", target: need, progress: have,
                  completed: false, rewardClaimed: false, rewardGold: 300, rewardXp: 150, rewardGems: 0)
        }
        appState.cachedTypedQuests = [
            job("pvp_wins", "Warrior", "Win 3 PvP battles", 1, of: 3),
            // No dungeon job: Gretta's hint about it would stand over every picture.
            job("gold_mine_collect", "Gold Miner", "Collect from the gold mine 2 times", 1, of: 2),
        ]
    }

    static var dungeons: [DungeonInfo] {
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

    /// What the places cost and pay, as the server would say it to this hero: the
    /// levels of `world-deeds.ts`, round sums, the Horned Skull already paid today.
    static var deeds: [String: WorldDeedOffer] {
        let levels: [(String, Int)] = [
            ("stones", 1), ("sword", 1), ("pines", 1), ("lantern", 1), ("bones", 4), ("wreck", 4), ("rock", 4),
            ("shallows", 4), ("burrow", 4), ("cart", 6), ("colossus", 10), ("ice", 10), ("graves", 10), ("cross", 10),
            ("mill", 20), ("camp", 20), ("skull", 20), ("shore", 20), ("pool", 30), ("gallery", 35), ("wheel", 42),
            ("tower", 45), ("bell", 45), ("shadow", 15),
        ]
        let free: Set<String> = ["sword", "lantern", "wreck", "rock", "shallows", "cart", "gallery", "wheel", "shadow"]
        let level = MockData.character.level
        return Dictionary(uniqueKeysWithValues: levels.map { id, opensAt in
            let hasNotches = !["lantern", "rock", "shadow"].contains(id)
            return (id, WorldDeedOffer(id: id, unlockLevel: opensAt, unlocked: level >= opensAt, paidToday: id == "skull",
                                       staminaCost: free.contains(id) ? 0 : 5, gold: 60, xp: 31, duel: id == "cross" || id == "shadow",
                                       notchOpen: hasNotches ? 4 : 0, notchToday: hasNotches && id != "skull",
                                       notchGold: hasNotches ? (0..<10).map { id == "skull" ? 0 : 60 + $0 / 2 * 5 } : []))
        })
    }

    /// Only the quests' bubbles (`QuestBeacons`).
    private func walkQuests() async {
        for _ in 0..<60 where Self.stage == nil { try? await Task.sleep(for: .seconds(1)) }
        guard let stage = Self.stage else { return say("broken") }
        try? await Task.sleep(for: .seconds(6))
        // The quests' bubbles with no card up: by the gate, and far from everything.
        stage.onTouch()
        for (name, point) in [("quests by the gate", CGPoint(x: 750, y: 300)), ("quests far south", CGPoint(x: 800, y: 1500))] {
            stage.fly(.init(center: point, zoom: 1, duration: 0, cardHeight: 0))
            await stop(name)
        }
        if let lantern = WorldMap.spots.first(where: { $0.name == "The Hanged Lantern" }) {
            stage.fly(.init(center: lantern.point, zoom: 1, duration: 0, cardHeight: 0))
            await stop("quest place in sight")
        }
        if let catacombs = WorldMap.place(for: "desecrated_catacombs") {
            stage.fly(.init(center: catacombs.foot, zoom: 1, duration: 0, cardHeight: 0))
            await stop("quest dungeon in sight")
        }
        stage.fly(.init(center: CGPoint(x: 750, y: 0), zoom: 1, duration: 0, cardHeight: 0))
        await stop("quests in the gate")

        stage.showAll(duration: 0)
        await stop("quests from afar")
        await questsOnAtlas(from: .map)

        isInCity = true
        try? await Task.sleep(for: .seconds(15))
        await stop("quests in the city")
        await questsOnAtlas(from: .city)
        // The mine's end: the gate is out of sight.
        CityPreviewView.fly?(200)
        await stop("quests at the mine")
        say("end")
    }

    private func questsOnAtlas(from place: HeroPlace) async {
        guard let atlas = Self.atlas else { return say("broken") }
        atlas.open(from: place)
        for _ in 0..<60 where atlas.phase != .home { try? await Task.sleep(for: .seconds(1)) }
        await stop("quests on the atlas over the \(place.spokenName)")
        atlas.shut()
        try? await Task.sleep(for: .seconds(3))
    }

    private func walk() async {
        for _ in 0..<60 where Self.stage == nil { try? await Task.sleep(for: .seconds(1)) }
        guard let stage = Self.stage else { return say("broken") }
        // The first look at the whole world, then the flight down to the hero.
        try? await Task.sleep(for: .seconds(6))
        await stop("at the hero")

        // Every state of a name plate, at the everyday zoom: cleared, the next fight (ember),
        // closed with its levels, no road, the dragon.
        for id in ["training_camp", "desecrated_catacombs", "frozen_abyss", "clockwork_citadel"] {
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
        // Whoever walks there: met at the everyday zoom, and the finds a pinch closer. A finger
        // on each opens its card.
        for (id, zoom) in [("cart", 1.0), ("dog", 1.6), ("stump", 2.0), ("deep", 1.4), ("nest", 2.2), ("ice", 2.2), ("pilgrim", 1.8), ("shadow", 1.6)] {
            guard let kind = WorldFolkKind.named(id), let point = stage.folk.whereabouts(of: kind) else { continue }
            stage.fly(.init(center: point, zoom: zoom, duration: 0, cardHeight: 0))
            await stop("folk \(id)")
            guard let now = stage.folk.whereabouts(of: kind) else { continue }
            _ = Self.poke?(now)
            await stop("folk \(id) met")
        }
        Self.openJournal?()
        await stop("folk journal")
        Self.closeJournal?()
        stage.showAll(duration: 0)
        await stop("the whole land")
        await atlasStops(from: .map)

        // The cards: an open dungeon, a closed one, a thing on the land.
        let goals: [(String, LorePlace)] = [
            ("card open dungeon", .dungeon("desecrated_catacombs")), ("card closed dungeon", .dungeon("frozen_abyss")),
            // Closed by level: the hero on his chain. Then open, a fight, paid today, long names.
            ("card closed spot", .spot("The Watchtower")), ("card closed spot far", .spot("The Great Wheel")),
            ("card closed spot near", .spot("Glow Pool")), ("card spot", .spot("The Wreck")),
            ("card spot long name", .spot("The Fallen Colossus")), ("card fight spot", .spot("The Crossroads")),
            ("card paid spot", .spot("Horned Skull")),
        ]
        for (name, goal) in goals {
            appState.worldGoal = goal
            await stop(name)
        }

        isInCity = true
        try? await Task.sleep(for: .seconds(15))
        await atlasStops(from: .city)
        say("end")
    }

    /// The map of the whole world: all of it, a closed land's card, the hand.
    private func atlasStops(from place: HeroPlace) async {
        guard let atlas = Self.atlas else { return say("broken") }
        let store = UserDefaults.standard
        defer { store.removeObject(forKey: GameLanguage.storageKey) }
        atlas.open(from: place)
        for _ in 0..<60 where atlas.phase != .home { try? await Task.sleep(for: .seconds(1)) }
        // English over the open world, Russian over the city: every closed land at least once.
        let language: GameLanguage = place == .map ? .en : .ru
        store.set(language.rawValue, forKey: GameLanguage.storageKey)
        await stop("atlas over the \(place.spokenName)")
        for land in place == .map ? [AtlasLand.dry, .scream, .hand] : [.wood, .spine, .sky, .scream] {
            atlas.approach(land)
            await stop("atlas \(land.name) \(language.rawValue)")
            atlas.stepBack()
            for _ in 0..<60 where atlas.phase != .home { try? await Task.sleep(for: .seconds(1)) }
        }
        atlas.shut()
        try? await Task.sleep(for: .seconds(3))
    }

    /// The photographer's note of the last picture it took (`scripts/living_tour.py`).
    private static var ackPath: String? { ProcessInfo.processInfo.environment["TOUR_ACK"] }
    /// How many pictures the walk has asked for.
    private static var pictures = 0

    private func stop(_ name: String) async {
        // The flight, the card and a runner without a GPU: a few frames a second.
        try? await Task.sleep(for: .seconds(5))
        say(name)
        await photographed()
    }

    /// Waits until this stop's picture is taken: here one can take a minute, and the walk
    /// was three stops further by then. Without a photographer, a moment to look.
    private func photographed() async {
        guard let path = Self.ackPath else {
            try? await Task.sleep(for: .seconds(5))
            return
        }
        for _ in 0..<600 {
            try? await Task.sleep(for: .milliseconds(500))
            let taken = (try? String(contentsOfFile: path, encoding: .utf8)).flatMap { Int($0.trimmingCharacters(in: .whitespacesAndNewlines)) } ?? 0
            if taken >= Self.pictures { return }
        }
    }

    private func say(_ name: String) {
        Self.pictures += 1
        FileHandle.standardOutput.write(Data("[tour] \(name)\n".utf8))
    }
}
#endif
