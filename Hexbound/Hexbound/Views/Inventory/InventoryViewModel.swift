import SwiftUI

@MainActor @Observable
final class InventoryViewModel {
    private let appState: AppState
    private let service: InventoryService
    private let shopService: ShopService

    var items: [Item] = []
    var isLoading = false
    var selectedItem: Item?
    var showItemDetail = false
    /// The blacksmith's verdict on the open card; nil when there is none.
    var upgradeOutcome: ItemUpgradeOutcome?
    /// True while the server rolls an upgrade — the card shows STRIKING….
    var isUpgrading = false
    var totalSlots: Int = 28
    var errorMessage: String? = nil

    // The bag as a grid (server flag `bag_grid`). Its rules and what it does are
    // in the extension at the end of this file.
    /// A request that rearranges the bag is on its way: sort, a row, junk.
    var isBagBusy = false
    /// A finger holds a thing of the bag: the screen under it does not scroll.
    var isBagLifting = false
    /// Goes up when the server rearranged the bag (sort, a new row, junk sold):
    /// the board slides its things to their new cells on it, and on nothing else.
    var bagShuffles = 0
    /// The thing the "No Room" window is open for.
    var noRoomItemID: String?
    /// Things whose window the player closed: it is not opened again unasked.
    private var noRoomPutOff: Set<String> = []

    /// True only when the last refresh failed AND there is nothing to show.
    ///
    /// A failed background refresh over warm cache must not replace a readable
    /// list with a full-screen error — the stale list is more useful. The error
    /// page is for the case where the screen would otherwise be blank.
    var showsErrorState: Bool { errorMessage != nil && items.isEmpty }

    // Search & Sort
    var searchText = ""
    var sortMode: InventorySortMode = .rarity

    init(appState: AppState) {
        self.appState = appState
        self.service = InventoryService(appState: appState)
        self.shopService = ShopService(appState: appState)
        self.totalSlots = appState.currentCharacter?.inventorySlots ?? 28
    }

    var gold: Int { appState.currentCharacter?.gold ?? 0 }
    var canExpand: Bool { totalSlots < 58 } // 28 + 3*10
    let expandCost = 5000

    var sortedItems: [Item] {
        var result = items.filter { $0.isEquipped != true }

        // Filter by search text
        if !searchText.isEmpty {
            let q = searchText.lowercased()
            result = result.filter {
                $0.displayName.lowercased().contains(q) ||
                $0.rarity.rawValue.lowercased().contains(q) ||
                $0.itemType.rawValue.lowercased().contains(q)
            }
        }

        // Sort
        return result.sorted { a, b in
            switch sortMode {
            case .rarity:
                let aR = Item.rarityOrder[a.rarity] ?? 0
                let bR = Item.rarityOrder[b.rarity] ?? 0
                if aR != bR { return aR > bR }
                return a.itemLevel > b.itemLevel
            case .level:
                if a.itemLevel != b.itemLevel { return a.itemLevel > b.itemLevel }
                return (Item.rarityOrder[a.rarity] ?? 0) > (Item.rarityOrder[b.rarity] ?? 0)
            case .type:
                if a.itemType != b.itemType { return a.itemType.rawValue < b.itemType.rawValue }
                return (Item.rarityOrder[a.rarity] ?? 0) > (Item.rarityOrder[b.rarity] ?? 0)
            case .newest:
                return a.id > b.id  // IDs are chronological UUIDs
            }
        }
    }

    /// Currently equipped item per slot — used for comparison indicators
    var equippedBySlot: [String: Item] {
        var map: [String: Item] = [:]
        for item in items where item.isEquipped == true {
            map[item.equipSlot] = item
        }
        return map
    }

    // MARK: - One slot of the hero

    /// The slot a thing goes to first: a weapon belongs to the main hand, whatever
    /// the off-hand would also take.
    private static func homeSlot(of item: Item) -> String? {
        serverSlotsByType[item.itemType.rawValue]?.first
    }

    /// The worn thing a piece of this type would replace. By slot, not by type:
    /// an amulet shares its place with a necklace, a relic with a shield, and a
    /// 2 Charisma chain was "Better" beside a rare necklace (QA 2026-12-28).
    static func wornRival(ofType itemType: String, in items: [Item]) -> Item? {
        let home = serverSlotsByType[itemType]?.first ?? itemType
        return items.first { item in
            item.isEquipped == true && (serverSlotsByType[item.equipSlot]?.first ?? item.equipSlot) == home
        }
    }

    /// Slots of the doll with something better in the bag that the hero can wear:
    /// the same comparison as the arrows in the bag, and an empty slot is always worse.
    var betterSlots: Set<String> {
        let worn = equippedBySlot
        let hero = appState.currentCharacter?.characterClass
        return Set(items.compactMap { item -> String? in
            guard item.isEquipped != true, item.itemType != .consumable, canEquip(item),
                  let slot = Self.homeSlot(of: item) else { return nil }
            let rival = Self.rival(of: item, in: worn)
            return item.power(for: hero) > (rival?.power(for: hero) ?? 0) ? slot : nil
        })
    }

