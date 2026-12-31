import SwiftUI

// MARK: - City Building Label (Banner above building on tap)

struct CityBuildingLabel: View {
    let text: String
    let visible: Bool
    /// W2.D5 — structured badge instead of a bare string. Defaults to
    /// `BuildingBadge.none` so existing callsites with no badge keep working.
    /// Priority picks the painted piece: `.critical` → wax seal, `.info` → red
    /// pennant, `.none` → nothing.
    var badge: BuildingBadge = .none
    var isLocked: Bool = false
    /// A brass medal with "!" when an NPC quest points to this building
    var hasQuest: Bool = false

    /// Under a locked sign: what opens the place ("LV 8").
    var requirement: String? = nil

    var body: some View {
        // A hanging sign on chains (2026-12-21) instead of the dark plate. What
        // is waiting there hangs off it as painted things (Art, 2026-12-23: the
        // gold "FREE 1" capsule "needs to be funnier and custom"): free fights
        // hang as a red pennant, rewards to collect are a wax seal
        // stuck on the plank, a quest a brass medal.
        HangingSign(text: text, locked: isLocked, requirement: requirement)
            .overlay(alignment: .topTrailing) {
                if showsBadge, badge.priority == .critical {
                    HubSignSeal(text: badge.text)
                        .offset(x: 12, y: 8)
                        .allowsHitTesting(false)
                }
            }
            // Hung by a plain offset from the top: the alignment guides used
            // here were ignored, and the pennant and the medal covered the
            // name on the plank (audit 2026-12-23, M2).
            .overlay(alignment: .topTrailing) {
                if showsBadge, badge.priority == .info {
                    HubSignTag(text: badge.text, swaying: visible)
                        .offset(x: -14, y: Self.plankBottom - 5)
                        .allowsHitTesting(false)
                }
            }
            .overlay(alignment: .topLeading) {
                if hasQuest && !isLocked {
                    HubSignMedal(swaying: visible)
                        .offset(x: 18, y: Self.plankBottom - 4)
                        .allowsHitTesting(false)
                }
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(accessibilityText)
            .opacity(visible ? 1 : 0)
            .offset(y: visible ? 0 : 6)
            .animation(.easeOut(duration: 0.25), value: visible)
    }

    /// Bottom edge of an open sign's plank (`HangingSign`, 56 pt tall).
    private static let plankBottom: CGFloat = 56

    private var showsBadge: Bool { !isLocked && badge.shouldShow }

    private var accessibilityText: String {
        var parts = [text]
        if isLocked, let requirement { parts.append(tr("locked, \(requirement)", "закрыто, \(requirement)")) }
        if hasQuest && !isLocked { parts.append(tr("quest here", "здесь задание")) }
        if showsBadge {
            if let free = HubSignTag.freeCount(badge.text) {
                parts.append(tr("\(free) free \(free == 1 ? "fight" : "fights")", "бесплатных боёв: \(free)"))
            } else {
                parts.append(badge.text == "READY" ? tr("ready to collect", "можно забрать") : tr("\(badge.text) waiting", "ждёт: \(badge.text)"))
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

/// A red pennant hanging off the sign on its rod (Art's pick, 2026-12-23, of
/// eight painted options): the count big, "free" under it for free fights.
/// A bare number (a passive count) shows the number alone.
struct HubSignTag: View {
    let text: String
    let swaying: Bool

    /// "FREE 2" → 2.
    static func freeCount(_ text: String) -> Int? {
        guard text.hasPrefix("FREE ") else { return nil }
        return Int(text.dropFirst(5))
    }

    private var count: String { Self.freeCount(text).map(String.init) ?? text }
    private var isFree: Bool { Self.freeCount(text) != nil }

    var body: some View {
        Image(decorative: "hub-badge-pennant")
            .resizable()
            .interpolation(.high)
            .frame(width: 50, height: 57)
            .overlay(alignment: .top) {
                // The cloth hangs from 14 % down; letters sit in its upper two
                // thirds, clear of the swallowtail.
                VStack(spacing: -4) {
                    Text(count)
                        .font(DarkFantasyTheme.numeralLarge)
                    if isFree {
                        Text(tr("free", "даром"))
                            .font(DarkFantasyTheme.diceRibbon)
                    }
                }
                .foregroundStyle(DarkFantasyTheme.hubSealInk)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, x: 0, y: 1)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 2)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .frame(width: 32)
                .padding(.top, 57 * 0.16)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
            .modifier(SignSway(active: swaying, anchor: UnitPoint(x: 0.5, y: 0.04), degrees: 4))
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
