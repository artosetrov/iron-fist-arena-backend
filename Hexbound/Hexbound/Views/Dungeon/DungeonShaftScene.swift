import SwiftUI

// MARK: - Dungeon Shaft Scenes
//
// What the shaft (`DungeonShaftView`) knows about each dungeon: its painting,
// its light and where things stand in it. Points are fractions of the painting
// (0…1 from the top-left). Art + prompts: docs/08_prompts/DUNGEON_SHAFT_PROMPTS.md.

struct DungeonShaftScene {
    /// Which way the motes in the air go.
    enum Air { case rising, falling, drifting }

    /// A fire, a lava fall, a glowing pool: a spot of the scene's light.
    struct Light {
        let x: CGFloat
        let y: CGFloat
        /// Diameter ÷ the painting's width.
        let size: CGFloat
    }

    let dungeonId: String
    let light: Color
    let air: Air
    let lights: [Light]
    /// The seal's centre; lower where the painting has something to look at.
    var sealY: CGFloat = 0.595
    /// The floor a boss stands on.
    var floorY: CGFloat = 0.865
    /// The last boss's shadow under the seal (off where the seal hangs low).
    var showsLord = true

    /// Every painting is 4:5.
    static let aspect: CGFloat = 1.25

    /// Top to bottom. The order of the levels; the server's list only says
    /// which of them are open to players.
    static let all: [DungeonShaftScene] = [
        .init(dungeonId: "training_camp", light: DarkFantasyTheme.shaftFire, air: .rising, lights: [
            .init(x: 0.256, y: 0.37, size: 0.33), .init(x: 0.746, y: 0.37, size: 0.33),
            .init(x: 0.349, y: 0.65, size: 0.24), .init(x: 0.649, y: 0.65, size: 0.24),
        ], floorY: 0.81),
        .init(dungeonId: "desecrated_catacombs", light: DarkFantasyTheme.shaftCrypt, air: .rising, lights: [
            .init(x: 0.375, y: 0.60, size: 0.29), .init(x: 0.625, y: 0.60, size: 0.29),
            .init(x: 0.166, y: 0.58, size: 0.24), .init(x: 0.834, y: 0.58, size: 0.24),
        ]),
        .init(dungeonId: "volcanic_forge", light: DarkFantasyTheme.shaftLava, air: .rising, lights: [
            .init(x: 0.12, y: 0.62, size: 0.50), .init(x: 0.88, y: 0.62, size: 0.50),
        ]),
        .init(dungeonId: "fungal_grotto", light: DarkFantasyTheme.shaftSpore, air: .drifting, lights: [
            .init(x: 0.14, y: 0.74, size: 0.44), .init(x: 0.86, y: 0.72, size: 0.44),
        ]),
        .init(dungeonId: "scorched_mines", light: DarkFantasyTheme.shaftMagma, air: .rising, lights: [
            .init(x: 0.36, y: 0.42, size: 0.29), .init(x: 0.63, y: 0.42, size: 0.29),
            .init(x: 0.32, y: 0.57, size: 0.24),
        ]),
        .init(dungeonId: "frozen_abyss", light: DarkFantasyTheme.shaftFrost, air: .falling, lights: [
            .init(x: 0.33, y: 0.42, size: 0.49),
        ]),
        .init(dungeonId: "realm_of_light", light: DarkFantasyTheme.shaftSun, air: .drifting, lights: [
            .init(x: 0.50, y: 0.35, size: 0.53),
            .init(x: 0.37, y: 0.60, size: 0.24), .init(x: 0.63, y: 0.60, size: 0.24),
        ]),
        .init(dungeonId: "shadow_realm", light: DarkFantasyTheme.shaftVoid, air: .drifting, lights: [
            .init(x: 0.50, y: 0.53, size: 0.66),
        ], sealY: 0.745, showsLord: false),
        .init(dungeonId: "clockwork_citadel", light: DarkFantasyTheme.shaftSpark, air: .rising, lights: [
            .init(x: 0.30, y: 0.39, size: 0.31), .init(x: 0.70, y: 0.39, size: 0.31),
        ]),
        .init(dungeonId: "abyssal_depths", light: DarkFantasyTheme.shaftDeep, air: .drifting, lights: [
            .init(x: 0.57, y: 0.37, size: 0.44),
        ]),
        .init(dungeonId: "infernal_throne", light: DarkFantasyTheme.shaftHell, air: .rising, lights: [
            .init(x: 0.20, y: 0.70, size: 0.50), .init(x: 0.80, y: 0.70, size: 0.50),
            .init(x: 0.50, y: 0.35, size: 0.35),
        ]),
        // Not a dungeon yet: `DungeonInfo.dragonLair`, added by the view.
        .init(dungeonId: DungeonInfo.dragonLairId, light: DarkFantasyTheme.shaftVoid, air: .drifting, lights: [
            .init(x: 0.46, y: 0.52, size: 0.34),
            .init(x: 0.10, y: 0.45, size: 0.18), .init(x: 0.90, y: 0.45, size: 0.18),
        ], sealY: 0.76, showsLord: false),
    ]

    /// The scene of a dungeon. One the app has no scene for yet (added on the
    /// server later) still gets a level: its boss pit, lit by its own colour.
    static func scene(for dungeon: DungeonInfo) -> DungeonShaftScene {
        all.first { $0.dungeonId == dungeon.id }
            ?? DungeonShaftScene(dungeonId: dungeon.id, light: dungeon.themeColor, air: .rising, lights: [])
    }

    var asset: String? {
        let name = "shaft-" + dungeonId.replacingOccurrences(of: "_", with: "-")
        return UIImage(named: name) != nil ? name : BossPit.asset(for: dungeonId)
    }

    /// Dungeons from the surface down. Unknown ones go to the bottom, by level.
    static func sorted(_ dungeons: [DungeonInfo]) -> [DungeonInfo] {
        func depth(_ dungeon: DungeonInfo) -> Int {
            all.firstIndex { $0.dungeonId == dungeon.id } ?? all.count
        }
        return dungeons.sorted { a, b in
            let (da, db) = (depth(a), depth(b))
            return da == db ? a.minLevel < b.minLevel : da < db
        }
    }
}

// MARK: - The dragon's lair

extension DungeonInfo {
    static let dragonLairId = "dragon_lair"

    /// The level under the last dungeon: the Fate Dragon, who deals the cards
    /// at hero creation. Sealed for everyone (2026-12-23, Art: the last map
    /// after all the bosses, closed for now; the fight comes later, for a team).
    /// Lives only in the shaft: it has no bosses, no cost and no way in, and it
    /// must not reach the dungeon list, the cache or the unlock chain. Once the
    /// server sends a dungeon with this id, that one takes its place.
    static let dragonLair = DungeonInfo(
        id: dragonLairId,
        name: "The Dragon's Lair",
        icon: "lock.fill",
        description: "He drank the last breath of a god. He has never lost a throw.",
        minLevel: 0, maxLevel: 0, energyCost: 0,
        bosses: [],
        themeColor: DarkFantasyTheme.shaftVoid,
        rewardIcons: []
    )

    /// The teaser above, not a dungeon the server knows.
    var isDragonLairTeaser: Bool { id == Self.dragonLairId && bosses.isEmpty }
}
