import SwiftUI

// MARK: - A page found in the dark

/// Words of the people who died here, on the parchment they were written on
/// (2026-12-25). The text is the server's: `dungeon-finds.ts`.
struct LivingPage: View {
    let page: DungeonFindResponse.Page
    let onClose: () -> Void

    var body: some View {
        VStack(spacing: LayoutConstants.spaceLG) {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
                Text(page.title)
                    .font(DarkFantasyTheme.section)
                    .accessibilityAddTraits(.isHeader)
                Text(page.text)
                    .font(DarkFantasyTheme.body.italic())
                    .lineSpacing(6)
            }
            .foregroundStyle(DarkFantasyTheme.scrollParchmentInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(LayoutConstants.spaceLG)
            .frame(maxWidth: 340, alignment: .leading)
            .background {
                Image(decorative: "scroll-parchment")
                    .resizable(capInsets: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14), resizingMode: .stretch)
                    .interpolation(.high)
                    .dualShadow(glowColor: .clear, depth: .modal)
            }
            Button(tr("Fold it away", "Свернуть"), action: onClose)
                .buttonStyle(.primary)
                .frame(maxWidth: 340)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(DarkFantasyTheme.livingDark.opacity(DarkFantasyTheme.opacityDense))
        .contentShape(Rectangle())
        .accessibilityAddTraits(.isModal)
    }
}
