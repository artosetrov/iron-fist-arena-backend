#if DEBUG
import Metal
import os
import SwiftUI

// MARK: - A living dungeon without a server

/// Opens a living dungeon straight from the launch, with a mock hero, and walks
/// through it by itself: map, whole world, the boss's entrance, the table (dark
/// here), his fall, the reward, the next way. For the pictures of
/// `.github/workflows/living-worlds.yml` and for a look on a simulator:
///
///     LIVING_PREVIEW=training_camp LIVING_SLAIN=3 LIVING_FILM=1
///
/// `LIVING_FREE=3,9` is a dungeon walked again with these two slain: the walk picks
/// the seventh boss by his card.
///
/// `LIVING_HAND=1` leaves the walk to a finger: FIGHT lays an empty table, the
/// buttons on the left edge end that fight, "next" opens the next dungeon,
/// "slain" the same one after so many bosses, "film" with its first arrival.
///
/// `LIVING_PREVIEW=all` runs through every world for a quarter of a minute each
/// and prints what this phone makes of them: opening time, frames, memory.
///
/// Every stop is printed as `[tour] <name>`; the script that watches the
/// console takes a screenshot there.
struct LivingPreviewView: View {
    static var dungeonId: String? { ProcessInfo.processInfo.environment["LIVING_PREVIEW"] }

    /// The stage on screen, set by `LivingStage.open`.
    static weak var stage: LivingStage?
    /// The button of the reward card, set by `LivingDungeonView`.
    static var onward: (() -> Void)?
    /// Takes the items lying before the player, set by `LivingLoot`.
    static var clearTable: (() -> Void)?
    /// Set by `LivingDungeonView`: opens the waking sheet, and wakes.
    static var wakeSheet: (() -> Void)?
    static var wakeNow: (() -> Void)?
    /// What the meter read since it was last asked (`LivingStage.read`).
    static var readings: [LivingStage.Reading] = []

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var isReady = false
    @State private var isBroken = false
    /// Another dungeon than the one asked for, by hand.
    @State private var other: String?
    @State private var slainByHand: Int?
    /// Goes up when the same dungeon is opened anew.
    @State private var visit = 0
    @State private var report = ""

