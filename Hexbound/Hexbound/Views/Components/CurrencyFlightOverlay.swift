import SwiftUI

/// Draws what the «Поток» and «Отказ» channels put in the air: coins on their way
/// to or from the wallet, the dust a sold item leaves, "+75" over the counter and
/// "NEED 320 MORE" under it. Lives at the app's root (`HexboundApp`), above the
/// screens and their modals, in global coordinates; it never takes a touch.
///
/// Everything here is driven by the clock, not by animated state: a piece knows
/// when it started and draws where it should be now.
struct CurrencyFlightOverlay: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        let center = appState.currencyFlights
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            ZStack {
                ForEach(center.puffs) { puff in
                    FlightPuffView(puff: puff)
                        .position(x: puff.at.x - origin.x, y: puff.at.y - origin.y)
                }
                ForEach(center.flights) { flight in
                    FlightCoinsView(flight: flight, origin: origin)
                }
                ForEach(center.strikes) { strike in
                    RepairStrikeView(strike: strike)
                        .position(x: strike.cell.midX - origin.x, y: strike.cell.midY - origin.y)
                }
                ForEach(center.tags) { tag in
                    WalletGainTagView(tag: tag)
                        // right edge on the counter's right edge, just above the number
                        .frame(width: WalletGainTagView.width, alignment: .trailing)
                        .position(
                            x: tag.wallet.maxX - WalletGainTagView.width / 2 - origin.x,
                            y: tag.wallet.minY - 6 - origin.y
                        )
                }
                if let refusal = center.refusal {
                    WalletRefusalView(refusal: refusal, origin: origin)
                        .id(refusal.id)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Coins

private struct FlightCoinsView: View {
    let flight: CurrencyFlight
    let origin: CGPoint

    private func place(_ anchor: String) -> CGPoint? {
        FlightAnchors.shared.frame(anchor).map { CGPoint(x: $0.midX, y: $0.midY) }
    }

    var body: some View {
        let side = flight.pieceSize
        TimelineView(.animation) { context in
            let time = context.date.timeIntervalSince(flight.started)
            let leaving = flight.direction == .outOfWallet ? flight.currency.flatMap { place($0.walletAnchor) } : nil
            let arriving = flight.target.flatMap { place($0) }
            ZStack {
                ForEach(flight.coins) { coin in
                    if let state = flight.state(of: coin, at: time, leaving: leaving, arriving: arriving) {
                        flight.piece
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .frame(width: side, height: side)
                            .scaleEffect(x: state.flip * state.scale, y: state.scale)
                            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 1.5, y: 2)
                            .opacity(state.opacity)
                            .position(x: state.point.x - origin.x, y: state.point.y - origin.y)
                    }
                }
            }
        }
    }
}

// MARK: - The hammer on a mended item

/// The blacksmith's own hammer, sparks and ring (`ItemForgeOverlay`), the size of
/// the mended item's cell.
private struct RepairStrikeView: View {
    let strike: RepairStrike

    var body: some View {
        let size = strike.cell.width
        TimelineView(.animation) { context in
            let look = ItemForgeLook.mending(context.date.timeIntervalSince(strike.started), seed: strike.seed)
            ZStack {
                ItemForgeBloom(amount: look.bloom, size: size)
                ItemForgeOverlay(look: look, size: size)
            }
        }
    }
}

// MARK: - Dust

/// A puff where the sold item lay: in fast, then drifting up and thinning out.
private struct FlightPuffView: View {
    let puff: FlightPuff

    private static let width: CGFloat = 96

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(puff.started) / MotionConstants.flightPuffLife
            let rise = CGFloat(min(1, max(0, t / 0.3)))
            let thin = CGFloat(min(1, max(0, (t - 0.3) / 0.7)))
            Image(decorative: "fx-dust-2")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: Self.width)
                .scaleEffect(0.5 + 0.5 * rise + 0.35 * thin)
                .opacity(Double(0.85 * rise * (1 - thin)))
                .offset(y: -6 * thin)
        }
    }
}

// MARK: - "+75"

/// The sum that just landed, over the counter: it rises a little and fades.
private struct WalletGainTagView: View {
    let tag: WalletGainTag

    static let width: CGFloat = 140

    private var text: String {
        tag.amount >= 0 ? "+\(tag.amount.formatted())" : "−\((-tag.amount).formatted())"
    }

    var body: some View {
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(tag.started) / MotionConstants.walletTagLife
            let appear = CGFloat(min(1, max(0, t / 0.12)))
            let leave = CGFloat(min(1, max(0, (t - 0.8) / 0.2)))
            Text(text)
                .font(DarkFantasyTheme.heraldTag)
                .foregroundStyle(DarkFantasyTheme.walletGainInk)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .fixedSize()
                .opacity(Double(appear * (1 - leave)))
                .offset(y: 8 * (1 - appear) - 8 * CGFloat(min(1, max(0, t))))
        }
    }
}

// MARK: - "NEED 320 MORE"

/// The wallet's answer to "you can't pay": a red light behind it and a crimson
/// tag under it that says how much is missing.
private struct WalletRefusalView: View {
    let refusal: WalletRefusal
    let origin: CGPoint

    private var text: String {
        tr("NEED \(refusal.missing.formatted()) MORE", "НУЖНО ЕЩЁ \(refusal.missing.formatted())")
    }

    var body: some View {
        let wallet = refusal.wallet
        TimelineView(.animation) { context in
            let t = context.date.timeIntervalSince(refusal.started) / MotionConstants.walletRefusalLife
            let appear = CGFloat(min(1, max(0, t / 0.08)))
            let leave = CGFloat(min(1, max(0, (t - 0.85) / 0.15)))
            let flash = CGFloat(max(0, 1 - t / 0.25))
            ZStack {
                // the red light behind the wallet, gone in half a second
                Ellipse()
                    .fill(RadialGradient(
                        colors: [DarkFantasyTheme.danger.opacity(0.5), DarkFantasyTheme.danger.opacity(0)],
                        center: .center, startRadius: 0, endRadius: 70
                    ))
                    .frame(width: 180, height: 70)
                    .opacity(Double(flash))
                    .position(x: wallet.midX - origin.x, y: wallet.midY - origin.y)

                tagBody
                    .opacity(Double(appear * (1 - leave)))
                    .offset(y: -8 * (1 - appear) - 4 * leave)
                    .position(
                        x: wallet.minX + tagWidth / 2 - origin.x,
                        y: wallet.maxY + 4 + HeraldMetrics.needTagHeight / 2 - origin.y
                    )
            }
        }
    }

    /// Wide enough for the line; the painted ends never stretch.
    private var tagWidth: CGFloat {
        // 9 pt a character is generous for Oswald 18 in capitals
        max(HeraldMetrics.needTagWidth, CGFloat(text.count) * 9 + 62)
    }

    private var tagBody: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: refusal.currency == .gold ? "icon-gold" : "icon-gems")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
            Text(text)
                .font(DarkFantasyTheme.heraldTag)
                .foregroundStyle(DarkFantasyTheme.itemSlotSaleInk)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .padding(.leading, HeraldMetrics.needTagCapLeading + 2)
        .padding(.trailing, HeraldMetrics.needTagCapTrailing + 4)
        .frame(width: tagWidth, height: HeraldMetrics.needTagHeight)
        .background {
            Image(decorative: "herald-need-tag")
                .resizable(
                    capInsets: EdgeInsets(
                        top: 0, leading: HeraldMetrics.needTagCapLeading,
                        bottom: 0, trailing: HeraldMetrics.needTagCapTrailing
                    ),
                    resizingMode: .stretch
                )
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
        }
    }
}
