import Foundation

struct CombatData: Codable {
    let player: CombatFighter
    let enemy: CombatFighter
    let combatLog: [CombatLog]
    let result: CombatResultInfo
    let rewards: CombatRewards?
    let loot: [CombatLootItem]?
    let source: String?
    let matchId: String?
    let stamina: StaminaInfo?
    let postCombatHp: PostCombatHp?
    /// Dungeon-boss fights only (`/pvp/match/complete` with
    /// `opponent_type: dungeon_boss`): which floor fell and whether the
    /// dungeon is now cleared. nil for arena / bot / challenge fights.
    let dungeon: CombatDungeonResult?
    /// Halls this fight opened for the hero (`/pvp/match/complete`).
    var hallsWon: [HallWon]?
    /// The dice nest that fell out of the boss.
    var nestWon: DiceNestWon?
    /// The finger of the Right Hand the boss or beast held.
    var boneWon: FingerWon?

    // Memberwise init
    init(player: CombatFighter, enemy: CombatFighter, combatLog: [CombatLog], result: CombatResultInfo, rewards: CombatRewards? = nil, loot: [CombatLootItem]? = nil, source: String? = nil, matchId: String? = nil, stamina: StaminaInfo? = nil, postCombatHp: PostCombatHp? = nil, dungeon: CombatDungeonResult? = nil) {
        self.player = player
        self.enemy = enemy
        self.combatLog = combatLog
        self.result = result
        self.rewards = rewards
        self.loot = loot
        self.source = source
        self.matchId = matchId
        self.stamina = stamina
        self.postCombatHp = postCombatHp
        self.dungeon = dungeon
    }

    // No custom CodingKeys — APIClient's .convertFromSnakeCase handles
    // snake_case JSON keys automatically (combat_log → combatLog, etc.)
}

struct CombatFighter: Codable, Identifiable {
    let id: String
    let characterName: String
    let characterClass: CharacterClass
    /// Optional: `/pvp/match/complete` sends `origin: null` for bot and
    /// dungeon_boss opponents (their snapshot has no origin). A non-optional
    /// field here made every bot/boss fight fail to decode (AUDIT-2026-10-13 C1).
    let origin: CharacterOrigin?
    let level: Int
    let maxHp: Int
    let currentHp: Int?
    let avatar: String?
    /// No player stands behind him; nil = nobody asked, or an old server.
    var isBot: Bool? = nil

    init(id: String, characterName: String, characterClass: CharacterClass, origin: CharacterOrigin?, level: Int, maxHp: Int, currentHp: Int?, avatar: String?) {
        self.id = id
        self.characterName = characterName
        self.characterClass = characterClass
        self.origin = origin
        self.level = level
        self.maxHp = maxHp
        self.currentHp = currentHp
        self.avatar = avatar
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        characterClass = try container.decode(CharacterClass.self, forKey: .characterClass)
        // Tolerate null AND unknown origin strings — origin is display-only here.
        origin = (try? container.decodeIfPresent(CharacterOrigin.self, forKey: .origin)) ?? nil
        let name = try container.decode(String.self, forKey: .characterName)
        characterName = origin == nil ? BossNames.current(name) : name
        level = try container.decode(Int.self, forKey: .level)
        maxHp = try container.decode(Int.self, forKey: .maxHp)
        currentHp = try container.decodeIfPresent(Int.self, forKey: .currentHp)
        avatar = try container.decodeIfPresent(String.self, forKey: .avatar)
        isBot = try container.decodeIfPresent(Bool.self, forKey: .isBot)
    }

    // CodingKeys use camelCase raw values to work with .convertFromSnakeCase decoder.
    // The strategy converts JSON snake_case keys (character_name → characterName, max_hp → maxHp)
    // BEFORE matching against CodingKey raw values. Explicit snake_case mappings here would
    // cause double-conversion failure (character_name → characterName ≠ "character_name").
    // Only "class" needs an explicit mapping because it's a Swift reserved keyword.
    enum CodingKeys: String, CodingKey {
        case id
        case characterName
        case characterClass = "class"
        case origin, level
        case maxHp
        case currentHp
        case avatar, isBot
    }
}

