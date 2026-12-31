import SwiftUI
import StoreKit

// MARK: - CurrencyPurchaseView

/// GET CURRENCY as «The Hoard» (2026-12-23, Art: "not a template, everything
/// custom, animated, so you want to buy it all"; prototype "Hexbound goblin
/// shop"). One painted scene instead of tabs of cards: the goblin behind his
/// counter, every product standing on a shelf with its price on a tag. A tap
/// takes a thing off its shelf (`HoardAltar`): what is inside jumps out, and
/// the same screen is the "purchase complete" ceremony.
///
/// This file is the shop's business: prices, purchases, what the goblin says.
/// The scene lives in `Views/Shop/Hoard/`.
struct CurrencyPurchaseView: View {
    /// Which shelf to open on: 0 the counter, 1 the gems, 2 the Gem Card and Premium.
    var initialTab: Int = 0
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Observed so prices re-render when StoreKit finishes loading products.
    @ObservedObject private var store = StoreKitService.shared
    @State private var purchaseState: PurchaseState = .idle
    @State private var productLoadFinished = false
    @State private var isRetryingPrices = false

    /// The thing in the player's hands.
    @State private var picked: HoardOffer?
    @State private var isWon = false
    @State private var closeRequests = 0
    /// The wallet as it was when the purchase started.
    @State private var balanceBefore: (gold: Int, gems: Int) = (0, 0)
    /// The Starter Bundle was bought on this visit: its tag says so.
    @State private var starterJustSold = false

    @State private var line = ""
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var lineIndex = 0
    @State private var pendulum = HoardPendulum()
    @State private var hops: [String: Int] = [:]
    @State private var didOpen = false
    /// The shelves have moved up under the header.
    @State private var isScrolled = false

    /// Starter Bundle availability and Monthly Gem Card terms/status, from
    /// GET /api/iap/offers. Observable, so the shelves follow it.
    private var offers: IAPOffersService { .shared }

    /// Kill switch (admin → Feature Flags → iap_enabled). The server rejects
    /// receipts too; this keeps the player from paying Apple for something we
    /// cannot grant right now.
    private var isPaused: Bool { !cache.isKillSwitchOn("iap_enabled") }

    private static let chatter = [
        "Look all you like. Touching costs extra.",
        "Tap a thing. I'll take it off the shelf for you.",
        "Every price is on its tag. No tricks. Today.",
        "The crown? You rent it by the month.",
        "That big chest bit a customer once.",
    ]

    var body: some View {
        GeometryReader { outer in
            let insets = outer.safeAreaInsets
            let layout = HoardLayout(
                size: CGSize(width: outer.size.width, height: outer.size.height + insets.top + insets.bottom),
                topInset: insets.top, bottomInset: insets.bottom
            )
            ZStack(alignment: .top) {
                DarkFantasyTheme.hoardDark
                shop(layout: layout)
                    .accessibilityHidden(picked != nil)
                if let picked {
                    altar(picked, layout: layout)
                } else if store.products.isEmpty, productLoadFinished, !isPaused {
                    StorePricesNotice(isLoading: isRetryingPrices) { retryPrices() }
                        .padding(.horizontal, LayoutConstants.screenPadding)
                        .padding(.bottom, max(layout.bottomInset, LayoutConstants.spaceMD))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                }
                header(layout: layout)
            }
            .frame(width: layout.size.width, height: layout.size.height)
            .clipped()
            .ignoresSafeArea()
        }
        .background(DarkFantasyTheme.hoardDark.ignoresSafeArea())
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear {
            guard !didOpen else { return }
            didOpen = true
            line = isPaused ? "No coin today. The lock's jammed. Come back soon." : Self.chatter[0]
            NPCVoice.shared.speakOnce(line, in: language)
        }
        .onDisappear { NPCVoice.shared.stop() }
        // Off the shelf, or leafed to: he says his word on it.
        .onChange(of: picked) { _, offer in
            guard let offer else { return }
            NPCVoice.shared.stop()
            if !isPaused { NPCVoice.shared.speak(pitchVoice(for: offer), in: language) }
        }
        // StoreKit loads products once at init; if that attempt failed
        // (offline at launch) every price would stay unknown for the session.
        // Entering the screen retries it.
        .task {
            if store.products.isEmpty {
                await store.loadProducts()
            }
            productLoadFinished = true
        }
        .task {
            await offers.refresh(userId: appState.currentUser?.id)
        }
        .task { await stir() }
    }

