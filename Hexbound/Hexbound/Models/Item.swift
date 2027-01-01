import Foundation
import SwiftUI

struct Item: Codable, Identifiable {
    static var fallbackUpgradeStatBonusPerLevel: Int = 1

    let id: String
    var itemName: String
    var itemType: ItemType
    var rarity: ItemRarity
    var itemLevel: Int
    var upgradeLevel: Int?
    var isEquipped: Bool?
    var equippedSlot: String?
    var baseStats: [String: Int]?
    var rolledStats: [String: Int]?
    var buyPrice: Int?
    var sellPrice: Int?
    var setName: String?
    var specialEffect: String?
    var uniquePassive: String?
    var durability: Int?
    var maxDurability: Int?
    var description: String?
    var catalogId: String?
    var classRestriction: String?
    var imageUrl: String?
    var imageKey: String?
    var quantity: Int?
    var consumableType: String?
    var isTwoHanded: Bool?
    var authoritativeEffectiveStats: [String: Int]? = nil
    /// The bag as a grid: where it stands and how many cells it takes. Nil for
    /// a hero whose bag is the plain list.
    var bagSpot: BagSpot? = nil

    // No CodingKeys needed — Prisma sends camelCase which matches
    // Swift property names directly (itemName, itemType, etc.)

    var displayName: String {
        if let level = upgradeLevel, level > 0 {
            return "\(itemName.tr) +\(level)"
        }
        return itemName.tr
    }

    var totalStats: [String: Int] {
        var stats: [String: Int] = [:]
        if let base = baseStats {
            for (key, val) in base { stats[key, default: 0] += val }
        }
        if let rolled = rolledStats {
            for (key, val) in rolled { stats[key, default: 0] += val }
        }
        return stats
    }

    /// Stats including upgrade bonus. Prefer the authoritative server snapshot
    /// when present; otherwise fall back to local config-backed computation.
    var effectiveStats: [String: Int] {
        if let authoritativeEffectiveStats, !authoritativeEffectiveStats.isEmpty {
            return authoritativeEffectiveStats
        }

        let base = totalStats
        let level = upgradeLevel ?? 0
        guard level > 0 else { return base }
        var result: [String: Int] = [:]
        for (key, val) in base {
            result[key] = val + (level * Self.fallbackUpgradeStatBonusPerLevel)
        }
        return result
    }

    /// The total upgrade bonus currently applied per stat.
    var upgradeBonusPerStat: Int {
        if let authoritativeEffectiveStats,
           let level = upgradeLevel,
           level > 0 {
            let mergedStats = totalStats
            for key in authoritativeEffectiveStats.keys.sorted() {
                if let mergedValue = mergedStats[key],
                   let effectiveValue = authoritativeEffectiveStats[key] {
                    return max(0, (effectiveValue - mergedValue) / level)
                }
            }
        }
        return Self.fallbackUpgradeStatBonusPerLevel
    }

    /// Best-effort preview for the next upgrade step per stat.
    /// When the item already carries authoritative stats from the backend,
    /// derive the per-level increment from the merged base+rolled stat set;
    /// otherwise use the current config-backed per-level fallback.
    var upgradeIncrementPerStat: Int {
        if let level = upgradeLevel, level > 0 {
            let totalBonus = upgradeBonusPerStat
            return max(1, totalBonus)
        }
        return Self.fallbackUpgradeStatBonusPerLevel
    }

    /// What it is worth to a hero of this class: the one measure behind every
    /// "better" and "worse" in the game.
    func power(for heroClass: CharacterClass?) -> Double {
        GearWorth.power(effectiveStats, for: heroClass)
    }

    /// Upgrade pricing from /api/game/init (server: item-balance.ts). The
    /// defaults are the server's own formulas, for a server that predates
    /// these fields: round(150 × (n+1)^1.4), 40 gems, downgrade from +8.
    /// `upgradeCosts[n]` is the gold to attempt +n → +n+1.
    static var upgradeCosts: [Int] = (0..<10).map { Int((150 * pow(Double($0 + 1), 1.4)).rounded()) }
    /// Gem price of protection when no Protection Scroll is owned.
    static var upgradeProtectionGems: Int = 40
    /// From this level a failed attempt loses a level — the only levels where
    /// protection does anything (the server charges nothing below it).
    static var upgradeDowngradeFrom: Int = 8

    static func upgradeCost(atLevel level: Int) -> Int? {
        upgradeCosts.indices.contains(level) ? upgradeCosts[level] : nil
    }

    /// The share of the levels' own price that moving them to another piece
    /// costs (/shop/upgrade/move). Nil until the server names it: a server
    /// without the route sends nothing, and the button stays away.
    static var upgradeMoveShare: Double?

    /// Gold to move the upgrade of a +`from` piece onto a +`to` one. Counted as
    /// the server counts it (balance.ts `upgradeMoveCost`): two rounded sums.
    static func upgradeMoveCost(from: Int, to: Int) -> Int? {
        guard let share = upgradeMoveShare, from > to, from <= upgradeCosts.count else { return nil }
        func whole(_ levels: Int) -> Int {
            Int((Double(upgradeCosts.prefix(levels).reduce(0, +)) * share).rounded())
        }
        return whole(from) - whole(to)
    }

