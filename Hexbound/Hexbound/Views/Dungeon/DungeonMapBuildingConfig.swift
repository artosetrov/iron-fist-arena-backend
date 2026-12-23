import SwiftUI

// MARK: - Dungeon Map Building Data Model

/// A dungeon node on the dungeon map (analogous to CityBuilding on the hub).
struct DungeonMapBuilding: Identifiable {
    let id: String               // dungeon slug (e.g. "training_camp")
    let imageName: String        // asset name in xcassets (e.g. "building-dungeon")
    let label: String            // display name
    let minLevel: Int            // level required to unlock
    var relativeX: CGFloat       // 0.0...1.0 position on terrain X
    var relativeY: CGFloat       // 0.0...1.0 position on terrain Y
    var relativeSize: CGFloat    // size relative to terrain height
    let glowColor: Color         // glow color on tap / idle
    let fallbackIcon: String     // SF Symbol fallback if asset missing
    let sortOrder: Int           // display order (0 = first dungeon)
}

// MARK: - Default Dungeon Map Configurations (hardcoded fallback)

/// 10 dungeons spread across the dungeon map.
/// Positions are rough defaults — admin editor overrides via server.
let defaultDungeonMapBuildings: [DungeonMapBuilding] = [
    DungeonMapBuilding(
        id: "training_camp",
        imageName: "building-dungeon-training-camp",
        label: "Training Camp",
        minLevel: 1,
        relativeX: 0.08,
        relativeY: 0.70,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "shield.lefthalf.filled",
        sortOrder: 0
    ),
    DungeonMapBuilding(
        id: "desecrated_catacombs",
        imageName: "building-dungeon-catacombs",
        label: "Catacombs",
        minLevel: 10,
        relativeX: 0.20,
        relativeY: 0.45,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "building.columns.fill",
        sortOrder: 1
    ),
    DungeonMapBuilding(
        id: "volcanic_forge",
        imageName: "building-dungeon-volcanic-forge",
        label: "Volcanic Forge",
        minLevel: 20,
        relativeX: 0.32,
        relativeY: 0.65,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "flame.fill",
        sortOrder: 2
    ),
    DungeonMapBuilding(
        id: "fungal_grotto",
        imageName: "building-dungeon-fungal-grotto",
        label: "Fungal Grotto",
        minLevel: 30,
        relativeX: 0.42,
        relativeY: 0.35,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "leaf.fill",
        sortOrder: 3
    ),
    DungeonMapBuilding(
        id: "scorched_mines",
        imageName: "building-dungeon-scorched-mines",
        label: "Scorched Mines",
        minLevel: 35,
        relativeX: 0.52,
        relativeY: 0.60,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "hammer.fill",
        sortOrder: 4
    ),
    DungeonMapBuilding(
        id: "frozen_abyss",
        imageName: "building-dungeon-frozen-abyss",
        label: "Frozen Abyss",
        minLevel: 40,
        relativeX: 0.62,
        relativeY: 0.30,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "snowflake",
        sortOrder: 5
    ),
    DungeonMapBuilding(
        id: "realm_of_light",
        imageName: "building-dungeon-realm-of-light",
        label: "Realm of Light",
        minLevel: 45,
        relativeX: 0.72,
        relativeY: 0.55,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "sun.max.fill",
        sortOrder: 6
    ),
    DungeonMapBuilding(
        id: "shadow_realm",   // DB slug (was "shadow_depths" — never matched a dungeon; AUDIT-2026-10-13 H11)
        imageName: "building-dungeon-shadow-depths",
        label: "Shadow Realm",
        minLevel: 50,
        relativeX: 0.80,
        relativeY: 0.40,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "moon.fill",
        sortOrder: 7
    ),
    DungeonMapBuilding(
        id: "clockwork_citadel",
        imageName: "building-dungeon-clockwork-citadel",
        label: "Clockwork Citadel",
        minLevel: 55,
        relativeX: 0.88,
        relativeY: 0.60,
        relativeSize: 0.18,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "gearshape.2.fill",
        sortOrder: 8
    ),
    DungeonMapBuilding(
        id: "infernal_throne",
        imageName: "building-dungeon-infernal-throne",
        label: "Infernal Throne",
        minLevel: 65,
        relativeX: 0.94,
        relativeY: 0.35,
        relativeSize: 0.20,
        glowColor: DarkFantasyTheme.glowFire,
        fallbackIcon: "crown.fill",
        sortOrder: 9
    ),
]

// MARK: - Resolved dungeon map buildings (server overrides → hardcoded defaults)

@MainActor
func resolvedDungeonMapBuildings(from cache: GameDataCache) -> [DungeonMapBuilding] {
    let overrides = cache.dungeonMapLayout

    // Hide buildings for dungeons the server no longer serves (is_active=false,
    // e.g. the over-level-cap ones). Only when we actually have a server list —
    // an empty/expired cache must not blank the map.
    let active: Set<String>? = cache.cachedDungeonList().map { Set($0.map(\.id)) }
    let visible = defaultDungeonMapBuildings.filter { b in
        guard let active, !active.isEmpty else { return true }
        return active.contains(b.id)
    }

    guard !overrides.isEmpty else { return visible }

    return visible.map { building in
        var b = building
        if let o = overrides[building.id] {
            b.relativeX = o.x
            b.relativeY = o.y
            if let size = o.size { b.relativeSize = size }
        }
        return b
    }
}

// MARK: - Next Available Dungeon

/// Returns the id of the next dungeon the player should tackle:
/// the first unlocked-and-not-completed building, using the same
/// sequential-unlock rules as `DungeonShaftView`. Returns `nil` if
/// nothing is currently available (all completed or all locked).
@MainActor
func nextAvailableDungeonId(from cache: GameDataCache, characterLevel: Int) -> String? {
    let buildings = resolvedDungeonMapBuildings(from: cache)
        .sorted { $0.sortOrder < $1.sortOrder }
    let progress = cache.dungeonProgress
    let dungeonList = cache.cachedDungeonList()

    func isCompleted(_ id: String) -> Bool {
        guard let defeated = progress[id] else { return false }
        let totalBosses = dungeonList?.first(where: { $0.id == id })?.totalBosses ?? 10
        return defeated >= totalBosses
    }

    func isLocked(_ building: DungeonMapBuilding) -> Bool {
        guard let idx = buildings.firstIndex(where: { $0.id == building.id }) else { return true }
        if idx == 0 {
            return characterLevel < building.minLevel
        }
        let prev = buildings[idx - 1]
        return !isCompleted(prev.id)
    }

    return buildings.first(where: { !isLocked($0) && !isCompleted($0.id) })?.id
}

// MARK: - Convenience

var dungeonMapBuildings: [DungeonMapBuilding] { defaultDungeonMapBuildings }
