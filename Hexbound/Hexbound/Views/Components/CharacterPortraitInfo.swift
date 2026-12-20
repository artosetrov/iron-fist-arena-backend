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

            Text(isMaxLevel ? "MAX LEVEL" : "XP \(experience) / \(xpNeeded)")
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
// Slot content shown below the class tag in the portrait area of
// `IntegratedCharacterCard` when the character has PvP rank+rating data (opponent).
// Occupies the same vertical slot as XP info, so Hero and Opponent cards remain
// structurally identical.
//
// Built from semantic DS tokens only — no inline hex values, no inline capsules
// with manual fill + stroke. Uses `DarkFantasyTheme.caption` / `.body` text styles
// so it stays in lockstep with the design system.

@MainActor
struct CharacterPortraitRankInfo: View {
    let rank: PvPRank
    let rating: Int

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            rankPill
            ratingPill
            Spacer(minLength: 0)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(rank.label) rank, \(rating) rating")
    }

    private var rankPill: some View {
        HStack(spacing: LayoutConstants.space2XS) {
            Image(systemName: rank.icon)
                .font(DarkFantasyTheme.caption.weight(.semibold))
                .foregroundStyle(rank.color)
            Text(rank.label)
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(rank.color)
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
        .padding(.vertical, LayoutConstants.space2XS)
        .background(
            Capsule()
                .fill(rank.color.opacity(0.15))
                .overlay(
                    Capsule().stroke(rank.color.opacity(0.35), lineWidth: 1)
                )
        )
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 2, y: 1)
    }

    private var ratingPill: some View {
        HStack(spacing: LayoutConstants.space2XS) {
            Image("icon-pvp-rating")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconXS, height: LayoutConstants.iconXS)
                .foregroundStyle(DarkFantasyTheme.gold)
            Text("\(rating)")
                .font(DarkFantasyTheme.caption)
                .foregroundStyle(DarkFantasyTheme.gold)
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
        .padding(.vertical, LayoutConstants.space2XS)
        .background(
            Capsule()
                .fill(DarkFantasyTheme.gold.opacity(0.15))
                .overlay(
                    Capsule().stroke(DarkFantasyTheme.gold.opacity(0.35), lineWidth: 1)
                )
        )
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 2, y: 1)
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
