import SwiftUI

// MARK: - Off the shelf

/// The thing the player took off its shelf: it flies to the middle of the dark,
/// what is inside jumps out into a row, the goblin says his word, one button
/// buys it. The same screen is the "purchase complete" ceremony (`isWon`).
///
/// Owns every animation of the visit; what is bought and for how much is the
/// shop's business (`CurrencyPurchaseView`).
struct HoardAltar: View {
    let offer: HoardOffer
    let layout: HoardLayout
    let subtitle: String?
    let pitch: String
    /// The same word as it is recorded, without its figures.
    let pitchVoice: String
    let terms: IAPOffers.GemCard
    let price: String?
    let priceLoading: Bool
    let isPurchasing: Bool
    /// `iap_enabled` is off: he takes no money today.
    let isPaused: Bool
    let isWon: Bool
    /// False once the one-time bundle is bought: no shelf to fly back to.
    let comesBack: Bool
    /// Ticks when the header's back button asks to put the thing back.
    let closeRequests: Int
    let onBuy: () -> Void
    let onStep: (Int) -> Void
    let onClosed: () -> Void

    /// Where the wallet's coins fly from after a purchase.
    static let anchor = "hoard-altar"

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var isLit = false
    @State private var hasArrived = false
    @State private var slide: CGFloat = 0
    @State private var isBusy = false
    @State private var artFrame: CGRect = .zero
    @State private var burst: HoardBurst?
    @State private var flash = false
    @State private var turns = false

