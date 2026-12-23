import SwiftUI

// MARK: - City Building Label (Banner above building on tap)

struct CityBuildingLabel: View {
    let text: String
    let visible: Bool
    /// W2.D5 — structured badge instead of a bare string. Defaults to
    /// `BuildingBadge.none` so existing callsites with no badge keep working.
    /// Priority drives styling: `.critical` → danger-red pulsing pill,
    /// `.info` → gold static pill, `.none` → nothing.
    var badge: BuildingBadge = .none
    var isLocked: Bool = false
    /// Shows a pulsing quest indicator (!) when an NPC quest points to this building
    var hasQuest: Bool = false

    /// Under a locked sign: what opens the place ("LV 8").
    var requirement: String? = nil

    var body: some View {
        // A hanging sign on chains (2026-12-21) instead of the dark plate. What
        // is waiting there hangs off it as painted things (Art, 2026-12-23: the
        // gold "FREE 1" capsule "needs to be funnier and custom"): free fights
        // are a torn arena ticket on a string, rewards to collect a wax seal
        // stuck on the plank, a quest a brass medal.
        HangingSign(text: text, locked: isLocked, requirement: requirement)
            .overlay(alignment: .topTrailing) {
                if showsBadge, badge.priority == .critical {
                    HubSignSeal(text: badge.text)
                        .offset(x: 12, y: 8)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .bottomTrailing) {
                if showsBadge, badge.priority == .info {
                    HubSignTag(text: badge.text, swaying: visible)
                        .alignmentGuide(.bottom) { d in d[.top] + 5 }
                        .padding(.trailing, 14)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .bottomLeading) {
                if hasQuest && !isLocked {
                    HubSignMedal(swaying: visible)
                        .alignmentGuide(.bottom) { d in d[.top] + 4 }
                        .padding(.leading, 18)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 6)
            .animation(.easeOut(duration: 0.25), value: visible)
    }

    private var showsBadge: Bool { !isLocked && badge.shouldShow }

    private var accessibilityText: String {
        var parts = [text]
        if isLocked, let requirement { parts.append("locked, \(requirement)") }
        if hasQuest && !isLocked { parts.append("quest here") }
        if showsBadge {
            if let free = HubSignTag.freeCount(badge.text) {
                parts.append("\(free) free \(free == 1 ? "fight" : "fights")")
            } else {
                parts.append(badge.text == "READY" ? "ready to collect" : "\(badge.text) waiting")
            }
        }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Painted badges on the sign

/// Sways a hanging thing a little on its string; still with Reduce Motion
/// or while the sign is hidden.
private struct SignSway: ViewModifier {
    let active: Bool
    let anchor: UnitPoint
    let degrees: Double
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var swing = false

    func body(content: Content) -> some View {
        content
            .rotationEffect(.degrees(swing ? degrees : -degrees * 0.6), anchor: anchor)
            .onAppear { start() }
            .onChange(of: active) { _, _ in start() }
            .onDisappear { swing = false }
    }

    private func start() {
        guard active, !reduceMotion else {
            withAnimation(nil) { swing = false }
            return
        }
        withAnimation(.easeInOut(duration: 2.6).repeatForever(autoreverses: true)) { swing = true }
    }
}

/// A torn arena ticket hanging off the sign on its twine: "2 free".
/// Also takes a bare number (a passive count) the same way.
struct HubSignTag: View {
    let text: String
    let swaying: Bool

    /// "FREE 2" → 2.
    static func freeCount(_ text: String) -> Int? {
        guard text.hasPrefix("FREE ") else { return nil }
        return Int(text.dropFirst(5))
    }

    private var label: String {
        if let n = Self.freeCount(text) { return "\(n) free" }
        return text
    }

    var body: some View {
        Image(decorative: "hub-badge-ticket")
            .resizable()
            .interpolation(.high)
            .frame(width: 72, height: 51)
            .overlay(alignment: .top) {
                Text(label)
                    .font(DarkFantasyTheme.numeral)
                    .foregroundStyle(DarkFantasyTheme.hubTicketInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .rotationEffect(.degrees(-4))
                    // The parchment starts 26 % down, under the twine.
                    .padding(.top, 51 * 0.26 + 5)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
            .modifier(SignSway(active: swaying, anchor: UnitPoint(x: 0.58, y: 0.02), degrees: 5))
    }
}

/// A red wax seal pressed on the plank's corner: the count, or a coin for READY.
struct HubSignSeal: View {
    let text: String

    var body: some View {
        Image(decorative: "hub-badge-seal")
            .resizable()
            .interpolation(.high)
            .frame(width: 34, height: 34)
            .overlay {
                if text == "READY" {
                    Image(decorative: "icon-gold")
                        .resizable()
                        .scaledToFit()
                        .frame(width: 18, height: 18)
                } else {
                    Text(text)
                        .font(DarkFantasyTheme.numeral)
                        .foregroundStyle(DarkFantasyTheme.hubSealInk)
                        .lineLimit(1)
                        .minimumScaleFactor(0.7)
                        .frame(width: 24)
                }
            }
            .rotationEffect(.degrees(-8))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 1)
    }
}

/// A brass medal with "!" hanging off the sign: a quest points here.
struct HubSignMedal: View {
    let swaying: Bool

    var body: some View {
        Image(decorative: "hub-badge-medal")
            .resizable()
            .interpolation(.high)
            .frame(width: 26, height: 34)
            .overlay(alignment: .bottom) {
                Text("!")
                    .font(DarkFantasyTheme.numeral)
                    .foregroundStyle(DarkFantasyTheme.hubTicketInk)
                    .padding(.bottom, 5)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
            .modifier(SignSway(active: swaying, anchor: .top, degrees: 7))
    }
}
