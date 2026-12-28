import SwiftUI

// The circles down the right edge, the same in the city and over the open world
// (Art, 2026-12-27; canvas board "OneHud"): the other place first, then the
// Tribute, quests, letters and Settings.

/// One circle: a painted thing on the kit's round plate, with a red count.
struct HudCircle: View {
    let icon: String
    let label: String
    var count = 0
    var iconSide = LayoutConstants.hudCircleIcon
    /// What it opens is up: it glows and a tap closes that again.
    var isOpen = false
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Image(decorative: icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: iconSide, height: iconSide)
        }
        .buttonStyle(HudCircleStyle(isOpen: isOpen))
        .overlay(alignment: .topTrailing) {
            if isOpen {
                Image(systemName: "xmark")
                    .font(.system(size: 13, weight: .heavy))
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
                    .offset(x: 1, y: -1)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            } else if count > 0 {
                Text(count > 9 ? "9+" : "\(count)")
                    .font(DarkFantasyTheme.badge)
                    .monospacedDigit()
                    .foregroundStyle(DarkFantasyTheme.badgeStudInk)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 0, y: 1)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: LayoutConstants.hudCircleStud, height: LayoutConstants.hudCircleStud)
                    .background(Image(decorative: "fk-stud").resizable())
                    .offset(x: 4, y: -3)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }
        }
        .accessibilityLabel(label)
        .accessibilityValue(count > 0 ? "\(count) new" : "")
    }
}

/// The round plate stepped back into the shade, so that the thing on it is the
/// brightest; the glyph sinks 1 pt under the finger.
private struct HudCircleStyle: ButtonStyle {
    var isOpen = false

    func makeBody(configuration: Configuration) -> some View {
        let side = LayoutConstants.hudCircle
        configuration.label
            .offset(y: configuration.isPressed ? 1 : 0)
            .frame(width: side, height: side)
            .background {
                ForgedIconPlate(kind: .round, state: configuration.isPressed ? .pressed : .normal)
                    .brightness(isOpen ? 0.12 : -0.12)
            }
            .shadow(color: DarkFantasyTheme.goldBright.opacity(isOpen ? 0.7 : 0), radius: 7)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.65), radius: 3, y: 3)
            .contentShape(Circle())
    }
}

/// Tribute, quests, letters, Settings: what both places share.
struct HudCommonCircles: View {
    /// The tour of the city lights the Tribute.
    var isTourStop = false
    /// Which of the two places the circles stand in.
    var place = HeroPlace.city

    @Environment(AppState.self) private var appState

    var body: some View {
        HudCircle(
            icon: "hud-circle-tribute", label: "Daily Tribute",
            count: appState.dailyLoginCanClaim ? 1 : 0
        ) {
            tap()
            // BUG-53: manual opens go through the shared modal queue too, and count
            // as shown today, so a cold restart doesn't open it again.
            appState.markDailyLoginShownToday()
            appState.enqueueModal(.dailyLogin)
        }
        .modifier(TourStop(isOn: isTourStop))

        // Only what can be taken now: a count that never goes out says nothing.
        HudCircle(
            icon: "hud-circle-quests", label: "Daily Quests",
            count: appState.cachedTypedQuests?.filter(\.canClaim).count ?? 0
        ) {
            tap()
            appState.openQuests(from: place)
        }

        HudCircle(icon: "hud-circle-letters", label: "Letters", count: appState.unreadMailCount) {
            tap()
            appState.mainPath.append(AppRoute.inbox)
        }

        HudCircle(icon: "icon-settings", label: "Settings") {
            tap()
            appState.mainPath.append(AppRoute.settings)
        }
    }

    private func tap() {
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
    }

    private struct TourStop: ViewModifier {
        let isOn: Bool
        func body(content: Content) -> some View {
            if isOn { content.tutorialAnchor(.hubDailyLogin) } else { content }
        }
    }
}
