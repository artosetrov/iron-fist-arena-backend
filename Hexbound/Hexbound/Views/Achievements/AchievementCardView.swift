import SwiftUI

struct AchievementCardView: View {
    let achievement: Achievement
    let onClaim: () -> Void

    @State private var showClaimBurst = false

    // MARK: - Accent color based on state

    private var accentColor: Color {
        if achievement.rewardClaimed { return DarkFantasyTheme.success }
        if achievement.canClaim { return DarkFantasyTheme.gold }
        return DarkFantasyTheme.borderMedium
    }

    // A forged row (Art, 2026-12-21: "сделай кастомный интерфейс"): the badge
    // on a round forged stud, the name in Pirata, the count set in the forged
    // bar itself (it used to wrap: "999/1,\n500"), the reward on a tag, and
    // the claim on a gold plate. Done rows go quiet with a seal.
    var body: some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceMS) {
            categoryIconView
                .frame(width: 46, height: 46)
                .frame(width: 60, height: 60)
                .background(ForgedIconPlate(kind: achievement.canClaim ? .gold : .round))
                .shadow(color: achievement.canClaim ? DarkFantasyTheme.goldGlow : .clear, radius: 10)
                .overlay(alignment: .bottomTrailing) {
                    if achievement.rewardClaimed {
                        Image("slot-seal-claimed")
                            .resizable().scaledToFit()
                            .frame(width: 24, height: 24)
                            .offset(x: 4, y: 4)
                    }
                }

            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(achievement.title)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(
                        achievement.rewardClaimed ? DarkFantasyTheme.textSecondary
                        : achievement.canClaim ? DarkFantasyTheme.goldBright
                        : DarkFantasyTheme.textPrimary
                    )
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(achievement.description)
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)

                ForgedProgressBar(
                    fraction: max(0, min(1, achievement.progressFraction)),
                    height: 22,
                    tint: achievement.rewardClaimed ? DarkFantasyTheme.success : nil
                )
                .overlay {
                    Text("\(achievement.formattedProgress) / \(achievement.formattedTarget)")
                        .font(DarkFantasyTheme.numeral)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                }

                HStack(spacing: LayoutConstants.spaceSM) {
                    rewardRow
                    Spacer(minLength: 0)
                    if achievement.canClaim {
                        Button(action: {
                            showClaimBurst = true
                            onClaim()
                        }) {
                            Text(tr("Claim", "Забрать"))
                        }
                        .buttonStyle(.compactPrimary)
                    }
                }
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .forgedWell(tint: achievement.canClaim ? DarkFantasyTheme.gold : achievement.rewardClaimed ? DarkFantasyTheme.success : nil)
        .opacity(achievement.rewardClaimed ? 0.85 : 1)
        .shadow(color: achievement.canClaim ? DarkFantasyTheme.goldGlow : Color.clear, radius: 10)
        .overlay {
            if showClaimBurst {
                GeometryReader { geo in
                    RewardBurstView(
                        style: .gold,
                        isActive: $showClaimBurst
                    )
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                    .allowsHitTesting(false)
                }
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(accessibilityDescription)
    }

    // MARK: - Category Icon (C2 fix: SF Symbol with themed circle instead of emoji)

    @ViewBuilder
    private var categoryIconView: some View {
        let (iconName, iconColor) = achievement.categoryAsset
        if UIImage(named: achievement.badgeAsset) != nil {
            // Badge art (2026-10-14). Not yet earned → muted, earned → full colour.
            Image(achievement.badgeAsset)
                .resizable()
                .scaledToFit()
                .saturation(achievement.completed ? 1 : 0.2)
                .opacity(achievement.completed ? 1 : 0.7)
                .accessibilityHidden(true)
        } else {
            ZStack {
                Circle()
                    .fill(iconColor.opacity(0.15))
                GameGlyph(iconName)
                    .font(DarkFantasyTheme.cardTitle.weight(.semibold))
                    .foregroundStyle(iconColor)
            }
        }
    }

    // MARK: - Reward Row (H2 fix: CurrencyDisplay instead of raw text)

    @ViewBuilder
    private var rewardRow: some View {
        if achievement.rewardClaimed {
            ForgedTag(text: tr("Claimed", "Забрано"), ink: DarkFantasyTheme.success, height: 26)
        } else if let reward = achievement.reward {
            HStack(spacing: LayoutConstants.spaceXS) {
                if let gold = reward.gold, gold > 0 {
                    ForgedTag(text: gold.formatted(), icon: "icon-gold", ink: DarkFantasyTheme.goldBright, height: 26)
                }
                if let gems = reward.gems, gems > 0 {
                    ForgedTag(text: "\(gems)", icon: "icon-gems", ink: DarkFantasyTheme.cyan, height: 26)
                }
                if let title = reward.title {
                    ForgedTag(text: tr("Title: \(title)", "Титул: \(title)"), ink: DarkFantasyTheme.goldBright, height: 26)
                }
                if let frame = reward.frame {
                    ForgedTag(text: tr("Frame: \(frame)", "Рамка: \(frame)"), ink: DarkFantasyTheme.goldBright, height: 26)
                }
            }
        }
    }

    // MARK: - Accessibility

    private var accessibilityDescription: String {
        var parts = [achievement.title, achievement.description]
        parts.append(tr("Progress: \(achievement.progress) of \(achievement.target)", "Прогресс: \(achievement.progress) из \(achievement.target)"))
        if achievement.canClaim { parts.append(tr("Ready to claim", "Можно забрать")) }
        if achievement.rewardClaimed { parts.append(tr("Already claimed", "Уже забрано")) }
        return parts.joined(separator: ". ")
    }
}
