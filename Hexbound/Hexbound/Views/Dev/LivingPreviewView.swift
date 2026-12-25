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
/// `LIVING_HAND=1` leaves the walk to a finger: FIGHT lays an empty table, the
/// buttons on the left edge end that fight, and "next" opens the next dungeon.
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
    /// Another dungeon than the one asked for, by hand.
    @State private var other: String?

    private var environment: [String: String] { ProcessInfo.processInfo.environment }
    private var slain: Int { Int(environment["LIVING_SLAIN"] ?? "") ?? 3 }
    private var id: String { other ?? Self.dungeonId ?? "training_camp" }
    private var isByHand: Bool { environment["LIVING_HAND"] == "1" }

    var body: some View {
        NavigationStack {
            if isBroken {
                Text("The world broke down").foregroundStyle(DarkFantasyTheme.textPrimary)
            } else if isReady {
                Group {
                    if LivingPacks.shared.state(of: id) == .here {
                        LivingDungeonView(dungeonId: id) { isBroken = true }
                    } else {
                        LivingDoorView(dungeonId: id) { isBroken = true }
                    }
                }
                .id(id)
                .overlay(alignment: .leading) { if isByHand { hand } }
            }
        }
        .task {
            MockData.injectIntoAppState(appState)
            cache.cacheDungeonList(DungeonInfo.fallback + Self.laterDungeons)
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
            Button("next") { openNext() }
        }
        .font(DarkFantasyTheme.worldPinLine)
        .foregroundStyle(DarkFantasyTheme.worldInk)
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }

    private func openNext() {
        let all = cache.dungeonList.map(\.id)
        let next = all[((all.firstIndex(of: id) ?? 0) + 1) % all.count]
        appState.mainPath = NavigationPath()
        appState.selectedDungeonId = next
        cache.cacheDungeonProgress([next: slain])
        LivingWorlds.setFilmSeen(next)
        other = next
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

// MARK: - Dungeons only the server knows

private extension LivingPreviewView {
    /// Their names as they were on 2026-12-24; health and lines are made up.
    static let laterDungeons: [DungeonInfo] = [
        dungeon("fungal_grotto", "Fungal Grotto", 30, "Spore Sprite|Mushroom Brute|Vine Strangler|Poison Toad|Mycelium Golem|Rot Witch|Fungal Hydra|Sporeling Hive Mind|Blight Treant|The Overgrowth"),
        dungeon("scorched_mines", "Scorched Mines", 35, "Ember Rat|Magma Slime|Mine Foreman|Lava Beetle|Cinder Elemental|Soot Dragon Whelp|Obsidian Guardian|Flame Witch|Infernal Siege Engine|Pyrax the Molten King"),
        dungeon("frozen_abyss", "Frozen Abyss", 40, "Frost Wisp|Ice Wolf|Glacier Troll|Frozen Sentinel|Blizzard Harpy|Crystal Golem|Frost Wyvern|Ice Lich|Permafrost Colossus|Glacius the Eternal"),
        dungeon("realm_of_light", "Realm of Light", 45, "Light Sprite|Radiant Archer|Crystal Beast|Solar Monk|Golden Golem|Seraph Guardian|Prism Dragon|Light Weaver|Solar Colossus|The Heart of the Ray"),
        dungeon("shadow_realm", "Shadow Realm", 50, "Shadow Wisp|Dark Stalker|Void Spider|Shade Knight|Eclipse Wolf|Nightborne Mage|Abyss Hydra|Shadow Dragon|Void Colossus|The Whispering Dark"),
        dungeon("clockwork_citadel", "Clockwork Citadel", 42, "Gear Sprite|Clockwork Hound|Piston Golem|Sawblade Dancer|Tesla Turret|Steam Knight|Gear Dragon|Grand Mechanist|Siege Automaton|The Grand Engine"),
        dungeon("infernal_throne", "Infernal Throne", 50, "Imp Swarm|Hellhound Alpha|Flame Demoness|Iron Demon|Pit Fiend|Soul Reaver|Infernal Dragon|Dark Seraph|The Throne Guardian|Archfiend Malachar"),
    ]

    private static func dungeon(_ id: String, _ name: String, _ level: Int, _ names: String) -> DungeonInfo {
        var bosses: [BossInfo] = []
        for name in names.split(separator: "|") {
            let place = bosses.count + 1
            let slug = name.lowercased().replacingOccurrences(of: " ", with: "-")
            bosses.append(BossInfo(
                id: place, name: String(name), level: level + place - 1, hp: 560 + 40 * place,
                description: "It has waited here longer than you have lived. It is not in a hurry.",
                portraitImage: "boss-\(slug)-portrait", fullImage: "boss-\(slug)-full", loot: LootPreview.pay(floor: place)
            ))
        }
        return DungeonInfo(
            id: id, name: name, icon: "", description: "", minLevel: level, maxLevel: level + 10,
            energyCost: DungeonInfo.defaultRunCost, bosses: bosses, themeColor: DarkFantasyTheme.goldBright, rewardIcons: []
        )
    }
}
#endif
