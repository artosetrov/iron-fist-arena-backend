import Foundation

@MainActor
final class InventoryService {
    private struct InventoryMutationBody: Encodable {
        let characterId: String
        let inventoryId: String
    }

    private struct InventorySnapshotResponse: Codable {
        let equipment: [EquipmentInventoryEntry]
        let consumables: [ConsumableInventoryEntry]
        let inventorySlots: Int
        /// The bag as a grid. Absent: the plain list.
        let bag: BagGrid?

        func toItems(
            consumableMapper: (ConsumableInventoryEntry) -> Item?
        ) -> [Item] {
            equipment.map { $0.toItem() } + consumables.compactMap(consumableMapper)
        }
    }

    private struct EquipmentInventoryEntry: Codable {
        let id: String
        let upgradeLevel: Int
        let durability: Int
        let maxDurability: Int
        let isEquipped: Bool
        let equippedSlot: String?
        let rolledStats: [String: Int]?
        let isTwoHanded: Bool?
        let effectiveStats: [String: Int]?
        /// The bag as a grid: its cell and its size in cells.
        let bagX: Int?
        let bagY: Int?
        let bagW: Int?
        let bagH: Int?
        let item: InventoryItemRecord

        func toItem() -> Item {
            var made = Item(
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
                isTwoHanded: isTwoHanded,
                authoritativeEffectiveStats: effectiveStats
            )
            if let bagW, let bagH {
                made.bagSpot = BagSpot(x: bagX, y: bagY, w: bagW, h: bagH)
            }
            return made
        }
    }

    private struct InventoryItemRecord: Codable {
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
        let catalogId: String?
        let buyPrice: Int?
        let sellPrice: Int?
    }

    private struct ConsumableInventoryEntry: Codable {
        let id: String
        let consumableType: String
        let quantity: Int
        /// The bag as a grid: the stack's cell.
        let bagX: Int?
        let bagY: Int?
    }

    private struct BagMoveBody: Encodable {
        let characterId: String
        let id: String
        let kind: String
        let x: Int
        let y: Int
    }

    private struct InventoryExpandRequest: Encodable {
        let characterId: String
    }

    private struct InventorySellResponse: Decodable {
        let gold: Int
        let soldFor: Int
    }

    private struct ConsumableUseBody: Encodable {
        let characterId: String
        let consumableType: String
    }

    private struct ConsumableResourceDelta: Decodable {
        let before: Int
        let after: Int
        let max: Int
        let restored: Int
    }

    private struct ConsumableUseResponse: Decodable {
        let used: Bool?
        let consumableType: String?
        let itemName: String?
        let stamina: ConsumableResourceDelta?
        let health: ConsumableResourceDelta?
        let remainingQuantity: Int?
        let potionsUsedToday: Int?
    }

    private struct InventoryExpandResponse: Decodable {
        let inventorySlots: Int
        let gold: Int
    }

    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    /// Items sold in this session. A list the server made before the sale (an equip sent just
    /// before it, a load still on its way) has the item in it and put it back into the bag
    /// (Art, 2026-12-26). Every list from the server passes through `withoutSold`.
    private static var sold: Set<String> = []

    private static func withoutSold(_ items: [Item]) -> [Item] {
        sold.isEmpty ? items : items.filter { !sold.contains($0.id) }
    }

    // MARK: - Load Inventory

