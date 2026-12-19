import SwiftUI

/// Unified currency display used across all screens.
///
/// Sizes:
/// - `.standard` — Large icons (36px) + large text (28px) — shop header, GET CURRENCY balance
/// - `.compact` — Small icons (14px) + small text — UnifiedHeroWidget, inventory header
/// - `.mini` — Small icons (16px) + uiLabel text — price tags on shop cards, item detail prices, reward rows
///
/// Currency type:
/// - `.both` (default) — Shows gold and optionally gems
/// - `.gold` — Shows only gold amount
/// - `.gems` — Shows only gems amount
///
/// The screen's wallet — the balance the hero pays from — is marked `.wallet()`:
/// coins of a sale fly into it, a purchase's coins leave it, and it answers when
/// the hero can't pay (`WalletCounter`, `CurrencyFlightCenter`). One per screen.
struct CurrencyDisplay: View {
    let gold: Int
    var gems: Int? = nil
    var showAddButton: Bool = false
    var onAdd: (() -> Void)? = nil

    /// Display size preset.
    var size: DisplaySize = .standard

    /// Whether to show gems (overrides default behavior).
    var showGems: Bool = true

    /// Which currency to display. Defaults to `.both`.
    var currencyType: CurrencyType = .both

    /// Whether to use animated tick-up text. Defaults to true.
    var animated: Bool = true

    /// Override text color for all currencies (e.g. textOnGold inside gold buttons).
    var textColorOverride: Color? = nil

    /// This display is the screen's wallet. Set with `.wallet()`.
    var isWallet: Bool = false

    /// Marks this display as the screen's wallet: flying coins land on it, the
    /// counter catches up coin by coin, and it shakes when the hero can't pay.
    func wallet() -> CurrencyDisplay {
        var copy = self
        copy.isWallet = true
        return copy
    }

    enum CurrencyType {
        case both   // Gold + gems (default)
        case gold   // Only gold
        case gems   // Only gems
    }

    enum DisplaySize {
        case standard  // Large icons + text (shop, inventory)
        case widget    // Medium icons + text (UnifiedHeroWidget)
        case compact   // Small inline (widget, header)
        case mini      // Tiny price tags (shop cards, item detail)

        var iconSize: CGFloat {
            switch self {
            case .standard: 36
            case .widget: 18
            case .compact: 14
            case .mini: 16
            }
        }

        var font: Font {
            switch self {
            case .standard: DarkFantasyTheme.title
            case .widget: DarkFantasyTheme.body.bold()
            case .compact: DarkFantasyTheme.body
            case .mini: DarkFantasyTheme.body
            }
        }

        var spacing: CGFloat {
            switch self {
            case .standard: LayoutConstants.spaceXS
            case .widget: LayoutConstants.space2XS
            case .compact: LayoutConstants.space2XS
            case .mini: LayoutConstants.spaceXS
            }
        }

        var groupSpacing: CGFloat {
            switch self {
            case .standard: LayoutConstants.spaceMD
            case .widget: LayoutConstants.spaceSM
            case .compact: LayoutConstants.spaceMS
            case .mini: LayoutConstants.spaceSM
            }
        }

        var goldColor: Color {
            switch self {
            case .standard: DarkFantasyTheme.goldBright
            case .widget: DarkFantasyTheme.textGold
            case .compact: DarkFantasyTheme.textGold
            case .mini: DarkFantasyTheme.goldBright
            }
        }

        var gemsColor: Color {
            switch self {
            case .standard: DarkFantasyTheme.cyan
            case .widget: DarkFantasyTheme.cyan
            case .compact: DarkFantasyTheme.cyan
            case .mini: DarkFantasyTheme.cyan
            }
        }
    }

    // MARK: - Body

    var body: some View {
        HStack(spacing: size.groupSpacing) {
            // Gold
            if currencyType == .both || currencyType == .gold {
                currencyItem(
                    icon: "icon-gold",
                    value: gold,
                    color: textColorOverride ?? size.goldColor,
                    label: "Gold",
                    currency: .gold
                )
            }

            // Gems
            if currencyType == .gems || (currencyType == .both && showGems) {
                let gemsValue = gems ?? 0
                if currencyType == .gems || gemsValue > 0 {
                    currencyItem(
                        icon: "icon-gems",
                        value: gemsValue,
                        color: textColorOverride ?? size.gemsColor,
                        label: "Gems",
                        currency: .gems
                    )
                }
            }

            if showAddButton {
                Button {
                    onAdd?()
                } label: {
                    Image(systemName: "plus.circle.fill")
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.gold)
                }
                .buttonStyle(.plain)
                .contentShape(Circle())
                .accessibilityLabel("Buy currency")
            }
        }
    }

    // MARK: - Currency Item

    @ViewBuilder
    private func currencyItem(icon: String, value: Int, color: Color, label: String, currency: FlightCurrency) -> some View {
        if isWallet {
            WalletCounter(
                currency: currency,
                icon: icon,
                value: value,
                color: color,
                iconSize: size.iconSize,
                font: size.font,
                spacing: size.spacing,
                label: label
            )
        } else {
            HStack(spacing: size.spacing) {
                Image(icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size.iconSize, height: size.iconSize)
                if animated {
                    NumberTickUpText(
                        value: value,
                        color: color,
                        font: size.font
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                } else {
                    Text("\(value)")
                        .font(size.font)
                        .foregroundStyle(color)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
            .accessibilityLabel("\(label): \(value)")
        }
    }
}
