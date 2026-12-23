import SwiftUI

struct ShopDetailView: View {
    /// Three columns, not the global four: each tile now carries a name and
    /// a stat line under the art, which needs the width.
    static let gridColumns = 3

    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm: ShopViewModel?

    // Merchant strip state — persisted so NPC only shows on first visit
    @AppStorage(AppConstants.udNPCMerchantDismissed) private var merchantDismissed = false
    @State private var showMerchant = false
    @State private var showMerchantMini = false
    @State private var tipProvider = MerchantTipProvider()
    @State private var shopHint: NPCHint?

    var body: some View {
        ZStack {
            // Background image with dark overlay
            GeometryReader { geo in
                Image("bg-shop")
                    .resizable()
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
            .ignoresSafeArea()
            ShopRoomScrim()
                .ignoresSafeArea()

            if let vm {
                // One ZStack: `mainContent` is several layers (the shop, the
                // item card, the reward modal). A modifier on several views
                // stacks them in a column — `.guideAnchor` did that (#137), so
                // the item card opened under the shop, squeezed into the bottom
                // half with its text cut off (Art, 2026-12-23).
                ZStack {
                    mainContent(vm)
                }
                .transaction { $0.animation = nil }
                .guideAnchor(GuideAnchorID.shopScreen)
            }

            merchantOverlay()
        }
        .forgedDialog(
            "Confirm Purchase",
            isPresented: Binding(
                get: { (vm?.showPurchaseConfirm ?? false) && vm?.pendingPurchaseItem != nil },
                set: { if !$0 { vm?.cancelPendingPurchase() } }
            ),
            medal: .key,
            message: vm?.pendingPurchaseItem.map { "Spend \($0.displayPrice) on \($0.itemName)?" },
            actions: [
                ForgedDialogAction(title: vm?.pendingPurchaseItem.map { "Buy for \($0.displayPrice)" } ?? "Buy") {
                    vm?.confirmPendingPurchase()
                },
                .cancel { vm?.cancelPendingPurchase() },
            ]
        )
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        // One coach at a time: while "Warrior's Gear" is open the merchant
        // overlay leads with the quest tip, so the generic intro waits.
        .npcHint(.shop, isReady: vm != nil && !gearQuestOpen)
        .contextualHint(shopHint)
        .tutorialOverlay(steps: [.shopGems])
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
        }
        .onAppear {
            AmbientManager.shared.setZone(.shop)
            SFXManager.shared.play(.merchantGreet)
        }
        .onDisappear {
            AmbientManager.shared.setZone(.hub)
        }
        .task {
            // Show merchant NPC on first visit (not yet dismissed), and while
            // the gear quest is open — its first tip tells you what to buy.
            // Not over the guided tutorial: its own merchant does the talking.
            if (!merchantDismissed || gearQuestOpen) && !GuideManager.shared.isRunning {
                showMerchant = true
            }
            if vm == nil {
                let shopVM = ShopViewModel(appState: appState, cache: cache)
                if appState.shopInitialTab > 0 {
                    shopVM.selectedTab = appState.shopInitialTab
                    appState.shopInitialTab = 0
                    tipProvider.updateTab(shopVM.selectedTab)
                }
                vm = shopVM
            }
            await vm?.loadItems()
            updateShopHint()
        }
    }

    /// Tutorial quest "Warrior's Gear" is open (QA 2026-12-16 prototype).
    private var gearQuestOpen: Bool {
        TutorialManager.shared.tutorialQuests.contains { $0.questId == "equip_gear" && !$0.isCompleted }
    }

    // MARK: - Contextual Hint

    private func updateShopHint() {
        guard let char = appState.currentCharacter else { return }
        let quests = appState.cachedTypedQuests ?? cache.cachedDailyQuests()?.quests ?? []
        // Determine redirect reason from navigation context
        let redirectReason: ContextualHintProvider.ShopRedirectReason? = nil
        shopHint = ContextualHintProvider.shopHint(
            character: char,
            quests: quests,
            redirectReason: redirectReason
        )
    }