    // MARK: - Header

    /// The wallet stays over everything: a purchase's coins fly into it.
    private func header(layout: HoardLayout) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            HubLogoButton {
                if picked != nil {
                    closeRequests += 1
                } else if !appState.mainPath.isEmpty {
                    appState.mainPath.removeLast(1)
                }
            }
            Text(tr("The Hoard", "Сокровищница"))
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .subtleShadow()
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            HeroPurse(gold: appState.currentCharacter?.gold ?? 0, gems: appState.currentCharacter?.gems ?? 0, isWallet: true)
                .layoutPriority(1)
        }
        .frame(height: HoardLayout.headerHeight)
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.top, layout.topInset)
        .background(alignment: .top) {
            // Denser once goods pass under it: the purse was unreadable over a
            // price tag (Art's screenshot, 2026-12-24).
            LinearGradient(colors: [DarkFantasyTheme.hoardDark.opacity(isScrolled ? 1 : 0.92), DarkFantasyTheme.hoardDark.opacity(0)],
                           startPoint: UnitPoint(x: 0.5, y: isScrolled ? 0.86 : 0.45), endPoint: .bottom)
                .frame(height: layout.headerBottom + 14)
                .allowsHitTesting(false)
        }
    }

    // MARK: - The shop

    private func shop(layout: HoardLayout) -> some View {
        ScrollViewReader { scroll in
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    HoardStage(layout: layout, line: line, onPoke: talk) {
                        if let starter = stock.first(where: { $0.shelf == .counter }) {
                            item(starter, index: 0, layout: layout)
                                .offset(x: (starter.x - starter.height * starter.aspect / 2) * layout.u,
                                        y: starter.shelf.base * layout.u)
                        }
                    }
                    cabinet(layout: layout)
                        // The lowest tags hang over the cabinet's edge: the
                        // floor drew over them (Art, 2026-12-24).
                        .zIndex(1)
                    floor
                        .padding(.bottom, layout.bottomInset)
                }
                .onGeometryChange(for: CGFloat.self) { $0.frame(in: .global).minY } action: { y in
                    pendulum.scrolled(to: y)
                    if isScrolled != (y < -40) { isScrolled = y < -40 }
                }
            }
            .scrollDisabled(picked != nil)
            .onAppear {
                if let shelf = Self.shelf(forTab: initialTab) { scroll.scrollTo(shelf, anchor: .center) }
            }
            // The shelf follows what the player leafs to, so it flies back home.
            .onChange(of: picked) { old, offer in
                guard old != nil, let offer, offer.shelf != .counter else { return }
                scroll.scrollTo(offer.shelf, anchor: .center)
            }
        }
    }

    private func cabinet(layout: HoardLayout) -> some View {
        let u = layout.u
        return ZStack(alignment: .topLeading) {
            HoardCabinet(layout: layout)
            VStack(spacing: 0) {
                ForEach(HoardShelf.allCases.dropFirst(), id: \.self) { shelf in
                    Color.clear.frame(height: layout.cabinetHeight / 4).id(shelf)
                }
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)

            ForEach(Array(stock.filter { $0.shelf != .counter }.enumerated()), id: \.element.id) { index, offer in
                item(offer, index: index % 3, layout: layout)
                    .offset(x: (offer.x - offer.height * offer.aspect / 2) * u,
                            y: (offer.shelf.base - offer.height) * u)
            }
            HoardTags(layout: layout, tags: tags, pendulum: pendulum, isPaused: picked != nil)
            if !reduceMotion, picked == nil {
                HoardGlints(spots: stock.filter { $0.shelf != .counter }.map { offer in
                    let width = offer.height * offer.aspect
                    return CGRect(x: (offer.x - width / 2) * u, y: (offer.shelf.base - offer.height) * u,
                                  width: width * u, height: offer.height * u)
                })
            }
        }
        .frame(width: layout.size.width, height: layout.cabinetHeight, alignment: .topLeading)
    }

    private func item(_ offer: HoardOffer, index: Int, layout: HoardLayout) -> some View {
        HoardShelfItem(
            offer: offer, layout: layout, index: index, spoken: spoken(offer),
            isAway: picked == offer, hops: hops[offer.id] ?? 0,
            onTap: { take(offer) }
        )
    }

    private var floor: some View {
        Button { restorePurchases() } label: { Text(tr("Restore Purchases", "Восстановить покупки")) }
            .buttonStyle(.ghost)
            .padding(.horizontal, LayoutConstants.screenPadding)
            // Clear of the tags hanging from the last shelf.
            .padding(.top, LayoutConstants.space2XL + LayoutConstants.spaceMD)
            .padding(.bottom, LayoutConstants.spaceMD)
            .background {
                LinearGradient(colors: [DarkFantasyTheme.hoardFloor, DarkFantasyTheme.hoardDark],
                               startPoint: .top, endPoint: .bottom)
            }
    }

    private static func shelf(forTab tab: Int) -> HoardShelf? {
        switch tab {
        case 1: return .gems
        case 2: return .special
        default: return nil
        }
    }

    /// Everything still for sale to this account.
    private var stock: [HoardOffer] {
        let hasStarter = offers.isStarterBundleAvailable(for: appState.currentUser?.id)
        return HoardOffer.all.filter { offer in
            // Bought a moment ago: it stays in the player's hands until closed.
            offer.id != HoardOffer.starterId || hasStarter || picked == offer
        }
    }

    // MARK: - Tags

    private var tags: [(offer: HoardOffer, text: HoardTagText)] {
        let onSale = Set(stock.map(\.id))
        return HoardOffer.all.compactMap { offer in
            if offer.id == HoardOffer.starterId {
                if starterJustSold { return (offer, HoardTagText(main: .sold)) }
                guard onSale.contains(offer.id) else { return nil }
                return (offer, HoardTagText(main: priceTag(offer), note: tr("one per account", "один на аккаунт")))
            }
            if case .premium = offer.kind {
                if store.isPremium { return (offer, HoardTagText(main: .word(tr("Active", "Работает")))) }
                return (offer, HoardTagText(main: priceTag(offer), note: tr("Premium, monthly", "Премиум, на месяц")))
            }
            if case .gemCard = offer.kind, offers.gemCard.active {
                let days = offers.gemCard.daysRemaining
                return (offer, HoardTagText(main: priceTag(offer), note: days == 1 ? tr("1 day left", "остался 1 день") : tr("\(days) days left", "осталось дней: \(days)")))
            }
            if case .gemCard = offer.kind { return (offer, HoardTagText(main: priceTag(offer), note: tr("Gem Card", "Карта камней"))) }
            return (offer, HoardTagText(main: priceTag(offer)))
        }
    }

    private func priceTag(_ offer: HoardOffer) -> HoardTagText.Main {
        if let price = price(for: offer.productId) { return .price(price) }
        return isPriceLoading ? .loading : .unknown
    }

    private func spoken(_ offer: HoardOffer) -> String {
        var parts: [String]
        switch offer.kind {
        case .package(let package): parts = [offer.name, package.rewards.map(\.label).joined(separator: ", ")]
        case .gemCard: parts = [offer.name, tr("Up to \(offers.gemCard.maxGems.formatted()) gems over \(offers.gemCard.days) days", "До \(offers.gemCard.maxGems.formatted()) камней за \(offers.gemCard.days) дней")]
        case .premium: parts = [offer.name, tr("Monthly subscription", "Подписка на месяц")]
        }
        parts.append(price(for: offer.productId) ?? tr("Price unavailable", "Цена недоступна"))
        return parts.joined(separator: ". ")
    }

    // MARK: - Off the shelf

    private func altar(_ offer: HoardOffer, layout: HoardLayout) -> some View {
        HoardAltar(
            offer: offer,
            layout: layout,
            subtitle: subtitle(for: offer),
            pitch: isPaused ? language("Purchases are temporarily unavailable. Please check back soon.", "Покупки пока недоступны. Загляни позже.") : pitch(for: offer),
            pitchVoice: pitchVoice(for: offer),
            terms: offers.gemCard,
            price: price(for: offer.productId),
            priceLoading: isPriceLoading,
            isPurchasing: purchaseState == .purchasing(packageId: offer.id),
            isPaused: isPaused,
            isWon: isWon,
            comesBack: !(isWon && offer.id == HoardOffer.starterId),
            closeRequests: closeRequests,
            onBuy: { buy(offer) },
            onStep: { step($0) },
            onClosed: { putBack(offer) }
        )
        .zIndex(1)
    }

    private func take(_ offer: HoardOffer) {
        guard picked == nil else { return }
        isWon = false
        picked = offer
    }

    private func step(_ direction: Int) {
        let shelf = stock
        guard let picked, let index = shelf.firstIndex(of: picked) else { return }
        self.picked = shelf[(index + direction + shelf.count) % shelf.count]
    }

    private func putBack(_ offer: HoardOffer) {
        let bought = isWon
        picked = nil
        isWon = false
        if purchaseState == .success(packageId: offer.id) { purchaseState = .idle }
        if bought {
            line = Self.thanks[offer.id] ?? "Pleasure. Come back richer."
            NPCVoice.shared.speak(line, in: language)
        } else {
            hops[offer.id, default: 0] += 1
            NPCVoice.shared.stop()
        }
    }

    private static let thanks: [String: String] = [
        HoardOffer.starterId: "New blood, full bag. Go make a mess.",
        HoardOffer.gemCardId: "Come back tomorrow. I'll have more for you.",
        "adventurer_bundle_III": "You paid. I'm crying. Both true.",
    ]

    private func subtitle(for offer: HoardOffer) -> String? {
        switch offer.kind {
        case .package(let package):
            if offer.id == HoardOffer.starterId { return tr("One per account", "Один на аккаунт") }
            return package.bonusPercent.map { tr("+\($0)% bonus gems", "+\($0)% камней сверху") }
        case .gemCard:
            let terms = offers.gemCard
            if isWon { return tr("\(terms.daysRemaining) days of +\(terms.dailyGems) gems ahead", "Впереди дней: \(terms.daysRemaining), по +\(terms.dailyGems) камней") }
            if terms.active {
                return terms.daysRemaining == 1 ? tr("Active · 1 day left", "Работает · остался 1 день") : tr("Active · \(terms.daysRemaining) days left", "Работает · осталось дней: \(terms.daysRemaining)")
            }
            return tr("Up to \(terms.maxGems.formatted()) gems over \(terms.days) days", "До \(terms.maxGems.formatted()) камней за \(terms.days) дней")
        case .premium:
            return store.isPremium ? tr("Active", "Работает") : nil
        }
    }

    // MARK: - The goblin's words

    private func talk() {
        lineIndex = (lineIndex + 1) % Self.chatter.count
        line = Self.chatter[lineIndex]
        NPCVoice.shared.speak(line, in: language)
    }

    /// What he says about a thing. Figures only where the server or StoreKit
    /// stand behind them.
    private func pitch(for offer: HoardOffer) -> String {
        switch offer.kind {
        case .package(let package):
            return twinLine(offer, package) ?? language.city(offer.pitch)
        case .gemCard:
            let terms = offers.gemCard
            if terms.active {
                return language("Another \(terms.days) days on top. The days you have left are kept.",
                                "Ещё \(terms.days) дней сверху. Оставшиеся дни не пропадут.")
            }
            return language("\(terms.instantGems) now, then \(terms.dailyGems) each day you log in. Miss a day and that day's gems are gone.",
                            "\(terms.instantGems) сразу и по \(terms.dailyGems) в день, когда заходишь. Пропустил день, за него не получишь.")
        case .premium:
            return language.city(offer.pitch)
        }
    }

    /// The same word aloud. Lines with figures in them are said without:
    /// every string needs a recording (`scripts/npc_voice`).
    private func pitchVoice(for offer: HoardOffer) -> String {
        switch offer.kind {
        case .package(let package):
            return twinLine(offer, package) == nil
                ? offer.pitch
                : "Same price as the plain gems. You get more of them, and everything else in the box."
        case .gemCard:
            return offers.gemCard.active
                ? "Another stretch on top. The days you have left are kept."
                : "Gems now, then more each day you log in. Miss a day, and that day's gems are gone."
        case .premium:
            return offer.pitch
        }
    }

    /// "Same price as the 550 gems. You get 50 more, and everything else in the
    /// box." (Economy Rule 10: show the value comparison). Only when StoreKit
    /// confirms both SKUs cost the same in this storefront.
    private func twinLine(_ offer: HoardOffer, _ package: CurrencyPackage) -> String? {
        guard let twinId = offer.twinId,
              let twin = HoardOffer.all.first(where: { $0.id == twinId })?.package,
              let mine = store.products.first(where: { $0.id == package.productId })?.price,
              let its = store.products.first(where: { $0.id == twin.productId })?.price,
              mine == its
        else { return nil }
        let gems = package.rewards.filter { $0.kind == .gems }.reduce(0) { $0 + $1.quantity }
        let more = gems - twin.totalAmount
        guard more > 0 else { return nil }
        return language("Same price as the \(twin.totalAmount.formatted()) gems. You get \(more.formatted()) more, and everything else in the box.",
                        "Цена как у набора на \(twin.totalAmount.formatted()). Самоцветов больше на \(more.formatted()), и остальное в ящике впридачу.")
    }

    /// Now and then something on the shelves cannot sit still.
    private func stir() async {
        guard !reduceMotion else { return }
        var turn = 0
        while !Task.isCancelled {
            try? await Task.sleep(for: .seconds(2.6))
            guard !Task.isCancelled, picked == nil else { continue }
            let goods = stock
            guard !goods.isEmpty else { continue }
            turn += 5
            hops[goods[turn % goods.count].id, default: 0] += 1
        }
    }

    // MARK: - Prices

    private func retryPrices() {
        guard !isRetryingPrices else { return }
        isRetryingPrices = true
        Task {
            await store.loadProducts()
            isRetryingPrices = false
        }
    }

    /// Localized App Store price, or nil until StoreKit has the product.
    private func price(for productId: String) -> String? {
        store.products.first { $0.id == productId }?.displayPrice
    }

    /// True while the first product fetch is still running, so tags show a
    /// placeholder rather than a guessed price.
    private var isPriceLoading: Bool {
        store.products.isEmpty && !productLoadFinished
    }

    // MARK: - Purchase Actions

    private func buy(_ offer: HoardOffer) {
        // The Premium screen carries the subscription's terms and links.
        if case .premium = offer.kind {
            appState.mainPath.append(AppRoute.premiumPurchase)
            return
        }
        startPurchase(offer)
    }

    private func startPurchase(_ offer: HoardOffer) {
        guard purchaseState == .idle else { return }
        guard cache.isKillSwitchOn("iap_enabled") else {
            appState.showToast(tr("Purchases unavailable", "Покупки недоступны"), subtitle: tr("Please check back soon", "Загляни чуть позже"), type: .info)
            return
        }

        balanceBefore = (appState.currentCharacter?.gold ?? 0, appState.currentCharacter?.gems ?? 0)
        withAnimation(MotionConstants.snappy) { purchaseState = .purchasing(packageId: offer.id) }

        Task {
            do {
                // StoreKitService redeems on the server before finishing the
                // transaction, so reaching this line means the account was
                // actually credited.
                _ = try await store.purchase(productId: offer.productId)
                await MainActor.run { celebrate(offer) }
            } catch {
                await MainActor.run {
                    handlePurchaseFailure(error, offer: offer) { startPurchase(offer) }
                }
            }
        }
    }

    /// The ceremony on the altar, then the coins into the wallet.
    private func celebrate(_ offer: HoardOffer) {
        purchaseState = .success(packageId: offer.id)
        let gain = contents(of: offer)
        let before = balanceBefore
        updateOffers(after: offer.id)
        // A retry from the ribbon can find the player leafing through
        // something else, or back in front of the shelves.
        if picked != offer {
            purchaseState = .idle
            appState.invalidateCache("character")
            appState.showToast(tr("Purchase delivered", "Покупка выдана"), subtitle: tr("\(offer.name) is yours.", "\(offer.name.tr): теперь твоё."), type: .reward)
            return
        }
        withAnimation(MotionConstants.dramatic) { isWon = true }
        Task { @MainActor in
            // The slam and the burst first (HoardAltar.celebrate).
            if !reduceMotion { try? await Task.sleep(for: .seconds(0.75)) }
            // The server has credited the account. A refresh may have brought
            // that in already (the app comes back from Apple's sheet), so only
            // what is still missing is added here.
            let goldNow = appState.currentCharacter?.gold ?? 0
            let gemsNow = appState.currentCharacter?.gems ?? 0
            appState.creditRewardOptimistically(
                gold: min(gain.gold, before.gold + gain.gold - goldNow),
                gems: min(gain.gems, before.gems + gain.gems - gemsNow),
                xp: 0
            )
            appState.currencyFlights.gain(.gold, amount: gain.gold, from: HoardAltar.anchor)
            appState.currencyFlights.gain(.gems, amount: gain.gems, from: HoardAltar.anchor)
            appState.invalidateCache("character")
        }
    }

    private func contents(of offer: HoardOffer) -> (gold: Int, gems: Int) {
        guard let package = offer.package else { return (0, offers.gemCard.instantGems) }
        func sum(_ kind: PackageReward.Kind) -> Int {
            package.rewards.filter { $0.kind == kind }.reduce(0) { $0 + $1.quantity }
        }
        return (sum(.gold), sum(.gems))
    }

    /// Optimistic: the Starter Bundle goes away and the Gem Card shows its new
    /// days at once; the refresh then takes the server's word for both.
    private func updateOffers(after offerId: String) {
        let userId = appState.currentUser?.id
        switch offerId {
        case HoardOffer.starterId:
            starterJustSold = true
            offers.starterBundleBought(userId: userId)
        case HoardOffer.gemCardId:
            offers.gemCardBought()
        default:
            return
        }
        Task { await offers.refresh(userId: userId) }
    }

    /// Routes a failed purchase to the right message. Once Apple has charged,
    /// "Retry" must never start a new purchase — that would charge twice.
    private func handlePurchaseFailure(
        _ error: Error,
        offer: HoardOffer,
        retryPurchase: @escaping () -> Void
    ) {
        withAnimation(MotionConstants.snappy) { purchaseState = .idle }

        switch error as? StoreKitError {
        case .purchaseCancelled?:
            return

        case .pending?:
            // Ask to Buy / bank confirmation: not a failure. The transaction
            // listener credits it once it is approved.
            appState.showToast(
                tr("Waiting for approval", "Ждём одобрения"),
                subtitle: tr("Your purchase arrives as soon as it's approved.", "Покупка придёт, как только её одобрят."),
                type: .info
            )

        case .deliveryDeferred?:
            appState.showToast(
                tr("Payment received — delivery delayed", "Оплата прошла, выдача задерживается"),
                subtitle: tr("It will arrive automatically. Retry to deliver it now.", "Придёт само. Нажми «Ещё раз», чтобы выдать сейчас."),
                type: .error,
                actionLabel: tr("Retry", "Ещё раз"),
                action: { retryDelivery(offer) }
            )

        case .unknownProduct?, .verificationFailed?:
            // Charged but permanently undeliverable. No Retry on purpose
            // (exception to the toast rule): buying again would charge again.
            appState.showToast(
                tr("Purchase couldn't be delivered", "Покупку не удалось выдать"),
                subtitle: tr("Your receipt is saved. Please contact support.", "Чек сохранён. Напиши в поддержку."),
                type: .error
            )

        case .productNotFound?, .purchaseFailed?:
            appState.showToast(
                tr("Purchase failed", "Покупка не прошла"),
                subtitle: error.localizedDescription,
                type: .error,
                actionLabel: tr("Retry", "Ещё раз"),
                action: retryPurchase
            )

        case nil:
            // StoreKit failed before charging (network, App Store unavailable),
            // so buying again is the right retry.
            appState.showToast(
                tr("Purchase failed", "Покупка не прошла"),
                subtitle: tr("Check your connection and try again.", "Проверь связь и попробуй ещё раз."),
                type: .error,
                actionLabel: tr("Retry", "Ещё раз"),
                action: retryPurchase
            )
        }
    }

    /// Retry for `.deliveryDeferred`: hands the unfinished transaction back to
    /// the server instead of buying again.
    private func retryDelivery(_ offer: HoardOffer) {
        guard purchaseState == .idle else { return }
        withAnimation(MotionConstants.snappy) { purchaseState = .purchasing(packageId: offer.id) }

        Task {
            let result = await store.redeemUnfinished()
            await MainActor.run {
                if result.hasUnresolved {
                    withAnimation(MotionConstants.snappy) { purchaseState = .idle }
                    appState.showToast(
                        tr("Still couldn't deliver it", "Всё ещё не удалось выдать"),
                        subtitle: tr("Check your connection. It will also arrive automatically.", "Проверь связь. Она придёт и сама."),
                        type: .error,
                        actionLabel: tr("Retry", "Ещё раз"),
                        action: { retryDelivery(offer) }
                    )
                } else if result.hasUndeliverable {
                    withAnimation(MotionConstants.snappy) { purchaseState = .idle }
                    appState.showToast(
                        tr("Purchase couldn't be delivered", "Покупку не удалось выдать"),
                        subtitle: tr("Your receipt is saved. Please contact support.", "Чек сохранён. Напиши в поддержку."),
                        type: .error
                    )
                } else {
                    // Redeemed now, or already credited by an earlier attempt.
                    celebrate(offer)
                }
            }
        }
    }

    private func restorePurchases() {
        Task {
            let result = await store.restorePurchases()
            await MainActor.run {
                if result.hasUnresolved {
                    appState.showToast(
                        tr("Some purchases couldn't be restored", "Часть покупок восстановить не удалось"),
                        subtitle: tr("Check your connection and try again.", "Проверь связь и попробуй ещё раз."),
                        type: .error,
                        actionLabel: tr("Retry", "Ещё раз"),
                        action: { restorePurchases() }
                    )
                } else if result.hasUndeliverable {
                    // Permanent — retrying cannot help, so no Retry.
                    appState.showToast(
                        tr("A purchase couldn't be delivered", "Покупку не удалось выдать"),
                        subtitle: tr("Please contact support with your receipt.", "Напиши в поддержку и приложи чек."),
                        type: .error
                    )
                } else if result.recoveredPurchases > 0 {
                    appState.invalidateCache("character")
                    appState.showToast(
                        tr("Purchases restored", "Покупки восстановлены"),
                        subtitle: tr("Your account has been credited.", "Всё зачислено на твой аккаунт."),
                        type: .reward
                    )
                } else {
                    appState.showToast(
                        tr("You're all set", "Всё в порядке"),
                        subtitle: tr("Everything you bought has already been delivered.", "Всё купленное уже выдано."),
                        type: .info
                    )
                }
            }
        }
    }
}
