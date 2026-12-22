import SwiftUI

// MARK: - PvP Stats Data Protocol

/// Unified data source for PvP stats widget.
/// Both `Character` and `OpponentProfile` conform to this.
protocol PvPStatsProvider {
    var pvpRating: Int { get }
    var pvpWins: Int { get }
    var pvpLosses: Int { get }
    var pvpWinStreak: Int? { get }
    var pvpLossStreak: Int? { get }
}

extension PvPStatsProvider {
    var pvpTotalGames: Int { pvpWins + pvpLosses }

    var pvpWinRate: Int {
        guard pvpTotalGames > 0 else { return 0 }
        return Int(round(Double(pvpWins) / Double(pvpTotalGames) * 100))
    }

    /// Positive = win streak, negative = loss streak, 0 = none
    var pvpCurrentStreak: Int {
        let winS = pvpWinStreak ?? 0
        let lossS = pvpLossStreak ?? 0
        if winS > 0 { return winS }
        if lossS > 0 { return -lossS }
        return 0
    }

    var pvpRank: PvPRank {
        PvPLadder.current.rank(for: pvpRating)
    }

    var pvpRankColor: Color {
        pvpRank.color
    }

    /// Progress toward the next division or tier, or `nil` at the top of the
    /// ladder. Thresholds come from the server ladder, not from this file.
    var pvpRankProgress: PvPRankProgress? {
        PvPLadder.current.progress(for: pvpRating)
    }

    var pvpWinRateColor: Color {
        let rate = pvpWinRate
        if rate >= 60 { return DarkFantasyTheme.success }
        if rate >= 45 { return DarkFantasyTheme.gold }
        return DarkFantasyTheme.danger
    }
}

// MARK: - Layout Mode

enum PvPStatsLayout {
    /// Single-row compact bar for Arena lobby
    case compact
    /// Card with tier progress for Hero Profile / Character Profile
    case full
}

// MARK: - PvPStatsWidget

/// Unified PvP stats widget used across Arena, Hero Profile, and Character Profile.
/// Single source of truth for PvP stat display.
struct PvPStatsWidget: View {
    let data: any PvPStatsProvider
    let layout: PvPStatsLayout
    /// Leaderboard position (nil if unknown, e.g. for opponents)
    let leaderboardRank: Int?
    let totalPlayers: Int?

    init(
        _ layout: PvPStatsLayout,
        data: any PvPStatsProvider,
        leaderboardRank: Int? = nil,
        totalPlayers: Int? = nil
    ) {
        self.layout = layout
        self.data = data
        self.leaderboardRank = leaderboardRank
        self.totalPlayers = totalPlayers
    }

    var body: some View {
        switch layout {
        case .compact:
            compactLayout
        case .full:
            fullLayout
        }
    }

    // MARK: - Compact Layout (Arena)

    /// The rank's painted shield when one exists, else its symbol.
    @ViewBuilder
    private var rankEmblem: some View {
        let asset = "achievement-rank-\(data.pvpRank.key)"
        if UIImage(named: asset) != nil {
            Image(asset).resizable().scaledToFit()
        } else {
            Image(systemName: data.pvpRank.icon)
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(data.pvpRankColor)
        }
    }

