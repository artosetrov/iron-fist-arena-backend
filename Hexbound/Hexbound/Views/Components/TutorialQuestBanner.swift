import SwiftUI

/// The current NPC tutorial quest on the Hub, as one compact row in the
/// style of the reward banners: who asks, what to do, how far along, and a
/// small button that says where it takes you.
///
/// Was a card with the NPC's paragraph, a bar and a full-width gold "GO" —
/// a giant button with no destination (Art, 2026-12-16). The NPC line is
/// still voiced; the row shows the goal in a few words instead.
struct TutorialQuestBanner: View {
    let questId: String
    let title: String
    /// Short goal, a few words ("Win 3 Arena fights").
    let goal: String
    /// The NPC's full line — voiced once, read by VoiceOver.
    let npcMessage: String
    /// Where the button goes ("ARENA").
    let destination: String
    /// Gold the quest pays (0 = none or already paid on this account).
    var rewardGold: Int = 0
    /// A consumable the quest pays, e.g. "health_potion_medium".
    var rewardConsumable: String? = nil
    var rewardConsumableAmount: Int = 0
    let progress: Int
    let target: Int
    let isCompleted: Bool
    let rewardClaimed: Bool
    let onTap: () -> Void
    let onClaim: () -> Void

    private var progressFraction: CGFloat {
        guard target > 0 else { return 0 }
        return min(CGFloat(progress) / CGFloat(target), 1.0)
    }

    var body: some View {
        if rewardClaimed { EmptyView() } else {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(NPCSpeaker.tavern.face)
                    .resizable()
                    .scaledToFill()
                    .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                    .clipShape(Circle())
                    .overlay(Circle().stroke(DarkFantasyTheme.gold.opacity(0.5), lineWidth: 1))
                    .accessibilityHidden(true)

                // What to do and what you get lead; the quest's name is for
                // VoiceOver only (Art, 2026-12-16: "важнее что сделать и что
                // получишь, чем заголовок").
                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(goal)
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                    HStack(spacing: LayoutConstants.spaceSM) {
                        rewardRow
                        Spacer(minLength: 0)
                        Text("\(progress)/\(target)")
                            .font(DarkFantasyTheme.badge)
                            .monospacedDigit()
                            .foregroundStyle(isCompleted ? DarkFantasyTheme.success : DarkFantasyTheme.textSecondary)
                    }
                    progressBar
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("\(title). \(goal). \(rewardSpoken) Progress \(progress) of \(target)."))

                Spacer(minLength: LayoutConstants.spaceXS)

                if isCompleted {
                    Button {
                        HapticManager.success()
                        SFXManager.shared.play(.uiRewardClaim)
                        onClaim()
                    } label: {
                        Text("Claim").frame(minWidth: 60)
                    }
                    .buttonStyle(.compactPrimary)
                } else {
                    Button {
                        HapticManager.selection()
                        SFXManager.shared.play(.uiTap)
                        onTap()
                    } label: {
                        HStack(spacing: LayoutConstants.space2XS) {
                            Text(destination.uppercased())
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                            Image(systemName: "chevron.right")
                                .font(DarkFantasyTheme.badge)
                        }
                        .frame(minWidth: 60)
                    }
                    .buttonStyle(.compactPrimary)
                    .accessibilityLabel("Go to \(destination)")
                }
            }
            .modifier(QuestRewardCardStyle(accentColor: isCompleted ? DarkFantasyTheme.success : DarkFantasyTheme.gold))
            .contentShape(Rectangle())
            .onTapGesture { if !isCompleted { onTap() } }
            .task(id: npcMessage) { NPCVoice.shared.speakOnce(npcMessage) }
            .accessibilityElement(children: .contain)
            .accessibilityHint(Text(npcMessage))
        }
    }

    private var progressBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule().fill(DarkFantasyTheme.bgDarkPanel)
                Capsule()
                    .fill(isCompleted ? DarkFantasyTheme.success : DarkFantasyTheme.gold)
                    .frame(width: geo.size.width * progressFraction)
                    .animation(.easeOut(duration: 0.3), value: progress)
            }
        }
        .frame(height: 3)
    }

    /// "+300 gold · 1 potion", in the style of the reward banners above it.
    @ViewBuilder
    private var rewardRow: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if rewardGold > 0 {
                HStack(spacing: LayoutConstants.space2XS) {
                    Image("icon-gold")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 14, height: 14)
                    Text("+\(rewardGold)")
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
            }
            if let consumable = rewardConsumable, rewardConsumableAmount > 0 {
                let meta = ConsumableCatalog.metadata(consumableType: consumable, catalogId: consumable, imageKey: consumable)
                HStack(spacing: LayoutConstants.space2XS) {
                    if let key = meta?.imageKey, UIImage(named: key) != nil {
                        Image(key)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 16, height: 16)
                    } else {
                        Image(systemName: meta?.systemIcon ?? "cross.vial")
                            .font(DarkFantasyTheme.badge)
                            .foregroundStyle(DarkFantasyTheme.hpBlood)
                    }
                    Text("×\(rewardConsumableAmount)")
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                }
            }
        }
    }

    private var rewardSpoken: String {
        var parts: [String] = []
        if rewardGold > 0 { parts.append("Reward \(rewardGold) gold.") }
        if let consumable = rewardConsumable, rewardConsumableAmount > 0 {
            parts.append("\(rewardConsumableAmount) \(ConsumableCatalog.displayName(forKnownOrRaw: consumable)).")
        }
        return parts.joined(separator: " ")
    }
}