    // MARK: - Main Content (VStack + Item Detail)

    @ViewBuilder
    private func mainContent(_ vm: ShopViewModel) -> some View {
        VStack(spacing: 0) {
            // Screen title
            ShopkeeperHeader(
                style: .shop,
                title: "Shop",
                tagline: "Goblin trading post",
                keeperName: "Sterling the merchant",
                keeperImage: NPCSpeaker.merchant.portrait,
                lines: ShopkeeperLines.merchant
            )

            currencyBar(vm)

            // Active quest banner
            ActiveQuestBanner(questTypes: ["gold_spent"])
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.top, LayoutConstants.spaceSM)
                .padding(.bottom, LayoutConstants.spaceSM)

            // Special Offers carousel. It used to be hidden until "The
            // Scavenger" above it had been claimed, so the two widgets would
            // not compete; the Scavenger now has its own screen
            // (BlackMarketDetailView), so offers show whenever there are any
            // left to buy.
            let activeOffers = vm.offers.filter { $0.canPurchase }
            if !activeOffers.isEmpty {
                ShopOfferBannerView(
                    offers: activeOffers,
                    canAfford: { vm.canAffordOffer($0) },
                    buyingId: vm.buyingOfferId,
                    onBuy: { offer in Task { await vm.buyOffer(offer) } }
                )
                .padding(.bottom, LayoutConstants.spaceSM)
            }

            // Tab switcher
            TabSwitcher(
                tabs: ShopViewModel.tabs,
                selectedIndex: Binding(
                    get: { vm.selectedTab },
                    set: { vm.selectedTab = $0 }
                )
            )
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.tabSwitcherPaddingV)
            .accessibilityLabel("Shop tabs: \(ShopViewModel.tabs.joined(separator: ", "))")
            .accessibilityValue("Current tab: \(ShopViewModel.tabs[vm.selectedTab])")
            .onChange(of: vm.selectedTab) { _, newTab in
                tipProvider.updateTab(newTab)
            }