    private var u: CGFloat { layout.u }

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: 0) {
                title
                art
                loot
                word
                button
                footnote
            }
            .padding(.top, layout.headerBottom + LayoutConstants.spaceSM)
            .padding(.bottom, max(layout.bottomInset, LayoutConstants.spaceMS))
            .padding(.horizontal, LayoutConstants.screenPadding)

            if let burst, !reduceMotion {
                HoardBurstView(burst: burst)
            }
            DarkFantasyTheme.hoardFlash
                .opacity(flash ? 0.8 : 0)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
        }
        .frame(width: layout.size.width, height: layout.size.height)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { close() }
        .task { arrive() }
        .onChange(of: closeRequests) { _, _ in close() }
        .onChange(of: isWon) { _, won in if won { celebrate() } }
    }

    // MARK: - The dark

    private var backdrop: some View {
        ZStack {
            DarkFantasyTheme.hoardDark
            RadialGradient(colors: [offer.light.opacity(0.36), offer.light.opacity(0)],
                           center: UnitPoint(x: 0.5, y: 0.36), startRadius: 0, endRadius: 320 * u)
            HoardRays(color: offer.light)
                .frame(width: 680 * u, height: 680 * u)
                .rotationEffect(.degrees(turns ? 360 : 0))
                .opacity(isWon ? 0.6 : 0.3)
                .position(x: layout.size.width / 2, y: layout.size.height * 0.36)
        }
        .opacity(isLit ? 1 : 0)
        .contentShape(Rectangle())
        .onTapGesture { close() }
        .accessibilityHidden(true)
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.linear(duration: 46).repeatForever(autoreverses: false)) { turns = true }
        }
        .onDisappear { withAnimation(nil) { turns = false } }
    }

    // MARK: - Name

    private var title: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Text(isWon ? tr("It's yours!", "Твоё!") : offer.name)
                .font(DarkFantasyTheme.hoardName)
                .foregroundStyle(DarkFantasyTheme.hoardInk)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .subtleShadow()
                .accessibilityAddTraits(.isHeader)
            Text(subtitle ?? " ")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.hoardInkDim)
                .multilineTextAlignment(.center)
                .opacity(subtitle == nil ? 0 : 1)
                .accessibilityHidden(subtitle == nil)
        }
        .opacity(hasArrived ? 1 : 0)
    }

    // MARK: - The thing itself

    private var art: some View {
        GeometryReader { box in
            let frame = box.frame(in: .global)
            let from = reduceMotion || !comesBack ? nil : FlightAnchors.shared.frame(offer.anchor)
            let shown = min(box.size.height, box.size.width / offer.aspect)
            let scale = from.map { max(0.05, $0.height / max(1, shown)) } ?? 1
            let away = from.map { CGSize(width: $0.midX - frame.midX, height: $0.maxY - frame.maxY) } ?? .zero

            picture(in: box.size)
                .modifier(HoardSlamMotion(trigger: isWon, isStill: reduceMotion))
                // The flight from its shelf: the same picture, the shelf's size.
                .scaleEffect(hasArrived ? 1 : scale, anchor: .bottom)
                .offset(hasArrived ? .zero : away)
                .opacity(hasArrived || from != nil ? 1 : 0)
                .rotationEffect(.degrees(Double(slide) * 0.05), anchor: .bottom)
                .offset(x: slide)
                .contentShape(Rectangle())
                .gesture(swipe)
                .accessibilityHidden(true)
        }
        .frame(minHeight: 110 * u, maxHeight: 330 * u)
        .flightAnchor(Self.anchor)
        .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { artFrame = $0 }
        .overlay {
            HStack {
                arrow(-1, label: tr("Previous", "Назад"))
                Spacer()
                arrow(1, label: tr("Next", "Дальше"))
            }
            .padding(.horizontal, -LayoutConstants.spaceMS)
            .opacity(isWon || isPurchasing || !hasArrived ? 0 : 1)
            .allowsHitTesting(!isWon && !isPurchasing)
        }
        .padding(.vertical, LayoutConstants.spaceSM)
    }

    private func picture(in size: CGSize) -> some View {
        Image(offer.art)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size.width, height: size.height, alignment: .bottom)
            .background(alignment: .bottom) {
                Ellipse()
                    .fill(RadialGradient(colors: [DarkFantasyTheme.bgAbyss, DarkFantasyTheme.bgAbyss.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: 120 * u))
                    .frame(width: 250 * u, height: 30 * u)
                    .offset(y: 10 * u)
                    .opacity(hasArrived ? 1 : 0)
            }
            .overlay {
                if hasArrived, !reduceMotion {
                    HoardGlints(spots: [CGRect(x: size.width * 0.18, y: 0,
                                               width: size.width * 0.64, height: size.height)], rate: 0.8)
                }
            }
    }

    private func arrow(_ direction: Int, label: String) -> some View {
        Button { step(direction) } label: {
            ForgedBackArrow()
                .scaleEffect(x: direction > 0 ? -1 : 1)
                .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.forgedBack)
        .accessibilityLabel(label)
    }

    private var swipe: some Gesture {
        DragGesture(minimumDistance: 12)
            .onChanged { drag in
                guard !isBusy, !isWon, !isPurchasing else { return }
                slide = drag.translation.width * 0.8
            }
            .onEnded { drag in
                guard !isBusy, !isWon, !isPurchasing else { return }
                if abs(drag.translation.width) > 56 {
                    step(drag.translation.width < 0 ? 1 : -1)
                } else {
                    withAnimation(MotionConstants.springBouncy) { slide = 0 }
                }
            }
    }

    // MARK: - What is inside

    private var loot: some View {
        Group {
            switch offer.kind {
            case .package(let package):
                let rewards = package.rewards.sorted { $0.kind == .gems && $1.kind != .gems }
                HStack(alignment: .top, spacing: LayoutConstants.spaceXS) {
                    ForEach(Array(rewards.enumerated()), id: \.element.id) { index, reward in
                        HoardLootCell(reward: reward, index: index, count: rewards.count, u: u)
                    }
                }
            case .gemCard:
                HoardGemDays(terms: terms, isWon: isWon, u: u)
            case .premium:
                HoardPerks()
            }
        }
        .frame(maxWidth: .infinity)
        // A new thing jumps out anew.
        .id(offer.id)
        .padding(.top, LayoutConstants.spaceSM)
    }

    // MARK: - The goblin's word, and his joy

    private var word: some View {
        HStack(spacing: LayoutConstants.npcBubbleTailOut) {
            Image(decorative: "npc-merchant-face")
                .resizable()
                .scaledToFill()
                .frame(width: 56, height: 56)
                .clipShape(Circle())
                .overlay(Circle().stroke(DarkFantasyTheme.gold.opacity(0.5), lineWidth: 1.5))
            NPCRemark(name: language.city(NPCSpeaker.merchant.name), line: NPCLine(pitch, spoken: [pitchVoice], language: language),
                      tail: .leading(LayoutConstants.spaceMD), nameEdge: .trailing)
        }
        .padding(.vertical, LayoutConstants.spaceMS)
        .opacity(isWon || !hasArrived ? 0 : 1)
        .accessibilityElement(children: .combine)
        .accessibilityHidden(isWon)
        .frame(minHeight: isWon ? 176 * u : nil)
        .overlay(alignment: .top) {
            if isWon {
                HoardJoy(u: u)
                    .transition(reduceMotion ? .opacity : .move(edge: .bottom).combined(with: .opacity))
            }
        }
        // He rises from behind the button, not over it.
        .clipped()
    }

    // MARK: - The button

    @ViewBuilder
    private var button: some View {
        Group {
            if isWon {
                Button(tr("Back to the Shelves", "Назад к полкам")) { close() }
                    .buttonStyle(.primary)
            } else if case .premium = offer.kind {
                // The Premium screen carries the subscription's terms and links.
                Button(action: onBuy) {
                    Text(price.map { tr("See Premium · \($0) / mo", "Смотреть Премиум · \($0) / мес") } ?? tr("See Premium", "Смотреть Премиум"))
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .frame(maxWidth: .infinity)
                        .frame(height: LayoutConstants.buttonHeightLG)
                }
                .buttonStyle(.premium)
            } else {
                Button(action: onBuy) {
                    HoardBuyLabel(verb: verb, price: price, isLoading: priceLoading)
                }
                .buttonStyle(.primary)
                .buttonLoading(isPurchasing)
                .disabled(isPaused || price == nil)
                .accessibilityLabel(isPurchasing ? "Purchasing \(offer.name)"
                                    : price.map { "\(verb), \(offer.name), \($0)" } ?? tr("\(offer.name), price unavailable", "\(offer.name.tr), цена недоступна"))
            }
        }
        .opacity(hasArrived ? 1 : 0)
    }

    private var verb: String {
        if case .gemCard = offer.kind, terms.active { return tr("Add \(terms.days) Days", "Добавить дней: \(terms.days)") }
        return tr("Take It", "Забрать")
    }

    @ViewBuilder
    private var footnote: some View {
        if case .premium = offer.kind {
            Text(tr("Monthly subscription · cancel anytime", "Подписка на месяц · отмена в любой момент"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.hoardInkDim)
                .padding(.top, LayoutConstants.spaceXS)
                .opacity(hasArrived ? 1 : 0)
        }
    }

    // MARK: - Moves

    private func arrive() {
        guard !hasArrived else { return }
        SFXManager.shared.play(.uiSlide)
        withAnimation(.easeOut(duration: MotionConstants.fast)) { isLit = true }
        withAnimation(reduceMotion ? .easeOut(duration: MotionConstants.fast)
                      : .spring(response: 0.46, dampingFraction: 0.7)) { hasArrived = true }
    }

    /// Back onto its shelf; once bought for good, it just goes.
    private func close() {
        guard hasArrived, !isBusy, !isPurchasing else { return }
        isBusy = true
        burst = nil
        SFXManager.shared.play(.uiClose)
        withAnimation(.easeIn(duration: 0.28), completionCriteria: .logicallyComplete) {
            isLit = false
            hasArrived = false
        } completion: {
            onClosed()
        }
    }

    private func step(_ direction: Int) {
        guard hasArrived, !isBusy, !isWon, !isPurchasing else { return }
        isBusy = true
        SFXManager.shared.play(.uiSlide)
        let width = layout.size.width
        guard !reduceMotion else {
            slide = 0
            onStep(direction)
            isBusy = false
            return
        }
        withAnimation(.easeIn(duration: 0.16)) { slide = -CGFloat(direction) * width }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.17))
            var still = Transaction()
            still.disablesAnimations = true
            withTransaction(still) {
                onStep(direction)
                slide = CGFloat(direction) * width
            }
            // The next frame, or the two moves above and below become one.
            try? await Task.sleep(for: .milliseconds(20))
            withAnimation(MotionConstants.springBouncy) { slide = 0 }
            isBusy = false
        }
    }

    /// Lifted, slammed down, and everything flies out of it.
    private func celebrate() {
        slide = 0
        SFXManager.shared.play(.uiRewardClaim)
        guard !reduceMotion else {
            HapticManager.success()
            return
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.37))
            HapticManager.legendaryReveal()
            SFXManager.shared.play(.chestOpen)
            SFXManager.shared.play(.coinsJingle)
            burst = HoardBurst(from: CGPoint(x: artFrame.midX, y: artFrame.midY + artFrame.height * 0.1),
                               goods: Self.goods(offer))
            flash = true
            withAnimation(.easeOut(duration: 0.45)) { flash = false }
            try? await Task.sleep(for: .seconds(HoardBurst.life))
            burst = nil
        }
    }

    /// What flies: more of it for a fuller box, scrolls and shards one for one.
    private static func goods(_ offer: HoardOffer) -> [String] {
        guard let package = offer.package else { return Array(repeating: "icon-gems", count: 16) }
        return package.rewards.flatMap { reward -> [String] in
            switch reward.kind {
            case .gold: return Array(repeating: "rush2-fx-coin", count: min(26, 12 + reward.quantity / 1500))
            case .gems: return Array(repeating: "icon-gems", count: min(24, 8 + reward.quantity / 250))
            case .protectionScroll, .legendaryShard: return Array(repeating: reward.assetIcon, count: reward.quantity)
            }
        }
    }
}

