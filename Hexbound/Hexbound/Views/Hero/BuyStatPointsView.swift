import SwiftUI

struct BuyStatPointsView: View {
    @Environment(AppState.self) private var appState
    @State private var vm: BuyStatPointsViewModel?

    /// Opens with the question already asked: for the pictures (`DuelPreviewView`).
    private let asksAtOnce: Bool

    init(asksAtOnce: Bool = false) {
        self.asksAtOnce = asksAtOnce
    }

    /// While the question is up, only what is on its card can be pressed.
    private var isAsking: Bool { vm?.showConfirmation ?? false }

    var body: some View {
        ZStack {
            // The hero screen's armory: this page opens from it
            ScreenBackdrop(image: "bg-armory", scrim: .text)

            if let vm {
                mainContent(vm)
                    .accessibilityHidden(vm.showConfirmation)
            } else {
                LoadingOverlay()
            }

            if let vm, vm.showConfirmation {
                StatPointConfirmCard(
                    price: vm.nextPrice ?? 0,
                    gems: appState.currentCharacter?.gems ?? 0,
                    points: appState.currentCharacter?.statPoints ?? 0,
                    isBuying: vm.isPurchasing,
                    onBuy: { vm.purchase() },
                    onCancel: { vm.showConfirmation = false }
                )
                .transition(.opacity)
                .zIndex(ZLayer.modal)
            }
        }
        .animation(.easeOut(duration: MotionConstants.overlayFade), value: isAsking)
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton {
                    if !appState.mainPath.isEmpty {
                        appState.mainPath.removeLast()
                    }
                }
                // Hidden in place: hiding the whole bar would make the page jump.
                .opacity(isAsking ? 0 : 1)
                .disabled(isAsking)
                .accessibilityHidden(isAsking)
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text(tr("Buy Stat Points", "Купить очки характеристик"))
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .opacity(isAsking ? 0 : 1)
                    .accessibilityHidden(isAsking)
            }
        }
        .task {
            let service = CharacterService(appState: appState)
            let viewModel = BuyStatPointsViewModel(service: service)
            vm = viewModel
            await viewModel.loadStatus()
            if asksAtOnce { viewModel.showConfirmation = true }
        }
    }

    @ViewBuilder
    private func mainContent(_ vm: BuyStatPointsViewModel) -> some View {
        ScrollView {
            VStack(spacing: LayoutConstants.spaceLG) {
                gemBalanceCard()
                    .padding(.top, LayoutConstants.spaceSM)

                // Free points badge
                if let pts = appState.currentCharacter?.statPoints, pts > 0 {
                    StatPointsBadge(points: pts, style: .banner)
                        .padding(.horizontal, LayoutConstants.screenPadding)
                }

                GoldDivider()
                    .padding(.horizontal, LayoutConstants.screenPadding)

                // Daily purchases section
                dailyPurchaseSection(vm)

                GoldDivider()
                    .padding(.horizontal, LayoutConstants.screenPadding)

                // Global cap progress
                globalCapCard(vm)

                // Reset timer
                resetTimerView()

                Spacer(minLength: LayoutConstants.spaceLG)
            }
        }
    }

    // MARK: - Gem Balance

    @ViewBuilder
    private func gemBalanceCard() -> some View {
        let gems = appState.currentCharacter?.gems ?? 0

        HStack {
            HeroPurse(gold: appState.currentCharacter?.gold ?? 0, gems: gems, opensShop: true)

            Spacer()

            Button {
                appState.mainPath.append(AppRoute.currencyPurchase())
            } label: {
                Text(tr("Get More", "Взять ещё"))
            }
            .buttonStyle(.compactPrimary)
            .accessibilityLabel("Get more gems")
        }
        .padding(LayoutConstants.cardPadding)
        .forgedWell(tint: DarkFantasyTheme.cyan)
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - Daily Purchase Section

    @ViewBuilder
    private func dailyPurchaseSection(_ vm: BuyStatPointsViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            HStack {
                Text(tr("Today's Offers", "Сегодня в продаже"))
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)

                Spacer()

                ForgedTag(text: tr("\(vm.dailyRemaining) of \(vm.dailyLimit) left", "Осталось \(vm.dailyRemaining) из \(vm.dailyLimit)"))
            }
            .padding(.horizontal, LayoutConstants.screenPadding)

            // Purchase rows
            VStack(spacing: LayoutConstants.spaceSM) {
                ForEach(0..<vm.prices.count, id: \.self) { index in
                    purchaseRow(vm: vm, index: index)
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
    }

    // MARK: - Purchase Row

    @ViewBuilder
    private func purchaseRow(vm: BuyStatPointsViewModel, index: Int) -> some View {
        let price = vm.prices[index]
        let isPurchased = index < vm.purchasesToday
        let isNext = index == vm.purchasesToday && !vm.isDailyLimitReached && !vm.isGlobalCapReached
        let gems = appState.currentCharacter?.gems ?? 0
        let canAfford = gems >= price

        HStack(spacing: LayoutConstants.spaceSM) {
            // Which of today's buys this is: gold = the one on sale now
            Group {
                if isPurchased {
                    Image("slot-seal-claimed")
                        .resizable()
                        .scaledToFit()
                } else {
                    ForgedIconPlate(kind: isNext ? .gold : .iron)
                        .overlay {
                            Text("\(index + 1)")
                                .font(DarkFantasyTheme.numeral)
                                .foregroundStyle(isNext ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.textPrimary)
                        }
                }
            }
            .frame(width: 36, height: 36)
            .accessibilityHidden(true)

            // Info
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(tr("+1 Stat Point", "+1 очко характеристик"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(isPurchased ? DarkFantasyTheme.textDisabled : DarkFantasyTheme.textPrimary)

                Text(
                    isPurchased ? tr("Purchased today", "Сегодня куплено")
                    : index == 0 ? tr("Best price today", "Лучшая цена дня")
                    : tr("+\(Int((Double(price) / Double(vm.prices[0]) - 1) * 100))% on the first price", "+\(Int((Double(price) / Double(vm.prices[0]) - 1) * 100))% к первой цене")
                )
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }

            Spacer()

            // Price button
            if isPurchased {
                Text(tr("Done", "Готово"))
                    .font(DarkFantasyTheme.badge)
                    .foregroundStyle(DarkFantasyTheme.textDisabled)
                    .padding(.horizontal, LayoutConstants.spaceMS)
                    .padding(.vertical, LayoutConstants.spaceSM)
            } else if isNext {
                Button {
                    HapticManager.light()
                    vm.showConfirmation = true
                } label: {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Image("icon-gems")
                            .resizable()
                            .frame(width: 18, height: 18)
                        Text("\(price)")
                    }
                }
                .buttonStyle(.compactPrimary)
                .accessibilityLabel("Buy one stat point for \(price) gems")
                .disabled(!canAfford)
                .opacity(canAfford ? 1 : 0.5)
            } else {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image("icon-gems")
                        .resizable()
                        .frame(width: 18, height: 18)
                    Text("\(price)")
                        .font(DarkFantasyTheme.numeral)
                }
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .padding(.horizontal, LayoutConstants.spaceMS)
                .padding(.vertical, LayoutConstants.spaceSM)
            }
        }
        .padding(LayoutConstants.spaceMS)
        .forgedWell(tint: isNext ? DarkFantasyTheme.cyan : nil)
        .opacity(isPurchased ? 0.5 : 1)
    }

    // MARK: - Global Cap

    @ViewBuilder
    private func globalCapCard(_ vm: BuyStatPointsViewModel) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack {
                Text(tr("Lifetime Purchases", "Покупки за всё время"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)

                Spacer()

                Text("\(vm.totalPurchased) / \(vm.globalCap)")
                    .font(DarkFantasyTheme.uiLabel.bold())
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
            }

            // Progress bar
            ForgedProgressBar(
                fraction: Double(vm.totalPurchased) / Double(max(vm.globalCap, 1)),
                tint: DarkFantasyTheme.cyan
            )

            Text(tr("\(vm.globalCap - vm.totalPurchased) purchases remaining", "Осталось покупок: \(vm.globalCap - vm.totalPurchased)"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textDisabled)
        }
        .padding(LayoutConstants.cardPadding)
        .forgedWell()
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    // MARK: - Reset Timer

    @ViewBuilder
    private func resetTimerView() -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Text(tr("Daily limit resets at midnight UTC", "Дневной лимит сбрасывается в полночь по UTC"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textDisabled)
        }
    }
}

