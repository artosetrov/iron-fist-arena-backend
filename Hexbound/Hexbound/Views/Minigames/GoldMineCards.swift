import SwiftUI

// Gold Mine — the small painted pieces the tunnel's details sheet, the payout card
// and the panels of the living mine share.

// MARK: - Tunnel art

/// The slot's tunnel painting, cropped to fill; desaturated while empty.
struct MineTunnelArt: View {
    let index: Int
    var dimmed: Bool = false

    var body: some View {
        Color.clear
            .overlay(
                Image("mine-slot-\(min(index, 5) + 1)")
                    .resizable()
                    .scaledToFill()
            )
            .clipped()
            .saturation(dimmed ? 0.5 : 1)
            .opacity(dimmed ? 0.75 : 1)
            .accessibilityHidden(true)
    }
}

// MARK: - Rails + cart

/// Tiled iron track (`mine-rail-tile`) with the side-view cart standing on
/// it at `progress` (0 = start of the tunnel, 1 = arrived). The wheels rest
/// on the rail top; a thin gold line marks the stretch already travelled.
struct MineRails: View {
    let progress: Double
    let cart: String
    var cartWidth: CGFloat = 68
    /// Keeps the cart off the card's rounded corners at either end.
    var cartInset: CGFloat = LayoutConstants.spaceSM

    static let emptyCart = "mine-cart-side-empty"
    static let fullCart = "mine-cart-side-full"

    /// `mine-rail-tile` is 24 × 14 pt; its top row is the rail top.
    static let trackHeight: CGFloat = 14
    /// Height ÷ width of the taller cart (`mine-cart-side-full`, 360 × 325 px
    /// @3x: ore heaped over the rim). Both carts share the width, wheels at
    /// the bottom edge, so either one stands on the same line.
    private static let cartAspect: CGFloat = 325.0 / 360.0
    /// The wheels overlap the rail top by this much, so they rest on it.
    private static let wheelSink: CGFloat = 1

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let p = CGFloat(min(max(progress, 0), 1))
            let travel = max(width - cartWidth - cartInset * 2, 0)
            VStack(alignment: .leading, spacing: -Self.wheelSink) {
                Image(cart)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: cartWidth)
                    .offset(x: cartInset + travel * p)
                    .zIndex(1)
                track(width: width, travelled: cartInset + travel * p + cartWidth / 2)
            }
            .frame(width: width, height: geo.size.height, alignment: .bottomLeading)
        }
        .frame(height: cartWidth * Self.cartAspect + Self.trackHeight - Self.wheelSink)
        // The cart's position follows the clock; never animate it (no sliding).
        .transaction { $0.animation = nil }
        .accessibilityHidden(true)
    }

    private func track(width: CGFloat, travelled: CGFloat) -> some View {
        Image("mine-rail-tile")
            .resizable(resizingMode: .tile)
            .frame(width: width, height: Self.trackHeight)
            .overlay(alignment: .topLeading) {
                Rectangle()
                    .fill(DarkFantasyTheme.gold.opacity(0.85))
                    .frame(width: max(travelled, 0), height: 2)
            }
    }
}

// MARK: - Icon

/// Asset icon at a fixed size (never an SF Symbol on this screen).
struct MineIcon: View {
    let name: String
    let size: CGFloat

    var body: some View {
        Image(name)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .accessibilityHidden(true)
    }
}
