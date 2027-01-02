import Foundation

/// Calls /api/game/init and populates AppState + GameDataCache with all hub data.
/// Replaces 5+ individual API calls the client would otherwise make on startup.
@MainActor
final class GameInitService {
    private let appState: AppState
    private let cache: GameDataCache

    init(appState: AppState, cache: GameDataCache) {
        self.appState = appState
        self.cache = cache
    }

    /// Load all game data in a single request.
    /// Falls back to individual CharacterService if game/init fails.
    func loadGameData() async {
        guard let charId = appState.currentCharacter?.id else { return }

        // Fetch the skins catalog alongside game/init rather than after it:
        // the boot path waits for both anyway, so this saves one round trip.
        let skinsFetch: Task<[AppearanceSkin]?, Never>? = cache.skins.isEmpty
            ? Task { await Self.fetchSkins() }
            : nil

        do {
            let response: GameInitResponse = try await APIClient.shared.get(
                APIEndpoints.gameInit,
                params: ["character_id": charId]
            )

            // The player may have picked another hero while this was in
            // flight; a late answer for the old one must not overwrite the
            // hero or its per-hero caches. Account-wide config still applies.
            let isCurrentHero = appState.currentCharacter?.id == charId
            if isCurrentHero {
                appState.currentCharacter = response.character
            }
            appState.currentUser = response.user
            appState.guestBind = response.guestBind
            StoreKitService.shared.appAccountToken = response.user.flatMap { UUID(uuidString: $0.id) }
            StoreKitService.shared.onCredited = { [weak appState = appState] in
                Task { @MainActor in
                    guard let appState else { return }
                    await CharacterService(appState: appState).refreshCharacterSilently()
                }
            }
            AnalyticsService.shared.currentCharacterId = response.character.id
            AnalyticsService.shared.trackSessionStart(
                characterId: response.character.id,
                level: response.character.level,
                characterClass: response.character.characterClass.rawValue
            )
            // Tie crash reports to the session that produced them — account id
            // only, no email or display name.
            ObservabilityService.setUser(id: response.user?.id)
            if isCurrentHero {
                appState.cachedInventory = response.inventoryItems
                appState.cachedTypedQuests = response.quests
                appState.cachedDailyLogin = response.dailyLogin
            }

            // BUG-53: auto-open the Daily Login modal at most once per local
            // calendar day. Decision happens here — the exact moment we know
            // fresh server state — so subsequent NavigationStack pop-backs,
            // re-entries, or `.task` re-fires can never retrigger the popup.
            // `maybeEnqueueDailyLogin` also syncs `dailyLoginCanClaim` for the
            // hub badge, so HubView no longer needs its own daily-login probe.
            appState.maybeEnqueueDailyLogin()
            appState.offerBindingInCity()

            cache.gameConfig = GameConfig(config: response.config)
            Item.fallbackUpgradeStatBonusPerLevel = response.config.upgradeStatBonusPerLevel
            if let costs = response.config.upgradeCosts, !costs.isEmpty {
                Item.upgradeCosts = costs
            }
            if let gems = response.config.upgradeProtectionGems {
                Item.upgradeProtectionGems = gems
            }
            Item.upgradeMoveShare = response.config.upgradeMoveShare
            if let level = response.config.upgradeDowngradeFrom {
                Item.upgradeDowngradeFrom = level
            }
            if let potions = response.config.staminaPotionsPerDay {
                AppConstants.staminaPotionsPerDay = potions
            }
            if let perPoint = response.config.repairGoldPerPoint {
                Item.repairGoldPerPoint = perPoint
            }
            if let multipliers = response.config.repairRarityMultipliers {
                Item.repairRarityMultipliers = multipliers
            }
            // The PvP ladder is server-authored from here on. Keeps its
            // bundled fallback if the payload predates `pvpLadder` or carries
            // a ladder that cannot be rendered.
            PvPLadder.adopt(response.config.pvpLadder)
            cache.cacheFeatureFlags(response.featureFlags.compactMapValues(\.boolValue))

            // Calculate server time delta for client-side stamina calculation
            if let serverDate = Self.parseServerDate(response.serverTime) {
                cache.serverTimeDelta = Date().timeIntervalSince(serverDate)
            }

            cache.isInitLoaded = true
        } catch {
            #if DEBUG
            print("[GameInitService] game/init failed: \(error). Falling back to individual loads.")
            #endif
            // Fallback — load character individually
            let charService = CharacterService(appState: appState)
            await charService.loadCharacter()
        }

        if let skins = await skinsFetch?.value, cache.skins.isEmpty {
            cache.cacheSkins(skins)
        }
    }