// MARK: - The question before the gems go

/// The game's own dialog in place of the iOS sheet (Art, 2026-12-27: "the old
/// interface"): the shop's medal and title, and between them and the buttons the
/// trade itself, gems on the left, the point on the right.
private struct StatPointConfirmCard: View {
    let isBuying: Bool
    let onBuy: () -> Void
    let onCancel: () -> Void

    /// What was asked. Kept, so the figures don't move on while the card fades
    /// after the server has already taken the gems.
    @State private var price: Int
    @State private var gems: Int
    @State private var points: Int

    init(price: Int, gems: Int, points: Int, isBuying: Bool, onBuy: @escaping () -> Void, onCancel: @escaping () -> Void) {
        _price = State(initialValue: price)
        _gems = State(initialValue: gems)
        _points = State(initialValue: points)
        self.isBuying = isBuying
        self.onBuy = onBuy
        self.onCancel = onCancel
    }

    var body: some View {
        GameModal(
            accent: ForgedMedal.key.accent,
            dismissOnBackdropTap: false,
            dismissOnSwipeDown: !isBuying,
            onDismiss: onCancel
        ) {
            VStack(spacing: LayoutConstants.spaceMD) {
                Image(ForgedMedal.key.asset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 92, height: 92)
                    .shadow(color: ForgedMedal.key.accent.opacity(0.35), radius: 14)
                    .padding(.top, -LayoutConstants.spaceXL - 46)
                    .accessibilityHidden(true)

                Text(tr("Buy a Stat Point?", "Купить очко характеристик?"))
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)

                ForgedDivider(railHeight: 7)
                    .frame(height: 14)
                    .padding(.horizontal, LayoutConstants.spaceLG)

                trade

                VStack(spacing: LayoutConstants.spaceSM) {
                    balanceRow(tr("Gems left", "Камней останется"), value: gems - price, color: DarkFantasyTheme.cyan)
                    balanceRow(tr("Points to spend", "Очков на руках"), value: points + 1, color: DarkFantasyTheme.goldBright)
                }
                .padding(.horizontal, LayoutConstants.spaceXS)

                VStack(spacing: LayoutConstants.spaceSM) {
                    Button(action: onBuy) {
                        HStack(spacing: LayoutConstants.spaceSM) {
                            Text(tr("Buy for", "Купить за"))
                            Image(decorative: "icon-gems")
                                .resizable()
                                .scaledToFit()
                                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                            Text("\(price)")
                                .font(DarkFantasyTheme.numeral)
                        }
                    }
                    .buttonStyle(.primary)
                    .buttonLoading(isBuying)
                    .accessibilityLabel("Buy one stat point for \(price) gems")

                    Button(tr("Cancel", "Отмена"), action: onCancel)
                        .buttonStyle(.ghost)
                        .disabled(isBuying)
                }
                .padding(.top, LayoutConstants.spaceXS)
            }
            .padding(.top, LayoutConstants.spaceXL)
        }
        .accessibilityAddTraits(.isModal)
    }

    /// Gems, the forged arrow, the gold seal with +1 on it.
    private var trade: some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
            side(tr("\(price) Gems", "\(price) камней")) {
                Image(decorative: "icon-gems")
                    .resizable()
                    .scaledToFit()
            }

            // The painted back arrow, turned to point forward
            Image(decorative: "ui-back-gold")
                .resizable()
                .scaledToFit()
                .frame(width: 34, height: 30)
                .scaleEffect(x: -1)
                .frame(height: 60)   // level with the pictures, not with their names

            side(tr("Stat Point", "Очко характеристик")) {
                Image(decorative: "hero-level-seal")
                    .resizable()
                    .scaledToFit()
                    .overlay {
                        Text("+1")
                            .font(DarkFantasyTheme.numeralLarge)
                            .foregroundStyle(DarkFantasyTheme.textOnGold)
                    }
            }
        }
        .padding(.vertical, LayoutConstants.spaceMD)
        .padding(.horizontal, LayoutConstants.spaceSM)
        .forgedWell(tint: DarkFantasyTheme.gold)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(price) gems for one stat point")
    }

    private func side(_ name: String, @ViewBuilder picture: () -> some View) -> some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            picture()
                .frame(width: 60, height: 60)
                .subtleShadow()
            Text(name)
                .font(DarkFantasyTheme.itemSlotTab)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .frame(maxWidth: .infinity)
    }

    private func balanceRow(_ label: String, value: Int, color: Color) -> some View {
        HStack {
            Text(label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
            Text("\(value)")
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(color)
        }
        .accessibilityElement(children: .combine)
    }
}