private struct HoardSlam {
    var lift: CGFloat = 0
    var wide: CGFloat = 1
    var tall: CGFloat = 1
}

/// Up, down hard, and back to its shape. The one squash in the shop: part of
/// the ceremony, not press feedback.
private struct HoardSlamMotion: ViewModifier {
    let trigger: Bool
    let isStill: Bool

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: HoardSlam(), trigger: trigger) { view, slam in
            view
                .scaleEffect(x: isStill ? 1 : slam.wide, y: isStill ? 1 : slam.tall, anchor: .bottom)
                .offset(y: isStill ? 0 : slam.lift)
        } keyframes: { _ in
            KeyframeTrack(\.lift) {
                CubicKeyframe(-44, duration: 0.24)
                CubicKeyframe(0, duration: 0.13)
                CubicKeyframe(0, duration: 0.5)
            }
            KeyframeTrack(\.wide) {
                CubicKeyframe(1, duration: 0.3)
                CubicKeyframe(1.12, duration: 0.09)
                SpringKeyframe(1, duration: 0.48, spring: .bouncy)
            }
            KeyframeTrack(\.tall) {
                CubicKeyframe(1, duration: 0.3)
                CubicKeyframe(0.84, duration: 0.09)
                SpringKeyframe(1, duration: 0.48, spring: .bouncy)
            }
        }
    }
}