    private var environment: [String: String] { ProcessInfo.processInfo.environment }
    private var slain: Int { slainByHand ?? Int(environment["LIVING_SLAIN"] ?? "") ?? 3 }
    private var id: String { other ?? (isMeasuring ? nil : Self.dungeonId) ?? "training_camp" }
    private var isMeasuring: Bool { Self.dungeonId == "all" }
    private var free: [Int]? { environment["LIVING_FREE"].map { $0.split(separator: ",").compactMap { Int($0) } } }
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
                .id("\(id)-\(visit)")
                .overlay(alignment: .leading) { if isByHand { hand } }
            }
        }
        .overlay {
            if !report.isEmpty {
                Text(report)
                    .font(DarkFantasyTheme.worldPinLine.monospacedDigit())
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .padding(LayoutConstants.spaceMD)
                    .background(DarkFantasyTheme.livingDark)
            }
        }
        .task {
            MockData.injectIntoAppState(appState)
            cache.cacheDungeonList(Self.underLevel(DungeonInfo.fallback + Self.laterDungeons))
            appState.selectedDungeonId = id
            cache.cacheDungeonProgress([id: slain])
            hideThings(in: id)
            if let free {
                cache.updateDungeonLap(DungeonLap(dungeonId: id, lap: 2, slain: free.count, slainFloors: free, isFree: true, bossStamina: 10,
                                                  isAsleep: false, wakesFree: false, wakesAt: nil, paidWakeUsed: false))
            }
            DungeonRoomViewModel.standInRun = "preview"
            LivingWorlds.setFilmSeen(id, environment["LIVING_FILM"] != "1")
            stop("launch, world ready: \(LivingWorlds.isReady(id))")
            isReady = true
            if isMeasuring { await measure() } else if !isByHand { await tour() }
        }
    }

    // MARK: By hand

    private var hand: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Button("win") { settle(won: true) }
            Button("lose") { settle(won: false) }
            Button("fps") { Self.stage?.toggleMeter() }
            Button("next") { openNext() }
            Button("slain \(slain)") {
                slainByHand = [0: 3, 3: 9][slain] ?? 0
                open(id)
            }
            Button("film") { open(id, withFilm: true) }
        }
        .font(DarkFantasyTheme.worldPinLine)
        .foregroundStyle(DarkFantasyTheme.worldInk)
        .buttonStyle(.bordered)
        .controlSize(.mini)
    }

    private func openNext() {
        let all = cache.dungeonList.map(\.id)
        open(all[((all.firstIndex(of: id) ?? 0) + 1) % all.count])
    }

    private func open(_ dungeonId: String, withFilm: Bool = false) {
        appState.mainPath = NavigationPath()
        appState.selectedDungeonId = dungeonId
        cache.cacheDungeonProgress([dungeonId: slain])
        hideThings(in: dungeonId)
        LivingWorlds.setFilmSeen(dungeonId, !withFilm)
        Self.stage = nil
        other = dungeonId
        visit += 1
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
            rewards: CombatRewards(gold: won ? 120 : 0, xp: won ? 90 : 0),
            loot: won ? Self.finds : nil,
            dungeon: won ? Self.result(slain: free == nil ? slain : (Self.stage?.here ?? 1) - 1, dungeonId: id) : nil
        )
        appState.mainPath.removeLast()
    }

    /// A trophy in the grave, two items in the chest, everything in the room.
    private static var finds: [CombatLootItem] {
        [find("Rusty Oath Ring", "ring", "rare"), find("Iron Longsword", "weapon", "uncommon"), find("Warden Plate", "chest", "epic")]
    }

    private static func find(_ name: String, _ type: String, _ rarity: String) -> CombatLootItem {
        CombatLootItem(id: name, itemName: name, name: name, itemType: type, rarity: rarity, itemLevel: 5, upgradeLevel: 0,
                       baseStats: ["str": 6, "vit": 4], rolledStats: nil, sellPrice: 40, imageKey: nil, imageUrl: nil)
    }

    private func hideThings(in dungeonId: String) {
        cache.updateDungeonFinds(dungeonId, ["coins", "note", "coins", "purse", "coins", "gem", "coins", "purse", "coins", "journal"])
    }

    static func found(_ kind: String) -> DungeonFindResponse {
        let isPage = kind == "note" || kind == "journal"
        return DungeonFindResponse(
            kind: kind, found: .init(gold: isPage || kind == "gem" ? 0 : 35, gems: kind == "gem" ? 2 : 0),
            page: isPage ? .init(title: "A recruit’s letter", text: "Mother, the food is good and the straw dummy is easy. They say I may fight a real one next week. Do not sell my bed yet.") : nil,
            gold: 1000, gems: 100
        )
    }

    static func offer(of dungeonId: String) -> DungeonWakeOffer {
        let trophies = [("Rusty Oath Ring", "ring", "rare", 25.0), ("Iron Longsword", "weapon", "uncommon", 20), ("Warden Plate", "chest", "epic", 10)]
        return DungeonWakeOffer(
            lap: DungeonLap(dungeonId: dungeonId, lap: 1, slain: 10, isAsleep: true, wakesFree: false, wakesAt: nil, paidWakeUsed: false),
            price: .init(gold: 1632, gems: 40), pityPoints: 5, fightStamina: 10,
            trophies: trophies.enumerated().map { place, t in
                .init(floor: place + 3, name: t.0, type: t.1, rarity: t.2, imageKey: nil, imageUrl: nil, isFound: place == 1, chance: t.3)
            }
        )
    }

    static func answer(of dungeonId: String) -> DungeonWakeResponse {
        DungeonWakeResponse(
            lap: DungeonLap(dungeonId: dungeonId, lap: 2, slain: 0, slainFloors: [], isFree: true, isAsleep: false, wakesFree: false, wakesAt: nil, paidWakeUsed: true),
            spent: .init(gold: 0, gems: 40), gold: 1000, gems: 100
        )
    }

    private static func result(slain: Int, dungeonId: String) -> CombatDungeonResult {
        let all = finds
        return CombatDungeonResult(
            runId: nil, dungeonId: dungeonId, floorCleared: slain + 1, isFinalBoss: slain == 9, dungeonComplete: slain == 9 && ProcessInfo.processInfo.environment["LIVING_FREE"] == nil,
            room: DungeonRoomLoot(lap: 1, grave: .init(gold: 60, items: [all[0]]), chest: .init(gold: 0, items: Array(all.dropFirst())),
                                  sack: .init(gold: 60), gems: 1)
        )
    }

    // MARK: What this phone makes of them

    private func measure() async {
        UIApplication.shared.isIdleTimerDisabled = true
        var lines: [String] = []
        for _ in cache.dungeonList.indices {
            let name = id
            // Its paintings may still be on the way.
            let door = Date()
            while LivingPacks.shared.state(of: name) != .here, LivingPacks.shared.state(of: name) != .failed { await wait(0.1) }
            let start = Date()
            await reach("open") { $0 != .loading }
            let opened = Date().timeIntervalSince(start), waited = start.timeIntervalSince(door)
            await reach("map") { if case .map = $0 { true } else { false } }
            Self.stage?.toggleMeter()
            let rest = await read(seconds: 3)
            Self.stage?.world()
            let flight = await read(seconds: 4)
            Self.stage?.go()
            let entrance = await read(seconds: 7)
            lines.append(String(format: "%@ door %.1fs, open %.1fs | rest %@ | flight %@ | boss %@ | %@",
                                name, waited, opened, rest, flight, entrance, Self.memory))
            // Between two worlds nothing of the last one may stay.
            isReady = false
            await wait(1)
            lines[lines.count - 1] += " | left behind \(LivingCensus.words)"
            stop(lines.last ?? "")
            openNext()
            isReady = true
            await wait(0.5)
        }
        lines.append("heat \(ProcessInfo.processInfo.thermalState.rawValue) of 3")
        // Nothing runs behind the report: the console stays at its last lines.
        isReady = false
        report = lines.joined(separator: "\n")
        for line in lines { print("[worlds] \(line)") }
        await wait(1)
        // The player of this phone has not seen the films yet.
        for dungeon in cache.dungeonList { LivingWorlds.setFilmSeen(dungeon.id, false) }
        stop("end")
    }

    /// Lowest and highest frame rate (30 at rest, 60 when something flies), slowest
    /// frame, script and GPU time over some seconds.
    private func read(seconds: Double) async -> String {
        Self.readings = []
        await wait(seconds)
        let all = Self.readings
        guard !all.isEmpty else { return "?" }
        func mean(_ part: (LivingStage.Reading) -> Double) -> Double { all.map(part).reduce(0, +) / Double(all.count) }
        let rates = all.map(\.fps)
        return String(format: "%.0f-%.0f fps, %.0f ms, js %.1f, gpu %.1f, %.0f%%",
                      rates.min() ?? 0, rates.max() ?? 0, (all.map(\.slowest).max() ?? 0) * 1000,
                      mean(\.script) * 1000, mean(\.gpu) * 1000, (all.map(\.sharpness).min() ?? 0) * 100)
    }

    /// What iOS counts against the app, the paintings now alive, what Metal holds
    /// in all, and how much more the app may take (the last two on a phone only).
    private static var memory: String {
        var info = task_vm_info_data_t()
        var count = mach_msg_type_number_t(MemoryLayout<task_vm_info_data_t>.size / MemoryLayout<natural_t>.size)
        let result = withUnsafeMutablePointer(to: &info) {
            $0.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { task_info(mach_task_self_, task_flavor_t(TASK_VM_INFO), $0, &count) }
        }
        let app = result == KERN_SUCCESS ? Int(info.phys_footprint / 1_048_576) : 0
        let pictures = (MTLCreateSystemDefaultDevice()?.currentAllocatedSize ?? 0) / 1_048_576
        return "\(app) MB, \(LivingCensus.words), GPU \(pictures) MB, \(os_proc_available_memory() / 1_048_576) MB left"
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

    /// A finger held on the place where something is hidden, then the thing itself.
    private func torchlight() async {
        guard let stage = Self.stage else { return }
        stage.holdTorch(true)
        await wait(1.2)
        stop("torch")
        await wait(1)
        stop("torch burns")
        stage.holdTorch(false)
        await wait(0.6)
        stage.find(at: slain + 1)
        await wait(1.5)
        stop("found")
        await wait(2.5)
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
        await torchlight()
        Self.stage?.world()
        await wait(2.2)
        stop("whole world")
        await wait(1.5)
        Self.stage?.world()
        await wait(2)
        if free != nil {
            Self.stage?.look(at: 7)
            await wait(2)
            stop("picked by his card")
            Self.stage?.visit()
        } else {
            Self.stage?.go()
        }
        for moment in 1...5 {
            await wait(1.3)
            stop("entrance \(moment)")
        }
        await reach("meet") { if case .meet = $0 { true } else { false } }
        await wait(1.5)
        stop("meet settled")
        // Under level the plate before the boss is what the walk is for, and the
        // hosted runner takes its pictures seconds late.
        await wait(environment["PREVIEW_GAP"] == nil ? 1.5 : 30)
        Self.stage?.strike()
        await wait(0.5)
        stop("he comes")
        // The walk under level ends where it is lost: the card that says why.
        if environment["PREVIEW_GAP"] != nil {
            await wait(2.4)
            settle(won: false)
            await wait(4)
            stop("defeat")
            await wait(2)
            return stop("end")
        }
        await wait(1.4)
        stop("only his eyes")
        await wait(1)
        settle(won: true)
        await wait(1)
        stop("he burns")
        await reach("loot") { if case .loot = $0 { true } else { false } }
        await wait(2)
        stop("his room")
        for thing in LivingStage.Thing.allCases {
            Self.stage?.take(thing)
            await wait(0.9)
            stop("open \(thing.rawValue)")
            await wait(1)
            Self.clearTable?()
            await wait(0.8)
        }
        stop("empty")
        Self.onward?()
        for moment in 1...6 {
            await wait(1.5)
            stop("way \(moment)")
        }
        await reach("next place") { if case .map = $0 { true } else { false } }
        await wait(2)
        stop("next place settled")
        if slain == 9 {
            Self.wakeSheet?()
            await wait(1.5)
            stop("waking sheet")
            await wait(1)
            Self.wakeNow?()
            for moment in 1...6 {
                await wait(1.3)
                stop("they rise \(moment)")
            }
            await reach("awake") { $0 == .map(0) }
            await wait(1.5)
            stop("second lap")
        }
        await wait(2)
        stop("end")
    }
}

