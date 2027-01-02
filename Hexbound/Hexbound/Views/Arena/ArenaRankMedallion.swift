import SwiftUI

// Arena header (2026-12-17, prototype "Арена — выбор соперника", artboard
// "Финал"). Replaces the quest strip + four-number rating panel + HP capsule
// that sat stacked above the opponent deck. One airy row, no panel behind it:
//   painted rank crest in a progress ring · rating + rank · quest seal · streak.
// W/L and win rate live in HISTORY and on the leaderboard (tap the crest).

struct ArenaRankMedallion: View {
    let character: Character
    let onOpenLadder: () -> Void

    private static let crestTiers: Set<String> = [
        "bronze", "silver", "gold", "platinum", "diamond", "master", "grandmaster", "challenger"
    ]

    /// Painted crest for a tier key (`ArenaCrests/arena-crest-<key>`), or nil
    /// for a tier the client has no art for yet (falls back to the SF symbol).
    static func crestAsset(forTierKey key: String) -> String? {
        crestTiers.contains(key) ? "arena-crest-\(key)" : nil
    }

    private var rank: PvPRank { character.pvpRank }
    private var progress: PvPRankProgress? { character.pvpRankProgress }
    private var winStreak: Int { max(0, character.pvpCurrentStreak) }

    /// 60 since the living pit (2026-12-24): the stands need the room.
    private let ringSize: CGFloat = 60

    var body: some View {
        HStack(spacing: LayoutConstants.spaceMD) {
            Button(action: onOpenLadder) {
                HStack(spacing: LayoutConstants.spaceMD) {
                    crest
                    VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                        Text("\(character.pvpRating)")
                            .font(DarkFantasyTheme.arenaRating)
                            .foregroundStyle(DarkFantasyTheme.textPrimary)
                            .monospacedDigit()
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                        rankLine
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .accessibilityHint("Opens the leaderboard")

            ActiveQuestBanner(questTypes: ["pvp_wins"], style: .seal)
                .fixedSize()

            if winStreak > 0 {
                streakBadge
            }
        }
        .frame(minHeight: ringSize)
    }

    // MARK: - Pieces

    private var crest: some View {
        ZStack {
            Circle()
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.85))
            Circle()
                .stroke(DarkFantasyTheme.borderMedium.opacity(0.35), lineWidth: 5)
            if let progress {
                Circle()
                    .trim(from: 0, to: max(0.02, min(1, progress.fraction)))
                    .stroke(rank.color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                    .rotationEffect(.degrees(-90))
            }
            if let asset = Self.crestAsset(forTierKey: rank.key) {
                Image(asset)
                    .resizable()
                    .scaledToFit()
                    .padding(LayoutConstants.spaceSM + 2)
            } else {
                GameGlyph(rank.icon)
                    .font(DarkFantasyTheme.iconLarge)
                    .foregroundStyle(rank.color)
            }
        }
        .frame(width: ringSize, height: ringSize)
        .shadow(color: rank.color.opacity(0.35), radius: 14)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 6, y: 3)
        .compositingGroup()
    }

    private var rankLine: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text(rank.label)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(rank.color)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            if let progress {
                Text(tr("· \(progress.ratingToNext) to \(nextShortLabel(progress))", "· ещё \(progress.ratingToNext) до ранга \(nextShortLabel(progress))"))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        // The skull's glow and the crowd run right under this line.
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 5)
    }

    /// Always the full next label ("Silver I", "Gold III"). A bare "I"/"II"
    /// read as truncated text in the header (QA 2026-12-20, B6).
    private func nextShortLabel(_ p: PvPRankProgress) -> String {
        p.next.label
    }

    private var streakBadge: some View {
        VStack(spacing: 0) {
            Image("icon-flame")
                .resizable()
                .scaledToFit()
                .frame(width: 32, height: 32)
            Text("\(winStreak)")
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .monospacedDigit()
        }
        .frame(minWidth: 36)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Win streak \(winStreak)")
    }

    private var accessibilityText: String {
        var text = tr("Rating \(character.pvpRating), \(rank.label)", "Рейтинг \(character.pvpRating), \(rank.label)")
        if let progress {
            text += tr(", \(progress.ratingToNext) to \(progress.next.label)", ", ещё \(progress.ratingToNext) до ранга \(progress.next.label)")
        }
        return text
    }
}