struct CombatLog: Codable {
    let attackerId: String
    let action: String?
    let targetZone: String?
    let defendZone: String?
    let damage: Int
    let isCrit: Bool
    let isMiss: Bool
    let isDodge: Bool
    let isBlocked: Bool
    let statusApplied: String?
    let heal: Int?
    let damageType: String?
    let skillUsed: String?

    // No custom CodingKeys — .convertFromSnakeCase handles it:
    // attacker_id → attackerId, target_zone → targetZone, etc.

    init(attackerId: String, action: String?, targetZone: String?, defendZone: String?, damage: Int, isCrit: Bool, isMiss: Bool, isDodge: Bool, isBlocked: Bool, statusApplied: String?, heal: Int?, damageType: String?, skillUsed: String?) {
        self.attackerId = attackerId
        self.action = action
        self.targetZone = targetZone
        self.defendZone = defendZone
        self.damage = damage
        self.isCrit = isCrit
        self.isMiss = isMiss
        self.isDodge = isDodge
        self.isBlocked = isBlocked
        self.statusApplied = statusApplied
        self.heal = heal
        self.damageType = damageType
        self.skillUsed = skillUsed
    }

    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        attackerId = try container.decode(String.self, forKey: .attackerId)
        action = try container.decodeIfPresent(String.self, forKey: .action)
        targetZone = try container.decodeIfPresent(String.self, forKey: .targetZone)
        defendZone = try container.decodeIfPresent(String.self, forKey: .defendZone)
        damage = try container.decodeIfPresent(Int.self, forKey: .damage) ?? 0
        isCrit = try container.decodeIfPresent(Bool.self, forKey: .isCrit) ?? false
        isMiss = try container.decodeIfPresent(Bool.self, forKey: .isMiss) ?? false
        isDodge = try container.decodeIfPresent(Bool.self, forKey: .isDodge) ?? false
        isBlocked = try container.decodeIfPresent(Bool.self, forKey: .isBlocked) ?? false
        statusApplied = try container.decodeIfPresent(String.self, forKey: .statusApplied)
        heal = try container.decodeIfPresent(Int.self, forKey: .heal)
        damageType = try container.decodeIfPresent(String.self, forKey: .damageType)
        skillUsed = try container.decodeIfPresent(String.self, forKey: .skillUsed)
    }

    // CodingKeys use camelCase to work with .convertFromSnakeCase decoder
    enum CodingKeys: String, CodingKey {
        case attackerId, action, targetZone, defendZone, damage
        case isCrit, isMiss, isDodge, isBlocked
        case statusApplied, heal, damageType, skillUsed
    }
}

/// One side of a ladder crossing, as `/api/pvp/resolve` reports it.
struct TierSnapshotInfo: Codable {
    let tier: String
    /// "III" / "II" / "I", or nil for Master and above, which have no divisions.
    let division: String?
    /// Ready-to-render label: "Silver II", "Master".
    let label: String
    /// Global 0-based ladder position — the only safe way to compare two
    /// snapshots, since tier keys alone say nothing about order.
    let index: Int
}

/// Present only when the fight moved the player across a division or tier
/// boundary. The server resolves it against the live ladder, so a floor
/// edited in the admin balance panel is the one the promotion is measured
/// against; the client does no threshold maths of its own.
///
/// Challenger never appears here — it is a top-100 cutoff on the absolute
/// leaderboard, not a rating band, and resolve does not know anyone's rank.
struct TierChangeInfo: Codable {
    let direction: String
    /// True when the tier itself changed (Silver → Gold), false for a move
    /// between divisions of one tier. Only the former earns the ceremony.
    let isTierChange: Bool
    let from: TierSnapshotInfo
    let to: TierSnapshotInfo

    var isPromotion: Bool { direction == "promotion" }
}