// MARK: - Dungeons only the server knows

private extension LivingPreviewView {
    /// Their names as they were on 2026-12-24; health and lines are made up.
    static let laterDungeons: [DungeonInfo] = [
        dungeon("fungal_grotto", "Fungal Grotto", 30, "Spore Sprite|Mushroom Brute|Vine Strangler|Poison Toad|Mycelium Golem|Rot Witch|Fungal Hydra|Sporeling Hive Mind|Blight Treant|Mycora, the Overgrowth"),
        dungeon("scorched_mines", "Scorched Mines", 35, "Ember Rat|Magma Slime|Mine Foreman|Lava Beetle|Cinder Elemental|Soot Dragon Whelp|Obsidian Guardian|Flame Witch|Infernal Siege Engine|Magroth the Molten King"),
        dungeon("frozen_abyss", "Frozen Abyss", 40, "Frost Wisp|Ice Wolf|Glacier Troll|Frozen Sentinel|Blizzard Harpy|Crystal Golem|Frost Wyvern|Ice Lich|Permafrost Colossus|Iskarn the Eternal"),
        dungeon("realm_of_light", "Realm of Light", 45, "Light Sprite|Radiant Archer|Crystal Beast|Solar Monk|Golden Golem|Seraph Guardian|Prism Dragon|Light Weaver|Solar Colossus|Lumenar, the Heart of the Ray"),
        dungeon("shadow_realm", "Shadow Realm", 50, "Shadow Wisp|Dark Stalker|Void Spider|Shade Knight|Eclipse Wolf|Nightborne Mage|Abyss Hydra|Shadow Dragon|Void Colossus|Nyxul, the Whispering Dark"),
        dungeon("clockwork_citadel", "Clockwork Citadel", 42, "Gear Sprite|Clockwork Hound|Piston Golem|Sawblade Dancer|Tesla Turret|Steam Knight|Gear Dragon|Grand Mechanist|Siege Automaton|Gyrrax, the Grand Engine"),
        dungeon("infernal_throne", "Infernal Throne", 50, "Imp Swarm|Hellhound Alpha|Flame Demoness|Iron Demon|Pit Fiend|Soul Reaver|Infernal Dragon|Dark Seraph|The Throne Guardian|Archfiend Malachar"),
    ]