    /// What the hero has for one slot: the worn thing first, then the strongest he
    /// can wear, then what he can't wear yet.
    func shelf(for slot: String) -> [Item] {
        let worn = items.filter {
            guard $0.isEquipped == true else { return false }
            return $0.equipSlot == slot || (slot == "ring" && $0.itemType == .ring)
        }
        let hero = appState.currentCharacter?.characterClass
        let spare = items
            .filter { $0.isEquipped != true && $0.itemType != .consumable && Self.homeSlot(of: $0) == slot }
            .sorted { a, b in
                let (canA, canB) = (canEquip(a), canEquip(b))
                return canA == canB ? a.power(for: hero) > b.power(for: hero) : canA
            }
        return worn + spare
    }

    /// The shelf as cells, with empty sockets to the end of its second row.
    func slots(for slot: String) -> [InventorySlot] {
        let things = shelf(for: slot)
        let shown = max(LayoutConstants.inventoryCols * 2, things.count)
        return (0..<shown).map { InventorySlot(index: $0, item: $0 < things.count ? things[$0] : nil) }
    }

    // BUG-63: mirror of the server's equip validation
    // (backend/src/app/api/inventory/equip/route.ts) so the inventory grid
    // can pre-dim items that this character can't wear yet (level too low
    // or wrong class). The detail sheet has its own copy of this logic so
    // both layers stay consistent without a shared dependency.

    /// Whether the currently-viewed character can equip this item right now.
    /// Returns `true` for consumables, already-equipped items, and any item
    /// inside shop/view flows — those contexts have their own gating.
    func canEquip(_ item: Item) -> Bool {
        guard item.itemType != .consumable else { return true }
        guard item.isEquipped != true else { return true }
        guard let char = appState.currentCharacter else { return true }

        // Level check — prestige-aware, mirrors backend /inventory/equip
        if char.gearLevel < item.itemLevel { return false }

        // Class restriction check — same matrix as the server (warrior ↔ tank share)
        return Character.canWear(characterClass: char.characterClass.rawValue, restriction: item.classRestriction)
    }

    /// Grid slots: items + empty placeholders up to totalSlots
    var gridSlots: [InventorySlot] {
        let sorted = sortedItems
        var slots = sorted.enumerated().map { InventorySlot(index: $0.offset, item: $0.element) }
        let emptyCount = max(0, totalSlots - sorted.count)
        for i in 0..<emptyCount {
            slots.append(InventorySlot(index: sorted.count + i, item: nil))
        }
        return slots
    }

    // MARK: - Load

    /// Back from the shop: what was bought and put on there is already on the hero.
    /// The slot stood empty until the server answered again (QA 2026-12-28).
    func catchUpWithBag() {
        guard inFlightMutations == 0, !items.isEmpty, let bag = appState.cachedInventory else { return }
        items = bag
    }

    func loadInventory() async {
        // Serve cached inventory instantly if available
        if let cached = appState.cachedInventory, items.isEmpty {
            items = cached
        } else if items.isEmpty {
            isLoading = true
        }
        errorMessage = nil
        let seqAtStart = mutationSeq
        let outcome = await service.loadInventory()
        // An equip/unequip went out while this was loading: this snapshot
        // may predate it and would undo the optimistic change on screen.
        // Still in flight → reload once they settle; already settled → the
        // mutation's own snapshot is newer than this one, keep it.
        if inFlightMutations > 0 {
            needsResyncAfterMutations = true
            // The service already wrote this (older) snapshot to the shared
            // cache — put the on-screen optimistic state back.
            appState.cachedInventory = items
            isLoading = false
            return
        }
        if mutationSeq != seqAtStart {
            appState.cachedInventory = items
            isLoading = false
            return
        }
        outcome.apply(
            assign: { self.items = $0 },
            cache: { self.appState.cachedInventory = $0 },
            setError: { self.errorMessage = $0 }
        )
        totalSlots = appState.currentCharacter?.inventorySlots ?? 28
        isLoading = false
        offerNoRoom()
    }

    // MARK: - Actions

    func selectItem(_ item: Item) {
        selectedItem = item
        upgradeOutcome = nil
        showItemDetail = true
    }

    // MARK: - Deposit to the chest

    /// The chest shop is open; `item` waits to go in as soon as there is room.
    struct ChestErrand: Identifiable {
        let id = UUID()
        var item: Item? = nil
    }
    var chestErrand: ChestErrand?

    /// "To Chest": into the chest when there is room, else to the one who sells them.
    func sendToChest(_ item: Item) async {
        let chest = ChestStore.shared
        if !chest.isLoaded {
            // Could not ask: the deposit itself will say what is wrong.
            _ = await StashService(appState: appState).loadStash()
        }
        if chest.isLoaded, !chest.isOwned || (chest.isFull && !chest.isLargest) {
            chestErrand = ChestErrand(item: item)
        } else if chest.isLoaded, chest.isFull {
            appState.showToast(tr("Your chest is full", "Сундук полон"), subtitle: tr("Take something out first", "Сначала что-нибудь достань"), type: .error)
        } else {
            await depositToStash(item)
        }
    }

    func depositToStash(_ item: Item) async {
        // Optimistic UI — remove instantly, API in background with rollback
        let previousItems = items
        items.removeAll { $0.id == item.id }
        appState.cachedInventory = items
        showItemDetail = false
        appState.showToast(tr("\(item.displayName) is in the chest", "\(item.displayName.tr): в сундуке"), type: .success)

        let stashService = StashService(appState: appState)
        let success = await stashService.deposit(equipmentId: item.id)
        if !success {
            // Rollback on failure
            items = previousItems
            appState.cachedInventory = previousItems
        }
    }

