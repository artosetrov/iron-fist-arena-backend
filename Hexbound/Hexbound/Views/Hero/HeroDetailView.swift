import SwiftUI

// MARK: - Hero Tab

enum HeroTab: Int, CaseIterable {
    case equipment = 0
    case stats = 1
    case talents = 2
    case dice = 3

    var label: String {
        switch self {
        case .equipment: tr("Hero", "Герой")
        case .stats: tr("Status", "Статус")
        case .talents: tr("Talents", "Таланты")
        case .dice: tr("Dice", "Кости")
        }
    }
}

/// What lies under the hero on his first tab.
enum HeroShelf: Int, CaseIterable {
    case bag, chest, sets

    var label: String {
        switch self {
        case .bag: tr("Bag", "Сумка")
        case .chest: tr("Chest", "Сундук")
        case .sets: tr("Sets", "Сеты")
        }
    }
}

// MARK: - Hero Detail View

struct HeroDetailView: View {
    @Environment(AppState.self) var appState
    @Environment(\.accessibilityReduceMotion) var reduceMotion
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
    static let bagAnchor = "hero-bag"
    /// The slot whose things the bag shows (Art, 2026-12-27); nil = the whole bag.
    @State var pickedSlot: String?
    @State var stageScroll = HeroStageScroll()
    /// A thing on its way from the bag to its slot, and what it gave.
    @State var gearFlight: HeroGearFlight?
    @State var gains: [HeroGain] = []
    @State var gainsShown = 0
    /// Under the hero: his bag, the shared chest, his sets.
    @State var shelf: HeroShelf = .bag
    @State var chestVM: StashViewModel?
    @State var openSet: BroodSet?
    @State var showsHunts = false
    /// Talents were just learnt: a rune among them starts its lesson.
    @State var hasForged = false

    /// He came to place his points: no advice about the bag over them.
    private var isSpending: Bool {
        selectedTab == .stats && (appState.currentCharacter?.statPoints ?? 0) > 0
    }

    /// The pictures of the preview walk: no sage over the bag.
    private var isPhotographed: Bool {
        #if DEBUG
        return ItemTalePreviewView.path != nil
        #else
        return false
        #endif
    }

    /// An item card or the shop of chests is up: no advice over it.
    var isCovered: Bool {
        inventoryVM?.showItemDetail == true || inventoryVM?.chestErrand != nil
            || inventoryVM?.noRoomItem != nil
            || chestVM?.showItemDetail == true || chestVM?.isShopOpen == true
    }