struct CombatResultInfo: Codable {
    let isWin: Bool
    let winnerId: String?
    let goldReward: Int?
    let xpReward: Int?
    let turnsTaken: Int?
    let ratingChange: Int?
    /// Rating BEFORE the match. Combat V2 D-1 (shipped 2026-04-29) — used
    /// alongside `ratingAfter` to render delta + total in the END screen
    /// rewards block. `nil` on responses from a backend older than the D-1
    /// rollout; the view falls back to delta-only in that case.
    let ratingBefore: Int?
    /// Rating AFTER the match. See `ratingBefore`.
    let ratingAfter: Int?
    /// Set when this fight crossed a ladder boundary. See `TierChangeInfo`.
    /// `nil` on responses from a backend older than 2026-10-14, and on the
    /// overwhelming majority of fights, which move nobody anywhere.
    let tierChange: TierChangeInfo?
    let firstWinBonus: Bool?
    let leveledUp: Bool?
    let newLevel: Int?
    let statPointsAwarded: Int?
    let passivePointsAwarded: Int?
    /// Lost by a hair, and today's free rematch is still there: the same rival
    /// again at no cost (`InteractiveMatchStartRequest.rematchOf`).
    var freeRematch: Bool? = nil
    /// Today's rated fights with this rival are over: the fight paid, the rating stood.
    var ratingRests: Bool? = nil

    // No custom CodingKeys — .convertFromSnakeCase handles it:
    // is_win → isWin, winner_id → winnerId, etc.
}

struct CombatRewards: Codable {
    let gold: Int?
    let xp: Int?
}

/// Loot item from combat rewards
struct CombatLootItem: Codable, Identifiable {
    let id: String?
    let itemName: String?
    let name: String?          // backend sends both `name` and `item_name`
    let itemType: String?
    let rarity: String?
    let itemLevel: Int?
    let upgradeLevel: Int?
    let baseStats: [String: Int]?
    /// This copy's bonus over the catalogue, rolled when it dropped.
    let rolledStats: [String: Int]?
    let sellPrice: Int?
    let imageKey: String?
    let imageUrl: String?

    /// Stable identifier for SwiftUI — generated once, not on every access
    private let _stableId: String = UUID().uuidString
    var identifier: String { id ?? _stableId }

    /// Resolved display name — prefers itemName, falls back to name
    var displayName: String { itemName ?? name ?? tr("Unknown Item", "Неизвестная вещь") }

    /// The drop as a bag item, until the bag itself has loaded. nil for a shard.
    var asItem: Item? {
        guard let id, let type = itemType.flatMap(ItemType.init(rawValue:)) else { return nil }
        return Item(
            id: id,
            itemName: displayName,
            itemType: type,
            rarity: rarity.flatMap(ItemRarity.init(rawValue:)) ?? .common,
            itemLevel: itemLevel ?? 1,
            upgradeLevel: upgradeLevel,
            baseStats: baseStats,
            rolledStats: rolledStats,
            sellPrice: sellPrice,
            imageUrl: imageUrl,
            imageKey: imageKey
        )
    }

    private enum CodingKeys: String, CodingKey {
        case id, itemName, name, itemType, rarity, itemLevel, upgradeLevel, baseStats, rolledStats, sellPrice, imageKey, imageUrl
    }
}

struct PendingLootShard: Codable {
    let tier: String
    let amount: Int
}

struct PendingLootItem: Codable, Identifiable {
    let id: String?
    let itemName: String?
    let name: String?
    let type: String?
    let itemType: String?
    let rarity: String?
    let itemLevel: Int?
    let level: Int?
    let upgradeLevel: Int?
    let baseStats: [String: Int]?
    let stats: [String: Int]?
    let imageKey: String?
    let imageUrl: String?
    let sellPrice: Int?
    let description: String?
    let specialEffect: String?
    let quantity: Int?
    let amount: Int?
    let consumableType: String?
    let shard: PendingLootShard?