    // MARK: - Equip / Unequip (optimistic, sequenced)
    //
    // Latency pass (2026-10-15). The optimistic step used to unequip EVERY
    // item of the same type — a second ring took the first one off, a
    // necklace left the amulet on, an off-hand weapon dropped the main
    // hand — and then the server snapshot put them back a round trip
    // later. That snap-back was the "equip isn't instant" bug. The local
    // step now mirrors the server's slot rules exactly
    // (backend/src/app/api/inventory/equip/route.ts), so the snapshot
    // normally changes nothing on screen.
    //
    // Rapid taps: every mutation gets a sequence number. A server snapshot
    // is applied only if no newer optimistic change is on screen (the newer
    // request's response will carry the newer truth). A failure of an
    // older request triggers one authoritative reload once everything in
    // flight has settled, instead of rolling back over newer changes.

    private var mutationSeq = 0
    private var inFlightMutations = 0
    private var needsResyncAfterMutations = false
    private var characterNeedsRefresh = false
    /// Two requests were in flight at once. Their DB transactions may have
    /// committed in a different order than the taps, so the newest snapshot
    /// isn't guaranteed to contain the older change — reload once at the end.
    private var mutationsOverlapped = false

    /// `announces`: false where the screen itself shows what came of it.
    func equip(_ item: Item, announces: Bool = true) async {
        // Optimistic UI: update immediately
        let previousItems = items
        let seq = beginMutation()
        applyOptimisticEquip(item)
        appState.cachedInventory = items
        showItemDetail = false
        if announces { appState.showToast(tr("Equipped \(item.displayName)", "Надето: \(item.displayName.tr)"), type: .reward) }

        // Failure toast comes from the service (it has the server's reason).
        let updated = await service.equip(inventoryId: item.id)
        endMutation(seq: seq, snapshot: updated, rollback: previousItems)
    }

    /// Every piece of a set he has, one after another: the server's slot rules are
    /// the same as for one.
    func wearAll(_ pieces: [Item], of name: String) async {
        for piece in pieces {
            let previousItems = items
            let seq = beginMutation()
            applyOptimisticEquip(piece)
            appState.cachedInventory = items
            let updated = await service.equip(inventoryId: piece.id)
            endMutation(seq: seq, snapshot: updated, rollback: previousItems)
            guard updated != nil else { return }
        }
        SFXManager.shared.play(.armorClink)
        appState.showToast(tr("\(name): everything is on", "\(name): всё надето"), type: .reward)
    }

    func unequip(_ item: Item) async {
        // Optimistic UI: update immediately
        let previousItems = items
        let seq = beginMutation()
        applyOptimisticUnequip(item)
        appState.cachedInventory = items
        showItemDetail = false
        appState.showToast(tr("Unequipped \(item.displayName)", "Снято: \(item.displayName.tr)"), type: .info)

        let updated = await service.unequip(inventoryId: item.id)
        endMutation(seq: seq, snapshot: updated, rollback: previousItems)
    }

    private func beginMutation() -> Int {
        if inFlightMutations > 0 { mutationsOverlapped = true }
        mutationSeq += 1
        inFlightMutations += 1
        return mutationSeq
    }

    /// Reconcile one equip/unequip response. `snapshot == nil` means failure.
    private func endMutation(seq: Int, snapshot: [Item]?, rollback: [Item]) {
        inFlightMutations = max(0, inFlightMutations - 1)
        let isLatest = seq == mutationSeq

        if let snapshot {
            characterNeedsRefresh = true
            if isLatest {
                items = snapshot
                appState.cachedInventory = snapshot
            }
        } else if isLatest {
            items = rollback
            appState.cachedInventory = rollback
        } else {
            needsResyncAfterMutations = true
        }

        guard inFlightMutations == 0 else { return }
        if mutationsOverlapped {
            mutationsOverlapped = false
            needsResyncAfterMutations = true
        }
        if needsResyncAfterMutations {
            needsResyncAfterMutations = false
            Task { [weak self] in await self?.loadInventory() }
        }
        if characterNeedsRefresh {
            characterNeedsRefresh = false
            // Equip recomputes derived stats (max HP, damage…) server-side;
            // the inventory snapshot doesn't carry them. One silent refresh
            // after the burst of taps settles, never blocking the UI.
            let characterService = CharacterService(appState: appState)
            Task { await characterService.refreshCharacterSilently() }
        }
    }

    func sell(_ item: Item) async {
        // Optimistic UI: remove item + add gold immediately
        let previousGold = appState.currentCharacter?.gold ?? 0
        let sellPrice = item.sellPrice ?? 0
        // The coins fly out of the item's cell into the wallet — its place is
        // read here, before the cell goes. No wallet on this screen: the ribbon.
        let coinsFlew = appState.currencyFlights.gain(.gold, amount: sellPrice, from: FlightAnchors.inventoryCell(item.id))
        items.removeAll { $0.id == item.id }
        // The shared list too: a screen opened before the answer reads it.
        appState.cachedInventory = items
        appState.currentCharacter?.gold = previousGold + sellPrice
        showItemDetail = false
        if !coinsFlew {
            appState.showToast(tr("Sold for \(sellPrice) gold", "Продано за \(sellPrice) золота"), type: .reward)
        }

        if let result = await service.sell(inventoryId: item.id) {
            // Server confirmed — sync authoritative gold
            appState.currentCharacter?.gold = result.gold
        } else {
            // Rollback on failure: this item only, whatever else has changed meanwhile stays.
            appState.currencyFlights.settle(.gold)
            if !items.contains(where: { $0.id == item.id }) { items.append(item) }
            appState.currentCharacter?.gold = previousGold
            appState.cachedInventory = items
            appState.showToast(tr("Failed to sell", "Продать не удалось"), subtitle: tr("Unequip the item first", "Сначала сними вещь"), type: .error)
        }
    }