    var body: some View {
        ZStack {
            if selectedTab == .equipment, let char = appState.currentCharacter {
                // The hero himself, big, in his hall (Art, 2026-12-27).
                HeroStage(character: char, scroll: stageScroll)
            } else {
                // The hero's armory, behind the other tabs (2026-12-19).
                ScreenBackdrop(image: "bg-armory")
            }

            if let char = appState.currentCharacter {
                tabContent(char)

                // Item detail overlay (shared across tabs)
                if let vm = inventoryVM, vm.showItemDetail, let item = vm.selectedItem {
                    ItemDetailSheet(
                        item: item,
                        comparedItem: vm.equippedItemInSlot(for: item),
                        playerGems: appState.currentCharacter?.gems ?? 0,
                        upgradeChances: cache.gameConfig?.upgradeChances ?? [100,100,100,100,100,80,60,40,25,15],
                        onEquip: { putOn(item, vm: vm) },
                        onUnequip: { let _ = Task { await vm.unequip(item) } },
                        onSell: { let _ = Task { await vm.sell(item) } },
                        onUse: { let _ = Task { await vm.useItem(item) } },
                        onUpgrade: { useProtection in let _ = Task { await vm.upgrade(item, useProtection: useProtection) } },
                        onRepair: { vm.repair(item) },
                        onClose: {
                            vm.showItemDetail = false
                            vm.upgradeOutcome = nil
                            GuideManager.shared.leaveUpgradeLesson()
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
                        staminaPotionsToday: char.staminaPotionsToday,
                        heroHealth: (current: char.currentHp, max: char.maxHp),
                        upgradeOutcome: vm.upgradeOutcome,
                        isUpgrading: vm.isUpgrading,
                        onUpgradeOutcomeSeen: { vm.upgradeOutcome = nil },
                        onMoveUpgrade: {
                            guard let worn = vm.equippedItemInSlot(for: item) else { return }
                            let _ = Task { await vm.moveUpgrade(from: worn, to: item) }
                        }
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
                // The bag as a grid: a thing that found no cells asks what to do with it.
                if let vm = inventoryVM, let stuck = vm.noRoomItem, !vm.showItemDetail, vm.chestErrand == nil {
                    BagNoRoomWindow(vm: vm, item: stuck)
                        .transition(.opacity)
                }
                if selectedTab == .dice, let diceVM {
                    RunePickerHost(vm: diceVM) { selectedTab = .talents }
                }
                if let chestVM {
                    ChestOverlays(vm: chestVM) { await inventoryVM?.loadInventory() }
                }
            } else {
                HexPulseLoader(.compact)
            }

            if let gearFlight {
                HeroGearFlightView(flight: gearFlight).id(gearFlight.id)
            }

            // Sticky Save Bar (stats tab)
            if selectedTab == .stats, let vm = characterVM, vm.hasChanges {
                statsStickyBar(vm: vm)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .fullScreenCover(item: $openSet) { SetPageView(set: $0).environment(appState) }
        .fullScreenCover(isPresented: $showsHunts) { SetHuntsView() }
        .forgedDialog(
            tr("Save Your Stat Points?", "Сохранить очки характеристик?"),
            isPresented: $showUnsavedPoints,
            medal: .scroll,
            message: {
                let n = characterVM?.pointsSpent ?? 0
                return tr("You placed \(n) point\(n == 1 ? "" : "s") but didn't save. If you discard, they go back to your pool.", "Вложено очков: \(n), но не сохранено. Если сбросить, они вернутся в запас.")
            }(),
            actions: [
                ForgedDialogAction(title: tr("Save", "Сохранить")) {
                    characterVM?.saveStats()
                    finishUnsavedExit()
                },
                ForgedDialogAction(title: tr("Discard", "Сбросить"), role: .destructive) {
                    characterVM?.resetChanges()
                    finishUnsavedExit()
                },
                .cancel(tr("Keep Editing", "Править дальше")) {
                    pendingTab = nil
                    pendingLeave = false
                },
            ]
        )
        .onAppear {
            if let tab = appState.heroTabToOpen {
                appState.heroTabToOpen = nil
                selectedTab = tab
            }
            if characterVM == nil { characterVM = CharacterViewModel(appState: appState) }
            if inventoryVM == nil { inventoryVM = InventoryViewModel(appState: appState) }
            inventoryVM?.catchUpWithBag()
            if chestVM == nil { chestVM = StashViewModel(appState: appState) }
            // The forge zone was written for this screen (upgrade + inventory)
            // and had never been entered from anywhere.
            AmbientManager.shared.setZone(.forge)
        }
        .onDisappear {
            AmbientManager.shared.setZone(.hub)
            GuideManager.shared.leaveRuneLesson()
        }
        .task(id: inventoryVM != nil) {
            guard let vm = inventoryVM else { return }
            await vm.loadInventory()
            updateHeroHint()
            await SetBookStore.shared.load(appState)
        }
        .task {
            // Talents took seconds to appear when they were asked for only on
            // their own tab (QA 2026-12-28).
            guard talentVM == nil, let id = appState.currentCharacter?.id else { return }
            let vm = PassiveTreeViewModel(
                service: PassiveTreeService(appState: appState),
                appState: appState,
                characterId: id
            )
            talentVM = vm
            await vm.load()
        }
        .onChange(of: inventoryVM?.items.count) { _, _ in updateHeroHint() }
        .onChange(of: HeroPotion.count(in: appState.cachedInventory)) { _, _ in
            // A potion drunk from the widget leaves the bag too.
            if let bag = appState.cachedInventory { inventoryVM?.items = bag }
        }
        .onChange(of: selectedTab) { _, tab in
            pickedSlot = nil
            if tab != .dice { GuideManager.shared.leftDiceTab() }
        }
        .task(id: diceVM?.data) { await offerRuneLesson() }
        .task(id: inventoryVM?.items.count) { await offerAnvilLesson() }
        .onChange(of: appState.currentCharacter?.currentHp) { _, _ in updateHeroHint() }
        .contextualHint(isCovered || isPhotographed || isSpending || GuideManager.shared.isRunning ? nil : heroHint, onCTA: {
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

    // MARK: - The first rune

    /// The lesson of the first rune, right after it is learnt; one he walked out of
    /// comes back when he opens his dice or talents again.
    private func offerRuneLesson() async {
        guard let dice = diceVM?.data, let hero = appState.currentCharacter?.id else { return }
        if hasForged {
            hasForged = false
            GuideManager.shared.runeLearnt(heroId: hero, dice: dice)
            // "Talents Forged" names the rune first.
            try? await Task.sleep(for: .seconds(1.4))
            guard !Task.isCancelled else { return }
        }
        GuideManager.shared.offerRuneLesson(heroId: hero, dice: dice)
    }

    // MARK: - The first upgrade

    /// The smith's lesson on the weapon the hero wears: a heavy purse, or a lost
    /// fight, and steel nobody has worked on. It opens the weapon's own card.
    private func offerAnvilLesson() async {
        guard selectedTab == .equipment, let vm = inventoryVM, !vm.showItemDetail,
              let hero = appState.currentCharacter else { return }
        // The screen settles first: the card would open over its own arrival.
        try? await Task.sleep(for: .seconds(0.6))
        guard !Task.isCancelled, !isCovered, !vm.showItemDetail else { return }
        let worn = vm.items.filter { $0.isEquipped == true }
        let weapon = worn.first { $0.equippedSlot == "weapon" }
        guard GuideManager.shared.offerUpgradeLesson(
            heroId: hero.id, weapon: weapon,
            anyUpgraded: worn.contains { ($0.upgradeLevel ?? 0) > 0 },
            gold: hero.gold, level: hero.level
        ), let weapon else { return }
        vm.upgradeOutcome = nil
        vm.selectedItem = weapon
        vm.showItemDetail = true
    }

    // MARK: - Contextual Hint

    func updateHeroHint() {
        guard let char = appState.currentCharacter else { return }
        let items = inventoryVM?.items ?? []
        let equippedCount = items.filter { $0.isEquipped == true }.count
        let potionCount = items.filter { $0.consumableType?.contains("health_potion") == true }.count
        // A fight takes 1–3 points, so "any wear" cried ruin after two fights.
        let hasDamagedGear = items.contains { item in
            guard let dur = item.durability, let maxDur = item.maxDurability else { return false }
            return dur * 2 < maxDur && (item.isEquipped ?? false)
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
            appState.showToast(tr("All gear repaired!", "Все вещи починены!"), type: .reward)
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

    /// The thing flies from its cell into its slot, and the hero says what it gave.
    /// The change itself is made at once, the flight only shows it.
    func putOn(_ item: Item, vm: InventoryViewModel) {
        let before = vm.items
        let after = InventoryViewModel.wearing(item, in: before)
        let slot = InventoryViewModel.predictedSlot(for: item, in: before)
        if !reduceMotion,
           let from = FlightAnchors.shared.frame(FlightAnchors.inventoryCell(item.id)),
           let to = slot.flatMap({ FlightAnchors.shared.frame(HeroSlotsStage.anchor($0 == "ring2" ? "ring" : $0)) }) {
            gearFlight = HeroGearFlight(item: item, from: from, to: to)
        }
        let flight = gearFlight

        Task { await vm.equip(item, announces: false) }
        Task {
            if let flight {
                try? await Task.sleep(for: .seconds(HeroGearFlightView.seconds))
                if gearFlight == flight { gearFlight = nil }
            }
            SFXManager.shared.play(.armorClink)
            HapticManager.success()
            if let char = appState.currentCharacter {
                await show(HeroGain.between(before, after, for: char.characterClass))
            }
        }
    }

    private func show(_ news: [HeroGain]) async {
        gainsShown += 1
        let turn = gainsShown
        withAnimation(reduceMotion ? nil : MotionConstants.snappy) { gains = news }
        try? await Task.sleep(for: .seconds(2.6))
        guard turn == gainsShown else { return }
        withAnimation(reduceMotion ? nil : MotionConstants.smooth) { gains = [] }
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
            appState.leaveHero()
        }
    }

    // MARK: - One slot

    /// A tap on a slot shows what fits it in the bag; a second tap, the whole bag.
    /// "340 to go": what an empty slot waits for (the shop's list comes with the hub).
    private var slotGoals: [String: SlotGoal] {
        guard let inventoryVM, let shop = cache.staleShop(), let judge = LootJudge(appState) else { return [:] }
        let empty = EquipmentViewModel.slotAccepts.keys.filter { inventoryVM.shelf(for: $0).isEmpty }
        return empty.isEmpty ? [:] : judge.goals(in: shop, slots: empty)
    }

    func pick(_ slot: String) {
        let slot = slot == "ring2" ? "ring" : slot
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
        withAnimation(reduceMotion ? nil : MotionConstants.snappy) {
            pickedSlot = pickedSlot == slot ? nil : slot
            shelf = .bag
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
            badges: badges,
            guideTab: (HeroTab.dice.rawValue, GuideAnchorID.heroDiceTab)
        )
    }

    // MARK: - Tab Content Router

    @ViewBuilder
    func tabContent(_ char: Character) -> some View {
        let equippedItems = inventoryVM?.items.filter { $0.isEquipped == true } ?? []

        VStack(spacing: 0) {
            // The same widget as on the hub and over the open world, in the same
            // place; the medallion leads back instead of showing his face.
            UnifiedHeroWidget(character: char, context: .hero, place: appState.heroPlace) {
                SFXManager.shared.play(.uiTap)
                if hasUnsavedStats {
                    pendingLeave = true
                    showUnsavedPoints = true
                } else {
                    appState.leaveHero()
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, LayoutConstants.spaceLG)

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
                ScrollViewReader { proxy in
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

                            // The slots over the big hero.
                            IntegratedCharacterCard(
                                display: char,
                                equippedItems: equippedItems,
                                onTapPortrait: { appState.mainPath.append(AppRoute.appearanceEditor) },
                                onTapSlot: { item in pick(item.equipSlot) },
                                onTapEmptySlot: { slot in
                                    if inventoryVM?.shelf(for: slot).isEmpty == false {
                                        pick(slot)
                                    } else {
                                        // Weapons tab for the weapon slot, Equipment for the rest,
                                        // and the very piece the slot spoke of.
                                        appState.shopInitialItemId = slotGoals[slot]?.itemId
                                        appState.shopInitialTab = slot == "weapon" ? 1 : 2
                                        appState.mainPath.append(AppRoute.shop)
                                    }
                                },
                                stage: .init(
                                    picked: pickedSlot,
                                    better: inventoryVM?.betterSlots ?? [],
                                    goals: slotGoals,
                                    arriving: gearFlight?.item.id,
                                    gains: gains
                                ),
                                portraitInfo: {
                                    CharacterPortraitXPInfo(
                                        experience: char.experience ?? 0,
                                        xpNeeded: char.xpNeeded,
                                        xpPercentage: char.xpPercentage,
                                        isMaxLevel: char.level >= (cache.gameConfig?.maxLevel ?? Character.maxLevel)
                                    )
                                }
                            )
                            .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { stageScroll.slotsTop = $0 }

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
                                    .id(Self.bagAnchor)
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
                // A finger holds a thing of the bag's grid: the screen stays put under it.
                .scrollDisabled(inventoryVM?.isBagLifting == true)
                .animation(.none, value: selectedTab)
                .transition(.identity)
                // The lesson's die may lie under the fold.
                .onChange(of: GuideManager.shared.current?.id) { _, step in
                    guard step == GuideScript.runeFace, let die = GuideManager.shared.runeTarget?.kind else { return }
                    withAnimation(.easeInOut(duration: MotionConstants.normal)) {
                        proxy.scrollTo(DiceTabView.panelID(die), anchor: die == .attack ? nil : .top)
                    }
                }
                // On a small phone the bag starts under the lower edge: a slot was
                // picked and nothing seemed to happen (QA 2026-12-28). No anchor:
                // it moves only as far as the bag needs, the hero stays in view.
                .onChange(of: pickedSlot) { _, slot in
                    guard slot != nil else { return }
                    withAnimation(.easeInOut(duration: MotionConstants.normal)) {
                        proxy.scrollTo(Self.bagAnchor)
                    }
                }
                }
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
                onForged: {
                    hasForged = true
                    Task { await diceVM?.load() }
                }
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
