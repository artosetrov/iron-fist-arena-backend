import SwiftUI

// MARK: - Hero Tab

enum HeroTab: Int, CaseIterable {
    case equipment = 0
    case stats = 1
    case talents = 2
    case dice = 3

    var label: String {
        switch self {
        case .equipment: "Hero"
        case .stats: "Status"
        case .talents: "Talents"
        case .dice: "Dice"
        }
    }
}

/// What lies under the hero on his first tab.
enum HeroShelf: Int, CaseIterable {
    case bag, chest, sets

    var label: String {
        switch self {
        case .bag: "Bag"
        case .chest: "Chest"
        case .sets: "Sets"
        }
    }
}

// MARK: - Hero Detail View

struct HeroDetailView: View {
    @Environment(AppState.self) var appState
    @Environment(GameDataCache.self) var cache
    @State var selectedTab: HeroTab = .equipment
    @State var characterVM: CharacterViewModel?
    @State var inventoryVM: InventoryViewModel?
    @State var talentVM: PassiveTreeViewModel?
    @State var diceVM: DiceTabViewModel?
    @State var showRespecConfirm = false
    @State var showPrestigeConfirm = false
    @State var tooltipStat: StatType?
    @State var heroHint: NPCHint?
    /// Leaving Status with placed-but-unsaved points asks first — they used
    /// to vanish silently (QA 2026-12-16).
    @State var showUnsavedPoints = false
    @State var pendingTab: HeroTab?
    @State var pendingLeave = false
    /// Under the hero: his bag, the shared chest, his sets.
    @State var shelf: HeroShelf = .bag
    @State var chestVM: StashViewModel?
    @State var openSet: BroodSet?
    @State var showsHunts = false

    /// The pictures of the preview walk: no sage over the bag.
    private var isPhotographed: Bool {
        #if DEBUG
        return ItemTalePreviewView.path != nil
        #else
        return false
        #endif
    }

    /// An item card or the shop of chests is up: the header steps aside.
    var isCovered: Bool {
        inventoryVM?.showItemDetail == true || inventoryVM?.chestErrand != nil
            || chestVM?.showItemDetail == true || chestVM?.isShopOpen == true
    }

