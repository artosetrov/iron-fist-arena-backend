import Foundation

@MainActor
final class StashService {
    private struct StashActionRequest: Encodable {
        let characterId: String
        let equipmentId: String?
        let stashItemId: String?
    }

    private struct StashActionResponse: Decodable {
        let success: Bool
    }

    private struct StashPayload: Codable {
        let items: [StashItemEntry]
        let maxSlots: Int
        let usedSlots: Int
        let chestTier: Int?
        let chests: [ChestStore.Offer]?

        func toResponse() -> StashResponse {
            StashResponse(
                items: items.map { $0.toItem() },
                maxSlots: maxSlots,
                usedSlots: usedSlots,
                chestTier: chestTier,
                chests: chests ?? []
            )
        }
    }

    private struct BuyRequest: Encodable { let tier: Int }

    private struct BuyResponse: Decodable {
        let gold: Int
        let chestTier: Int
        let maxSlots: Int
        let chests: [ChestStore.Offer]
    }

    private struct StashItemEntry: Codable {
        let id: String
        let upgradeLevel: Int
        let durability: Int
        let maxDurability: Int
        let rolledStats: [String: Int]?
        let effectiveStats: [String: Int]?
        let item: StashCatalogItem

        func toItem() -> Item {
            Item(
                id: id,
                itemName: item.itemName,
                itemType: item.itemType,
                rarity: item.rarity,
                itemLevel: item.itemLevel,
                upgradeLevel: upgradeLevel,
                isEquipped: false,
                equippedSlot: nil,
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
                isTwoHanded: nil,
                authoritativeEffectiveStats: effectiveStats
            )
        }
    }

    private struct StashCatalogItem: Codable {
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

    private let appState: AppState

    init(appState: AppState) {
        self.appState = appState
    }

    // MARK: - Load Stash

    /// Fetches all items in the account-level stash.
    ///
    /// Returns a LoadOutcome so a failure reaches the screen as an error state
    /// instead of an empty chest. Before 2026-10-14 this returned nil on
    /// failure and showed a toast; the view then rendered "Your chest is
    /// empty", which is the exact confusion LoadOutcome exists to prevent.
    /// No toast here on purpose — loading errors belong to the screen, toasts
    /// to actions (deposit, withdraw).
    func loadStash() async -> LoadOutcome<StashResponse> {
        do {
            let response: StashPayload = try await APIClient.shared.get(APIEndpoints.stash)
            let loaded = response.toResponse()
            ChestStore.shared.take(loaded)
            return .loaded(loaded)
        } catch {
            #if DEBUG
            print("[StashService] loadStash error: \(error)")
            #endif
            return .failed(error)
        }
    }

    // MARK: - Deposit (Inventory → Stash)

    /// Moves an unequipped item from character inventory to the account stash.
    func deposit(equipmentId: String) async -> Bool {
        guard let charId = appState.currentCharacter?.id else { return false }
        do {
            let body = StashActionRequest(
                characterId: charId,
                equipmentId: equipmentId,
                stashItemId: nil
            )
            let _: StashActionResponse = try await APIClient.shared.post(
                APIEndpoints.stashDeposit,
                body: body
            )
            ChestStore.shared.moved(1)
            HapticManager.light()
            return true
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            default:
                appState.showToast(tr("Failed to deposit item", "Не удалось положить вещь"), type: .error)
            }
            return false
        } catch {
            appState.showToast(tr("Failed to deposit item", "Не удалось положить вещь"), type: .error)
            return false
        }
    }

    // MARK: - Buy

    /// A chest, or a bigger one for the difference. The purse is the server's answer.
    func buy(tier: Int) async -> Bool {
        do {
            let answer: BuyResponse = try await APIClient.shared.post(APIEndpoints.stashBuy, body: BuyRequest(tier: tier))
            ChestStore.shared.bought(tier: answer.chestTier, slots: answer.maxSlots, offers: answer.chests)
            appState.currentCharacter?.gold = answer.gold
            return true
        } catch let error as APIError {
            if case .clientError(_, let message, _) = error {
                appState.showToast(message, type: .error)
            } else {
                appState.showToast(tr("The chest was not bought", "Сундук не куплен"), subtitle: tr("Check your connection and try again", "Проверь связь и попробуй ещё раз"), type: .error)
            }
            return false
        } catch {
            appState.showToast(tr("The chest was not bought", "Сундук не куплен"), subtitle: tr("Check your connection and try again", "Проверь связь и попробуй ещё раз"), type: .error)
            return false
        }
    }

    // MARK: - Withdraw (Stash → Inventory)

    /// Moves an item from the account stash to the current character's inventory.
    func withdraw(stashItemId: String) async -> Bool {
        guard let charId = appState.currentCharacter?.id else { return false }
        do {
            let body = StashActionRequest(
                characterId: charId,
                equipmentId: nil,
                stashItemId: stashItemId
            )
            let _: StashActionResponse = try await APIClient.shared.post(
                APIEndpoints.stashWithdraw,
                body: body
            )
            ChestStore.shared.moved(-1)
            HapticManager.light()
            return true
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                appState.showToast(message, type: .error)
            default:
                appState.showToast(tr("Failed to withdraw item", "Не удалось достать вещь"), type: .error)
            }
            return false
        } catch {
            appState.showToast(tr("Failed to withdraw item", "Не удалось достать вещь"), type: .error)
            return false
        }
    }

}

// MARK: - Stash Response

struct StashResponse {
    let items: [Item]
    let maxSlots: Int
    let usedSlots: Int
    /// nil = a server older than the bought chest.
    var chestTier: Int? = nil
    var chests: [ChestStore.Offer] = []
}
