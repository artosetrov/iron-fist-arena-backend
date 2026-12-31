import SwiftUI

/// Persistent banner shown when the device has no network connection: one
/// crimson plate of the kit. It lies over screen headers for as long as the
/// connection is gone, so it stays thin and lets every tap through.
struct OfflineBannerView: View {
    private static let height: CGFloat = 40

    var body: some View {
        if !NetworkMonitor.shared.isConnected {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text(tr("No Connection", "Нет связи"))
                    .font(DarkFantasyTheme.heraldTitle)
                    .foregroundStyle(ForgedPlateFamily.crimson.ink)

                Spacer(minLength: LayoutConstants.spaceXS)

                Text(tr("Some features may not work", "Часть игры может не работать"))
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(ForgedPlateFamily.crimson.ink)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .shadow(color: ForgedPlateFamily.crimson.inkShadow, radius: 0, y: 1)
            // Clear of the plate's end rivets.
            .padding(.horizontal, Self.height * 0.5)
            .frame(height: Self.height)
            .background(ForgedPlate(family: .crimson))
            .cardShadow()
            .padding(.horizontal, LayoutConstants.screenPadding)
            .allowsHitTesting(false)
            .accessibilityElement(children: .combine)
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }
}
