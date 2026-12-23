import SwiftUI

/// One counter of the screen's wallet: the icon coins land on, and the number
/// that catches up as they do. `CurrencyDisplay` draws it in place of its plain
/// icon and number once it is marked `.wallet()`.
///
/// - Coins in the air: the number shows the balance without them and rolls a step
///   with every coin that lands (or leaves); the icon hops and flashes.
/// - The hero can't pay: the number turns red and the counter shakes; the overlay
///   hangs "NEED 320 MORE" under it.
struct WalletCounter: View {
    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    let currency: FlightCurrency
    let icon: String
    let value: Int
    let color: Color
    let iconSize: CGFloat
    let font: Font
    let spacing: CGFloat
    let label: String

    @State private var hops = false
    @State private var shakes = false

    var body: some View {
        let center = appState.currencyFlights
        let shown = max(0, value + (center.offset[currency] ?? 0))
        let refused = center.refusal?.currency == currency

        HStack(spacing: spacing) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: iconSize, height: iconSize)
                .brightness(hops ? 0.3 : 0)
                .offset(y: hops && !reduceMotion ? -3 : 0)
                .flightAnchor(currency.walletAnchor)
            Text(shown.formatted())
                .font(font)
                .foregroundStyle(refused ? DarkFantasyTheme.itemSlotPriceShort : color)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .contentTransition(.numericText(value: Double(shown)))
                .animation(.easeOut(duration: MotionConstants.walletRoll), value: shown)
                .animation(.easeOut(duration: MotionConstants.fast), value: refused)
        }
        .screenShake(trigger: $shakes, intensity: 6)
        .flightAnchor(currency.walletFrameAnchor)
        .onChange(of: center.beat[currency] ?? 0) { _, _ in
            hop()
        }
        .onChange(of: center.refusal?.id) { _, _ in
            if center.refusal?.currency == currency && !reduceMotion {
                shakes = true
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(label): \(value)")
    }

    /// A coin landed (or left): the icon lights up and hops.
    private func hop() {
        withAnimation(.easeOut(duration: MotionConstants.walletHop * 0.5)) {
            hops = true
        }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(MotionConstants.walletHop))
            withAnimation(.easeIn(duration: MotionConstants.walletHop)) {
                hops = false
            }
        }
    }
}
