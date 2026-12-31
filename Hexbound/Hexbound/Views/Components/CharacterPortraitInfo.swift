import SwiftUI

// MARK: - CharacterPortraitXPInfo
//
// Slot content shown below the class tag in the portrait area of
// `IntegratedCharacterCard` when the character has XP data (own hero).
// Mirrors the layout that was previously inlined in `HeroIntegratedCard`.
//
// Reusability: extracted so both hero cards and any future portrait-style
// surface can share one XP progress presentation.

@MainActor
struct CharacterPortraitXPInfo: View {
    let experience: Int
    let xpNeeded: Int
    let xpPercentage: Double
    /// At the level cap there is no next level: the bar is full and reads
    /// MAX LEVEL instead of "XP 408 / 6,360" (QA 2026-12-20, B45).
    var isMaxLevel: Bool = false

    var body: some View {
        // The kit's forged bar, the XP count under it (the hero stands in his
        // frame now, so this sits under the name ribbon, not over the avatar).
        VStack(spacing: LayoutConstants.space2XS) {
            ForgedProgressBar(
                fraction: isMaxLevel ? 1 : xpPercentage,
                height: LayoutConstants.heroFrameXpBar,
                tint: DarkFantasyTheme.xpRing
            )
            .animation(.easeInOut(duration: MotionConstants.reward), value: xpPercentage)

            Text(isMaxLevel ? tr("MAX LEVEL", "МАКС. УРОВЕНЬ") : tr("XP \(experience) / \(xpNeeded)", "Опыт \(experience) / \(xpNeeded)"))
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel(isMaxLevel ? "Maximum level" : "Experience \(experience) of \(xpNeeded)")
    }
}

// MARK: - CharacterPortraitRankInfo
//
// Under another player's name on his profile: his tier's painted crest, the tier
// and the rating (2026-12-24: the two tinted capsules read as a template).

@MainActor
struct CharacterPortraitRankInfo: View {
    let rank: PvPRank
    let rating: Int

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            if let crest = ArenaRankMedallion.crestAsset(forTierKey: rank.key) {
                Image(decorative: crest)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 26, height: 28)
            }
            Text(rank.label)
                .font(DarkFantasyTheme.heroRibbonName)
                .foregroundStyle(DarkFantasyTheme.statTierInk)
            Text(rating.formatted())
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .monospacedDigit()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(rank.label) rank, \(rating) rating")
    }
}

// MARK: - EmptyPortraitInfo
//
// Placeholder for call sites that want no extra info under the class tag.
// Keeps the portrait layout balanced (same bottom padding as XP/Rank variants).

@MainActor
struct EmptyPortraitInfo: View {
    var body: some View {
        Color.clear
            .frame(height: 1)
            .accessibilityHidden(true)
    }
}