    var body: some View {
        ZStack {
            // The hero's armory, behind every tab (2026-12-19).
            ScreenBackdrop(image: "bg-armory")

            if let char = appState.currentCharacter {
                tabContent(char)

                // Item detail overlay (shared across tabs)
                if let vm = inventoryVM, vm.showItemDetail, let item = vm.selectedItem {
                    ItemDetailSheet(
                        item: item,
                        comparedItem: vm.equippedItemInSlot(for: item),
                        playerGems: appState.currentCharacter?.gems ?? 0,
                        upgradeChances: cache.gameConfig?.upgradeChances ?? [100,100,100,100,100,80,60,40,25,15],
                        onEquip: { let _ = Task { await vm.equip(item) } },
                        onUnequip: { let _ = Task { await vm.unequip(item) } },
                        onSell: { let _ = Task { await vm.sell(item) } },
                        onUse: { let _ = Task { await vm.useItem(item) } },
                        onUpgrade: { useProtection in let _ = Task { await vm.upgrade(item, useProtection: useProtection) } },
                        onRepair: { vm.repair(item) },
                        onClose: {
                            vm.showItemDetail = false
                            vm.upgradeOutcome = nil
                        },
                        // BUG-63: pass player level + class so the sheet can
                        // paint the required-level / class-restriction red and
                        // disable EQUIP before the user taps it.
                        playerLevel: char.gearLevel,
                        playerClass: char.characterClass,
                        onDeposit: item.isEquipped != true && item.itemType != .consumable
                            ? { let _ = Task { await vm.sendToChest(item) } }
                            : nil,
                        currentMaxHp: char.maxHp,
                        heroStamina: (current: char.currentStamina, max: char.maxStamina),
                        heroHealth: (current: char.currentHp, max: char.maxHp),
                        upgradeOutcome: vm.upgradeOutcome,
                        isUpgrading: vm.isUpgrading,
                        onUpgradeOutcomeSeen: { vm.upgradeOutcome = nil }
                    )
                    .transition(.opacity)
                }
                if let vm = inventoryVM, let errand = vm.chestErrand {
                    ChestShop(
                        waiting: errand.item,
                        onBought: { if let item = errand.item { Task { await vm.depositToStash(item) } } },
                        onClose: { vm.chestErrand = nil }
                    )
                }
                if let chestVM {
                    ChestOverlays(vm: chestVM) { await inventoryVM?.loadInventory() }
                }
            } else {
                HexPulseLoader(.compact)
            }

            // Sticky Save Bar (stats tab)
            if selectedTab == .stats, let vm = characterVM, vm.hasChanges {
                statsStickyBar(vm: vm)
            }
        }
        .navigationBarBackButtonHidden(true)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton(action: hasUnsavedStats ? {
                    pendingLeave = true
                    showUnsavedPoints = true
                } : nil)
                .steppedAside(isCovered)
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text("Hero")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .steppedAside(isCovered)
            }
            ToolbarItem(placement: .navigationBarTrailing) {
                Button { appState.mainPath.append(AppRoute.settings) } label: {
                    Image("icon-settings")
                        .resizable()
                        .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                }
                .buttonStyle(.forgedIcon(.round))
                .accessibilityLabel("Settings")
                .steppedAside(isCovered)
            }
            .noGlassPlatter()
        }
        .fullScreenCover(item: $openSet) { SetPageView(set: $0).environment(appState) }
        .fullScreenCover(isPresented: $showsHunts) { SetHuntsView() }
        .forgedDialog(
            "Save Your Stat Points?",
            isPresented: $showUnsavedPoints,
            medal: .scroll,
            message: {
                let n = characterVM?.pointsSpent ?? 0
                return "You placed \(n) point\(n == 1 ? "" : "s") but didn't save. If you discard, they go back to your pool."
            }(),
            actions: [
                ForgedDialogAction(title: "Save") {
                    characterVM?.saveStats()
                    finishUnsavedExit()
                },
                ForgedDialogAction(title: "Discard", role: .destructive) {
                    characterVM?.resetChanges()
                    finishUnsavedExit()
                },
                .cancel("Keep Editing") {
                    pendingTab = nil
                    pendingLeave = false
                },
            ]
        )
        .onAppear {
            if characterVM == nil { characterVM = CharacterViewModel(appState: appState) }
            if inventoryVM == nil { inventoryVM = InventoryViewModel(appState: appState) }
            if chestVM == nil { chestVM = StashViewModel(appState: appState) }
            // The forge zone was written for this screen (upgrade + inventory)
            // and had never been entered from anywhere.
            AmbientManager.shared.setZone(.forge)
        }
        .onDisappear {
            AmbientManager.shared.setZone(.hub)
        }
        .task(id: inventoryVM != nil) {
            guard let vm = inventoryVM else { return }
            await vm.loadInventory()
            updateHeroHint()
            await SetBookStore.shared.load(appState)
        }
        .onChange(of: inventoryVM?.items.count) { _, _ in updateHeroHint() }
        .onChange(of: appState.currentCharacter?.currentHp) { _, _ in updateHeroHint() }
        .contextualHint(isCovered || isPhotographed ? nil : heroHint, onCTA: {
            // Route CTA based on hint type
            if let hint = heroHint {
                switch hint.id {
                case "hero_no_gear", "hero_upgrade_no_item":
                    appState.mainPath.append(AppRoute.shop)
                case "hero_low_hp_no_potions":
                    appState.mainPath.append(AppRoute.shop)
                default:
                    break
                }
            }
        })
    }

    // MARK: - Contextual Hint

    func updateHeroHint() {
        guard let char = appState.currentCharacter else { return }
        let items = inventoryVM?.items ?? []
        let equippedCount = items.filter { $0.isEquipped == true }.count
        let potionCount = items.filter { $0.consumableType?.contains("health_potion") == true }.count
        let hasDamagedGear = items.contains { item in
            guard let dur = item.durability, let maxDur = item.maxDurability else { return false }
            return dur < maxDur && (item.isEquipped ?? false)
        }
        let quests = appState.cachedTypedQuests ?? cache.cachedDailyQuests()?.quests ?? []
        let inventoryCount = items.count

        heroHint = ContextualHintProvider.heroHint(
            character: char,
            equippedCount: equippedCount,
            potionCount: potionCount,
            hasDamagedGear: hasDamagedGear,
            quests: quests,
            inventoryCount: inventoryCount
        )
    }

    // MARK: - Actions

    func repairAllDamagedItems() async {
        guard let vm = inventoryVM else { return }
        let damagedItems = vm.items.filter { item in
            guard let dur = item.durability, let maxDur = item.maxDurability else { return false }
            return dur < maxDur && (item.isEquipped ?? false)
        }
        guard !damagedItems.isEmpty else { return }

        // Optimistic update: mark all damaged items as fully repaired
        vm.items = vm.items.map { existing in
            guard damagedItems.contains(where: { $0.id == existing.id }) else { return existing }
            var updated = existing
            updated.durability = existing.maxDurability ?? 100
            return updated
        }
        appState.cachedInventory = vm.items

        // The whole price leaves the wallet at once and flies into the worn gear,
        // item by item, under the smith's hammer.
        let bills = damagedItems.map { CurrencyFlightCenter.RepairBill(itemId: $0.id, cost: $0.repairCost ?? 0) }
        let totalCost = bills.reduce(0) { $0 + $1.cost }
        let previousGold = appState.currentCharacter?.gold ?? 0
        appState.currentCharacter?.gold = max(0, previousGold - totalCost)
        if !appState.currencyFlights.repair(bills) {
            appState.showToast("All gear repaired!", type: .reward)
        }

        // Fire repair calls in background; the server's balance is set once, after
        // the last of them, so the counter does not jump back and forth.
        let service = ShopService(appState: appState)
        var serverGold: Int?
        var failed: [String: Item] = [:]
        for item in damagedItems {
            guard let result = await service.repair(inventoryId: item.id, updatesWallet: false) else {
                failed[item.id] = item
                continue
            }
            serverGold = result.gold
            // Update with actual server values
            vm.items = vm.items.map { existing in
                guard existing.id == item.id else { return existing }
                var updated = existing
                updated.durability = result.newDurability
                updated.maxDurability = result.maxDurability
                return updated
            }
        }

        if !failed.isEmpty {
            // Not mended after all: the wear comes back (the service said why).
            appState.currencyFlights.settle(.gold)
            vm.items = vm.items.map { existing in
                guard let worn = failed[existing.id] else { return existing }
                var updated = existing
                updated.durability = worn.durability
                return updated
            }
        }
        // Nothing went through: give back what was taken off here.
        appState.currentCharacter?.gold = serverGold
            ?? (appState.currentCharacter?.gold ?? 0) + min(previousGold, totalCost)
        appState.cachedInventory = vm.items
    }

    func useHealthPotion() async {
        guard var items = appState.cachedInventory else { return }
        guard let potion = items.first(where: { $0.consumableType?.contains("health_potion") == true }) else { return }

        // Optimistic UI — update inventory + HP instantly
        let previousItems = items
        let previousHp = appState.currentCharacter?.currentHp ?? 0
        let maxHp = appState.currentCharacter?.maxHp ?? 100

        if let qty = potion.quantity, qty > 1 {
            items = items.map { existing in
                guard existing.id == potion.id else { return existing }
                var updated = existing
                updated.quantity = qty - 1
                return updated
            }
        } else {
            items.removeAll { $0.id == potion.id }
        }
        appState.cachedInventory = items
        inventoryVM?.items = items

        let estimatedHeal = InventoryService.estimatedHpRestore(consumableType: potion.consumableType, maxHp: maxHp)
        let newHp = min(previousHp + estimatedHeal, maxHp)
        appState.currentCharacter?.currentHp = newHp

        HapticManager.success()
        appState.showToast("Healed! HP: \(newHp)/\(maxHp)", type: .reward)

        // Fire API in background — server corrects HP on success
        let potionId = potion.id
        let consumableType = potion.consumableType
        let service = InventoryService(appState: appState)
        Task {
            let success = await service.useItem(inventoryId: potionId, consumableType: consumableType)
            if !success {
                await MainActor.run {
                    appState.cachedInventory = previousItems
                    inventoryVM?.items = previousItems
                    appState.currentCharacter?.currentHp = previousHp
                }
            }
        }
    }

    // MARK: - Unsaved stat points

    var hasUnsavedStats: Bool {
        selectedTab == .stats && (characterVM?.hasChanges ?? false)
    }

    func finishUnsavedExit() {
        if let tab = pendingTab { selectedTab = tab }
        pendingTab = nil
        if pendingLeave {
            pendingLeave = false
            if !appState.mainPath.isEmpty { appState.mainPath.removeLast(1) }
        }
    }

    // MARK: - Tab Selector

    var hasStatPoints: Bool {
        (appState.currentCharacter?.statPoints ?? 0) > 0
    }

    @ViewBuilder
    func tabSelector() -> some View {
        // Per-tab badges. STATUS → unspent stat points; TALENTS → unspent passive points.
        // Order matches `HeroTab.allCases`: [INVENTORY, STATUS, TALENTS].
        // The previous `.trailing` overlay on the whole TabSwitcher was visually above
        // STATUS when the hero had 2 tabs; after TALENTS was added as a 3rd tab it
        // silently drifted above TALENTS and read the wrong counter. TabSwitcher now
        // owns per-tab badge positioning so this class of bug can't recur.
        let statPoints = appState.currentCharacter?.statPoints ?? 0
        let talentPoints = appState.currentCharacter?.passivePointsAvailable ?? 0
        let badges: [Int?] = [nil, statPoints, talentPoints, (diceVM?.hasFreeSocketAndRune ?? false) ? 1 : nil]

        TabSwitcher(
            tabs: HeroTab.allCases.map(\.label),
            selectedIndex: Binding(
                get: { selectedTab.rawValue },
                set: { newValue in
                    guard let tab = HeroTab(rawValue: newValue) else { return }
                    if hasUnsavedStats && tab != .stats {
                        pendingTab = tab
                        showUnsavedPoints = true
                    } else {
                        selectedTab = tab
                    }
                }
            ),
            badges: badges
        )
    }

    // MARK: - Tab Content Router

    @ViewBuilder
    func tabContent(_ char: Character) -> some View {
        let equippedItems = inventoryVM?.items.filter { $0.isEquipped == true } ?? []

        VStack(spacing: 0) {
            // ── Sticky tab selector (pinned at top, does NOT scroll) ──
            tabSelector()
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.spaceSM)

            if selectedTab == .talents {
                // The talent tree owns the space under the tabs: its own scroll,
                // a pinned points strip, and a card / APPLY dock that stay on screen.
                // Swapped at once: the tab plate's animation faded this and the
                // other tabs through each other (audit 2026-12-22).
                talentsTab(char)
                    .transition(.identity)
            } else {
                ScrollView {
                    VStack(spacing: LayoutConstants.spaceMD) {
                        // ── Tab-specific content ──
                        switch selectedTab {
                        case .equipment:
                            // A guest is asked to keep the hero: a parchment
                            // strip above the card (Art, 2026-12-23).
                            if appState.isGuest {
                                GuestOathBanner(hasProgress: char.level >= 2, gift: appState.guestGift?.giftWords) {
                                    appState.enqueueModal(.bindHero)
                                }
                            }

                            // Hero card only on Inventory tab
                            IntegratedCharacterCard(
                                display: char,
                                equippedItems: equippedItems,
                                onTapPortrait: { appState.mainPath.append(AppRoute.appearanceEditor) },
                                onTapSlot: { item in inventoryVM?.selectItem(item) },
                                onTapEmptySlot: { slot in
                                    // Weapons tab for the weapon slot, Equipment for the rest.
                                    appState.shopInitialTab = slot == "weapon" ? 1 : 2
                                    appState.mainPath.append(AppRoute.shop)
                                },
                                portraitInfo: {
                                    CharacterPortraitXPInfo(
                                        experience: char.experience ?? 0,
                                        xpNeeded: char.xpNeeded,
                                        xpPercentage: char.xpPercentage,
                                        isMaxLevel: char.level >= (cache.gameConfig?.maxLevel ?? Character.maxLevel)
                                    )
                                },
                                footer: {
                                    HPBarView(
                                        currentHp: char.currentHp,
                                        maxHp: char.maxHp,
                                        size: .large,
                                        label: "HP"
                                    )
                                }
                            )

                            // Low HP / no potions — only shows when it matters.
                            lowResourcesWidget(char)

                            // Repair sits right under the hero, where the worn
                            // gear is — not below the whole bag (Art: "не видно").
                            repairEquipmentWidget(equippedItems, char: char)

                            // The bag sits right under the hero. It used to start
                            // two screens down, below repair, dice and quest cards,
                            // so a fresh purchase looked lost (QA 2026-12-16).
                            if let vm = inventoryVM {
                                inventoryInlineContent(vm)
                            }

                            // ── Dice widget (dice combat replaced the stance pick) ──
                            DiceSummaryButton { selectedTab = .dice }
                                .padding(.horizontal, LayoutConstants.screenPadding)

                            ActiveQuestBanner(questTypes: ["item_upgrade", "consumable_use"])
                                .padding(.horizontal, LayoutConstants.screenPadding)

                        case .stats:
                            if let vm = characterVM {
                                statsTabContent(char, vm: vm)
                            }

                        case .talents:
                            EmptyView()   // rendered by talentsTab(_:) outside the ScrollView

                        case .dice:
                            if let vm = diceVM {
                                DiceTabView(vm: vm, onOpenTalents: { selectedTab = .talents })
                            } else {
                                Color.clear
                                    .frame(height: 1)
                                    .onAppear {
                                        diceVM = DiceTabViewModel(appState: appState, characterId: char.id)
                                    }
                            }
                        }
                    }
                    .padding(.top, LayoutConstants.spaceMD)
                    .padding(.bottom, LayoutConstants.spaceLG)
                }
                .animation(.none, value: selectedTab)
                .transition(.identity)
            }
        }
    }

    // MARK: - Talents tab

    @ViewBuilder
    func talentsTab(_ char: Character) -> some View {
        if let vm = talentVM {
            TalentsTabView(
                vm: vm,
                diceRunes: diceVM?.data?.runes ?? [],
                onOpenDice: { selectedTab = .dice },
                onForged: { Task { await diceVM?.load() } }
            )
            .task(id: char.id) {
                // The tree shows where each learned rune sits on the dice.
                if diceVM == nil { diceVM = DiceTabViewModel(appState: appState, characterId: char.id) }
                if diceVM?.data == nil { await diceVM?.load() }
            }
        } else {
            Color.clear
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .onAppear {
                    talentVM = PassiveTreeViewModel(
                        service: PassiveTreeService(appState: appState),
                        appState: appState,
                        characterId: char.id
                    )
                }
        }
    }

    // MARK: - Equipment Bonuses

}
