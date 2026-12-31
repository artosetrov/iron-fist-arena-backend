import SwiftUI

extension HeroDetailView {
    @ViewBuilder
    func lowResourcesWidget(_ char: Character) -> some View {
        let lowHP = char.hpPercentage < 0.5
        let lowStamina = char.staminaPercentage < 0.3
        let hasHealthPotion = appState.cachedInventory?.contains {
            $0.consumableType?.contains("health_potion") == true && ($0.quantity ?? 0) > 0
        } ?? false
        let hasStaminaPotion = appState.cachedInventory?.contains {
            $0.consumableType?.contains("stamina_potion") == true && ($0.quantity ?? 0) > 0
        } ?? false

        if lowHP {
            // With a potion the flask at the end of his HP bar says it.
            if !hasHealthPotion {
                lowResourceBanner(
                    icon: "health_potion_small",
                    sfFallback: "heart.fill",
                    title: tr("Health is low", "Мало здоровья"),
                    subtitle: tr("Buy a health potion to restore HP", "Купи зелье здоровья и подлечись"),
                    accentColor: DarkFantasyTheme.hpBlood,
                    ctaText: tr("Get Potions", "За зельями")
                ) {
                    appState.shopInitialTab = 3
                    appState.mainPath.append(AppRoute.shop)
                }
            }
        }

        if lowStamina && !hasStaminaPotion {
            lowResourceBanner(
                icon: "stamina_potion_small",
                sfFallback: GameIcon.stamina,
                title: tr("Stamina is low", "Мало выносливости"),
                subtitle: tr("Buy stamina potions to keep fighting", "Купи зелья выносливости и дерись дальше"),
                accentColor: DarkFantasyTheme.stamina,
                ctaText: tr("Get Potions", "За зельями")
            ) {
                appState.mainPath.append(AppRoute.shop)
            }
        }
    }

