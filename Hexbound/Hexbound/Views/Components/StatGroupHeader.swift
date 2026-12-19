import SwiftUI

/// A section header on the kit (kit v2, 2026-12-19): the forged rail with the
/// section's word on an iron tag in the middle. Used over the stat groups
/// (HeroDetailView STATUS, CharacterProfileView) and the status sections
/// (ARENA, DERIVED, GEAR BONUSES).
///
/// Usage:
/// ```swift
/// StatGroupHeader("Offensive")
/// ```
struct StatGroupHeader: View {
    let label: String

    init(_ label: String) {
        self.label = label
    }

    var body: some View {
        HStack(spacing: 0) {
            ForgedDivider(showsBoss: false)
            ForgedTag(text: label.uppercased(), ink: DarkFantasyTheme.statSectionInk)
                .padding(.horizontal, -2)
            ForgedDivider(showsBoss: false)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityAddTraits(.isHeader)
    }
}
