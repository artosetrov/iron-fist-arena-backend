import SwiftUI

// MARK: - Header

/// Inside the hall behind the title (`bg-guild-hall`, 2026-11-04): beams,
/// banners, the notice board on the left, the Chronicler's ledger on the right,
/// the cold hearth at the back. Dimmed under the title, fading into the
/// screen. Scrolls away; the banner tabs stay.
struct GuildHallHeader: View {
    var body: some View {
        OrnamentalTitle(tr("Guild Hall", "Зал гильдии"), subtitle: tr("Bonds forged in battle", "Узы, скованные в бою"), accentColor: DarkFantasyTheme.gold)
            .padding(.top, LayoutConstants.spaceSM)
            .frame(maxWidth: .infinity)
            .frame(height: 196, alignment: .top)
            .background {
                Color.clear
                    .overlay {
                        Image("bg-guild-hall")
                            .resizable()
                            .interpolation(.high)
                            .scaledToFill()
                            .brightness(-0.1)
                    }
                    .overlay {
                        VStack(spacing: 0) {
                            LinearGradient(
                                colors: [DarkFantasyTheme.bgPrimary.opacity(0.92), DarkFantasyTheme.bgPrimary.opacity(0.25)],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 96)
                            Spacer(minLength: 0)
                            LinearGradient(
                                colors: [DarkFantasyTheme.bgPrimary.opacity(0), DarkFantasyTheme.bgPrimary],
                                startPoint: .top,
                                endPoint: .bottom
                            )
                            .frame(height: 72)
                        }
                    }
                    .overlay { DescentVignette(strength: 0.45) }
                    .clipped()
                    .accessibilityHidden(true)
            }
    }
}

// MARK: - Banner tabs

/// The three tabs with their emblems on the kit's trough, the open one a gold
/// plate (2026-12-24; they were drawn pennants, the last tabs off the kit).
/// Plays the same tap sound and haptic as `TabSwitcher`.
struct GuildBannerTabs: View {
    struct Item: Identifiable {
        let id: Int
        let title: String
        let emblem: String
        let badge: Int
    }

    let items: [Item]
    @Binding var selectedIndex: Int

    var body: some View {
        HStack(spacing: 0) {
            ForEach(items) { item in
                let isOn = item.id == selectedIndex
                Button {
                    guard selectedIndex != item.id else { return }
                    selectedIndex = item.id
                    SFXManager.shared.play(.uiTap)
                    HapticManager.selection()
                } label: {
                    GuildTabLabel(title: item.title.capitalized, emblem: item.emblem, isOpen: isOn)
                        .overlay(alignment: .topTrailing) {
                            if item.badge > 0 {
                                Text("\(item.badge)")
                                    .font(DarkFantasyTheme.badge)
                                    .foregroundStyle(DarkFantasyTheme.badgeStudInk)
                                    .padding(.horizontal, 5)
                                    .frame(minWidth: 24, minHeight: 24)
                                    .background(Image(decorative: "fk-stud").resizable())
                                    .offset(x: -2, y: -10)
                            }
                        }
                }
                .buttonStyle(GuildPressStyle())
                .accessibilityLabel(item.badge > 0 ? "\(item.title.capitalized), \(item.badge) new" : item.title.capitalized)
                .accessibilityAddTraits(isOn ? [.isSelected] : [])
            }
        }
        .background(ForgedPlate(family: .smoke))
        .accessibilityElement(children: .contain)
    }
}

private struct GuildTabLabel: View {
    let title: String
    let emblem: String
    let isOpen: Bool

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(emblem)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 28, height: 24)
                .saturation(isOpen ? 1 : 0.6)
                .accessibilityHidden(true)
            Text(title)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(isOpen ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
        .frame(maxWidth: .infinity)
        .frame(height: LayoutConstants.touchMin)
        .background {
            if isOpen { ForgedPlate(family: .gold).padding(3) }
        }
        .contentShape(Rectangle())
    }
}

/// Press = a touch darker (the project's press rule), no scale.
struct GuildPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.06 : 0)
    }
}

// MARK: - Section label

/// "YOUR ALLIES ··········· 3 / 50" — a quiet label over a block.
struct GuildSectionLabel: View {
    let title: String
    var trailing: String? = nil
    var trailingColor: Color = DarkFantasyTheme.goldBright

    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(title)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: LayoutConstants.spaceSM)
            if let trailing {
                Text(trailing)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .foregroundStyle(trailingColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