    // MARK: - Skins Loader

    /// Non-critical: on failure avatars fall back to the skin key itself.
    private nonisolated static func fetchSkins() async -> [AppearanceSkin]? {
        do {
            let response: AppearancesResponse = try await APIClient.shared.get(APIEndpoints.appearances)
            return response.skins
        } catch {
            return nil
        }
    }

    // MARK: - Helpers

    private static func parseServerDate(_ value: String) -> Date? {
        let fractional = ISO8601DateFormatter()
        fractional.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        if let date = fractional.date(from: value) {
            return date
        }

        let plain = ISO8601DateFormatter()
        plain.formatOptions = [.withInternetDateTime]
        return plain.date(from: value)
    }
}

private struct GameInitResponse: Decodable {
    let user: CurrentUserSnapshot?
    let character: Character
    let equipment: [GameInitEquipmentInventoryEntry]
    let consumables: [GameInitConsumableInventoryEntry]
    let quests: [Quest]
    let dailyLogin: DailyLoginData
    let config: GameInitConfigPayload
    let featureFlags: [String: JSONValue]
    let serverTime: String
    /// Only for a guest; an older server does not send it.
    let guestBind: GuestBindOffer?

    var inventoryItems: [Item] {
        equipment.map(\.toItem) + consumables.compactMap(\.toItem)
    }
}

private struct GameInitEquipmentInventoryEntry: Decodable {
    let id: String
    let upgradeLevel: Int
    let durability: Int
    let maxDurability: Int
    let isEquipped: Bool
    let equippedSlot: String?
    let rolledStats: [String: Int]?
    let effectiveStats: [String: Int]?
    let item: GameInitItemRecord

    var toItem: Item {
        Item(
            id: id,
            itemName: item.itemName,
            itemType: item.itemType,
            rarity: item.rarity,
            itemLevel: item.itemLevel,
            upgradeLevel: upgradeLevel,
            isEquipped: isEquipped,
            equippedSlot: equippedSlot,
            baseStats: item.baseStats,
            rolledStats: rolledStats,
            buyPrice: item.buyPrice,
            sellPrice: item.sellPrice,
            setName: item.setName,
            specialEffect: item.specialEffect,
            uniquePassive: item.uniquePassive,
            durability: durability,
            maxDurability: maxDurability,
            description: item.description,
            catalogId: item.catalogId,
            classRestriction: item.classRestriction,
            imageUrl: item.imageUrl,
            imageKey: item.imageKey,
            quantity: nil,
            consumableType: nil,
            authoritativeEffectiveStats: effectiveStats
        )
    }
}

private struct GameInitItemRecord: Decodable {
    let catalogId: String?
    let itemName: String
    let itemType: ItemType
    let rarity: ItemRarity
    let itemLevel: Int
    let baseStats: [String: Int]?
    let setName: String?
    let specialEffect: String?
    let uniquePassive: String?
    let imageUrl: String?
    let imageKey: String?
    let classRestriction: String?
    let description: String?
    let buyPrice: Int?
    let sellPrice: Int?
}

private struct GameInitConsumableInventoryEntry: Decodable {
    let id: String
    let consumableType: String
    let quantity: Int

    var toItem: Item? {
        guard quantity > 0 else { return nil }

        let canonicalID = ConsumableCatalog.canonicalID(
            consumableType: consumableType,
            catalogId: consumableType,
            imageKey: nil
        )
        let displayName = canonicalID.map(ConsumableCatalog.displayName(for:))
            ?? ConsumableCatalog.displayName(forKnownOrRaw: consumableType)
        let imageKey = ConsumableCatalog.resolvedImageKey(
            consumableType: consumableType,
            catalogId: consumableType,
            imageKey: nil
        )
        let rarity = canonicalID.flatMap(ConsumableCatalog.rarity(for:)) ?? .common

        return Item(
            id: id,
            itemName: displayName,
            itemType: .consumable,
            rarity: rarity,
            itemLevel: 1,
            upgradeLevel: nil,
            isEquipped: false,
            equippedSlot: nil,
            baseStats: nil,
            rolledStats: nil,
            buyPrice: nil,
            sellPrice: nil,
            setName: nil,
            specialEffect: nil,
            uniquePassive: nil,
            durability: nil,
            maxDurability: nil,
            description: nil,
            catalogId: consumableType,
            classRestriction: nil,
            imageUrl: nil,
            imageKey: imageKey,
            quantity: quantity,
            consumableType: consumableType
        )
    }
}