    func useItem(_ item: Item) async {
        showItemDetail = false

        // Today's stamina potions are drunk as far as we know: the server decides
        // first. Drawn ahead, the bar jumped up and fell back (QA 2026-12-28).
        // Still asked, because its day may have turned since our count.
        if item.consumableType?.contains("stamina_potion") == true,
           (appState.currentCharacter?.staminaPotionsToday ?? 0) >= AppConstants.staminaPotionsPerDay {
            guard await service.useItem(inventoryId: item.id, consumableType: item.consumableType) else { return }
            if let qty = items.first(where: { $0.id == item.id })?.quantity, qty > 1 {
                items = items.map { existing in
                    guard existing.id == item.id else { return existing }
                    var updated = existing
                    updated.quantity = qty - 1
                    return updated
                }
            } else {
                items.removeAll { $0.id == item.id }
            }
            appState.cachedInventory = items
            appState.invalidateCache("quests")
            HapticManager.success()
            appState.showToast(tr("Used \(item.displayName)", "Использовано: \(item.displayName.tr)"), type: .reward)
            return
        }

        // Optimistic UI — update inventory instantly
        let previousItems = items
        if let qty = item.quantity, qty > 1 {
            items = items.map { existing in
                guard existing.id == item.id else { return existing }
                var updated = existing
                updated.quantity = qty - 1
                return updated
            }
        } else {
            items.removeAll { $0.id == item.id }
        }
        appState.cachedInventory = items

        // Optimistic stat update — estimate HP/stamina change immediately
        let previousHp = appState.currentCharacter?.currentHp ?? 0
        let previousStamina = appState.currentCharacter?.currentStamina ?? 0
        let isHealthPotion = item.consumableType?.contains("health_potion") == true
        let isStaminaPotion = item.consumableType?.contains("stamina_potion") == true

        if isHealthPotion, var char = appState.currentCharacter {
            let estimatedHeal = InventoryService.estimatedHpRestore(consumableType: item.consumableType, maxHp: char.maxHp)
            char.currentHp = min(char.currentHp + estimatedHeal, char.maxHp)
            appState.currentCharacter = char
        } else if isStaminaPotion, var char = appState.currentCharacter {
            let estimatedRestore = InventoryService.estimatedStaminaRestore(consumableType: item.consumableType, maxStamina: char.maxStamina)
            char.currentStamina = min(char.currentStamina + estimatedRestore, char.maxStamina)
            appState.currentCharacter = char
        }

        HapticManager.success()
        appState.showToast(tr("Used \(item.displayName)", "Использовано: \(item.displayName.tr)"), type: .reward)

        // Fire API in background — capture service + appState directly so the call
        // survives even if the InventoryViewModel is deallocated (user navigated away).
        // Previously used [weak self] which could nil-out mid-flight, causing the API
        // call to never reach the server while the optimistic UI already removed the potion.
        let capturedService = service
        let capturedAppState = appState
        let capturedItems = items
        let itemId = item.id
        let consumableType = item.consumableType
        Task { @MainActor [weak self] in
            let success = await capturedService.useItem(inventoryId: itemId, consumableType: consumableType)
            if !success {
                // Revert optimistic changes — use self if still alive, otherwise revert via appState
                if let self {
                    self.items = previousItems
                    self.appState.cachedInventory = previousItems
                } else {
                    capturedAppState.cachedInventory = previousItems
                }
                // Revert optimistic stat changes
                if isHealthPotion {
                    capturedAppState.currentCharacter?.currentHp = previousHp
                } else if isStaminaPotion {
                    capturedAppState.currentCharacter?.currentStamina = previousStamina
                }
            } else {
                // Server confirmed — sync the optimistic cache state
                if let self {
                    capturedAppState.cachedInventory = self.items
                } else {
                    capturedAppState.cachedInventory = capturedItems
                }
                capturedAppState.invalidateCache("quests")
            }
        }
    }

