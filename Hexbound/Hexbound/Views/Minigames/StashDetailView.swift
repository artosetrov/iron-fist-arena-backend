import SwiftUI

// MARK: - Stash Detail View

/// Account-level item chest accessible from the Tavern.
/// Shared across all characters of the same user — 100 slots.
/// Design mirrors the inventory grid in HeroDetailView.
struct StashDetailView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: StashViewModel?

    var body: some View {
        ZStack {
            // The chest stands in the tavern
            ScreenBackdrop(image: "bg-tavern")

            if let vm = vm {
                stashContent(vm)

                // Item detail overlay
                if vm.showItemDetail, let item = vm.selectedItem {
                    stashItemDetailOverlay(vm: vm, item: item)
                        .transition(.opacity)
                }
            } else {
                HexPulseLoader(.compact)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text("Shared Chest")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .task {
            if vm == nil {
                vm = StashViewModel(appState: appState)
            }
            await vm?.loadStash()
        }
        .onAppear {
            // The chest lives in the tavern — same room, same sound.
            AmbientManager.shared.setZone(.tavern)
        }
        .onDisappear {
            AmbientManager.shared.setZone(.hub)
        }
    }

    // MARK: - Content

    @ViewBuilder
    private func stashContent(_ vm: StashViewModel) -> some View {
        ScrollView {
            VStack(spacing: LayoutConstants.spaceMD) {
                // Header info
                stashHeader(vm)

                // Sort picker
                sortPicker(vm)

                // Item grid. Error before empty: a failed load must not read
                // as "you own nothing" (2026-10-14).
                if vm.showsErrorState {
                    ErrorStateView.loadFailed(message: vm.errorMessage) {
                        Task { await vm.loadStash() }
                    }
                } else if vm.isLoading && vm.items.isEmpty {
                    stashLoadingGrid()
                } else if vm.items.isEmpty {
                    // An empty chest says how to fill it, up top: under a
                    // hundred empty sockets the hint was off screen.
                    EmptyStateView.stash
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.top, LayoutConstants.spaceLG)
                } else {
                    stashGrid(vm)
                }

                Spacer().frame(height: LayoutConstants.spaceLG)
            }
        }
    }

    // MARK: - Header

    private func stashHeader(_ vm: StashViewModel) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image(decorative: "reward-loot")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)

            Text("One chest for all your heroes")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .fixedSize(horizontal: false, vertical: true)

            Spacer(minLength: LayoutConstants.spaceSM)

            // Slot counter
            ForgedTag(
                text: "\(vm.items.count)/\(vm.maxSlots)",
                ink: vm.items.count >= vm.maxSlots ? DarkFantasyTheme.danger : DarkFantasyTheme.textSecondary
            )
            .accessibilityLabel("\(vm.items.count) of \(vm.maxSlots) slots taken")
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceSM)
        .forgedWell()
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - Sort Picker

    private func sortPicker(_ vm: StashViewModel) -> some View {
        @Bindable var bvm = vm
        return ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(InventorySortMode.allCases, id: \.self) { mode in
                    Button {
                        bvm.sortMode = mode
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            GameGlyph(mode.icon)
                                .font(DarkFantasyTheme.body)
                            Text(mode.rawValue)
                                .font(DarkFantasyTheme.body)
                        }
                        .padding(.horizontal, LayoutConstants.spaceSM)
                    }
                    // Kit toggle plates, 16 pt captions (the hand-drawn chips
                    // were 12 pt, under the minimum — QA 2026-12-21).
                    .buttonStyle(.colorToggle(isActive: vm.sortMode == mode))
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
    }

    // MARK: - Item Grid

    @ViewBuilder
    private func stashGrid(_ vm: StashViewModel) -> some View {
        let slots = vm.gridSlots
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.inventoryGap), count: LayoutConstants.inventoryCols),
            spacing: LayoutConstants.inventoryRowGap
        ) {
            ForEach(slots) { slot in
                if let item = slot.item {
                    ItemCardView(
                        item: item,
                        context: .inventory(equippedItem: nil, canEquip: true)
                    ) {
                        vm.selectItem(item)
                    }
                } else {
                    // Empty slot — the painted empty socket
                    ItemSlotEmptyView()
                }
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)

    }

    // MARK: - Loading Grid

    private func stashLoadingGrid() -> some View {
        LazyVGrid(
            columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.inventoryGap), count: LayoutConstants.inventoryCols),
            spacing: LayoutConstants.inventoryRowGap
        ) {
            ForEach(0..<20, id: \.self) { _ in
                SkeletonInventoryItem()
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - Item Detail Overlay

    @ViewBuilder
    private func stashItemDetailOverlay(vm: StashViewModel, item: Item) -> some View {
        ItemDetailSheet(
            item: item,
            comparedItem: nil,
            playerGems: appState.currentCharacter?.gems ?? 0,
            upgradeChances: cache.gameConfig?.upgradeChances ?? [100, 100, 100, 100, 100, 80, 60, 40, 25, 15],
            onEquip: {},
            onUnequip: {},
            onSell: {},
            onUse: {},
            onUpgrade: { _ in },
            onRepair: {},
            onClose: { vm.showItemDetail = false },
            playerLevel: appState.currentCharacter?.gearLevel ?? 1,
            playerClass: appState.currentCharacter?.characterClass,
            // TAKE TO BAG is the card's own action now — the old overlay
            // button sat on top of the card and covered CLOSE.
            onWithdraw: {
                let _ = Task { await vm.withdraw(item) }
                vm.showItemDetail = false
            }
        )
    }
}