private struct GameInitConfigPayload: Decodable {
    let staminaMax: Int
    let staminaRegenMinutes: Int
    let pvpStaminaCost: Int
    let freePvpPerDay: Int
    let upgradeChances: [Int]
    let upgradeStatBonusPerLevel: Int
    /// Optional: older servers do not send prices; the client then keeps the
    /// server's default formulas (see the statics on Item).
    let upgradeCosts: [Int]?
    let upgradeProtectionGems: Int?
    let upgradeDowngradeFrom: Int?
    let upgradeMoveShare: Double?
    let repairGoldPerPoint: Int?
    let staminaPotionsPerDay: Int?
    let repairRarityMultipliers: [String: Double]?
    let maxLevel: Int
    let statPointsPerLevel: Int
    let pvpWinGold: Int
    let pvpLossGold: Int
    let pvpWinXp: Int
    let pvpLossXp: Int
    /// Optional: older servers do not send the first win's multipliers; the
    /// client then keeps the server's default (`AppConstants.firstWinMultiplier`).
    let firstWinGoldMult: Double?
    let firstWinXpMult: Double?
    let winStreakBonuses: [Double]?
    let critMultiplier: Double
    let maxCritChance: Int
    let maxDodgeChance: Int
    let dailyLoginRewards: [DailyLoginRewardDef]
    let gemCosts: GameInitGemCosts
    let interactiveCombatEnabled: Bool
    /// PvP tier ladder — see `PvPLadder`. Optional so a client built against
    /// this payload still decodes a response from a server that has not
    /// deployed the ladder contract yet.
    let pvpLadder: PvPLadder?
}

private struct GameInitGemCosts: Decodable {
    let goldMineSlotCost: Int
    let goldMineBoost: Int
    let staminaRefill: Int
    let extraPvpCombat: Int
}

private extension GameConfig {
    init(config: GameInitConfigPayload) {
        staminaMax = config.staminaMax
        staminaRegenMinutes = config.staminaRegenMinutes
        pvpStaminaCost = config.pvpStaminaCost
        freePvpPerDay = config.freePvpPerDay
        upgradeChances = config.upgradeChances
        upgradeStatBonusPerLevel = config.upgradeStatBonusPerLevel
        maxLevel = config.maxLevel
        statPointsPerLevel = config.statPointsPerLevel
        pvpWinGold = config.pvpWinGold
        pvpLossGold = config.pvpLossGold
        pvpWinXp = config.pvpWinXp
        pvpLossXp = config.pvpLossXp
        firstWinGoldMult = config.firstWinGoldMult ?? AppConstants.firstWinMultiplier
        firstWinXpMult = config.firstWinXpMult ?? AppConstants.firstWinMultiplier
        winStreakBonuses = config.winStreakBonuses ?? AppConstants.winStreakBonuses
        critMultiplier = config.critMultiplier
        maxCritChance = config.maxCritChance
        maxDodgeChance = config.maxDodgeChance
        dailyLoginRewards = config.dailyLoginRewards
        goldMineSlotCostGems = config.gemCosts.goldMineSlotCost
        goldMineBoostGems = config.gemCosts.goldMineBoost
        staminaRefillGems = config.gemCosts.staminaRefill
        extraPvpCombatGems = config.gemCosts.extraPvpCombat
        interactiveCombatEnabled = config.interactiveCombatEnabled
    }
}

private enum JSONValue: Decodable {
    case string(String)
    case number(Double)
    case bool(Bool)
    case array([JSONValue])
    case object([String: JSONValue])
    case null

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()

        if container.decodeNil() {
            self = .null
        } else if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else if let value = try? container.decode(String.self) {
            self = .string(value)
        } else if let value = try? container.decode([String: JSONValue].self) {
            self = .object(value)
        } else if let value = try? container.decode([JSONValue].self) {
            self = .array(value)
        } else {
            throw DecodingError.dataCorruptedError(
                in: container,
                debugDescription: "Unsupported JSON value in game/init payload"
            )
        }
    }

    var boolValue: Bool? {
        switch self {
        case .bool(let value):
            return value
        case .null:
            return nil
        default:
            return nil
        }
    }
}