    func upgrade(_ item: Item, useProtection: Bool) async {
        guard !isUpgrading else { return }
        // The card stays open: it shows STRIKING… while the server rolls
        // (the result is server-authoritative) and then the verdict as a stamp.
        isUpgrading = true
        upgradeOutcome = nil
        HapticManager.medium()
        defer { isUpgrading = false }

        guard let result = await shopService.upgrade(inventoryId: item.id, useProtection: useProtection) else { return }
        let levelChange = result.newLevel - (item.upgradeLevel ?? 0)
        let apply: (Item) -> Item = { existing in
            var updated = existing
            // The server's effective stats were read before the roll: move
            // them with the level so the card and the bag show the new numbers.
            if levelChange != 0, let stats = existing.authoritativeEffectiveStats, !stats.isEmpty {
                let step = existing.upgradeIncrementPerStat
                updated.authoritativeEffectiveStats = stats.mapValues { $0 + levelChange * step }
            }
            updated.upgradeLevel = result.newLevel
            return updated
        }
        items = items.map { $0.id == item.id ? apply($0) : $0 }
        if let open = selectedItem, open.id == item.id {
            selectedItem = apply(open)
        }
        appState.cachedInventory = items
        appState.invalidateCache("quests")

        let outcome: ItemUpgradeOutcome
        if result.success {
            GuideManager.shared.fire(.itemUpgraded)
            outcome = .success(level: result.newLevel)
            SFXManager.shared.play(.anvilStrike)
            SFXManager.shared.play(.enchantGlow)
            HapticManager.success()
        } else if result.protectionUsed {
            outcome = .protected(level: result.newLevel)
            HapticManager.light()
        } else if result.levelLost {
            outcome = .dropped(level: result.newLevel)
            HapticManager.error()
        } else {
            outcome = .failed(level: result.newLevel)
            HapticManager.error()
        }

        // The card is still open on this item: it shows the verdict. Closed
        // meanwhile: a toast, as before.
        if showItemDetail, selectedItem?.id == item.id {
            upgradeOutcome = outcome
            return
        }
        switch outcome {
        case .success(let level):
            appState.showToast("⬆ \(item.itemName) +\(level)!", type: .reward)
        case .protected(let level):
            appState.showToast(tr("Protected — level kept at +\(level)", "Защищено: уровень остался +\(level)"), type: .info)
        case .dropped(let level):
            appState.showToast(tr("Failed! Dropped to +\(level)", "Мимо! Упало до +\(level)"), type: .error)
        case .failed:
            appState.showToast(tr("Upgrade failed", "Улучшить не удалось"), subtitle: tr("Level unchanged", "Уровень не изменился"), type: .error)
        }
    }

    // MARK: - Move the upgrade

    /// The smith takes the +N off the worn piece and puts it on this one; the
    /// worn piece gets this one's level. Gold only, nothing is lost.
    func moveUpgrade(from worn: Item, to item: Item) async {
        guard !isUpgrading else { return }
        let fromLevel = worn.upgradeLevel ?? 0
        let toLevel = item.upgradeLevel ?? 0
        guard let cost = Item.upgradeMoveCost(from: fromLevel, to: toLevel) else { return }
        isUpgrading = true
        defer { isUpgrading = false }
        HapticManager.medium()

        guard await shopService.moveUpgrade(fromInventoryId: worn.id, toInventoryId: item.id, expectedCost: cost) else { return }
        let relevel: (Item, Int) -> Item = { existing, level in
            var updated = existing
            let change = level - (existing.upgradeLevel ?? 0)
            if change != 0, let stats = existing.authoritativeEffectiveStats, !stats.isEmpty {
                let step = existing.upgradeIncrementPerStat
                updated.authoritativeEffectiveStats = stats.mapValues { $0 + change * step }
            }
            updated.upgradeLevel = level
            return updated
        }
        items = items.map { existing in
            if existing.id == item.id { return relevel(existing, fromLevel) }
            if existing.id == worn.id { return relevel(existing, toLevel) }
            return existing
        }
        if let open = selectedItem, open.id == item.id {
            selectedItem = relevel(open, fromLevel)
        }
        appState.cachedInventory = items
        appState.invalidateCache("quests")
        SFXManager.shared.play(.anvilStrike)
        HapticManager.success()
        appState.showToast(tr("+\(fromLevel) moved to \(item.itemName)", "+\(fromLevel) перенесено: \(item.itemName.tr)"), type: .reward)
    }

    private var repairingItemId: String?

    func repair(_ item: Item) {
        guard repairingItemId == nil else { return } // prevent double-tap
        repairingItemId = item.id
        showItemDetail = false

        // Optimistic: restore durability + deduct gold instantly
        let previousItems = items
        let previousGold = appState.currentCharacter?.gold ?? 0
        let repairCost = item.repairCost ?? 0

        items = items.map { existing in
            guard existing.id == item.id else { return existing }
            var updated = existing
            updated.durability = existing.maxDurability
            return updated
        }
        appState.cachedInventory = items
        if repairCost > 0 {
            appState.currentCharacter?.gold = max(0, previousGold - repairCost)
        }
        // the price leaves the wallet for the item (in the bag or on the hero)
        // and the hammer lands on it
        let coinsFlew = appState.currencyFlights.repair([.init(itemId: item.id, cost: min(previousGold, repairCost))])
        if !coinsFlew {
            appState.showToast(tr("Repaired!", "Починено!"), type: .reward)
        }

        // Fire API in background
        let itemId = item.id
        Task { [weak self] in
            guard let self else { return }
            defer { repairingItemId = nil }
            guard let result = await shopService.repair(inventoryId: itemId) else {
                // Revert on failure
                appState.currencyFlights.settle(.gold)
                items = previousItems
                appState.cachedInventory = previousItems
                appState.currentCharacter?.gold = previousGold
                appState.showToast(tr("Repair failed", "Починить не удалось"), type: .error)
                return
            }
            // Sync with server values
            items = items.map { existing in
                guard existing.id == itemId else { return existing }
                var updated = existing
                updated.durability = result.newDurability
                updated.maxDurability = result.maxDurability
                return updated
            }
            appState.cachedInventory = items
        }
    }

    // MARK: - Expand Inventory

    private var isExpanding = false