    func loadInventory() async -> LoadOutcome<[Item]> {
        // No character yet (switching, or the screen raced hydration). Nothing
        // is known — assigning and caching [] here would recreate the exact bug
        // LoadOutcome exists to prevent.
        guard let charId = appState.currentCharacter?.id else { return .skipped }
        do {
            let response: InventorySnapshotResponse = try await APIClient.shared.get(
                APIEndpoints.inventory,
                // grid=1: this build can draw the bag as a grid. The server
                // sends one only where its flag is open for this player.
                params: ["character_id": charId, "grid": "1"]
            )
            appState.currentCharacter?.inventorySlots = response.inventorySlots
            appState.cachedBag = response.bag
            let allItems = Self.withoutSold(response.toItems(consumableMapper: mapConsumableToItem))
            // Pre-compute item alpha-trim rects off main so the Hero grid
            // renders without per-cell pixel scans.
            ItemImageView.prewarm(keys: allItems.map(\.imageKey))

            appState.cachedInventory = allItems
            return .loaded(allItems)
        } catch {
            #if DEBUG
            print("[InventoryService] Network error: \(error)")
            #endif
            // Toast ONLY when there is content on screen. The view's error
            // page (showsErrorState) appears exactly when the list is empty,
            // so toasting that case gave two messages for one event; the warm
            // cache case showed nothing at all. Inverted 2026-10-14.
            if appState.cachedInventory != nil {
                appState.showToast(tr("Failed to load inventory", "Сумка не загрузилась"), subtitle: tr("Check connection and try again", "Проверь связь и попробуй ещё раз"), type: .error, actionLabel: tr("Retry", "Ещё раз")) { [appState] in
                    // The service usually lives for one call: capture the state, not self.
                    Task { @MainActor in
                        _ = await InventoryService(appState: appState).loadInventory()
                    }
                }
            }
            // The warm cache is NOT returned as if it were a fresh load — the
            // caller keeps whatever it already shows and now learns the refresh
            // failed, instead of silently re-caching stale data as current.
            return .failed(error)
        }
    }

    // MARK: - Equip