    private let stableId: String = UUID().uuidString
    var identifier: String { id ?? stableId }
    var displayName: String { itemName ?? name ?? tr("Unknown Item", "Неизвестная вещь") }
    var resolvedTypeKey: String { type ?? itemType ?? "weapon" }
    var rarityKey: String { rarity ?? "common" }
    var resolvedLevel: Int { itemLevel ?? level ?? 1 }
    var resolvedUpgradeLevel: Int { upgradeLevel ?? 0 }
    var resolvedStats: [String: Int]? { stats ?? baseStats }
    var resolvedQuantity: Int? { quantity ?? amount }
    var resolvedSellPrice: Int { sellPrice ?? 0 }
    var isGoldLike: Bool { resolvedTypeKey == "gold" || resolvedTypeKey == "currency" }
    var isShard: Bool { resolvedTypeKey == "shard" || shard != nil }

    var displayTitle: String {
        if isGoldLike, let quantity = resolvedQuantity {
            return tr("\(quantity) Gold", "\(quantity) золота")
        }
        if isShard, let shard {
            return tr("\(shard.tier.capitalized) Shard x\(shard.amount)", "Осколок «\(shard.tier.capitalized.tr)» ×\(shard.amount)")
        }
        return resolvedUpgradeLevel > 0 ? "\(displayName) +\(resolvedUpgradeLevel)" : displayName
    }

    init(_ combatLoot: CombatLootItem) {
        self.id = combatLoot.id
        self.itemName = combatLoot.itemName
        self.name = combatLoot.name
        self.type = combatLoot.itemType
        self.itemType = combatLoot.itemType
        self.rarity = combatLoot.rarity
        self.itemLevel = combatLoot.itemLevel
        self.level = combatLoot.itemLevel
        self.upgradeLevel = combatLoot.upgradeLevel
        self.baseStats = combatLoot.baseStats
        self.stats = nil
        self.imageKey = combatLoot.imageKey
        self.imageUrl = combatLoot.imageUrl
        self.sellPrice = nil
        self.description = nil
        self.specialEffect = nil
        self.quantity = nil
        self.amount = nil
        self.consumableType = nil
        self.shard = nil
    }

    private enum CodingKeys: String, CodingKey {
        case id
        case itemName
        case name
        case type
        case itemType
        case rarity
        case itemLevel
        case level
        case upgradeLevel
        case baseStats
        case stats
        case imageKey
        case imageUrl
        case sellPrice
        case description
        case specialEffect
        case quantity
        case amount
        case consumableType
        case shard
    }
}

/// Stamina info returned from combat endpoints
struct StaminaInfo: Codable {
    let current: Int
    let max: Int
}

/// Post-combat HP for both fighters
struct PostCombatHp: Codable {
    let player: Int?
    let enemy: Int?
}

/// The `dungeon` block of a dice dungeon-boss result. Keys arrive snake_case
/// and are decoded by `.convertFromSnakeCase` (floor_cleared → floorCleared).
struct CombatDungeonResult: Codable {
    let runId: String?
    let dungeonId: String?
    let floorCleared: Int?
    let isFinalBoss: Bool?
    let dungeonComplete: Bool?
    /// Where the rewards lie in his room; nil from a server before 2026-12-25.
    var room: DungeonRoomLoot? = nil
    var trainingDr: TrainingXpShare? = nil
}

/// How much of a boss's XP was paid: old bosses walked over and over in one day pay less.
struct TrainingXpShare: Codable {
    let clearsToday: Int
    let currentMultiplier: Double

    /// Said beside the XP when it was cut; nil when it was paid in full.
    var note: String? {
        guard currentMultiplier < 1 else { return nil }
        return tr("\(clearsToday) bosses today: \(Int((currentMultiplier * 100).rounded()))% of the XP", "Боссов за сегодня: \(clearsToday). Опыта: \(Int((currentMultiplier * 100).rounded()))%")
    }
}

/// What a slain boss left, by the thing it lies in. All of it is already in the
/// bag and counted in `rewards` and `loot`: the living dungeon only shows it.
struct DungeonRoomLoot: Codable {
    struct Pile: Codable {
        let gold: Int
        var items: [CombatLootItem]? = nil
    }

    /// Which time through the dungeon this is, from 1.
    let lap: Int
    let grave: Pile
    let chest: Pile
    /// The hero's first win over him only.
    let sack: Pile?
    /// One at three bosses of a dungeon, once per account.
    let gems: Int
}