    func expandInventory() {
        guard !isExpanding else { return } // prevent double-tap
        guard canExpand else { return }
        guard gold >= expandCost else {
            appState.showToast(tr("Not enough gold", "Не хватает золота"), subtitle: tr("Earn gold in arena or dungeons", "Золото дают на арене и в подземельях"), type: .error)
            return
        }

        // Optimistic: increase slots + deduct gold instantly
        let previousSlots = totalSlots
        let previousGold = appState.currentCharacter?.gold ?? 0
        isExpanding = true
        totalSlots += 10
        appState.currentCharacter?.gold = max(0, previousGold - expandCost)
        // the price leaves the wallet for the button
        appState.currencyFlights.spend(.gold, amount: min(previousGold, expandCost), to: FlightAnchors.inventoryExpand)
        HapticManager.success()
        appState.showToast(tr("+10 inventory slots! Now: \(totalSlots)", "+10 мест в сумке! Теперь: \(totalSlots)"), type: .reward)

        // Fire API in background
        Task { [weak self] in
            guard let self else { return }
            defer { isExpanding = false }
            if let newSlots = await service.expandInventory() {
                totalSlots = newSlots
            } else {
                // Revert on failure
                appState.currencyFlights.settle(.gold)
                totalSlots = previousSlots
                appState.currentCharacter?.gold = previousGold
                appState.showToast(tr("Failed to expand", "Расширить не удалось"), type: .error)
            }
        }
    }

    // MARK: - Comparison

    /// The worn thing a piece of the bag is measured against. A shield goes to the
    /// off-hand, which it shares with the relics: by its own type it has no rival
    /// and stood in the bag without an arrow.
    static func rival(of item: Item, in worn: [String: Item]) -> Item? {
        worn[item.equipSlot] ?? homeSlot(of: item).flatMap { worn[$0] }
    }

    func equippedItemInSlot(for item: Item) -> Item? {
        guard item.isEquipped != true else { return nil }
        // Compare against what the server would actually replace. For a
        // second ring with one ring slot free that is nothing — fall back to
        // a same-type item so the sheet still shows a useful comparison.
        if let slot = Self.predictedSlot(for: item, in: items),
           let occupant = items.first(where: { $0.isEquipped == true && $0.equippedSlot == slot }) {
            return occupant
        }
        return items.first { $0.isEquipped == true && $0.itemType == item.itemType }
    }

    // MARK: - Optimistic Helpers

    /// Item type → candidate equipment slots, in server priority order.
    /// Mirror of `ITEM_TYPE_TO_SLOTS` in backend/src/app/api/inventory/equip/route.ts.
    static let serverSlotsByType: [String: [String]] = [
        "weapon": ["weapon", "relic"],   // main hand, then off-hand (dual wield)
        "helmet": ["helmet"],
        "chest": ["chest"],
        "gloves": ["gloves"],
        "legs": ["legs"],
        "boots": ["boots"],
        "accessory": ["relic"],
        "amulet": ["amulet"],
        "necklace": ["amulet"],          // shares the amulet slot
        "belt": ["belt"],
        "relic": ["relic"],
        "ring": ["ring", "ring2"],       // dual ring slots
    ]

    /// The slot the server will put `item` in, given what is equipped now:
    /// the first free candidate slot, else the first candidate.
    static func predictedSlot(for item: Item, in items: [Item]) -> String? {
        let candidates = serverSlotsByType[item.itemType.rawValue]
            ?? canonicalPrimarySlot(for: item.itemType.rawValue).map { [$0] }
            ?? []
        guard let first = candidates.first else { return nil }
        // A two-handed weapon knows only the main hand.
        if isTwoHandedWeapon(item) { return first }
        let occupied = Set(items.compactMap { other -> String? in
            guard other.id != item.id, other.isEquipped == true else { return nil }
            return other.equippedSlot
        })
        return candidates.first { !occupied.contains($0) } ?? first
    }

    private static func isTwoHandedWeapon(_ item: Item) -> Bool {
        item.itemType == .weapon && item.isTwoHanded == true
    }

    private func applyOptimisticEquip(_ item: Item) {
        items = Self.wearing(item, in: items)
    }

    /// The bag as it will be with `item` on.
    static func wearing(_ item: Item, in items: [Item]) -> [Item] {
        // Mirror the server: pick the slot (first free candidate, else the
        // primary), unequip ONLY what occupies that slot, plus the two-handed
        // rules. BUG-59 still holds — the equipped item always gets an
        // explicit `equippedSlot` so the card never matches it twice.
        guard let slot = predictedSlot(for: item, in: items) else { return items }

        // A two-handed weapon in one hand leaves nothing for the other, whatever
        // goes there: a weapon, a shield or a relic.
        let otherHand: String? = slot == "relic" ? "weapon" : slot == "weapon" ? "relic" : nil
        let takesBothHands = isTwoHandedWeapon(item) || items.contains {
            $0.isEquipped == true && $0.equippedSlot == otherHand && isTwoHandedWeapon($0)
        }

        return items.map { existing in
            var updated = existing
            if existing.id == item.id {
                updated.isEquipped = true
                updated.equippedSlot = slot
            } else if existing.isEquipped == true, let occupiedSlot = existing.equippedSlot {
                let displaced = occupiedSlot == slot
                    || (takesBothHands && occupiedSlot == otherHand)
                if displaced {
                    updated.isEquipped = false
                    updated.equippedSlot = nil
                }
            }
            return updated
        }
    }

    private func applyOptimisticUnequip(_ item: Item) {
        items = items.map { existing in
            var updated = existing
            if existing.id == item.id {
                updated.isEquipped = false
                updated.equippedSlot = nil
            }
            return updated
        }
    }

