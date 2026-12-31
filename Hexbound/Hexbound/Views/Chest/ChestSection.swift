import SwiftUI

// The account's shared chest, the same in the tavern and beside the hero's bag
// (Art, 2026-12-27: "it must be clear it is your chest; from the hero and from the
// tavern; bought for gold, in different sizes").

/// The chest with what is in it, or the offer to buy the first one.
struct ChestSection: View {
    @Bindable var vm: StashViewModel

    private var chest: ChestStore { ChestStore.shared }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            // Error before empty: a failed load must not read as "you own nothing"
            // (2026-10-14).
            if vm.showsErrorState {
                ErrorStateView.loadFailed(message: vm.errorMessage) { Task { await vm.loadStash() } }
            } else if !chest.isLoaded {
                loadingGrid
            } else if !chest.isOwned {
                offer
            } else {
                header
                if vm.items.isEmpty { emptyLine } else { sortPicker }
                grid
            }
        }
        .task { await vm.loadStash() }
    }

    // MARK: No chest yet

    private var offer: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Image(decorative: ChestStore.picture("pauper", isOpen: true))
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: 150)
            Text(tr("You Have No Chest Yet", "Сундука у тебя пока нет"))
                .font(DarkFantasyTheme.section)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            Text(tr("Buy one and keep gear outside the bag. All your heroes share it.", "Купи сундук и держи вещи вне сумки. Он общий для всех твоих героев."))
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Button(tr("Choose a Chest", "Выбрать сундук")) { vm.isShopOpen = true }
                .buttonStyle(.primary)
        }
        .padding(LayoutConstants.spaceMD)
        .frame(maxWidth: .infinity)
        .forgedWell()
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: The chest

    private var header: some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            Image(decorative: chest.owned?.openPicture ?? "reward-loot")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 72, height: 66)
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(chest.owned?.name ?? tr("Shared Chest", "Общий сундук"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                Text(tr("\(chest.used) of \(chest.slots) places taken", "Занято мест: \(chest.used) из \(chest.slots)"))
                    .font(DarkFantasyTheme.itemCardLabel)
                    .foregroundStyle(chest.isFull ? DarkFantasyTheme.textDanger : DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            Spacer(minLength: LayoutConstants.spaceXS)
            if !chest.isLargest {
                Button(tr("Bigger", "Побольше")) { vm.isShopOpen = true }
                    .buttonStyle(.compactPrimary)
                    .accessibilityLabel("Buy a bigger chest")
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceSM)
        .forgedWell()
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    private var emptyLine: some View {
        ItemCardLine(text: tr("Empty. Open a thing in the bag and press To Chest", "Пусто. Открой вещь в сумке и нажми «В сундук»"), ink: DarkFantasyTheme.textSecondary)
            .padding(.horizontal, LayoutConstants.screenPadding)
    }

    private var sortPicker: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: LayoutConstants.spaceXS) {
                ForEach(InventorySortMode.allCases, id: \.self) { mode in
                    Button {
                        vm.sortMode = mode
                    } label: {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            GameGlyph(mode.icon)
                                .font(DarkFantasyTheme.body)
                            Text(mode.rawValue.tr)
                                .font(DarkFantasyTheme.body)
                        }
                        .padding(.horizontal, LayoutConstants.spaceSM)
                    }
                    .buttonStyle(.colorToggle(isActive: vm.sortMode == mode))
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.inventoryGap), count: LayoutConstants.inventoryCols)
    }

    private var grid: some View {
        LazyVGrid(columns: columns, spacing: LayoutConstants.inventoryRowGap) {
            ForEach(vm.gridSlots) { slot in
                if let item = slot.item {
                    ItemCardView(item: item, context: .inventory(equippedItem: nil, canEquip: true)) {
                        vm.selectItem(item)
                    }
                } else {
                    ItemSlotEmptyView()
                }
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    private var loadingGrid: some View {
        LazyVGrid(columns: columns, spacing: LayoutConstants.inventoryRowGap) {
            ForEach(0..<12, id: \.self) { _ in SkeletonInventoryItem() }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
    }
}

/// What lies over a screen with a chest on it: the open thing, the shop of chests.
struct ChestOverlays: View {
    @Bindable var vm: StashViewModel
    /// The thing is back in the bag.
    var onTaken: () async -> Void = {}

    @Environment(AppState.self) private var appState

    var body: some View {
        ZStack {
            if vm.showItemDetail, let item = vm.selectedItem {
                ItemDetailSheet(
                    item: item,
                    comparedItem: nil,
                    playerGems: appState.currentCharacter?.gems ?? 0,
                    upgradeChances: [],
                    onEquip: {},
                    onUnequip: {},
                    onSell: {},
                    onUse: {},
                    onUpgrade: { _ in },
                    onRepair: {},
                    onClose: { vm.showItemDetail = false },
                    playerLevel: appState.currentCharacter?.gearLevel ?? 1,
                    playerClass: appState.currentCharacter?.characterClass,
                    onWithdraw: {
                        Task {
                            await vm.withdraw(item)
                            await onTaken()
                        }
                    }
                )
                .transition(.opacity)
            }
            if vm.isShopOpen {
                ChestShop(waiting: nil, onClose: { vm.isShopOpen = false })
                    .transition(.opacity)
            }
        }
    }
}