    /// Repair pricing from /api/game/init (server: `repairCost` in
    /// item-balance.ts). Defaults are the server's own.
    static var repairGoldPerPoint: Int = 5
    static var repairRarityMultipliers: [String: Double] = [
        "common": 1.0, "uncommon": 1.2, "rare": 1.5, "epic": 2.0, "legendary": 3.0,
    ]

    /// Gold to repair this item, exactly as /shop/repair charges it:
    /// ceil(missing × perPoint × rarity multiplier). It used to show 2 g per
    /// point, 2.5–7.5× less than the real charge.
    var repairCost: Int? {
        guard let dur = durability, let maxDur = maxDurability, dur < maxDur else { return nil }
        let mult = Self.repairRarityMultipliers[rarity.rawValue] ?? 1.0
        return Int((Double(maxDur - dur) * Double(Self.repairGoldPerPoint) * mult).rounded(.up))
    }

    /// Slot this item can go in (uses equippedSlot if set, otherwise derives from itemType)
    var equipSlot: String {
        if let slot = equippedSlot, !slot.isEmpty { return slot }
        return itemType.rawValue
    }

    /// Stat key → full display label mapping
    static let statLabels: [String: String] = [
        "str": tr("Strength", "Сила"), "agi": tr("Agility", "Ловкость"), "vit": tr("Vitality", "Живучесть"), "end": tr("Endurance", "Стойкость"),
        "int": tr("Intelligence", "Интеллект"), "wis": tr("Wisdom", "Мудрость"), "luk": tr("Luck", "Удача"), "cha": tr("Charisma", "Харизма"),
        "damageMin": tr("Min Damage", "Мин. урон"), "damageMax": tr("Max Damage", "Макс. урон"),
        "critChance": tr("Crit Chance", "Шанс крита"), "attackSpeed": tr("Attack Speed", "Скорость атаки"),
        "defense": tr("Defense", "Защита"), "hpBonus": tr("HP Bonus", "Бонус здоровья"), "manaBonus": tr("Mana Bonus", "Бонус маны"),
    ]

    static let rarityOrder: [ItemRarity: Int] = [
        .common: 1, .uncommon: 2, .rare: 3, .epic: 4, .legendary: 5
    ]

    // MARK: - Consumable Image Resolution

    /// Resolves imageKey for consumables — remaps legacy "pot_" keys and fills missing keys.
    /// Asset names match Supabase Storage (synced by sync-assets.sh).
    var resolvedImageKey: String? {
        // Non-consumables: return imageKey as-is
        if itemType != .consumable {
            return imageKey
        }
        return ConsumableCatalog.resolvedImageKey(
            consumableType: consumableType,
            catalogId: catalogId,
            imageKey: imageKey
        )
    }

    // MARK: - Consumable Icon Helpers

    /// SF Symbol name for consumable items based on consumableType
    var consumableIcon: String? {
        guard itemType == .consumable else { return nil }
        return ConsumableCatalog.systemIcon(
            consumableType: consumableType,
            catalogId: catalogId,
            imageKey: imageKey
        ) ?? "cross.vial.fill"
    }

    /// Tint color for consumable SF Symbol
    var consumableIconColor: Color? {
        guard itemType == .consumable else { return nil }
        return ConsumableCatalog.systemIconColor(
            consumableType: consumableType,
            catalogId: catalogId,
            imageKey: imageKey
        ) ?? DarkFantasyTheme.goldBright
    }
}

// MARK: - What gear is worth

/// Weighs stats for one class. The plain sum of them called a warlock's orb "better"
/// on a warrior, green arrow, Equip and all; since the worn gear counts in the damage
/// (#414) that advice makes him weaker (QA 2026-12-29).
enum GearWorth {
    /// The server's weights (item-balance.ts, DEFAULT_POWER_STAT_WEIGHTS).
    private static let weights: [String: Double] = [
        "str": 1, "agi": 1, "int": 1, "vit": 0.8, "end": 0.7, "wis": 0.7, "luk": 0.5, "cha": 0.3,
    ]

    /// What the class hits with.
    static func damageStat(of heroClass: CharacterClass) -> String {
        switch heroClass {
        case .warrior, .tank: "str"
        case .rogue: "agi"
        case .mage: "int"
        }
    }

    /// Damage stats of other classes (backend combat.ts: warrior and tank hit with STR,
    /// rogue with AGI, mage with INT). AGI also dodges and crits, so it is never idle.
    static func idleStats(of heroClass: CharacterClass) -> Set<String> {
        switch heroClass {
        case .warrior, .tank: ["int"]
        case .rogue: ["str", "int"]
        case .mage: ["str"]
        }
    }

    /// Without a class (nobody's hero is loaded yet) every stat counts.
    static func power(_ stats: [String: Int], for heroClass: CharacterClass?) -> Double {
        let idle = heroClass.map(idleStats) ?? []
        return stats.reduce(0) { sum, stat in
            idle.contains(stat.key) ? sum : sum + Double(stat.value) * (weights[stat.key] ?? 0)
        }
    }
}
