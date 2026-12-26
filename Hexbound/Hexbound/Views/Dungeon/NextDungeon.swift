import Foundation

/// The dungeons in the order they open. The first asks for a level, every next
/// one for the last boss of the one before it (the same rule as `OpenWorldView`).
private let dungeonOrder: [(id: String, minLevel: Int)] = [
    ("training_camp", 1),
    ("desecrated_catacombs", 10),
    ("volcanic_forge", 20),
    ("fungal_grotto", 30),
    ("scorched_mines", 35),
    ("frozen_abyss", 40),
    ("realm_of_light", 45),
    ("shadow_realm", 50),
    ("clockwork_citadel", 55),
    ("infernal_throne", 65),
]

/// The next dungeon to tackle: the first that is open and not cleared. `nil`
/// when all are cleared or locked.
@MainActor
func nextAvailableDungeonId(from cache: GameDataCache, characterLevel: Int) -> String? {
    let served = cache.cachedDungeonList()
    // Leave out what the server no longer serves; an empty cache hides nothing.
    let active = Set((served ?? []).map(\.id))
    let order = dungeonOrder.filter { active.isEmpty || active.contains($0.id) }

    func isCompleted(_ id: String) -> Bool {
        guard let defeated = cache.dungeonProgress[id] else { return false }
        return defeated >= (served?.first(where: { $0.id == id })?.totalBosses ?? 10)
    }

    for (index, dungeon) in order.enumerated() {
        let isLocked = index == 0 ? characterLevel < dungeon.minLevel : !isCompleted(order[index - 1].id)
        if !isLocked, !isCompleted(dungeon.id) { return dungeon.id }
    }
    return nil
}
