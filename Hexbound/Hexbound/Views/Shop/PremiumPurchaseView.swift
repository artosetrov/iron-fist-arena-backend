import SwiftUI
import StoreKit

// MARK: - Premium Feature

/// One bonus that works in every fight: its picture, how much, of what.
struct PremiumFeature: Identifiable {
    let icon: String
    let value: String
    let label: String
    /// The whole promise, for VoiceOver.
    let spoken: String
    let light: Color

    var id: String { icon }
}

// MARK: - PremiumPurchaseView

/// Everything the pass gives fits the first screen of the smallest phone, and
/// the button with its price is pinned to the bottom: until 2026-12-29 five
/// text rows and a table stood above it and the player had to scroll to buy
/// (Art: "ужасный интерфейс и кнопки купить не влазят").
struct PremiumPurchaseView: View {
    /// Pictures only (`PremiumPreviewView`): the simulator has no store.
    var previewPrice: String? = nil

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    // Observed so the view re-renders when StoreKit finishes loading products —
    // otherwise the legally-binding price in the disclosure below stays on its
    // hardcoded USD fallback in every storefront.
    @ObservedObject private var store = StoreKitService.shared
    @State private var purchaseState: PurchaseState = .idle
    @State private var showSuccessOverlay = false
    @State private var isRetryingPrice = false
    @State private var turns = false
    @State private var hasArrived = false

    // Economy v3: `premium_forever` is retired (backend returns 410).
    // Premium is now a 30-day auto-renewable pass — see
    // docs/06_game_systems/PREMIUM_PASS_MIGRATION.md.
    private let productId = IAPProduct.premiumPassMonthly.rawValue

    /// Localized App Store price, or nil while StoreKit is still loading.
    private var storePrice: String? {
        if let previewPrice { return previewPrice }
        let formatted = store.formattedPrice(for: .premiumPassMonthly)
        return formatted == "—" ? nil : formatted
    }

    /// The first price request has come back (with a price or without one).
    @State private var priceRequested = false

    // Only benefits the server actually grants. Until 2026-10-14 this list
    // promised nine; the backend implemented two. A paid auto-renewing
    // subscription whose purchase screen lists benefits it does not deliver is
    // a Guideline 3.1.2 problem as well as a broken promise — add a row here
    // only once the corresponding server code exists.
    // The gems have a panel of their own (`gemsPanel`): 300 with every payment
    // and 25 with each daily login, so 1,050 at most in a 30-day month.
    private static let features: [PremiumFeature] = [
        .init(icon: "icon-xp", value: "+20%", label: tr("arena XP", "опыт арены"),
              spoken: tr("20 percent more XP from arena fights, won or lost", "На 20 процентов больше опыта за бои на арене, и за победы, и за поражения"), light: DarkFantasyTheme.cyan),
        .init(icon: "icon-gold", value: "+10%", label: tr("gold from battles", "золота за бои"),
              spoken: tr("10 percent more gold from arena fights, dungeons, Dungeon Rush and duels", "На 10 процентов больше золота за бои на арене, подземелья, Спуск и дуэли"),
              light: DarkFantasyTheme.goldBright),
        .init(icon: "icon-fights", value: "+2", label: tr("free fights a\u{00A0}day", "бесплатных боя в\u{00A0}день"),
              spoken: tr("5 free arena fights a day instead of 3", "5 бесплатных боёв на арене в день вместо 3"), light: DarkFantasyTheme.hoardFire),
    ]

    private var isPurchasing: Bool {
        if case .purchasing = purchaseState { return true }
        return false
    }

    var body: some View {
        GeometryReader { screen in
            let isShort = screen.size.height < 640
            ScrollView(showsIndicators: false) {
                VStack(spacing: LayoutConstants.spaceMS) {
                    premiumHero(crown: isShort ? 104 : 168)
                    gemsPanel(chest: isShort ? 92 : 112)
                    bonuses(icon: isShort ? 48 : 64)
                    terms
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.spaceMD)
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { purchaseBar }
        }
        .background { backdrop }
        .overlay {
            if showSuccessOverlay {
                premiumSuccessOverlay
                    .transition(.opacity)
            }
        }
        // StoreKit loads products once at init; if that first attempt failed
        // (offline at launch) the price would stay unknown for the whole
        // session. Re-entering the screen retries it.
        .task {
            await store.loadProducts()
            priceRequested = true
        }
        .onAppear {
            guard !reduceMotion else {
                hasArrived = true
                return
            }
            withAnimation(MotionConstants.springBouncy) { hasArrived = true }
            withAnimation(.linear(duration: 46).repeatForever(autoreverses: false)) { turns = true }
        }
        .onDisappear { withAnimation(nil) { turns = false } }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
        }
    }

