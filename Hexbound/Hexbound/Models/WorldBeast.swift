import Foundation

/// A beast hiding at a point of the open world (`/api/world/beasts`). It
/// drops the hero's Brood set: armour or its weapon. One win a day pays.
struct WorldBeast: Decodable, Identifiable, Hashable {
    struct Drop: Decodable, Hashable {
        let name: String
        let type: String
        let rarity: String
        let level: Int
        let imageKey: String
        let baseStats: [String: Int]
        let classRestriction: String?
        let description: String
    }

    let id: String
    let name: String
    /// `WorldSpot.name` of the point it hides at.
    let spot: String
    let line: String
    let level: Int
    let hp: Int
    let unlockLevel: Int
    let unlocked: Bool
    let beatenToday: Bool
    let staminaCost: Int
    let dropChance: Int
    let setName: String
    let drops: [Drop]
    /// The finger of the Right Hand it holds; nil for most, and while the raid is shut.
    var finger: FingerHolder?
    /// What its level weighs against the hero (server, lib/game/level-gap.ts);
    /// nil when it does not stand above him, and on a server before 2026-12-29.
    var levelGap: LevelGapLine?

    /// "Seven Scars armour, 40%".
    var dropTitle: String {
        drops.count == 1 ? "\(drops[0].name) \(dropChance)%" : tr("\(setName) armour \(dropChance)%", "Броня сета «\(setName)» \(dropChance)%")
    }

    var loot: [LootPreview] {
        drops.map { drop in
            let rarity = ItemRarity(rawValue: drop.rarity) ?? .epic
            return LootPreview(
                icon: "shippingbox.fill", name: drop.name,
                detail: "\(rarity.rawValue.capitalized) · \(dropChance)%",
                imageKey: drop.imageKey, rarity: rarity, itemTypeRaw: drop.type,
                chance: dropChance, level: drop.level, stats: drop.baseStats,
                classRestriction: drop.classRestriction, blurb: drop.description)
        }
    }
}

struct WorldBeastsResponse: Decodable {
    let beasts: [WorldBeast]
}

extension WorldBeast {
    /// The beasts as bosses, so the battle screen can put one on its stage
    /// before the server answers. Numbers mirror `world-beasts.ts`; the fight
    /// itself always runs on the server's.
    static let bosses: [String: BossInfo] = [
        "beast_rootmother": boss(1, "The Rootmother", 30, 2790, "rootmother"),
        "beast_pool_keeper": boss(2, "The Pool Keeper", 32, 3000, "pool-keeper"),
        "beast_face_in_the_ice": boss(3, "The Face in the Ice", 40, 4230, "face-in-the-ice"),
        "beast_rime_scavenger": boss(4, "The Rime Scavenger", 42, 4625, "rime-scavenger"),
        "beast_snuffer": boss(5, "The Snuffer", 50, 6830, "snuffer"),
        "beast_nameless_drowned": boss(6, "The Nameless Drowned", 50, 6830, "nameless-drowned"),
    ]

    static func boss(named name: String) -> BossInfo? {
        bosses.values.first { $0.name.lowercased() == name.lowercased() }
    }

    /// Whose hall stands behind it in the fight.
    static func hall(forBossName name: String) -> String? {
        guard let level = boss(named: name)?.level else { return nil }
        return level < 40 ? "fungal_grotto" : level < 50 ? "frozen_abyss" : "shadow_realm"
    }

    private static func boss(_ id: Int, _ name: String, _ level: Int, _ hp: Int, _ art: String) -> BossInfo {
        // Beasts have one picture; the portrait falls back to it.
        BossInfo(id: id, name: name, level: level, hp: hp, description: "",
                 portraitImage: "boss-\(art)-full", fullImage: "boss-\(art)-full", loot: [])
    }
}