    /// - Parameter countsForFTUE: `false` for the automatic starter-weapon equip,
    ///   so it doesn't tick the player's own "Gear up" objective.
    func equip(inventoryId: String, countsForFTUE: Bool = true) async -> [Item]? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            let response: InventorySnapshotResponse = try await APIClient.shared.post(
                APIEndpoints.inventoryEquip,
                body: InventoryMutationBody(characterId: charId, inventoryId: inventoryId)
            )
            // FTUE: mark gear up complete on first equip
            if countsForFTUE { TutorialManager.shared.completeFTUEObjective(.gearUp) }
            // No haptic here: the EQUIP button already fired one on the tap.
            // This one landed a round trip later and read as lag.
            appState.currentCharacter?.inventorySlots = response.inventorySlots
            appState.cachedBag = response.bag
            return Self.withoutSold(response.toItems(consumableMapper: mapConsumableToItem))
        } catch let error as APIError {
            if case .clientError(_, let message, _) = error {
                appState.showToast(message, type: .error)
            } else {
                appState.showToast(tr("Equip failed", "Не надевается"), subtitle: tr("Item may have class or level restrictions", "Возможно, вещь не для твоего класса или уровня"), type: .error)
            }
            return nil
        } catch {
            appState.showToast(tr("Equip failed", "Не надевается"), subtitle: tr("Item may have class or level restrictions", "Возможно, вещь не для твоего класса или уровня"), type: .error)
            return nil
        }
    }

    // MARK: - Unequip

    func unequip(inventoryId: String) async -> [Item]? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            let response: InventorySnapshotResponse = try await APIClient.shared.post(
                APIEndpoints.inventoryUnequip,
                body: InventoryMutationBody(characterId: charId, inventoryId: inventoryId)
            )
            appState.currentCharacter?.inventorySlots = response.inventorySlots
            appState.cachedBag = response.bag
            return Self.withoutSold(response.toItems(consumableMapper: mapConsumableToItem))
        } catch let APIError.clientError(_, message, _) {
            appState.showToast(message, subtitle: tr("Item returned to its slot", "Вещь вернулась на место"), type: .error)
            return nil
        } catch {
            appState.showToast(tr("Unequip failed", "Не снимается"), subtitle: tr("Check connection and try again", "Проверь связь и попробуй ещё раз"), type: .error)
            return nil
        }
    }

    // MARK: - Sell

    /// Sells an item. Returns true on success, false on failure.
    /// Does NOT reload full inventory — caller should remove item locally.
    func sell(inventoryId: String) async -> SellResult? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        Self.sold.insert(inventoryId)
        do {
            let response: InventorySellResponse = try await APIClient.shared.post(
                APIEndpoints.inventorySell,
                body: InventoryMutationBody(characterId: charId, inventoryId: inventoryId)
            )
            appState.currentCharacter?.gold = response.gold
            HapticManager.light()
            return SellResult(gold: response.gold, soldFor: response.soldFor)
        } catch {
            Self.sold.remove(inventoryId)
            appState.showToast(tr("Sell failed", "Продать не удалось"), subtitle: tr("Unequip item first, then try again", "Сначала сними вещь, потом попробуй снова"), type: .error)
            return nil
        }
    }

    struct SellResult {
        let gold: Int
        let soldFor: Int
    }

    // MARK: - Use Consumable

    /// Uses an item/consumable. Returns true on success, false on failure.
    /// Does NOT reload full inventory — caller should update quantity locally.
    func useItem(inventoryId: String, consumableType: String? = nil) async -> Bool {
        guard let charId = appState.currentCharacter?.id else { return false }
        do {
            let response: ConsumableUseResponse

            if let consumableType = consumableType {
                // Consumable from consumableInventory — use /api/consumables/use
                response = try await APIClient.shared.post(
                    APIEndpoints.consumablesUse,
                    body: ConsumableUseBody(characterId: charId, consumableType: consumableType)
                )
            } else {
                // Equipment-based consumable — use /api/inventory/use
                response = try await APIClient.shared.post(
                    APIEndpoints.inventoryUse,
                    body: InventoryMutationBody(characterId: charId, inventoryId: inventoryId)
                )
            }

            // Update character stats from server response (corrects optimistic estimates)
            if var char = appState.currentCharacter {
                if let stamina = response.stamina {
                    char.currentStamina = stamina.after
                    char.staminaPotionsToday = response.potionsUsedToday ?? (char.staminaPotionsToday ?? 0) + 1
                }
                if let health = response.health {
                    char.currentHp = health.after
                }
                appState.currentCharacter = char
            }
            // Don't nil cachedInventory — caller already applied optimistic update.
            // Server confirmed success, so the optimistic state is correct.

            // Bug #10: refresh quest cache in background so the Alchemist
            // (consumable_use) daily quest progress and Claim button update
            // across Hub widgets (QuestRewardWidget, ActiveQuestBanner) and
            // the Daily Quests screen after a consumable use.
            // STALE-WHILE-REVALIDATE: keep existing cachedTypedQuests visible
            // (don't nil it) so dependent widgets don't flash empty during the
            // ~200ms refetch — the background task overwrites on success.
            let appStateRef = appState
            Task { @MainActor in
                // Fire-and-forget: if the refresh fails, the next screen
                // appearance will retry. No UI surface here to show an error.
                _ = try? await QuestService(appState: appStateRef).loadQuests()
            }

            return true
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            case .rateLimited(let message):
                // The daily potion cap is a 429 with its own words. It read
                // "Item may be on cooldown" (QA 2026-12-28).
                appState.showToast(message, type: .error)
            case .serverError(_, let message):
                appState.showToast(message, type: .error)
            default:
                appState.showToast(tr("Failed to use item", "Не удалось использовать"), subtitle: tr("Item may be on cooldown", "Возможно, ещё не перезарядилась"), type: .error)
            }
            return false
        } catch {
            appState.showToast(tr("Failed to use item", "Не удалось использовать"), subtitle: tr("Item may be on cooldown", "Возможно, ещё не перезарядилась"), type: .error)
            return false
        }
    }

    // MARK: - Expand Inventory

    func expandInventory() async -> Int? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            let response: InventoryExpandResponse = try await APIClient.shared.post(
                APIEndpoints.inventoryExpand,
                body: InventoryExpandRequest(characterId: charId)
            )
            // Single write-back to avoid @Observable re-entrant access
            if var char = appState.currentCharacter {
                char.inventorySlots = response.inventorySlots
                char.gold = response.gold
                appState.currentCharacter = char
            }
            HapticManager.light()
            return response.inventorySlots
        } catch let error as APIError {
            if case .clientError(_, let message, _) = error {
                appState.showToast(message, type: .error)
            } else {
                appState.showToast(tr("Failed to expand inventory", "Сумка не расширилась"), subtitle: tr("Check your gold balance", "Проверь, хватает ли золота"), type: .error)
            }
            return nil
        } catch {
            appState.showToast(tr("Failed to expand inventory", "Сумка не расширилась"), subtitle: tr("Check your gold balance", "Проверь, хватает ли золота"), type: .error)
            return nil
        }
    }

    // MARK: - Helpers

    // MARK: - Optimistic potion estimates
    //
    // Mirror of the backend defaults in lib/game/consumable-effects.ts
    // (health: small 25% / medium 50% / large 100% of max HP; stamina:
    // small 30 / medium 60 / large full). The optimistic bar used a flat
    // "30% of max, at least 50" for every potion, so it overshot or
    // undershot and visibly jumped when the server answered. Server values
    // stay authoritative (admin config can override these).

    static func estimatedHpRestore(consumableType: String?, maxHp: Int) -> Int {
        let fraction: Double
        switch consumableType {
        case "health_potion_small": fraction = 0.25
        case "health_potion_medium": fraction = 0.5
        case "health_potion_large": fraction = 1.0
        default: fraction = 0.3
        }
        return max(1, Int(Double(maxHp) * fraction))
    }

    static func estimatedStaminaRestore(consumableType: String?, maxStamina: Int) -> Int {
        switch consumableType {
        case "stamina_potion_small": return 30
        case "stamina_potion_medium": return 60
        case "stamina_potion_large": return maxStamina
        default: return max(Int(Double(maxStamina) * 0.3), 20)
        }
    }

    // MARK: - Consumable Helpers

    /// Maps a consumable inventory entry to an Item for display in the inventory grid.
    private func mapConsumableToItem(_ entry: ConsumableInventoryEntry) -> Item? {
        guard entry.quantity > 0 else { return nil }

        let id = entry.id
        let consumableType = entry.consumableType
        let quantity = entry.quantity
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

        var made = Item(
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
        // A stack takes one cell. Read only when the bag is a grid.
        made.bagSpot = BagSpot(x: entry.bagX, y: entry.bagY, w: 1, h: 1)
        return made
    }

    // MARK: - The bag as a grid

    /// Puts a thing on a cell. Nil when the server said no; the caller puts it back.
    func moveInBag(_ item: Item, x: Int, y: Int) async -> BagLayoutResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        let body = BagMoveBody(
            characterId: charId,
            id: item.id,
            kind: item.itemType == .consumable ? "stack" : "gear",
            x: x,
            y: y
        )
        return await bagCall(APIEndpoints.inventoryBagMove, body: body, failure: "It does not fit there")
    }

    func sortBag() async -> BagLayoutResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        return await bagCall(APIEndpoints.inventoryBagSort, body: InventoryExpandRequest(characterId: charId), failure: "Could not sort the bag")
    }

    func buyBagRow() async -> BagLayoutResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        return await bagCall(APIEndpoints.inventoryBagRow, body: InventoryExpandRequest(characterId: charId), failure: "Could not buy the row")
    }

    func sellBagJunk() async -> BagLayoutResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        return await bagCall(APIEndpoints.inventoryBagSellJunk, body: InventoryExpandRequest(characterId: charId), failure: "Could not sell the junk")
    }

    func leaveInBag(inventoryId: String) async -> BagLayoutResponse? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        Self.sold.insert(inventoryId)
        let answer = await bagCall(
            APIEndpoints.inventoryBagLeave,
            body: InventoryMutationBody(characterId: charId, inventoryId: inventoryId),
            failure: "Could not leave it"
        )
        if answer == nil { Self.sold.remove(inventoryId) }
        return answer
    }

    /// One call to a route of the grid: the server's own words on a refusal, ours otherwise.
    private func bagCall(_ endpoint: String, body: Encodable, failure: String) async -> BagLayoutResponse? {
        do {
            let answer: BagLayoutResponse = try await APIClient.shared.post(endpoint, body: body)
            appState.cachedBag = answer.bag
            if let gold = answer.gold { appState.currentCharacter?.gold = gold }
            return answer
        } catch let APIError.clientError(_, message, _) {
            appState.showToast(message, type: .error)
            return nil
        } catch {
            appState.showToast(failure, subtitle: "Check connection and try again", type: .error)
            return nil
        }
    }
}
