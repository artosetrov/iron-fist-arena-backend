import SwiftUI

/// Unified stat points indicator used across all screens.
///
/// Styles:
/// - `.banner` — Full-width green-bordered banner with star icon (HeroDetailView stats tab)
/// - `.pill` — Compact WidgetPill style for cards (HeroIntegratedCard, UnifiedHeroWidget)
/// - `.reward` — Inline reward row for modals (LevelUpModal)
struct StatPointsBadge: View {
    let points: Int

    /// Display style preset.
    var style: BadgeStyle = .banner

    /// Interactive action (pill style only).
    var onTap: (() -> Void)? = nil

    enum BadgeStyle {
        case banner   // Full-width green banner (character detail / stats tab)
        case pill     // Compact WidgetPill (hero card / widget)
        case reward   // Reward row for modals
    }

    var body: some View {
        switch style {
        case .banner:
            bannerLayout
        case .pill:
            WidgetPill(
                icon: "star.fill",
                text: tr("+\(points) Stats", "+\(points) очков"),
                style: .stat,
                isInteractive: onTap != nil,
                action: onTap
            )
        case .reward:
            rewardLayout
        }
    }

    // MARK: - Banner Layout (full-width, gold border)

    private var bannerLayout: some View {
        // The forged well, lit gold (audit 2026-12-22: it was a flat rounded
        // rectangle with a 1 pt stroke and an SF star).
        HStack(spacing: LayoutConstants.spaceSM) {
            Image("reward-level-up")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                .accessibilityHidden(true)
            Text(tr("Stat Points: \(points)", "Очки характеристик: \(points)"))
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)
        }
        .frame(maxWidth: .infinity)
        .frame(height: 48)
        .forgedWell(tint: DarkFantasyTheme.gold)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stat Points available: \(points)")
    }

    // MARK: - Reward Layout (inline row for modals)

    private var rewardLayout: some View {
        HStack {
            GameGlyph("star.fill")
                .font(.system(size: LayoutConstants.textCard))
                .foregroundStyle(DarkFantasyTheme.goldBright)
            Text(tr("Stat Points", "Очки характеристик"))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer()
            Text("+\(points)")
                .font(DarkFantasyTheme.buttonLabel.bold())
                .foregroundStyle(DarkFantasyTheme.goldBright)
        }
        .accessibilityLabel("Stat Points reward: plus \(points)")
    }
}

// MARK: - Preview

#if DEBUG
#Preview {
    VStack(spacing: LayoutConstants.spaceLG) {
        StatPointsBadge(points: 5, style: .banner)
            .padding(.horizontal, LayoutConstants.spaceMD)
        StatPointsBadge(points: 3, style: .pill, onTap: {})
        StatPointsBadge(points: 2, style: .reward)
            .padding(.horizontal, LayoutConstants.spaceMD)
    }
    .padding()
    .background(DarkFantasyTheme.bgPrimary)
}
#endif