    /// The arena bar as a forged strip (Art, 2026-12-21: "ужасный блок"): the
    /// rank's shield and the rating big on the left, then record, win rate and
    /// streak on forged studs, labels in Pirata, numbers in Oswald.
    private var compactLayout: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: LayoutConstants.spaceXS) {
                rankEmblem
                    .frame(width: 40, height: 44)
                    .shadow(color: data.pvpRankColor.opacity(0.5), radius: 6)
                VStack(alignment: .leading, spacing: -2) {
                    Text("\(data.pvpRating)")
                        .font(DarkFantasyTheme.numeralHuge)
                        .foregroundStyle(data.pvpRankColor)
                        .monospacedDigit()
                        // One line at its own width: squeezed by the stats it
                        // broke into a column, "9 / 3 / 6" (Art, 2026-12-22).
                        .lineLimit(1)
                        .fixedSize()
                        .contentTransition(.numericText())
                        // One line, always: squeezed by the stat studs it broke
                        // "936" into 9 / 3 / 6 (audit 2026-12-22).
                        .lineLimit(1)
                        .fixedSize()
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
                    Text(data.pvpRank.label)
                        .font(DarkFantasyTheme.buttonLabelCompact)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .fixedSize()
                }
            }
            .layoutPriority(1)

            compactDivider

            compactStat(label: "Record") {
                HStack(spacing: 2) {
                    Text("\(data.pvpWins)").foregroundStyle(DarkFantasyTheme.success)
                    Text("–").foregroundStyle(DarkFantasyTheme.textTertiary)
                    Text("\(data.pvpLosses)").foregroundStyle(DarkFantasyTheme.textDanger)
                }
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
            }

            compactStat(label: "Wins") {
                if data.pvpWins + data.pvpLosses == 0 {
                    Text("—").font(DarkFantasyTheme.numeral).foregroundStyle(DarkFantasyTheme.textTertiary)
                } else {
                    Text("\(data.pvpWinRate)%")
                        .font(DarkFantasyTheme.numeral)
                        .foregroundStyle(data.pvpWinRateColor)
                        .monospacedDigit()
                }
            }

            compactStat(label: "Streak") {
                streakBadge(compact: true)
            }

            if let rank = leaderboardRank {
                compactStat(label: "Place") {
                    Text("#\(rank)")
                        .font(DarkFantasyTheme.numeral)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .monospacedDigit()
                }
            }
        }
        .padding(.vertical, LayoutConstants.spaceMS)
        .padding(.horizontal, LayoutConstants.spaceMD)
        .forgedWell(tint: data.pvpRankColor)
    }

    // MARK: - Full Layout (Hero/Character Profile)

    private var fullLayout: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            // Header: PVP STATS + Tier badge + Rank
            HStack {
                Text("PvP")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)

                // Tier badge
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image(systemName: data.pvpRank.icon)
                        .font(DarkFantasyTheme.body.weight(.semibold))
                    Text(data.pvpRank.label)
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .fontWeight(.semibold)
                }
                .foregroundStyle(data.pvpRankColor)
                .padding(.horizontal, LayoutConstants.spaceSM)
                .padding(.vertical, LayoutConstants.space2XS)
                .background(
                    Capsule()
                        .fill(data.pvpRankColor.opacity(0.1))
                )

                Spacer()

                // Leaderboard rank
                if let rank = leaderboardRank {
                    HStack(spacing: LayoutConstants.space2XS) {
                        Text("#\(rank)")
                            .font(DarkFantasyTheme.body)
                            .fontWeight(.semibold)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                        if let total = totalPlayers {
                            Text("/ \(total)")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textTertiary)
                        }
                    }
                }
            }

            // Rating — hero number with tier progress
            VStack(spacing: LayoutConstants.spaceSM) {
                // Rating value
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS) {
                    Spacer()
                    Text("\(data.pvpRating)")
                        .font(DarkFantasyTheme.cinematicTitle)
                        .foregroundStyle(data.pvpRankColor)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                        .shadow(color: data.pvpRankColor.opacity(0.3), radius: 12, y: 0)
                    Spacer()
                }

                // Tier progress bar
                tierProgressBar
            }
            .padding(.vertical, LayoutConstants.spaceXS)

            // Stats grid: Record | Win Rate | Streak
            HStack(spacing: 1) {
                fullStatCell(
                    label: "Record",
                    content: {
                        HStack(spacing: LayoutConstants.space2XS) {
                            Text("\(data.pvpWins)")
                                .foregroundStyle(DarkFantasyTheme.success)
                            Text("/")
                                .foregroundStyle(DarkFantasyTheme.textTertiary)
                            Text("\(data.pvpLosses)")
                                .foregroundStyle(DarkFantasyTheme.danger)
                        }
                        .font(DarkFantasyTheme.body)
                    },
                    subtitle: "\(data.pvpTotalGames) games"
                )

                fullStatCell(
                    label: "Win Rate",
                    content: {
                        Text("\(data.pvpWinRate)%")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(data.pvpWinRateColor)
                    },
                    winRateBar: true
                )

                fullStatCell(
                    label: "Streak",
                    content: {
                        streakBadge(compact: false)
                    }
                )
            }
            .background(DarkFantasyTheme.bgAbyss.opacity(0.3))
            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
        }
        .padding(LayoutConstants.cardPadding)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.bgTertiary,
                glowIntensity: 0.4,
                cornerRadius: LayoutConstants.panelRadius
            )
        )
        .surfaceLighting(cornerRadius: LayoutConstants.panelRadius, topHighlight: 0.06, bottomShadow: 0.10)
        .innerBorder(cornerRadius: LayoutConstants.panelRadius - 2, inset: 2, color: DarkFantasyTheme.borderMedium.opacity(0.15))
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.panelRadius)
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
        .cornerBrackets(color: data.pvpRankColor.opacity(0.3), length: 12, thickness: 1.5)
        .compositingGroup()
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.3), radius: 2, y: 1)
    }

    // MARK: - Subcomponents

    @ViewBuilder
    private func compactStat<Content: View>(label: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(spacing: 2) {
            content()
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(height: 26)
                .frame(maxWidth: .infinity)
                .background(ForgedPlate(family: .smoke))
            Text(label)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .frame(maxWidth: .infinity)
    }

    private var compactDivider: some View {
        LinearGradient(colors: [.clear, DarkFantasyTheme.gold.opacity(0.5), .clear], startPoint: .top, endPoint: .bottom)
            .frame(width: 1.5, height: 44)
    }

    @ViewBuilder
    private func fullStatCell<Content: View>(
        label: String,
        @ViewBuilder content: () -> Content,
        subtitle: String? = nil,
        winRateBar: Bool = false
    ) -> some View {
        VStack(spacing: LayoutConstants.space2XS) {
            Text(label)
                .font(DarkFantasyTheme.body.weight(.semibold))
                .foregroundStyle(DarkFantasyTheme.textTertiary)
                .tracking(1.5)

            content()
                .monospacedDigit()
                .contentTransition(.numericText())

            if let subtitle {
                Text(subtitle)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
            }

            if winRateBar {
                // Mini win rate bar
                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                            .fill(DarkFantasyTheme.textPrimary.opacity(0.04))
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                            .fill(data.pvpWinRateColor)
                            .frame(width: geo.size.width * CGFloat(data.pvpWinRate) / 100)
                    }
                }
                .frame(height: 3)
                .padding(.horizontal, LayoutConstants.spaceSM)
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, LayoutConstants.spaceMS)
        .background(DarkFantasyTheme.bgPrimary.opacity(0.6))
    }

    @ViewBuilder
    private func streakBadge(compact: Bool) -> some View {
        let streak = data.pvpCurrentStreak
        if streak == 0 {
            Text("—")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
        } else {
            let isWin = streak > 0
            let abs = abs(streak)
            let color = isWin ? DarkFantasyTheme.success : DarkFantasyTheme.danger
            let isHot = abs >= 5

            HStack(spacing: 2) {
                if isWin {
                    Image("fx-fire-flame")
                        .resizable().scaledToFit()
                        .frame(width: isHot ? 18 : 14, height: isHot ? 18 : 14)
                        .accessibilityHidden(true)
                } else {
                    Image(systemName: "arrow.down")
                        .font(DarkFantasyTheme.caption.bold())
                }
                Text(isWin ? "\(abs)W" : "\(abs)L")
                    .font(DarkFantasyTheme.numeral)
                    .monospacedDigit()
            }
            .foregroundStyle(color)
            .padding(.horizontal, compact ? 0 : LayoutConstants.spaceXS + 2)
            .padding(.vertical, compact ? 0 : 2)
            .background(
                Group {
                    if !compact {
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                            .fill(color.opacity(0.1))
                    }
                }
            )
        }
    }

    @ViewBuilder
    private var tierProgressBar: some View {
        // `PvPRank.allCases` went away with the client-side ladder: the next
        // promotion is a division away as often as it is a tier away, and only
        // the server knows where either boundary sits.
        if let progress = data.pvpRankProgress {
            let nextColor = progress.next.color

            VStack(spacing: LayoutConstants.space2XS) {
                HStack {
                    Text(progress.current.label)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                    Spacer()
                    Text("\(progress.next.label) \(progress.rangeEnd)")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(nextColor.opacity(0.6))
                }

                GeometryReader { geo in
                    ZStack(alignment: .leading) {
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                            .fill(DarkFantasyTheme.textPrimary.opacity(0.04))
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                            .fill(
                                LinearGradient(
                                    colors: [data.pvpRankColor.opacity(0.6), nextColor],
                                    startPoint: .leading,
                                    endPoint: .trailing
                                )
                            )
                            .frame(width: geo.size.width * progress.fraction)
                    }
                }
                .frame(height: 3)
            }
        }
    }
}
