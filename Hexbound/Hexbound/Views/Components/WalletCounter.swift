import SwiftUI

/// What the hero has, on a screen without his header: the same gold and gems
/// counters as on `UnifiedHeroWidget` (Art, 2026-12-28: "money and resources are
/// shown as on the hero's widget"). The one way to show a balance: prices and
/// rewards stay `CurrencyDisplay`.
///
/// `isWallet`: the hero pays from it here. Coins of a sale fly into it, a purchase's
/// coins leave it, and it answers when he can't pay (`CurrencyFlightCenter`). One per screen.
struct HeroPurse: View {
    let gold: Int
    /// `nil`: a game that is played for gold only.
    var gems: Int? = nil
    var isWallet = false
    /// The hero whose stamina stands third in the row, where there is room for it.
    var staminaOf: Character? = nil
    /// A tap leads to where more is sold (`SoldCounter`).
    var opensShop = false

    @Environment(AppState.self) private var appState

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS + LayoutConstants.space2XS) {
            counter(.gold, gold, icon: "icon-gold", color: DarkFantasyTheme.textGold, name: tr("Gold", "Золото"))
            if let gems {
                counter(.gems, gems, icon: "icon-gems", color: DarkFantasyTheme.cyan, name: tr("Gems", "Камни"))
            }
            if let staminaOf {
                let counter = MedallionCounter.stamina(of: staminaOf)
                if opensShop { SoldCounter(goods: .stamina, counter: counter) } else { counter }
            }
        }
        // As wide as its numbers: in the header the counters share out the row.
        .fixedSize()
    }

    @ViewBuilder
    private func counter(_ currency: FlightCurrency, _ amount: Int, icon: String, color: Color, name: String) -> some View {
        // The number waits for the coins still in the air.
        let shown = isWallet ? max(0, amount + (appState.currencyFlights.offset[currency] ?? 0)) : amount
        let counter = MedallionCounter(
            icon: icon,
            text: MedallionCounter.short(shown),
            color: color,
            label: "\(name) \(amount.formatted())",
            purse: isWallet ? currency : nil,
            rolls: true
        )
        if opensShop {
            SoldCounter(goods: currency == .gems ? .gems : .gold, counter: counter)
        } else {
            counter
        }
    }
}

// MARK: - A counter that leads to a purchase

/// A tap on a counter opens the place where more of it is sold: gold and gems their
/// shelves in The Hoard, stamina the shop's potions (Art, 2026-12-28).
struct SoldCounter: View {
    enum Goods { case gold, gems, stamina }

    let goods: Goods
    let counter: MedallionCounter

    @Environment(AppState.self) private var appState

    var body: some View {
        // The plate is 30 pt, a finger needs `touchMin`: the touch reaches past it, the layout doesn't.
        let reach = max(0, (LayoutConstants.touchMin - LayoutConstants.medallionChipHeight) / 2)
        Button(action: open) {
            counter
                .padding(.vertical, reach)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .padding(.vertical, -reach)
        .accessibilityLabel(counter.label)
        .accessibilityHint(goods == .stamina ? "Opens the shop's potions" : "Get more gold and gems")
    }

    private func open() {
        HapticManager.light()
        SFXManager.shared.play(.uiTap)
        switch goods {
        case .gold:
            appState.mainPath.append(AppRoute.currencyPurchase())
        case .gems:
            appState.mainPath.append(AppRoute.currencyPurchase(initialTab: 1))
        case .stamina:
            appState.shopInitialTab = 3 // Potions
            appState.mainPath.append(AppRoute.shop)
        }
    }
}

// MARK: - Counter

/// A counter on the kit's smoke plate (Art, 2026-12-26: "в стиле игры"). The icon is
/// bigger than the plate and hangs over its left end; the number stands at the right
/// end. `purse`: this counter is the screen's wallet for that currency: coins land on
/// its icon, and when the hero can't pay it shakes and turns red.
struct MedallionCounter: View {
    let icon: String
    let text: String
    let color: Color
    let label: String
    var purse: FlightCurrency? = nil
    /// The number rolls when it changes.
    var rolls = false
    /// Running out: the plate glows crimson on and off (Art, 2026-12-28: "it blinks").
    /// Reduce Motion: it stays crimson.
    var isLow = false

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var shakes = false
    @State private var blinks = false

    private var isRefused: Bool { purse != nil && appState.currencyFlights.refusal?.currency == purse }