    /// Mirror of `IntegratedCharacterCard.canonicalPrimarySlot` — picks
    /// the first slot in `EquipmentViewModel.slotOrder` that accepts the
    /// given item type. Kept local so the view model doesn't depend on
    /// the view layer.
    private static func canonicalPrimarySlot(for itemType: String) -> String? {
        for candidate in EquipmentViewModel.slotOrder {
            let accepted = EquipmentViewModel.slotAccepts[candidate] ?? [candidate]
            if accepted.contains(itemType) {
                return candidate
            }
        }
        return nil
    }
}

// MARK: - Inventory Slot

struct InventorySlot: Identifiable {
    let index: Int
    let item: Item?
    var id: String { item?.id ?? "empty_\(index)" }
}

// MARK: - Sort Mode

enum InventorySortMode: String, CaseIterable {
    case rarity = "Rarity"
    case level = "Level"
    case type = "Type"
    case newest = "Newest"

    var icon: String {
        switch self {
        case .rarity: "star.fill"
        case .level: "arrow.up.right"
        case .type: "square.grid.2x2"
        case .newest: "clock"
        }
    }
}

// MARK: - The bag as a grid

/// A thing with a place on the board.
struct BagTile: Identifiable {
    let item: Item
    let x: Int
    let y: Int
    let w: Int
    let h: Int
    var id: String { item.id }
}

/// Which cells of the board are taken. Only for drawing and for the light
/// under a dragged thing: whether a thing may stand somewhere is the server's
/// word (`/api/inventory/bag/move`).
struct BagBoard {
    let cols: Int
    let rows: Int
    private var taken: [Bool]

    init(cols: Int, rows: Int) {
        self.cols = max(0, cols)
        self.rows = max(0, rows)
        taken = Array(repeating: false, count: self.cols * self.rows)
    }

    func isFree(x: Int, y: Int, w: Int, h: Int) -> Bool {
        guard x >= 0, y >= 0, w > 0, h > 0, x + w <= cols, y + h <= rows else { return false }
        for row in y..<(y + h) {
            for col in x..<(x + w) where taken[row * cols + col] { return false }
        }
        return true
    }

    mutating func fill(x: Int, y: Int, w: Int, h: Int) {
        guard isFree(x: x, y: y, w: w, h: h) else { return }
        for row in y..<(y + h) {
            for col in x..<(x + w) { taken[row * cols + col] = true }
        }
    }

    /// The first free place, row by row from the top: the server's own order.
    func firstFit(w: Int, h: Int) -> (x: Int, y: Int)? {
        guard w > 0, h > 0, w <= cols, h <= rows else { return nil }
        for y in 0...(rows - h) {
            for x in 0...(cols - w) where isFree(x: x, y: y, w: w, h: h) { return (x, y) }
        }
        return nil
    }

    var takenCount: Int { taken.filter { $0 }.count }
}

extension InventoryViewModel {
    /// The grid the server sent; nil while the bag is the plain list.
    var bag: BagGrid? { appState.cachedBag }

    /// What stands on the board, and what lies at the hero's feet.
    ///
    /// A thing just taken off the hero has no cell until the server answers: it
    /// is shown in the first free one, where the server will put it, so nothing
    /// blinks. A thing the server named as having no room is at the feet.
    var bagLayout: (tiles: [BagTile], feet: [Item], board: BagBoard) {
        guard let bag else { return ([], [], BagBoard(cols: 0, rows: 0)) }
        var board = BagBoard(cols: bag.cols, rows: bag.rows)
        let noRoom = Set(bag.loose.map(\.id))
        let mine = items.filter { $0.isEquipped != true }.sorted { $0.id < $1.id }
        var tiles: [BagTile] = []
        var arriving: [Item] = []
        var feet: [Item] = []
        for item in mine {
            let spot = item.bagSpot ?? BagSpot(x: nil, y: nil, w: 1, h: 1)
            if let x = spot.x, let y = spot.y, board.isFree(x: x, y: y, w: spot.w, h: spot.h) {
                board.fill(x: x, y: y, w: spot.w, h: spot.h)
                tiles.append(BagTile(item: item, x: x, y: y, w: spot.w, h: spot.h))
            } else if noRoom.contains(item.id) {
                feet.append(item)
            } else {
                arriving.append(item)
            }
        }
        for item in arriving {
            let spot = item.bagSpot ?? BagSpot(x: nil, y: nil, w: 1, h: 1)
            if let place = board.firstFit(w: spot.w, h: spot.h) {
                board.fill(x: place.x, y: place.y, w: spot.w, h: spot.h)
                tiles.append(BagTile(item: item, x: place.x, y: place.y, w: spot.w, h: spot.h))
            } else {
                feet.append(item)
            }
        }
        return (tiles, feet, board)
    }

    /// May the thing stand here, as far as the app can see? For the light under a dragged thing.
    func bagFits(_ tile: BagTile, x: Int, y: Int, among tiles: [BagTile]) -> Bool {
        guard let bag else { return false }
        var board = BagBoard(cols: bag.cols, rows: bag.rows)
        for other in tiles where other.id != tile.id {
            board.fill(x: other.x, y: other.y, w: other.w, h: other.h)
        }
        return board.isFree(x: x, y: y, w: tile.w, h: tile.h)
    }

    var noRoomItem: Item? {
        guard let noRoomItemID else { return nil }
        return items.first { $0.id == noRoomItemID && $0.isEquipped != true }
    }

    /// What the server said would let this thing in.
    func noRoomWays(for item: Item) -> BagGrid.Loose? {
        bag?.loose.first { $0.id == item.id }
    }