    // MARK: - The vault behind

    private var backdrop: some View {
        GeometryReader { geo in
            ZStack {
                Image(decorative: "bg-tribute-vault")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.hoardViolet.opacity(0.42), location: 0),
                        .init(color: DarkFantasyTheme.hoardAmethyst.opacity(0.34), location: 0.35),
                        .init(color: DarkFantasyTheme.bgPremium.opacity(0.78), location: 0.7),
                        .init(color: DarkFantasyTheme.bgPremiumDeep, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: - Crown and name

    private func premiumHero(crown: CGFloat) -> some View {
        VStack(spacing: 0) {
            Image(decorative: "hoard-crown")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: crown)
                .background {
                    Circle()
                        .fill(RadialGradient(
                            colors: [DarkFantasyTheme.hoardFlash.opacity(0.55), DarkFantasyTheme.hoardAmethyst.opacity(0)],
                            center: .center, startRadius: 0, endRadius: crown * 0.9
                        ))
                        .frame(width: crown * 1.8, height: crown * 1.8)
                }
                .background {
                    HoardRays(color: DarkFantasyTheme.goldBright)
                        .frame(width: 760, height: 760)
                        .rotationEffect(.degrees(turns ? 360 : 0))
                        .opacity(0.5)
                        .accessibilityHidden(true)
                }
                .scaleEffect(hasArrived ? 1 : 0.7, anchor: .bottom)
            Text(tr("Premium Pass", "Премиум"))
                .font(DarkFantasyTheme.cinematicTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 2)
                .accessibilityAddTraits(.isHeader)
        }
        // The crown stands beside the back arrow, not a bar's height below it.
        .padding(.top, -LayoutConstants.spaceXL)
    }

    // MARK: - The gems

    private func gemsPanel(chest: CGFloat) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            Image(decorative: "hoard-gems-4")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: chest, height: chest)
                .background { light(DarkFantasyTheme.hoardAmethyst, radius: chest * 0.75) }
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS) {
                    Text(tr("Up to", "До"))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.hoardInk)
                    Text(1050.formatted())
                        .font(DarkFantasyTheme.numeralHuge)
                        .foregroundStyle(DarkFantasyTheme.premiumPink)
                    Image(decorative: "icon-gems")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 30, height: 30)
                        .alignmentGuide(.firstTextBaseline) { $0[.bottom] }
                }
                .lineLimit(1)
                Text(tr("gems a month", "камней в месяц"))
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.hoardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                gemLine("300", tr("with every payment", "с каждым платежом"))
                gemLine("+25", tr("each day you log in", "за каждый день входа"))
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(LayoutConstants.spaceMD)
        .forgedPanel(glow: DarkFantasyTheme.hoardAmethyst.opacity(0.7))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Up to 1,050 gems a month: 300 with every payment and 25 each day you log in")
    }

    private func gemLine(_ value: String, _ text: String) -> some View {
        (Text(value).foregroundColor(DarkFantasyTheme.premiumPink).bold()
            + Text(" \(text)").foregroundColor(DarkFantasyTheme.hoardInkDim))
            .font(DarkFantasyTheme.body)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
    }

    // MARK: - The bonuses

    private func bonuses(icon: CGFloat) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ForEach(Array(Self.features.enumerated()), id: \.element.id) { index, feature in
                PremiumBonusTile(feature: feature, icon: icon)
                    .scaleEffect(hasArrived ? 1 : 0.8)
                    .opacity(hasArrived ? 1 : 0)
                    .animation(reduceMotion ? nil : MotionConstants.springBouncy.delay(0.12 + Double(index) * 0.09),
                               value: hasArrived)
            }
        }
        // One height for all three, the tallest one's.
        .fixedSize(horizontal: false, vertical: true)
    }

    private func light(_ color: Color, radius: CGFloat) -> some View {
        RadialGradient(colors: [color.opacity(0.75), color.opacity(0)], center: .center, startRadius: 0, endRadius: radius)
            .frame(width: radius * 2, height: radius * 2)
    }

    // MARK: - The button, always on the screen

    private var purchaseBar: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if case .failed(let message) = purchaseState {
                Text(message)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textDanger)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if storePrice == nil, priceRequested {
                StorePricesNotice(isLoading: isRetryingPrice) {
                    isRetryingPrice = true
                    Task {
                        await store.loadProducts()
                        isRetryingPrice = false
                    }
                }
            } else {
                Button {
                    buyPremium()
                } label: {
                    Text(storePrice.map { tr("Go Premium · \($0) / month", "Взять Премиум · \($0) / месяц") } ?? tr("Go Premium", "Взять Премиум"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                        .frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .buttonLoading(isPurchasing)
                .disabled(isPurchasing || storePrice == nil)

                Text(tr("Renews every month. Cancel anytime.", "Продлевается каждый месяц. Отмена в любой момент."))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.hoardInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .padding(.top, LayoutConstants.spaceLG)
        .padding(.bottom, LayoutConstants.spaceSM)
        .background {
            // What scrolls under goes out before it reaches the button.
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgPremiumDeep.opacity(0), location: 0),
                    .init(color: DarkFantasyTheme.bgPremiumDeep, location: 0.16),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .ignoresSafeArea(edges: .bottom)
        }
    }

    // MARK: - Terms

    // App Store Review Guideline 3.1.2 requires the length of the
    // subscription, the per-period price, the auto-renew terms and working
    // Terms of Use / Privacy Policy links at the point of sale. The price is
    // only stated once StoreKit has the real storefront price: quoting a
    // guessed one here would be a false price claim.
    private var terms: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceLG) {
                Button(action: restore) { termsWord(tr("Restore", "Восстановить")) }
                    .buttonStyle(.plain)
                if let eulaURL = URL(string: AppConstants.eulaURL) {
                    Link(destination: eulaURL) { termsWord(tr("Terms of Use", "Условия использования")) }
                }
                if let privacyURL = URL(string: AppConstants.privacyURL) {
                    Link(destination: privacyURL) { termsWord(tr("Privacy Policy", "Политика конфиденциальности")) }
                }
            }
            Text(renewalTerms)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.hoardInkDim)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func termsWord(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.body)
            .underline()
            .foregroundStyle(DarkFantasyTheme.goldBright)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .frame(minHeight: LayoutConstants.touchMin)
            .contentShape(Rectangle())
    }

    private func restore() {
        Task {
            let result = await store.restorePurchases()
            if result.hasUnresolved {
                appState.showToast(
                    tr("Some purchases could not be restored. Check your connection and try again.", "Часть покупок восстановить не удалось. Проверь связь и попробуй ещё раз."),
                    type: .error
                )
            } else if result.hasUndeliverable {
                appState.showToast(
                    tr("A purchase could not be delivered. Please contact support with your receipt.", "Покупку не удалось выдать. Напиши в поддержку и приложи чек."),
                    type: .error
                )
            } else if store.isPremium {
                appState.showToast(tr("Premium restored.", "Премиум восстановлен."), type: .reward)
                appState.invalidateCache("character")
            } else {
                appState.showToast(tr("No Premium purchase found.", "Покупка Премиума не найдена."), type: .info)
            }
        }
    }

    /// Renewal disclosure. Names the real storefront price when StoreKit has
    /// it, and stays price-free until then rather than quoting a US figure to
    /// a player in another market.
    private var renewalTerms: String {
        let opening = storePrice.map { tr("\($0) per month.", "\($0) в месяц.") }
            ?? tr("Billed monthly at the price shown on the purchase sheet.", "Списывается ежемесячно по цене, указанной в окне покупки.")
        return opening + tr(" Payment is charged to your Apple Account at confirmation of purchase. ", " Оплата списывается с вашего аккаунта Apple при подтверждении покупки. ")
            + tr("The subscription renews automatically unless cancelled at least 24 hours before the ", "Подписка продлевается автоматически, если не отменить её минимум за 24 часа до ")
            + tr("end of the current period. Manage or cancel it any time in your Apple Account settings.", "конца текущего периода. Управлять подпиской и отменить её можно в любой момент в настройках аккаунта Apple.")
    }

    // MARK: - Success Overlay

    @ViewBuilder
    private var premiumSuccessOverlay: some View {
        ZStack {
            DarkFantasyTheme.bgModal.ignoresSafeArea()

            VStack(spacing: LayoutConstants.spaceLG) {
                Image(decorative: "hoard-crown")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(height: 180)
                    .background { light(DarkFantasyTheme.goldBright, radius: 170) }

                Text(tr("Welcome to Premium!", "Добро пожаловать в Премиум!"))
                    .font(DarkFantasyTheme.cinematicTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .multilineTextAlignment(.center)

                Text(tr("All Premium benefits are now active.\nEnjoy your enhanced adventure!", "Все бонусы Премиума уже работают.\nУдачной охоты!"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)

                Button(tr("Continue", "Дальше")) {
                    withAnimation { showSuccessOverlay = false }
                    purchaseState = .idle
                    // Navigate back to hub
                    if !appState.mainPath.isEmpty {
                        appState.mainPath.removeLast()
                    }
                }
                .buttonStyle(.primary)
                .padding(.horizontal, LayoutConstants.spaceXL)
            }
            .padding(LayoutConstants.spaceLG)
        }
    }

    // MARK: - Buy Action

    private func buyPremium() {
        // Only an in-flight purchase blocks a tap. `.failed` used to block it
        // too, and nothing reset it, so one failed attempt killed the button.
        guard !isPurchasing else { return }
        withAnimation { purchaseState = .purchasing(packageId: "premium_pass_monthly") }

        Task {
            do {
                // Redemption happens inside StoreKitService, before the
                // transaction is finished — so getting here means the server
                // granted the pass.
                _ = try await store.purchase(productId: productId)

                await MainActor.run {
                    withAnimation {
                        purchaseState = .success(packageId: "premium_pass_monthly")
                        showSuccessOverlay = true
                    }
                    appState.invalidateCache("character")
                }
            } catch let error as StoreKitError where error == .purchaseCancelled {
                await MainActor.run {
                    withAnimation { purchaseState = .idle }
                }
            } catch let error as StoreKitError where error == .deliveryDeferred {
                // Apple charged, the server has not credited yet. Not a
                // failure to buy again: offer to deliver what was paid for.
                await MainActor.run {
                    withAnimation { purchaseState = .idle }
                    appState.showToast(
                        tr("Payment received — delivery delayed", "Оплата прошла, выдача задерживается"),
                        subtitle: tr("It will arrive automatically. Retry to deliver it now.", "Придёт само. Нажми «Ещё раз», чтобы выдать сейчас."),
                        type: .error,
                        actionLabel: tr("Retry", "Ещё раз"),
                        action: { retryDelivery() }
                    )
                }
            } catch {
                await MainActor.run {
                    withAnimation { purchaseState = .failed(message: error.localizedDescription) }
                }
            }
        }
    }

    /// Hands the unfinished transaction back to the server instead of
    /// buying again.
    private func retryDelivery() {
        guard !isPurchasing else { return }
        withAnimation { purchaseState = .purchasing(packageId: "premium_pass_monthly") }
        Task {
            let result = await store.redeemUnfinished()
            await MainActor.run {
                if result.hasUnresolved {
                    withAnimation { purchaseState = .idle }
                    appState.showToast(
                        tr("Still couldn't deliver it", "Всё ещё не удалось выдать"),
                        subtitle: tr("Check your connection. It will also arrive automatically.", "Проверь связь. Она придёт и сама."),
                        type: .error,
                        actionLabel: tr("Retry", "Ещё раз"),
                        action: { retryDelivery() }
                    )
                } else if result.hasUndeliverable {
                    withAnimation { purchaseState = .idle }
                    appState.showToast(
                        tr("Purchase couldn't be delivered", "Покупку не удалось выдать"),
                        subtitle: tr("Your receipt is saved. Please contact support.", "Чек сохранён. Напиши в поддержку."),
                        type: .error
                    )
                } else {
                    withAnimation {
                        purchaseState = .success(packageId: "premium_pass_monthly")
                        showSuccessOverlay = true
                    }
                    appState.invalidateCache("character")
                }
            }
        }
    }
}

// MARK: - Bonus tile

/// A bonus read at a glance: its picture in its own light, how much, of what.
private struct PremiumBonusTile: View {
    let feature: PremiumFeature
    let icon: CGFloat

    var body: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Image(decorative: feature.icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: icon, height: icon)
                .background {
                    RadialGradient(colors: [feature.light.opacity(0.6), feature.light.opacity(0)],
                                   center: .center, startRadius: 0, endRadius: icon * 0.85)
                        .frame(width: icon * 1.7, height: icon * 1.7)
                }
            Text(feature.value)
                .font(DarkFantasyTheme.itemCardStat)
                .foregroundStyle(feature.light)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Text(feature.label)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.hoardInk)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .forgedWell(tint: feature.light)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(feature.spoken)
    }
}