    var body: some View {
        let iconSize = LayoutConstants.medallionChipIcon
        let overhang = LayoutConstants.medallionChipIconOverhang

        HStack(spacing: 0) {
            // The part of the icon that lies on the plate.
            Color.clear
                .frame(width: iconSize - overhang, height: 1)
            Spacer(minLength: LayoutConstants.space2XS)
            Text(text)
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .contentTransition(rolls ? .numericText() : .identity)
                .animation(rolls ? .easeOut(duration: MotionConstants.walletRoll) : nil, value: text)
                .foregroundStyle(isRefused ? DarkFantasyTheme.itemSlotPriceShort : color)
                .lineLimit(1)
                .fixedSize()
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
        }
        .padding(.trailing, LayoutConstants.medallionChipTrailing)
        .frame(minWidth: LayoutConstants.medallionChipMinWidth, maxWidth: .infinity)
        .frame(height: LayoutConstants.medallionChipHeight)
        .background {
            ForgedPlate(family: .smoke)
                .overlay {
                    if isLow {
                        // Only the opacity is animated. An endless `.animation(_:value:)` caught the
                        // plate's place too, and it swung beside the counter (2026-12-28).
                        ForgedPlate(family: .crimson)
                            .animation(blinks ? MotionConstants.lowBlink : nil) { plate in
                                plate.opacity(blinks || reduceMotion ? 1 : 0)
                            }
                    }
                }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.65), radius: 1.5, y: 1)
        }
        .overlay(alignment: .leading) {
            MedallionChipIcon(icon: icon, size: iconSize, purse: purse)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 1.5, y: 1)
                .offset(x: -overhang)
        }
        // The overhang is part of the counter, so its neighbour keeps its gap.
        .padding(.leading, overhang)
        .screenShake(trigger: $shakes, intensity: 6)
        .onAppear { blinks = isLow && !reduceMotion }
        .onChange(of: isLow) { _, low in blinks = low && !reduceMotion }
        // NavigationStack keeps the screen alive: stop the loop.
        .onDisappear { blinks = false }
        .landing(purse?.walletFrameAnchor)
        .onChange(of: appState.currencyFlights.refusal?.id) { _, _ in
            if isRefused && !reduceMotion { shakes = true }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    /// Stamina; when it runs out the plate blinks.
    static func stamina(of hero: Character) -> MedallionCounter {
        let isLow = hero.maxStamina > 0 && Double(hero.currentStamina) / Double(hero.maxStamina) < 0.15
        return MedallionCounter(
            icon: "icon-stamina",
            text: "\(hero.currentStamina)",
            color: isLow ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.stamina,
            label: tr("Stamina \(hero.currentStamina) of \(hero.maxStamina)", "Выносливость \(hero.currentStamina) из \(hero.maxStamina)") + (isLow ? tr(", running out", ", на исходе") : ""),
            isLow: isLow
        )
    }

    /// 28712 → "28.7K", 1_250_000 → "1.2M", 3_400_000_000 → "3.4B"; below 10,000
    /// stays exact ("9,840"). Gold and gems have no ceiling (stamina has: its
    /// maximum), so the number never takes more than six characters and the
    /// plates keep their width. Cut, not rounded: the purse never shows more than it holds.
    static func short(_ n: Int) -> String {
        func cut(_ unit: Int, _ suffix: String) -> String {
            let tenths = n / (unit / 10)
            let whole = tenths / 10
            let part = tenths % 10
            return part == 0 ? "\(whole)\(suffix)" : "\(whole).\(part)\(suffix)"
        }
        switch n {
        case 1_000_000_000...:
            return cut(1_000_000_000, "B")
        case 1_000_000...:
            return cut(1_000_000, "M")
        case 10_000...:
            return cut(1_000, "K")
        default:
            return n.formatted()
        }
    }
}

/// The picture on a counter's plate. Where the counter is the wallet, coins land
/// on it: it says where it is and hops with every coin.
private struct MedallionChipIcon: View {
    let icon: String
    let size: CGFloat
    let purse: FlightCurrency?

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hops = false

    var body: some View {
        Image(icon)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .brightness(hops ? 0.3 : 0)
            .offset(y: hops && !reduceMotion ? -3 : 0)
            .landing(purse?.walletAnchor)
            .onChange(of: purse.map { appState.currencyFlights.beat[$0] ?? 0 } ?? 0) { _, _ in hop() }
    }

    private func hop() {
        withAnimation(.easeOut(duration: MotionConstants.walletHop * 0.5)) { hops = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(MotionConstants.walletHop))
            withAnimation(.easeIn(duration: MotionConstants.walletHop)) { hops = false }
        }
    }
}

extension View {
    /// A place things fly to (`FlightAnchors`), only where the widget is one.
    @ViewBuilder
    func landing(_ id: String?) -> some View {
        if let id { flightAnchor(id) } else { self }
    }
}
