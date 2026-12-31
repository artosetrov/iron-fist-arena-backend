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
    /// Forged panel with tier progress: Hero STATUS and another player's profile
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

    init(
        _ layout: PvPStatsLayout,
        data: any PvPStatsProvider,
        leaderboardRank: Int? = nil
    ) {
        self.layout = layout
        self.data = data
        self.leaderboardRank = leaderboardRank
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
            GameGlyph(data.pvpRank.icon)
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

            compactStat(label: tr("Record", "Счёт")) {
                HStack(spacing: 2) {
                    Text("\(data.pvpWins)").foregroundStyle(DarkFantasyTheme.success)
                    Text("–").foregroundStyle(DarkFantasyTheme.textTertiary)
                    Text("\(data.pvpLosses)").foregroundStyle(DarkFantasyTheme.textDanger)
                }
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
            }

            compactStat(label: tr("Wins", "Победы")) {
                if data.pvpWins + data.pvpLosses == 0 {
                    Text("—").font(DarkFantasyTheme.numeral).foregroundStyle(DarkFantasyTheme.textTertiary)
                } else {
                    Text("\(data.pvpWinRate)%")
                        .font(DarkFantasyTheme.numeral)
                        .foregroundStyle(data.pvpWinRateColor)
                        .monospacedDigit()
                }
            }

            compactStat(label: tr("Streak", "Серия")) {
                streakBadge
            }

            if let rank = leaderboardRank {
                compactStat(label: tr("Place", "Место")) {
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

    // MARK: - Full Layout (Hero STATUS / another player's profile)

    /// Where a hero stands in the arena: the tier's crest, the tier and any
    /// streak, the rating, the bar to the next tier, wins / losses / win rate.
    private var fullLayout: some View {
        let rank = data.pvpRank
        let streak = data.pvpCurrentStreak

        return VStack(spacing: 14) {
            HStack(spacing: LayoutConstants.spaceMD) {
                if let crest = ArenaRankMedallion.crestAsset(forTierKey: rank.key) {
                    Image(decorative: crest)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: 84, height: 90)
                }
                VStack(alignment: .leading, spacing: 2) {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Text(rank.label)
                            .font(DarkFantasyTheme.statArenaTier)
                            .tracking(0.5)
                            .foregroundStyle(DarkFantasyTheme.statTierInk)
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        if streak != 0 {
                            ForgedTag(
                                text: streak > 0 ? tr("↑\(streak) STREAK", "↑\(streak) СЕРИЯ") : tr("↓\(-streak) STREAK", "↓\(-streak) СЕРИЯ"),
                                ink: streak > 0 ? DarkFantasyTheme.statWinInk : DarkFantasyTheme.statLossInk,
                                height: 24
                            )
                        }
                    }
                    Text(data.pvpRating.formatted())
                        .font(DarkFantasyTheme.statArenaRating)
                        .foregroundStyle(DarkFantasyTheme.ladderName)
                        .monospacedDigit()
                    Text(tr("rating", "рейтинг"))
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.ladderSub)
                }
                Spacer(minLength: 0)
            }
            .accessibilityElement(children: .combine)

            if let progress = data.pvpRankProgress {
                VStack(spacing: 4) {
                    ForgedProgressBar(fraction: progress.fraction, height: 26)
                    HStack(spacing: 6) {
                        Text(rank.label)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.statTierInk)
                        Spacer(minLength: 0)
                        if let next = ArenaRankMedallion.crestAsset(forTierKey: progress.next.key) {
                            Image(decorative: next)
                                .resizable()
                                .interpolation(.high)
                                .scaledToFit()
                                .frame(width: 22, height: 23)
                        }
                        Text(tr("\(progress.next.label) · \(progress.ratingToNext) to go", "\(progress.next.label) · ещё \(progress.ratingToNext)"))
                            .font(DarkFantasyTheme.statPlateEffect)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(progress.ratingToNext) rating to \(progress.next.label)"))
            }

            HStack(spacing: LayoutConstants.spaceSM) {
                fullPlaque(icon: "icon-wins", value: "\(data.pvpWins)", word: tr("wins", "побед"), ink: DarkFantasyTheme.statWinInk)
                fullPlaque(icon: "icon-losses", value: "\(data.pvpLosses)", word: tr("losses", "поражений"), ink: DarkFantasyTheme.statLossInk)
                fullPlaque(icon: "icon-fights", value: "\(data.pvpWinRate)%", word: tr("win rate", "побед"), ink: DarkFantasyTheme.goldBright)
            }
        }
        .padding(18)
        .forgedPanel()
    }

    private func fullPlaque(icon: String, value: String, word: String, ink: Color) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 24, height: 24)
            VStack(alignment: .leading, spacing: 0) {
                Text(value)
                    .font(DarkFantasyTheme.statPlaqueValue)
                    .foregroundStyle(ink)
                    .monospacedDigit()
                Text(word)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.ladderSub)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            Spacer(minLength: 0)
        }
        // Clear of the panel's rim and rivets (the words sat on the bottom rim).
        // 10 / 24 / 4: at 14 / 30 / 8 a third of a 402 pt screen read
        // "los…" and "win…" (audit 2026-12-22).
        .padding(.horizontal, 10)
        .padding(.vertical, 12)
        .frame(maxWidth: .infinity)
        .frame(minHeight: 72)
        .forgedPanel(small: true)
        .accessibilityElement(children: .combine)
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
    private var streakBadge: some View {
        let streak = data.pvpCurrentStreak
        if streak == 0 {
            Text("—")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiary)
        } else {
            let isWin = streak > 0
            let count = abs(streak)
            let side: CGFloat = count >= 5 ? 18 : 14

            HStack(spacing: 2) {
                if isWin {
                    Image("fx-fire-flame")
                        .resizable().scaledToFit()
                        .frame(width: side, height: side)
                        .accessibilityHidden(true)
                } else {
                    GameGlyph("arrow.down")
                        .font(DarkFantasyTheme.caption.bold())
                }
                Text(isWin ? "\(count)W" : "\(count)L")
                    .font(DarkFantasyTheme.numeral)
                    .monospacedDigit()
            }
            .foregroundStyle(isWin ? DarkFantasyTheme.success : DarkFantasyTheme.danger)
        }
    }
}
