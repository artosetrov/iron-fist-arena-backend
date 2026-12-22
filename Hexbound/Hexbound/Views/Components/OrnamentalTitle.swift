import SwiftUI

// MARK: - Ornamental Screen Title
// Reusable centered title with scrollwork divider and optional subtitle.
// Used across: Shop, Arena, Dungeon, Hero, Inventory, Settings, Leaderboard screens.
//
// Usage:
//   OrnamentalTitle("SHOP")
//   OrnamentalTitle("ARENA", subtitle: "Prove your worth")
//   OrnamentalTitle("BESTIARY", accentColor: DarkFantasyTheme.purple)

struct OrnamentalTitle: View {
    let title: String
    var subtitle: String? = nil
    var accentColor: Color = DarkFantasyTheme.gold
    var titleSize: CGFloat = LayoutConstants.textScreen
    var showDivider: Bool = true

    init(_ title: String, subtitle: String? = nil, accentColor: Color = DarkFantasyTheme.gold, titleSize: CGFloat = LayoutConstants.textScreen, showDivider: Bool = true) {
        self.title = title
        self.subtitle = subtitle
        self.accentColor = accentColor
        self.titleSize = titleSize
        self.showDivider = showDivider
    }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            // Title text
            Text(title)
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .tracking(0.5)
                .textCase(nil) // Pirata One: title case, never capitals (2026-12-21)
                .shadow(color: accentColor.opacity(0.2), radius: 8)

            // Scrollwork divider
            if showDivider {
                ScrollworkDivider(
                    color: accentColor.opacity(0.4),
                    accentColor: accentColor
                )
                .frame(width: min(titleWidth, 240))
            }

            // Subtitle
            if let subtitle = subtitle {
                Text(subtitle)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
            }
        }
        .padding(.vertical, LayoutConstants.spaceXS)
    }

    /// Approximate title width for divider sizing
    private var titleWidth: CGFloat {
        CGFloat(title.count) * titleSize * 0.55
    }
}

// MARK: - Inline Ornamental Section Header
// Smaller version for section headers within screens (e.g. "EQUIPMENT", "STATS")

struct OrnamentalSectionHeader: View {
    let title: String
    var accentColor: Color = DarkFantasyTheme.gold

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            // Left line
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [.clear, accentColor.opacity(0.3)],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1)

            // Diamond + title + diamond
            HStack(spacing: LayoutConstants.spaceXS) {
                Rectangle()
                    .fill(accentColor.opacity(0.5))
                    .frame(width: 4, height: 4)
                    .rotationEffect(.degrees(45))

                // One line, never broken mid-word ("ADVENTURER'S BUNDL / ES").
                // No scale factor: text stays at the 16pt floor.
                Text(title)
                    // Pirata in title case, like every heading (audit 2026-12-22:
                    // it was tracked Inter capitals).
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(accentColor)
                    .tracking(0.5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Rectangle()
                    .fill(accentColor.opacity(0.5))
                    .frame(width: 4, height: 4)
                    .rotationEffect(.degrees(45))
            }
            // The flexible side lines give way first; the title keeps its width.
            .layoutPriority(1)

            // Right line
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [accentColor.opacity(0.3), .clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                )
                .frame(height: 1)
        }
    }
}

#Preview {
    ZStack {
        DarkFantasyTheme.bgPrimary.ignoresSafeArea()
        VStack(spacing: LayoutConstants.spaceLG) {
            OrnamentalTitle("SHOP", subtitle: "Equip yourself for battle")
            OrnamentalTitle("ARENA", accentColor: DarkFantasyTheme.stamina)
            OrnamentalSectionHeader(title: "Equipment")
            OrnamentalSectionHeader(title: "Stats", accentColor: DarkFantasyTheme.purple)
        }
        .padding()
    }
}
