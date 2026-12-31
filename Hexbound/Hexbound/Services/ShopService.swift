import Foundation

private struct ShopItemsResponse: Codable {
    let items: [ShopItem]?
    let shopItems: [ShopItem]?
    let characterLevel: Int?
}

private struct ShopCurrencySnapshot: Decodable {
    let gold: Int?
    let gems: Int?
}

private struct ShopBuyRequest: Encodable {
    let characterId: String
    let itemCatalogId: String
}

private struct ShopBuyResponse: Decodable {
    let gold: Int?
    let gems: Int?
    let character: ShopCurrencySnapshot?
    /// The new inventory row — its id lets the client equip the item right
    /// after buying ("Buy & Equip").
    let inventoryItem: BoughtInventoryRef?
}

private struct BoughtInventoryRef: Decodable {
    let id: String
}

private struct ShopBuyConsumableRequest: Encodable {
    let characterId: String
    let consumableType: String
    let quantity: Int
    /// What the screen showed: the server takes nothing if its price is another.
    let expectedCost: Int
}

private struct ShopBuyConsumableResponse: Decodable {
    let gold: Int?
    let gems: Int?
    let character: ShopCurrencySnapshot?
}

private struct ShopBuyGemsRequest: Encodable {
    let characterId: String
    let catalogId: String
}

private struct ShopBuyGemsResponse: Decodable {
    let gold: Int
    let gems: Int
}

private struct ShopRepairRequest: Encodable {
    let characterId: String
    let inventoryId: String
}

private struct ShopRepairItemSnapshot: Decodable {
    let durability: Int
    let maxDurability: Int
}

private struct ShopRepairResponse: Decodable {
    let inventoryItem: ShopRepairItemSnapshot
    let repairCost: Int
    let gold: Int?
    let gems: Int?
    let character: ShopCurrencySnapshot?
}

private struct ShopUpgradeRequest: Encodable {
    let characterId: String
    let inventoryId: String
    let useProtection: Bool
}

private struct ShopUpgradeResponse: Decodable {
    let success: Bool
    let newLevel: Int
    let levelLost: Bool
    let protectionUsed: Bool
    let upgradeCost: Int
    let gold: Int?
    let gems: Int?
    let character: ShopCurrencySnapshot?
}

private struct ShopUpgradeMoveRequest: Encodable {
    let characterId: String
    let fromInventoryId: String
    let toInventoryId: String
    let expectedCost: Int
}

private struct ShopUpgradeMoveResponse: Decodable {
    let cost: Int
    let gold: Int?
    let gems: Int?
}

@MainActor
final class ShopService {
    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    // MARK: - Get Items

    func getItems() async -> LoadOutcome<[ShopItem]> {
        // No character yet (switching, or the screen raced hydration). Nothing
        // is known — assigning and caching [] here would recreate the exact bug
        // LoadOutcome exists to prevent.
        guard let charId = appState.currentCharacter?.id else { return .skipped }
        do {
            let response: ShopItemsResponse = try await APIClient.shared.get(
                APIEndpoints.shopItems,
                params: ["character_id": charId]
            )
            return .loaded((response.items ?? response.shopItems ?? []).map(\.withDayPrice))
        } catch {
            // No toast here. The screen decides: ShopViewModel toasts only when
            // the shop already has items on display, because ErrorStateView
            // covers the empty case. Before 2026-10-14 both fired at once.
            return .failed(error)
        }
    }

    // MARK: - Buy Item