/// "Take It · $4.99": the localized price, or a placeholder while StoreKit
/// loads. While the purchase runs the button turns its cogs (`.buttonLoading`).
private struct HoardBuyLabel: View {
    let verb: String
    let price: String?
    let isLoading: Bool

    var body: some View {
        Group {
            if let price {
                Text("\(verb) · \(price)")
            } else if isLoading {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Text("\(verb) ·")
                    Text("$0.00").redacted(reason: .placeholder)
                }
            } else {
                // StoreKit has no price for this SKU right now: nothing to sell
                // (the button is off). A bare verb hid what it costs and failed
                // on the tap (audit 2026-12-23, M7).
                Text(tr("Unavailable", "Недоступно"))
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(maxWidth: .infinity)
    }
}

// MARK: - Loot

/// One reward of a box: it jumps out of the thing above and counts up.
private struct HoardLootCell: View {
    let reward: PackageReward
    let index: Int
    let count: Int
    let u: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOut = false

    var body: some View {
        let shift = (CGFloat(count - 1) / 2 - CGFloat(index)) * 88 * u
        VStack(spacing: 0) {
            Image(decorative: reward.assetIcon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 56 * u, height: 46 * u)
                .rotationEffect(.degrees(isOut ? 0 : -160))
                .scaleEffect(isOut ? 1 : 0.35)
                .offset(x: isOut ? 0 : shift, y: isOut ? 0 : -170 * u)
            NumberTickUpText(value: isOut ? reward.quantity : 0, color: reward.accent,
                             font: DarkFantasyTheme.hoardLoot, duration: MotionConstants.tickUpLong)
            Text(reward.noun)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.hoardInkDim)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: 96 * u)
        .opacity(isOut ? 1 : 0)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reward.label)
        .task {
            guard !reduceMotion else {
                isOut = true
                return
            }
            try? await Task.sleep(for: .seconds(0.26 + Double(index) * 0.11))
            guard !Task.isCancelled else { return }
            SFXManager.shared.play(reward.kind == .gold ? .coinDrop : .diceHit)
            withAnimation(.spring(response: 0.48, dampingFraction: 0.62)) { isOut = true }
        }
    }
}