    /// After a load: the first thing that found no room asks what to do with it,
    /// once. Closed with the cross, it waits at the feet without asking again.
    func offerNoRoom() {
        guard let bag else {
            noRoomItemID = nil
            return
        }
        let waiting = Set(bag.loose.map(\.id))
        if let open = noRoomItemID, !waiting.contains(open) { noRoomItemID = nil }
        noRoomPutOff.formIntersection(waiting)
        guard noRoomItemID == nil, !showItemDetail, chestErrand == nil else { return }
        noRoomItemID = bag.loose.first { !noRoomPutOff.contains($0.id) }?.id
    }

    func openNoRoom(_ item: Item) {
        noRoomPutOff.remove(item.id)
        noRoomItemID = item.id
    }

    func closeNoRoom() {
        if let noRoomItemID { noRoomPutOff.insert(noRoomItemID) }
        noRoomItemID = nil
    }

    /// Writes the server's places over the list. Sizes do not change.
    private func applyBagLayout(_ answer: BagLayoutResponse) {
        var places: [String: BagLayoutResponse.Place] = [:]
        for place in answer.gear { places[place.id] = place }
        for place in answer.stacks { places[place.id] = place }
        for index in items.indices {
            guard let place = places[items[index].id] else { continue }
            var spot = items[index].bagSpot ?? BagSpot(x: nil, y: nil, w: 1, h: 1)
            spot.x = place.x
            spot.y = place.y
            items[index].bagSpot = spot
        }
        appState.cachedInventory = items
        // The thing the window was open for has found a place: the window goes.
        if let open = noRoomItemID, !answer.bag.loose.contains(where: { $0.id == open }) {
            noRoomItemID = nil
        }
    }

    private func setBagSpot(of id: String, x: Int?, y: Int?) {
        guard let index = items.firstIndex(where: { $0.id == id }) else { return }
        var spot = items[index].bagSpot ?? BagSpot(x: nil, y: nil, w: 1, h: 1)
        spot.x = x
        spot.y = y
        items[index].bagSpot = spot
        appState.cachedInventory = items
    }

    /// The thing was dropped on a cell. It stands there in the same turn, so
    /// the finger never sees it go back; the server may still put it back.
    func dropInBag(_ tile: BagTile, x: Int, y: Int) {
        guard x != tile.x || y != tile.y || tile.item.bagSpot?.isPlaced != true else { return }
        let before = tile.item.bagSpot
        setBagSpot(of: tile.id, x: x, y: y)
        HapticManager.light()
        Task { [weak self] in
            guard let self else { return }
            if let answer = await service.moveInBag(tile.item, x: x, y: y) {
                applyBagLayout(answer)
            } else {
                setBagSpot(of: tile.id, x: before?.x, y: before?.y)
            }
        }
    }

    func sortBag() async {
        guard !isBagBusy else { return }
        isBagBusy = true
        defer { isBagBusy = false }
        guard let answer = await service.sortBag() else { return }
        HapticManager.light()
        bagShuffles += 1
        applyBagLayout(answer)
    }

    /// One more row for gold. The price flies out of the wallet at once and
    /// comes back if the server says no. Returns whether it was bought.
    @discardableResult
    func buyBagRow() async -> Bool {
        guard !isBagBusy, let price = bag?.nextRowPrice else { return false }
        let purse = appState.currentCharacter?.gold ?? 0
        guard purse >= price else {
            appState.showToast("Not enough gold", subtitle: "A new row costs \(price.formatted())", type: .error)
            return false
        }
        isBagBusy = true
        defer { isBagBusy = false }
        appState.currentCharacter?.gold = purse - price
        let flew = appState.currencyFlights.spend(.gold, amount: price, to: FlightAnchors.inventoryExpand)
        guard let answer = await service.buyBagRow() else {
            appState.currencyFlights.settle(.gold)
            appState.currentCharacter?.gold = purse
            return false
        }
        HapticManager.success()
        if !flew {
            appState.showToast("A new row in your bag", subtitle: "\(answer.bag.cols) more cells", type: .reward)
        }
        bagShuffles += 1
        applyBagLayout(answer)
        return true
    }

    /// Every plain common in the bag, sold at once. The list is read again: the sold ones are gone from it.
    func sellBagJunk() async {
        guard !isBagBusy else { return }
        isBagBusy = true
        defer { isBagBusy = false }
        guard let answer = await service.sellBagJunk() else { return }
        SFXManager.shared.play(.uiSell)
        HapticManager.success()
        if let sold = answer.sold, let soldFor = answer.soldFor {
            appState.showToast("Sold \(sold) \(sold == 1 ? "thing" : "things")", subtitle: "\(soldFor.formatted()) gold", type: .reward)
        }
        bagShuffles += 1
        applyBagLayout(answer)
        await loadInventory()
    }

    /// "Leave it": the thing is given up for a shard.
    func leaveNoRoomItem(_ item: Item) async {
        guard !isBagBusy else { return }
        isBagBusy = true
        defer { isBagBusy = false }
        guard let answer = await service.leaveInBag(inventoryId: item.id) else { return }
        items.removeAll { $0.id == item.id }
        appState.showToast("\(item.itemName) is left behind", subtitle: "A shard is all you kept", type: .info)
        applyBagLayout(answer)
        offerNoRoom()
    }

    /// "Repack and Take" and "To the Chest" end the same way: see whether another thing waits.
    func repackForNoRoom() async {
        await sortBag()
        offerNoRoom()
    }
}
