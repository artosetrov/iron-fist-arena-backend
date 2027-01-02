import SwiftUI

/// The guest's nudge on the Hero screen: one compact parchment strip with an
/// unstamped wax seal, why it matters, and the gold plate. It was a 160 pt
/// scroll with the plate hanging off its edge (Art, 2026-12-23: "плохо
/// кликается … сделать компактнее и заметнее").
/// The whole strip is one button to `BindHeroModal`, which keeps the hero;
/// a press anywhere on it sinks the plate.
struct GuestOathBanner: View {
    /// The hero has some progress worth losing (level 2+).
    let hasProgress: Bool
    /// "1,500 gold and 50 gems", while the bind still pays.
    var gift: String? = nil
    let onSignUp: () -> Void

    private var title: String { hasProgress ? tr("Save Your Hero", "Сохрани героя") : tr("Playing as Guest", "Ты играешь гостем") }
    private var subtitle: String {
        if let gift { return gift }
        return hasProgress ? tr("Guest heroes can be lost", "Гостевых героев можно потерять") : tr("Sign up to keep your hero", "Зарегистрируйся, чтобы сохранить героя")
    }

    var body: some View {
        Button {
            HapticManager.medium()
            onSignUp()
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Text(title)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                Text(subtitle)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
            }
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .buttonStyle(GuestOathStripStyle())
        .padding(.horizontal, LayoutConstants.screenPadding)
        .accessibilityLabel("\(title). \(subtitle)")
        .accessibilityHint("Create an account to keep your hero")
    }
}

/// Seal · words · gold plate on the painted parchment. A style, so that the
/// plate can show the press wherever on the strip the finger lands.
private struct GuestOathStripStyle: ButtonStyle {
    private static let height: CGFloat = 64
    /// The painted seal (55 × 80 pt art); its ribbon hangs over the lower edge.
    private static let seal = CGSize(width: 44, height: 64)

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        HStack(spacing: LayoutConstants.spaceSM) {
            Image(decorative: "guest-oath-seal")
                .resizable()
                .interpolation(.high)
                .frame(width: Self.seal.width, height: Self.seal.height)
                .offset(y: 6)

            configuration.label

            Text(tr("Sign Up", "Регистрация"))
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(ForgedPlateFamily.gold.ink)
                .shadow(color: ForgedPlateFamily.gold.inkShadow, radius: 0, y: 1)
                .fixedSize()
                .offset(y: pressed ? 1 : 0)
                // Clear of the plate's end rivets.
                .padding(.horizontal, 21)
                .frame(height: 44)
                .background(ForgedPlate(family: .gold, state: pressed ? .pressed : .normal))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 3, y: 2)
        }
        .padding(.leading, LayoutConstants.spaceSM)
        .padding(.trailing, LayoutConstants.spaceMS)
        .frame(height: Self.height)
        .background {
            Image(decorative: "scroll-parchment")
                .resizable(
                    capInsets: EdgeInsets(top: 14, leading: 14, bottom: 14, trailing: 14),
                    resizingMode: .stretch
                )
                .interpolation(.high)
                .dualShadow(glowColor: pressed ? DarkFantasyTheme.goldGlow : .clear, depth: .card)
        }
        .contentShape(Rectangle())
        .onChange(of: configuration.isPressed) { _, isPressed in
            if isPressed { SFXManager.shared.play(.uiTap) }
        }
    }
}

#Preview {
    ZStack {
        DarkFantasyTheme.bgPrimary.ignoresSafeArea()
        VStack(spacing: 24) {
            GuestOathBanner(hasProgress: true, onSignUp: {})
            GuestOathBanner(hasProgress: false, onSignUp: {})
            GuestOathBanner(hasProgress: true, gift: "1,500 gold and 50 gems", onSignUp: {})
        }
    }
}