/// The Gem Card's month, a gem for every daily payout. They light one after
/// another as the sum grows; once bought they go dark again, because only the
/// instant gems are the player's today.
private struct HoardGemDays: View {
    let terms: IAPOffers.GemCard
    let isWon: Bool
    let u: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = 0

    var body: some View {
        let shown = isWon ? 0 : lit
        HStack(spacing: LayoutConstants.spaceMS) {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 10), spacing: 3) {
                ForEach(0..<max(0, terms.days), id: \.self) { day in
                    Image(decorative: "icon-gems")
                        .resizable()
                        .scaledToFit()
                        .grayscale(day < shown ? 0 : 1)
                        .opacity(day < shown ? 1 : 0.25)
                }
            }
            VStack(spacing: 0) {
                Text((terms.instantGems + terms.dailyGems * shown).formatted())
                    .font(DarkFantasyTheme.hoardLoot)
                    .foregroundStyle(DarkFantasyTheme.cyan)
                    .monospacedDigit()
                Text(isWon ? tr("Gems today", "Камни сегодня") : tr("Gems", "Камни"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.hoardInkDim)
            }
            .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(isWon
            ? tr("\(terms.instantGems) gems now", "\(terms.instantGems) камней сразу")
            : tr("\(terms.instantGems) gems now, then \(terms.dailyGems) each day you log in for \(terms.days) days", "\(terms.instantGems) камней сразу, потом по \(terms.dailyGems) за каждый день входа, дней: \(terms.days)"))
        .task {
            guard !reduceMotion else {
                lit = terms.days
                return
            }
            try? await Task.sleep(for: .seconds(0.35))
            while lit < terms.days {
                guard !Task.isCancelled else { return }
                lit += 1
                if lit.isMultiple(of: 5) { SFXManager.shared.play(.uiTap) }
                try? await Task.sleep(for: .milliseconds(55))
            }
        }
    }
}

/// Only what the server grants: keep in step with `PremiumPurchaseView`.
private struct HoardPerks: View {
    private static let perks: [(icon: String, value: String, text: String)] = [
        ("icon-xp", "+20%", tr("XP from arena fights", "опыта за бои на арене")),
        ("icon-gold", "+10%", tr("gold from battles", "золота за бои")),
        ("icon-fights", "5", tr("free PvP fights a day", "бесплатных боёв в день")),
        ("icon-gems", "300", tr("gems every month", "камней каждый месяц")),
        ("hud-gift", "+25", tr("gems with each daily login", "камней за каждый ежедневный вход")),
    ]

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shown = 0

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            ForEach(Array(Self.perks.enumerated()), id: \.offset) { index, perk in
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image(decorative: perk.icon)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 26, height: 26)
                    (Text(perk.value).foregroundColor(DarkFantasyTheme.premiumPink).bold()
                        + Text(" \(perk.text)").foregroundColor(DarkFantasyTheme.hoardInk))
                        .font(DarkFantasyTheme.body)
                        .lineLimit(1)
                        .minimumScaleFactor(0.9)
                }
                .opacity(index < shown ? 1 : 0)
                .offset(x: index < shown ? 0 : -18)
                .accessibilityElement(children: .combine)
            }
        }
        .task {
            guard !reduceMotion else {
                shown = Self.perks.count
                return
            }
            try? await Task.sleep(for: .seconds(0.3))
            while shown < Self.perks.count {
                guard !Task.isCancelled else { return }
                withAnimation(MotionConstants.spring) { shown += 1 }
                try? await Task.sleep(for: .milliseconds(90))
            }
        }
    }
}