    private static func dungeon(_ id: String, _ name: String, _ level: Int, _ names: String) -> DungeonInfo {
        var bosses: [BossInfo] = []
        for name in names.split(separator: "|") {
            let place = bosses.count + 1
            let slug = BossNames.ofPictures(String(name)).lowercased().replacingOccurrences(of: " ", with: "-")
            bosses.append(BossInfo(
                id: place, name: String(name), level: level + place - 1, hp: 560 + 40 * place,
                description: "It has waited here longer than you have lived. It is not in a hurry.",
                portraitImage: "boss-\(slug)-portrait", fullImage: "boss-\(slug)-full",
                loot: LootPreview.pay(floor: place) + (place % 4 == 0 ? [] : [
                    LootPreview(icon: "shippingbox.fill", name: "Bandage of the Grove", detail: "", imageKey: "amu_copper_chain", rarity: .epic, itemTypeRaw: "amulet", chance: 8),
                ]) + [LootPreview.randomGear(chance: place == 10 ? 55 : 20)]
            ))
        }
        return DungeonInfo(
            id: id, name: name, icon: "", description: "", minLevel: level, maxLevel: level + 10,
            energyCost: DungeonInfo.defaultRunCost, bosses: bosses, themeColor: DarkFantasyTheme.goldBright, rewardIcons: []
        )
    }
}

// MARK: - A hero under the bosses' level

extension LivingPreviewView {
    /// `PREVIEW_GAP=8`: every boss stands that many levels above the hero, so the
    /// level gap's plate is in the pictures. The server counts it in the game.
    static func underLevel(_ dungeons: [DungeonInfo]) -> [DungeonInfo] {
        guard let levels = ProcessInfo.processInfo.environment["PREVIEW_GAP"].flatMap(Int.init), levels > 1 else { return dungeons }
        let blow = min(50, 5 * (levels - 1))
        return dungeons.map { dungeon in
            dungeon.withDoors([DungeonDoors(dungeonId: dungeon.id, bosses: dungeon.bosses.map { boss in
                BossDoor(floor: boss.id, level: boss.level, gold: 120, xp: 90,
                         levelGap: LevelGapLine(levels: levels, heroBlow: -blow, bossBlow: blow, evenLevel: max(1, boss.level - 1)))
            })])
        }
    }
}
#endif