            // Content area
            shopContent(vm)
        }

        // Item detail modal (unified template)
        itemDetailOverlay(vm)

        // Claim reward ceremony modal (offer purchases)
        if let rewardConfig = vm.claimRewardConfig {
            ClaimRewardModalView(config: rewardConfig) {
                rewardConfig.onDismiss?()
                vm.claimRewardConfig = nil
            }
            .transition(.opacity)
            .zIndex(ZLayer.ceremony)
        }
    }

    // MARK: - Currency Bar

    @ViewBuilder
    private func currencyBar(_ vm: ShopViewModel) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            // The screen's wallet: a purchase's coins leave it, and it answers
            // when the hero can't pay.
            CurrencyDisplay(gold: vm.gold, gems: vm.gems)
                .wallet()

            Spacer()

            Button {
                appState.mainPath.append(AppRoute.currencyPurchase())
            } label: {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image(systemName: "plus")
                        .font(DarkFantasyTheme.body.bold())
                    Text("Get More")
                }
            }
            .buttonStyle(.getMore)
            .shimmer(color: DarkFantasyTheme.goldBright, duration: 3)
            .glowPulse(color: DarkFantasyTheme.goldBright, intensity: 0.4, isActive: true)
        }
        .tutorialAnchor(.shopGems)
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceMD)
        .padding(.bottom, LayoutConstants.spaceSM)
        .background(ShopCounterBackground(style: .shop))
    }

    // MARK: - Shop Content (grid states)

    @ViewBuilder
    private func shopContent(_ vm: ShopViewModel) -> some View {
        if vm.showsErrorState {
            ErrorStateView.loadFailed(message: vm.errorMessage) { let _ = Task { await vm.loadItems() } }
        } else if vm.isLoading && vm.items.isEmpty {
            skeletonGrid()
        } else if vm.filteredItems.isEmpty {
            // Short screens: the scene scrolls instead of clipping.
            ViewThatFits(in: .vertical) {
                VStack(spacing: 0) {
                    Spacer(minLength: 0)
                    shopEmptyState(vm)
                    Spacer(minLength: 0)
                }
                ScrollView { shopEmptyState(vm) }
            }
        } else {
            itemGrid(vm)
        }
    }

    /// The shop only lists what this class can wear at this level, so an
    /// empty tab is never "sold out" — say why, and when it changes.
    private func shopEmptyState(_ vm: ShopViewModel) -> some View {
        let noun = ShopViewModel.tabNouns[vm.selectedTab]
        let isGearTab = vm.selectedTab != 3
        let nextLevel = vm.nextUnlockLevelInTab
        // Gear is gated by gearLevel — equal to level until prestige, which
        // unlocks every level; then only the class filter can empty a tab.
        let atLevel = vm.gearLevel == vm.playerLevel ? " at level \(vm.playerLevel)" : ""
        // Potions carry no class restriction — only the level gate applies.
        let fits = isGearTab
            ? "Nothing here fits your \(vm.playerClassName)\(atLevel)."
            : "None are sold\(atLevel) yet."
        let canSeeAll = vm.selectedTab != 0 && vm.hasAnyEquippableItem
        var seeAll: (() -> Void)?
        if canSeeAll { seeAll = { vm.selectedTab = 0 } }

        return EmptyStateScene(
            art: "empty-shop",
            title: nextLevel == nil ? "No \(noun) for you here" : "No \(noun) for you yet",
            message: nextLevel.map { "\(fits) Level \($0) unlocks new \(noun)." } ?? fits,
            actionLabel: canSeeAll ? "See All Items" : nil,
            action: seeAll,
            // Loot rolls a random item type after Arena and dungeon fights (lib/game/loot.ts).
            hint: isGearTab ? "Gear also drops from Arena fights and dungeons." : nil
        )
    }

    // MARK: - Skeleton Grid

    private func skeletonGrid() -> some View {
        ScrollView {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.shopGap), count: Self.gridColumns),
                spacing: LayoutConstants.shopGap
            ) {
                ForEach(0..<8, id: \.self) { index in
                    SkeletonShopItemCard()
                        .staggeredAppear(index: index)
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.spaceSM)
        }
    }

    // MARK: - Item Grid

    @ViewBuilder
    private func itemGrid(_ vm: ShopViewModel) -> some View {
        ScrollViewReader { proxy in
            itemScroll(vm)
                // The guide points at one tile, and it can be below the fold
                // (QA 2026-12-22): bring it up before the hand shows.
                .task(id: guideTarget(vm)) {
                    guard let id = guideTarget(vm) else { return }
                    try? await Task.sleep(for: .milliseconds(150))
                    withAnimation(.easeInOut(duration: MotionConstants.normal)) {
                        proxy.scrollTo(id, anchor: .center)
                    }
                }
        }
    }

    /// The tile the guide's shop part is about; nil outside it.
    private func guideTarget(_ vm: ShopViewModel) -> String? {
        let step = GuideManager.shared.current
        guard step?.screen == GuideAnchorID.shopScreen else { return nil }
        return vm.guideItemId
    }

    @ViewBuilder
    private func itemScroll(_ vm: ShopViewModel) -> some View {
        ScrollView {
            LazyVGrid(
                columns: Array(repeating: GridItem(.flexible(), spacing: LayoutConstants.shopGap), count: Self.gridColumns),
                spacing: LayoutConstants.shopGap
            ) {
                if vm.selectedTab == 0 {
                    sectionedItemsContent(vm)
                } else {
                    filteredItemsContent(vm)
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.vertical, LayoutConstants.spaceSM)
        }
        .transition(.opacity.combined(with: .scale(scale: 0.98)))
        .contentMargins(.bottom, showMerchant ? 80 : 0, for: .scrollContent)
        .gesture(
            DragGesture(minimumDistance: 50, coordinateSpace: .local)
                .onEnded { value in
                    let horizontal = value.translation.width
                    let vertical = abs(value.translation.height)
                    guard abs(horizontal) > vertical * 1.5 else { return }
                    if horizontal < 0 && vm.selectedTab < ShopViewModel.tabs.count - 1 {
                        HapticManager.selection()
                        withAnimation(MotionConstants.tabIndicatorSlide) {
                            vm.selectedTab += 1
                        }
                    } else if horizontal > 0 && vm.selectedTab > 0 {
                        HapticManager.selection()
                        withAnimation(MotionConstants.tabIndicatorSlide) {
                            vm.selectedTab -= 1
                        }
                    }
                }
        )
    }

    // MARK: - Sectioned Items (All tab)

    @ViewBuilder
    private func sectionedItemsContent(_ vm: ShopViewModel) -> some View {
        ForEach(vm.sectionedItems) { section in
            Section {
                ForEach(Array(section.items.enumerated()), id: \.element.id) { index, item in
                    shopItemCard(vm: vm, item: item, index: index)
                }
            } header: {
                // BUG-37 (QA 2026-04-10): Replaced leading Text(section.icon)
                // (which rendered the literal strings "swords" / "shield" /
                // "pills" / "diamond" as if they were emoji) with the
                // brand-aligned OrnamentalSectionHeader.
                OrnamentalSectionHeader(title: section.title)
                    .padding(.top, LayoutConstants.spaceSM)
            }
        }
    }

    // MARK: - Filtered Items (category tabs)

    @ViewBuilder
    private func filteredItemsContent(_ vm: ShopViewModel) -> some View {
        ForEach(Array(vm.filteredItems.enumerated()), id: \.element.id) { index, item in
            shopItemCard(vm: vm, item: item, index: index)
        }
    }

    // MARK: - Single Shop Item Card

    /// Card + caption: name, the stats it gives and whether it beats what's
    /// worn. Tiles used to be an icon and a price — the player had to open
    /// every item to find armor for the quest (QA 2026-12-16).
    private func shopItemCard(vm: ShopViewModel, item: ShopItem, index: Int) -> some View {
        let upgrade = vm.isUpgrade(item)
        return VStack(alignment: .leading, spacing: 2) {
            ItemCardView(
                shopItem: item,
                context: .shop(
                    price: item.isGemPurchase ? item.gemPrice : item.goldPrice,
                    isGem: item.isGemPurchase,
                    canAfford: vm.canAfford(item),
                    meetsLevel: vm.meetsLevel(item),
                    isBuying: vm.buyingItemId == item.id
                )
            ) { vm.selectItem(item) }
            .betterMark(upgrade == true)
            .needsLevel(vm.meetsLevel(item) ? nil : item.requiredLevel)
            .guideAnchor(item.id == vm.guideItemId ? GuideAnchorID.shopPick : nil)
            .accessibilityLabel(Self.tileA11y(item, upgrade: upgrade))
            // where a purchase's coins fly to
            .flightAnchor(FlightAnchors.shopTile(item.id))

            Text(item.itemName)
                .font(DarkFantasyTheme.caption.weight(.semibold))
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .accessibilityHidden(true)
            if let line = Self.statLine(item) {
                Text(line)
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textSuccess)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                    .accessibilityHidden(true)
            }
        }
        .staggeredAppear(index: index)
    }

    /// "+4 VIT +2 END" — the two biggest stats.
    private static func statLine(_ item: ShopItem) -> String? {
        guard let stats = item.baseStats, !stats.isEmpty else { return nil }
        let top = stats.filter { $0.value != 0 }
            .sorted { $0.value == $1.value ? $0.key < $1.key : $0.value > $1.value }
            .prefix(2)
        guard !top.isEmpty else { return nil }
        return top.map { "\($0.value > 0 ? "+" : "−")\(abs($0.value)) \($0.key.uppercased())" }
            .joined(separator: " ")
    }

    private static func tileA11y(_ item: ShopItem, upgrade: Bool?) -> String {
        var parts = [item.itemName, item.displayPrice]
        if let line = statLine(item) { parts.append(line) }
        if upgrade == true { parts.append("better than what you wear") }
        return parts.joined(separator: ", ")
    }

    // MARK: - Item Detail Overlay

    @ViewBuilder
    private func itemDetailOverlay(_ vm: ShopViewModel) -> some View {
        if vm.showItemDetail, let shopItem = vm.selectedItem {
            ItemDetailSheet(
                item: shopItem.toItem(),
                comparedItem: vm.equippedItemForSlot(shopItem),
                playerGems: vm.gems,
                upgradeChances: [],
                onEquip: {},
                onUnequip: {},
                onSell: {},
                onUse: {},
                onUpgrade: { _ in },
                onRepair: {},
                onClose: { vm.closeDetail() },
                shopMode: .init(
                    price: shopItem.isGemPurchase ? shopItem.gemPrice : shopItem.goldPrice,
                    isGemPurchase: shopItem.isGemPurchase,
                    canAfford: vm.canAfford(shopItem),
                    meetsLevel: vm.meetsLevel(shopItem),
                    isBuying: vm.buyingItemId == shopItem.id,
                    requiredLevel: shopItem.requiredLevel,
                    // Bug #20: enable quantity stepper for stackable consumables
                    // (gem packs are single-purchase so they stay on qty=1)
                    isConsumable: shopItem.isConsumable
                        && !(shopItem.consumableType?.hasPrefix("gem_pack_") ?? false)
                        && !shopItem.isGemPurchase,
                    playerGold: vm.gold,
                    onBuy: { qty in vm.requestBuy(shopItem, quantity: qty) },
                    onBuyAndEquip: shopItem.isConsumable
                        ? nil
                        : { vm.requestBuy(shopItem, equipAfter: true) }
                ),
                playerLevel: vm.gearLevel,
                currentMaxHp: appState.currentCharacter?.maxHp
            )
            .transition(.opacity)
            .animation(MotionConstants.snappy, value: vm.showItemDetail)
        }
    }

    // MARK: - Merchant Overlay

    @ViewBuilder
    private func merchantOverlay() -> some View {
        // NPC Guide Widget — presented via NPCGuideOverlay so the shop UI behind
        // is dimmed and tap-blocked while the merchant is talking.
        if showMerchant {
            NPCGuideOverlay(onBackdropTap: {
                withAnimation(MotionConstants.snappy) {
                    showMerchant = false
                }
                merchantDismissed = true
            }) {
                NPCGuideWidget(
                    npcTitle: "Merchant",
                    onDismiss: {
                        withAnimation(MotionConstants.snappy) {
                            showMerchant = false
                        }
                        merchantDismissed = true
                    },
                    npcImageName: NPCSpeaker.merchant.portrait,
                    attributedMessage: tipProvider.currentTip.attributedText,
                    onTapCard: { tipProvider.nextTip() },
                    messageId: AnyHashable(tipProvider.currentTip),
                    steps: tipProvider.tipPosition.map { NPCFrameSteps(index: $0.index, count: $0.count, noun: "Tip") }
                )
            }
            .transition(.opacity)
            .zIndex(ZLayer.modal)
        }

        // Collapsed merchant mini avatar
        if showMerchantMini {
            VStack {
                Spacer()
                HStack {
                    NPCMiniButton(npcImageName: NPCSpeaker.merchant.face, onTap: {
                        withAnimation(.easeOut(duration: 0.3)) {
                            showMerchantMini = false
                            showMerchant = true
                        }
                    })
                    .padding(.leading, LayoutConstants.screenPadding)
                    .padding(.bottom, LayoutConstants.spaceMD)
                    Spacer()
                }
            }
            .transition(.scale.combined(with: .opacity))
        }
    }
}
