import SwiftUI

/// The guest's nudge on the Hero screen (Art, 2026-12-23: a custom plate,
/// "заведи аккаунт"). An oath scroll with an unstamped wax seal and a quill
/// waiting on it: the hero isn't sworn to a name yet. The ask is lettered in
/// ink on the parchment and a small gold plate hangs off its lower edge.
/// The whole scroll is one button to `UpgradeGuestView`, which keeps the hero.
struct GuestOathBanner: View {
    /// The hero has some progress worth losing (level 2+).
    let hasProgress: Bool
    let onSignUp: () -> Void

    /// The painted scroll, 360 × 153 pt at full width.
    private static let aspect: CGFloat = 360.0 / 153.0

    private var title: String { hasProgress ? "Your Hero Is Unsworn" : "Playing as Guest" }
    private var subtitle: String {
        hasProgress
            ? "Guest heroes can be lost. Sign to keep yours."
            : "Sign to keep your hero on any device."
    }

    var body: some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            onSignUp()
        } label: {
            Image(decorative: "guest-oath-scroll")
                .resizable()
                .interpolation(.high)
                .aspectRatio(Self.aspect, contentMode: .fit)
                .frame(maxWidth: 360)
                .overlay {
                    GeometryReader { geo in
                        let w = geo.size.width, h = geo.size.height
                        // The flat parchment between the seal and the quill.
                        VStack(spacing: 2) {
                            Text(title)
                                .font(DarkFantasyTheme.cardTitle)
                                .foregroundStyle(DarkFantasyTheme.parchmentInk)
                                .lineLimit(1)
                                .minimumScaleFactor(0.7)
                            Text(subtitle)
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                                .multilineTextAlignment(.center)
                                .lineLimit(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .frame(width: w * 0.60, height: h * 0.46)
                        .position(x: w * 0.485, y: h * 0.45)
                    }
                }
                .overlay(alignment: .bottom) {
                    Text("Create Account")
                        .font(DarkFantasyTheme.buttonLabelCompact)
                        .tracking(0.5)
                        .foregroundStyle(DarkFantasyTheme.textOnGold)
                        .lineLimit(1)
                        .padding(.horizontal, LayoutConstants.spaceMD)
                        .frame(minHeight: 36)
                        .background(ForgedPlate(family: .gold))
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 2)
                        // Hangs off the lower edge of the parchment.
                        .offset(y: 8)
                }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 6, y: 4)
                .padding(.bottom, 8)
                .frame(maxWidth: .infinity)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(title)
        .accessibilityHint("Create an account to keep your hero")
    }
}

#Preview {
    ZStack {
        DarkFantasyTheme.bgPrimary.ignoresSafeArea()
        VStack(spacing: 24) {
            GuestOathBanner(hasProgress: true, onSignUp: {})
            GuestOathBanner(hasProgress: false, onSignUp: {})
        }
        .padding()
    }
}