    /// Buys one equipment item. Returns nil on failure; on success, the id of
    /// the new inventory row ("" if the server didn't send one).
    func buy(catalogId: String) async -> String? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            let response: ShopBuyResponse = try await APIClient.shared.post(
                APIEndpoints.shopBuy,
                body: ShopBuyRequest(characterId: charId, itemCatalogId: catalogId)
            )
            // Update character currency from response
            updateCharacter(from: response)
            // BUG-58: server incremented Big Spender (gold_spent) quest — refresh.
            refreshDailyQuestsAfterGoldSpend()
            refreshInventoryInBackground()
            return response.inventoryItem?.id ?? ""
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            case .rateLimited(let message):
                // The daily pack cap comes back as 429 with its own message.
                // Falling through to "check your gold balance" told a player
                // with plenty of gold that they were short of gold.
                appState.showToast(message, type: .error)
            default:
                appState.showToast(tr("Purchase failed", "Покупка не прошла"), subtitle: tr("Check your gold balance and try again", "Проверь, хватает ли золота, и попробуй снова"), type: .error)
            }
            return nil
        } catch {
            appState.showToast(tr("Purchase failed", "Покупка не прошла"), subtitle: tr("Check your gold balance and try again", "Проверь, хватает ли золота, и попробуй снова"), type: .error)
            return nil
        }
    }

    // MARK: - Buy Consumable

    func buyConsumable(consumableType: String, quantity: Int, expectedCost: Int) async -> Bool {
        guard let charId = appState.currentCharacter?.id else { return false }
        do {
            let response: ShopBuyConsumableResponse = try await APIClient.shared.post(
                APIEndpoints.shopBuyConsumable,
                body: ShopBuyConsumableRequest(
                    characterId: charId,
                    consumableType: consumableType,
                    quantity: quantity,
                    expectedCost: expectedCost
                )
            )
            updateCharacter(from: response)
            // BUG-58: consumable purchase now tracks gold_spent on the server —
            // invalidate the quest cache so Big Spender counter updates live.
            refreshDailyQuestsAfterGoldSpend()
            refreshInventoryInBackground()
            return true
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _), .rateLimited(let message):
                appState.showToast(message, type: .error)
            default:
                appState.showToast(tr("Purchase failed", "Покупка не прошла"), subtitle: tr("Check your gold balance and try again", "Проверь, хватает ли золота, и попробуй снова"), type: .error)
            }
            return false
        } catch {
            appState.showToast(tr("Purchase failed", "Покупка не прошла"), subtitle: tr("Check your gold balance and try again", "Проверь, хватает ли золота, и попробуй снова"), type: .error)
            return false
        }
    }

    // MARK: - Buy Gems (gold → gems)

    /// Buys a gem pack by its catalog id (`gem_pack_small`/`medium`/`large`).
    /// Price and gems amount are resolved server-side from the shared
    /// `gem-packs.ts` table — clients never send the gold cost.
    func buyGems(catalogId: String) async -> Bool {
        guard let charId = appState.currentCharacter?.id else { return false }
        do {
            let response: ShopBuyGemsResponse = try await APIClient.shared.post(
                APIEndpoints.shopBuyGems,
                body: ShopBuyGemsRequest(characterId: charId, catalogId: catalogId)
            )
            // Flat response: { gold, gems, goldSpent, gemsReceived, catalogId }
            updateCharacter(from: response)
            // Gem packs spend gold → server bumps Big Spender; refresh like buy().
            refreshDailyQuestsAfterGoldSpend()
            return true
        } catch let error as APIError {
            if case .clientError(_, let message, _) = error {
                appState.showToast(message, type: .error)
            } else {
                appState.showToast(tr("Purchase failed", "Покупка не прошла"), subtitle: tr("Check your gold balance and try again", "Проверь, хватает ли золота, и попробуй снова"), type: .error)
            }
            return false
        } catch {
            appState.showToast(tr("Purchase failed", "Покупка не прошла"), subtitle: tr("Check your gold balance and try again", "Проверь, хватает ли золота, и попробуй снова"), type: .error)
            return false
        }
    }

    // MARK: - Daily Quest Cache Invalidation

    /// Bring a purchase into the inventory cache without ever emptying it
    /// (stale-while-revalidate). Replaces the old `cachedInventory = nil`,
    /// which left the Hero / Arena potion buttons empty until a refetch.
    /// Covers every caller (Shop, the skill-picker's inline buy, …).
    private func refreshInventoryInBackground() {
        let inventoryService = InventoryService(appState: appState)
        Task { _ = await inventoryService.loadInventory() }
    }

    /// BUG-58 (QA 2026-04-10): After any gold-spending shop action, invalidate
    /// the typed quest cache and kick off a background reload so the Big Spender
    /// (`gold_spent`) daily quest progress and Claim state propagate to every
    /// widget reading from `appState.cachedTypedQuests` (Hub banner, Daily
    /// Quests screen, ActiveQuestBanner). Same pattern as Bug #10 fix in
    /// InventoryService for consumable_use.
    private func refreshDailyQuestsAfterGoldSpend() {
        // STALE-WHILE-REVALIDATE: keep the previously cached quest list on
        // screen so Hub banner / ActiveQuestBanner don't blink to an empty
        // state during the 150-400ms refetch. The background task will
        // overwrite `cachedTypedQuests` with fresh data when it lands.
        // (Pre-2026-04-13 this set `cachedTypedQuests = nil` which caused
        //  visible quest-list flicker on every shop purchase.)
        let appStateRef = appState
        Task { @MainActor in
            _ = try? await QuestService(appState: appStateRef).loadQuests()
        }
    }

    // MARK: - Repair Item

    struct RepairResult {
        let repairCost: Int
        let gold: Int
        let gems: Int
        let newDurability: Int
        let maxDurability: Int
    }

    /// `updatesWallet: false` when several repairs run in a row: the caller has
    /// already charged the whole sum and sets the balance once, at the end.
    func repair(inventoryId: String, updatesWallet: Bool = true) async -> RepairResult? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            let response: ShopRepairResponse = try await APIClient.shared.post(
                APIEndpoints.shopRepair,
                body: ShopRepairRequest(characterId: charId, inventoryId: inventoryId)
            )
            let (gold, gems) = resolvedCurrency(fromGold: response.gold, gems: response.gems, nested: response.character)
            if updatesWallet { applyCharacterCurrency(gold: gold, gems: gems) }
            // The server counts repairs toward Big Spender.
            appState.invalidateCache("quests")
            return RepairResult(
                repairCost: response.repairCost, gold: gold, gems: gems,
                newDurability: response.inventoryItem.durability,
                maxDurability: response.inventoryItem.maxDurability
            )
        } catch let error as APIError {
            if case .clientError(_, let message, _) = error {
                appState.showToast(message, type: .error)
            } else {
                appState.showToast(tr("Repair failed", "Починить не удалось"), subtitle: tr("Check your gold and try again", "Проверь золото и попробуй снова"), type: .error)
            }
            return nil
        } catch {
            appState.showToast(tr("Repair failed", "Починить не удалось"), subtitle: tr("Check your gold and try again", "Проверь золото и попробуй снова"), type: .error)
            return nil
        }
    }

    // MARK: - Move the upgrade to another piece

    /// The two pieces swap their upgrade levels for gold. True when it is done.
    func moveUpgrade(fromInventoryId: String, toInventoryId: String, expectedCost: Int) async -> Bool {
        guard let charId = appState.currentCharacter?.id else { return false }
        do {
            let response: ShopUpgradeMoveResponse = try await APIClient.shared.post(
                APIEndpoints.shopUpgradeMove,
                body: ShopUpgradeMoveRequest(
                    characterId: charId,
                    fromInventoryId: fromInventoryId,
                    toInventoryId: toInventoryId,
                    expectedCost: expectedCost
                )
            )
            let (gold, gems) = resolvedCurrency(fromGold: response.gold, gems: response.gems, nested: nil)
            applyCharacterCurrency(gold: gold, gems: gems)
            appState.cachedInventory = nil // both pieces changed their stats
            return true
        } catch let error as APIError {
            if case .clientError(_, let message, _) = error {
                appState.showToast(message, type: .error)
            } else {
                appState.showToast(tr("The smith could not do it", "Кузнец не справился"), subtitle: tr("Check your gold and try again", "Проверь золото и попробуй снова"), type: .error)
            }
            return false
        } catch {
            appState.showToast(tr("The smith could not do it", "Кузнец не справился"), subtitle: tr("Check your gold and try again", "Проверь золото и попробуй снова"), type: .error)
            return false
        }
    }

    // MARK: - Upgrade Item

    struct UpgradeResult {
        let success: Bool
        let newLevel: Int
        let levelLost: Bool
        let protectionUsed: Bool
        let upgradeCost: Int
        let gold: Int
        let gems: Int
    }

    func upgrade(inventoryId: String, useProtection: Bool) async -> UpgradeResult? {
        guard let charId = appState.currentCharacter?.id else { return nil }
        do {
            let response: ShopUpgradeResponse = try await APIClient.shared.post(
                APIEndpoints.shopUpgrade,
                body: ShopUpgradeRequest(
                    characterId: charId,
                    inventoryId: inventoryId,
                    useProtection: useProtection
                )
            )
            let (gold, gems) = resolvedCurrency(fromGold: response.gold, gems: response.gems, nested: response.character)
            applyCharacterCurrency(gold: gold, gems: gems)
            appState.cachedInventory = nil // upgrade changed item stats
            return UpgradeResult(
                success: response.success, newLevel: response.newLevel, levelLost: response.levelLost,
                protectionUsed: response.protectionUsed, upgradeCost: response.upgradeCost,
                gold: gold, gems: gems
            )
        } catch let error as APIError {
            if case .clientError(_, let message, _) = error {
                appState.showToast(message, type: .error)
            } else {
                appState.showToast(tr("Upgrade failed", "Улучшить не удалось"), subtitle: tr("Check your gold and try again", "Проверь золото и попробуй снова"), type: .error)
            }
            return nil
        } catch {
            appState.showToast(tr("Upgrade failed", "Улучшить не удалось"), subtitle: tr("Check your gold and try again", "Проверь золото и попробуй снова"), type: .error)
            return nil
        }
    }

    // MARK: - Helpers

    /// Reads `gold`/`gems` from the server response and updates character state.
    /// Handles two response shapes:
    ///   - Flat:   `{ gold, gems, ... }`  (buy-gems, offers)
    ///   - Nested: `{ character: { gold, gems }, ... }`  (buy, buy-consumable, repair, upgrade)
    private func updateCharacter(from response: ShopBuyResponse) {
        let (gold, gems) = resolvedCurrency(fromGold: response.gold, gems: response.gems, nested: response.character)
        applyCharacterCurrency(gold: gold, gems: gems)
        // No `cachedInventory = nil`: ShopViewModel revalidates the
        // inventory in the background after a purchase (an empty cache
        // broke the potion buttons until a refetch).
    }

    private func updateCharacter(from response: ShopBuyConsumableResponse) {
        let (gold, gems) = resolvedCurrency(fromGold: response.gold, gems: response.gems, nested: response.character)
        applyCharacterCurrency(gold: gold, gems: gems)
        // No `cachedInventory = nil`: ShopViewModel revalidates the
        // inventory in the background after a purchase (an empty cache
        // broke the potion buttons until a refetch).
    }

    private func updateCharacter(from response: ShopBuyGemsResponse) {
        applyCharacterCurrency(gold: response.gold, gems: response.gems)
    }

    private func resolvedCurrency(
        fromGold gold: Int?,
        gems: Int?,
        nested: ShopCurrencySnapshot?
    ) -> (gold: Int, gems: Int) {
        let resolvedGold = nested?.gold ?? gold ?? appState.currentCharacter?.gold ?? 0
        let resolvedGems = nested?.gems ?? gems ?? appState.currentCharacter?.gems ?? 0
        return (resolvedGold, resolvedGems)
    }

    private func applyCharacterCurrency(gold: Int, gems: Int) {
        if var char = appState.currentCharacter {
            char.gold = gold
            char.gems = gems
            appState.currentCharacter = char
            appState.noteAuthoritativeCurrencyWrite()
        }
    }
}