    @ViewBuilder
    func lowResourceBanner(
        icon: String,
        sfFallback: String,
        title: String,
        subtitle: String,
        accentColor: Color,
        ctaText: String,
        action: @escaping () -> Void
    ) -> some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                if UIImage(named: icon) != nil {
                    Image(icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 40, height: 40)
                } else {
                    GameGlyph(sfFallback)
                        .font(DarkFantasyTheme.title)
                        .foregroundStyle(accentColor)
                        .frame(width: 40, height: 40)
                }

                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(title)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(accentColor)
                    Text(subtitle)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(2)
                }

                Spacer(minLength: 0)
            }

            // CTA — proper ButtonStyle from design system
            Button(action: action) {
                Text(ctaText)
            }
            .buttonStyle(.secondary)
        }
        .padding(LayoutConstants.cardPadding)
        .forgedWell(tint: accentColor)
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - Repair Equipment Widget

    @ViewBuilder
    func repairEquipmentWidget(_ equippedItems: [Item], char: Character) -> some View {
        let damagedItems = equippedItems.filter { item in
            guard let dur = item.durability, let maxDur = item.maxDurability else { return false }
            return dur < maxDur
        }

        // A thing works in full until it breaks at 0 and loses 1–3 of 100 a fight:
        // the row asked for gold after every couple of fights (QA 2026-12-28). It
        // waits for the first thing worn as far as the item card calls worn.
        let isDue = damagedItems.contains { item in
            guard let dur = item.durability, let maxDur = item.maxDurability, maxDur > 0 else { return false }
            return Double(dur) / Double(maxDur) <= ItemDetailSheet.wornFraction
        }

        if isDue {
            let totalCost = damagedItems.reduce(0) { $0 + ($1.repairCost ?? 0) }
            let playerGold = char.gold
            let canAfford = playerGold >= totalCost

            // One forged row (Art, 2026-12-21: "компактнее"): the anvil,
            // what's worn down, and the price on the button itself.
            HStack(spacing: LayoutConstants.spaceMS) {
                Image("forge-card-anvil")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 30, height: 30)
                    .frame(width: 44, height: 44)
                    .background(ForgedIconPlate(kind: .iron))
                    .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 2) {
                    Text(tr("\(damagedItems.count) Worn Item\(damagedItems.count == 1 ? "" : "s")", "Изношенных вещей: \(damagedItems.count)"))
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(canAfford ? tr("Fix before a fight", "Почини перед боем") : tr("Not enough gold", "Не хватает золота"))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(canAfford ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.textDanger)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                Button {
                    let _ = Task { await repairAllDamagedItems() }
                } label: {
                    HStack(spacing: 4) {
                        Text(tr("Repair", "Починить"))
                        Image("icon-gold")
                            .resizable()
                            .scaledToFit()
                            .frame(width: 18, height: 18)
                        Text("\(totalCost)")
                            .font(DarkFantasyTheme.numeral)
                            .monospacedDigit()
                    }
                }
                .buttonStyle(CompactPrimaryButtonStyle())
                .disabled(!canAfford)
                .opacity(canAfford ? 1.0 : 0.5)
                .accessibilityLabel("Repair all for \(totalCost) gold")
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, LayoutConstants.spaceMS)
            .forgedWell(tint: DarkFantasyTheme.stamina)
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
    }

    // MARK: - INVENTORY (inline in Equipment tab)
    // ========================================

    @ViewBuilder
    func inventoryInlineContent(_ vm: InventoryViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Gold, gems and stamina stand in the widget on top (2026-12-27).
            if let slot = pickedSlot {
                HeroFilterBar(
                    title: Self.shelfName(slot),
                    note: shelfNote(slot, vm: vm)
                ) { pick(slot) }
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .transition(.opacity)
            } else {
                // One slot's things take the place of the shelves until its bar is closed.
                TabSwitcher(
                    tabs: HeroShelf.allCases.map(\.label),
                    selectedIndex: Binding(get: { shelf.rawValue }, set: { shelf = HeroShelf(rawValue: $0) ?? .bag })
                )
                .padding(.horizontal, LayoutConstants.screenPadding)
            }

            switch shelf {
            case .bag:
                if pickedSlot == nil { SetBagStrip(vm: vm) { openSet = $0 } }
                if vm.bag != nil, pickedSlot == nil {
                    // The bag as a grid, where the server sends one. One slot's
                    // things (a tap on the doll) are still the plain shelf below.
                    BagGridView(
                        vm: vm,
                        equipped: vm.equippedBySlot,
                        wearer: appState.currentCharacter?.characterClass
                    )
                } else {
                    bagGrid(vm)
                }
            case .chest:
                if let chestVM { ChestSection(vm: chestVM) }
            case .sets:
                SetBookSection(onOpen: { openSet = $0 }, onHunts: { showsHunts = true })
            }
        }
    }

    /// The bag itself — always all its slots.
    @ViewBuilder
    func bagGrid(_ vm: InventoryViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if vm.showsErrorState {
                ErrorStateView.loadFailed(message: vm.errorMessage) { let _ = Task { await vm.loadInventory() } }
            } else if vm.isLoading && vm.items.isEmpty {
                // Loading state
                inventoryLoadingGrid()
            } else {
                // Content state (shows empty slots when no items)
                // Cache computed properties once to avoid O(n log n) per cell.
                //
                // BUG-61 (2026-04-11): grid MUST use stable identity
                // (`InventorySlot.id` — item.id for filled slots, "empty_N"
                // for empty ones). Previously this was `ForEach(0..<count, id: \.self)`,
                // which identified cells by POSITION. On any equip/unequip,
                // `sortedItems` shrinks by 1 and every item shifts left —
                // SwiftUI diffs this as "cell 0 changed from A to B, cell 1
                // from B to C, …" and re-renders the entire grid, making
                // items visually "jump" between inventory and equipment.
                // With stable IDs, SwiftUI correctly recognises "item A
                // removed, others unchanged" and does a single clean diff.
                let equipped = vm.equippedBySlot
                let slots = pickedSlot.map { vm.slots(for: $0) } ?? vm.gridSlots
                LazyVGrid(
                    columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.inventoryGap), count: LayoutConstants.inventoryCols),
                    spacing: LayoutConstants.inventoryRowGap
                ) {
                    ForEach(slots) { slot in
                        if let item = slot.item {
                            // BUG-63: pass `canEquip` so the card dims + gets a
                            // red lock badge for items this character can't yet
                            // wear (level too low / wrong class). Mirror of the
                            // server's equip validation — see InventoryViewModel.
                            ItemCardView(
                                item: item,
                                context: .inventory(
                                    equippedItem: InventoryViewModel.rival(of: item, in: equipped),
                                    canEquip: vm.canEquip(item),
                                    wearer: appState.currentCharacter?.characterClass
                                )
                            ) {
                                vm.selectItem(item)
                            }
                            // where a sale's coins fly from
                            .flightAnchor(FlightAnchors.inventoryCell(item.id))
                        } else {
                            // Empty slot — the painted empty socket
                            ItemSlotEmptyView()
                        }
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)

                // Expand inventory button — secondary style, full width
                if vm.canExpand, pickedSlot == nil {
                    Button {
                        vm.expandInventory()
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            GameGlyph("plus.square.dashed")
                            Text(tr("+10 Slots (\(vm.expandCost) gold)", "+10 мест (\(vm.expandCost) золота)"))
                        }
                    }
                    .buttonStyle(.secondary)
                    .disabled(vm.gold < vm.expandCost)
                    .flightAnchor(FlightAnchors.inventoryExpand)
                    .padding(.horizontal, LayoutConstants.screenPadding)
                }
            }
        }
    }

    private static func shelfName(_ slot: String) -> String {
        switch slot {
        case "helmet": tr("Helmets", "Шлемы")
        case "chest": tr("Chest Armor", "Нагрудники")
        case "legs": tr("Leggings", "Поножи")
        case "amulet": tr("Amulets", "Амулеты")
        case "gloves": tr("Gloves", "Перчатки")
        case "boots": tr("Boots", "Сапоги")
        case "ring": tr("Rings", "Кольца")
        case "weapon": tr("Weapons", "Оружие")
        case "relic": "Off-hand"
        case "belt": tr("Belts", "Пояса")
        default: slot.capitalized
        }
    }

    private func shelfNote(_ slot: String, vm: InventoryViewModel) -> String {
        if vm.betterSlots.contains(slot) { return tr("Best first", "Сначала лучшее") }
        let spare = vm.shelf(for: slot).contains { $0.isEquipped != true }
        return spare ? tr("Yours is the best", "Твоя и так лучшая") : tr("Nothing else in the bag", "В сумке больше ничего")
    }

    // MARK: - Inventory Loading Grid

    func inventoryLoadingGrid() -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.inventoryGap), count: LayoutConstants.inventoryCols),
            spacing: LayoutConstants.inventoryRowGap
        ) {
            ForEach(0..<12, id: \.self) { _ in
                SkeletonInventoryItem()
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - Inventory Search & Sort Bar

}