// MARK: - His joy

private struct HoardJoy: View {
    let u: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    var body: some View {
        Image(decorative: "hoard-goblin-joy")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: 206 * u)
            .rotationEffect(.degrees(up ? 1.8 : -1.8), anchor: .bottom)
            .offset(y: up ? 0 : 8 * u)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 0.48).repeatForever(autoreverses: true)) { up = true }
            }
            .onDisappear { withAnimation(nil) { up = false } }
    }
}

// MARK: - Rays

/// The light behind the thing (and behind the crown of `PremiumPurchaseView`).
/// Drawn once; the screen turns it.
struct HoardRays: View {
    let color: Color

    var body: some View {
        Canvas { context, size in
            let center = CGPoint(x: size.width / 2, y: size.height / 2)
            let radius = min(size.width, size.height) / 2
            let shading = GraphicsContext.Shading.radialGradient(
                Gradient(stops: [
                    .init(color: color, location: 0.1),
                    .init(color: color.opacity(0.5), location: 0.45),
                    .init(color: color.opacity(0), location: 1),
                ]),
                center: center, startRadius: 0, endRadius: radius
            )
            for ray in 0..<18 {
                let start = Double(ray) * 20
                let spread = ray.isMultiple(of: 2) ? 8.0 : 3.0
                var path = Path()
                path.move(to: center)
                path.addArc(center: center, radius: radius, startAngle: .degrees(start),
                            endAngle: .degrees(start + spread), clockwise: false)
                path.closeSubpath()
                context.fill(path, with: shading)
            }
        }
        .allowsHitTesting(false)
    }
}

// MARK: - The burst

/// Everything in the box, thrown up and falling. Each piece is a pure function
/// of the time since it left; the coins that count are the wallet's own
/// (`CurrencyFlightCenter.gain`).
struct HoardBurst {
    struct Piece {
        let asset: String
        let push: CGVector
        let side: CGFloat
        let spin: Double
        let flip: Double
    }

    static let life: Double = 1.9

    let from: CGPoint
    let pieces: [Piece]
    let started = Date()

    init(from: CGPoint, goods: [String]) {
        self.from = from
        pieces = goods.map { asset in
            let isRare = asset != "rush2-fx-coin" && asset != "icon-gems"
            return Piece(
                asset: asset,
                push: CGVector(dx: .random(in: -250...250), dy: .random(in: -780 ... -330)),
                side: isRare ? .random(in: 42...50) : .random(in: 24...32),
                spin: .random(in: -6...6),
                flip: .random(in: 5...9)
            )
        }
    }
}

private struct HoardBurstView: View {
    let burst: HoardBurst

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, _ in
                let t = timeline.date.timeIntervalSince(burst.started)
                guard t >= 0, t < HoardBurst.life else { return }
                var sprites: [String: GraphicsContext.ResolvedImage] = [:]
                for piece in burst.pieces {
                    let sprite = sprites[piece.asset] ?? context.resolve(Image(piece.asset))
                    sprites[piece.asset] = sprite
                    guard sprite.size.width > 0 else { continue }
                    let x = burst.from.x + piece.push.dx * t
                    let y = burst.from.y + piece.push.dy * t + 700 * t * t
                    let width = piece.side
                    let height = piece.side * sprite.size.height / sprite.size.width
                    var layer = context
                    layer.opacity = min(1, max(0, (HoardBurst.life - t) / 0.4))
                    layer.translateBy(x: x, y: y)
                    layer.rotate(by: .radians(piece.spin * t))
                    if piece.asset == "rush2-fx-coin" {
                        layer.scaleBy(x: max(0.15, abs(cos(piece.flip * t))), y: 1)
                    }
                    layer.draw(sprite, in: CGRect(x: -width / 2, y: -height / 2, width: width, height: height))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
