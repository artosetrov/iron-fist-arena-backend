import SwiftUI

/// Unified guest gating banner — single source of truth for prompting
/// guest users to create an account. Replaces ad-hoc inline banners.
///
/// **Dynamic CTA copy (loss-aversion psychology):**
/// - `hasProgress == false` → "Playing as Guest" / **CREATE ACCOUNT**
/// - `hasProgress == true`  → "Save Your Progress!" / **SAVE MY PROGRESS**
///
/// **Variants:**
/// - `.prominent` — full card with vertical layout and full-width CTA.
///   Used on the character selection / onboarding screen where guest
///   gating is the primary conversion moment.
/// - `.soft` — compact inline nudge with inline pill CTA and dismiss
///   button. Used in-hub as a gentle reminder after level 3+.
/// - `.strip` — one tappable line (title + "SAVE ›"), no gold fill. Used on
///   the hero gate, where the full card pushed the ENTER button off screen
///   and its gold button competed with ENTER (QA 2026-12-16).
///
/// Does NOT compete with a bottom gold primary CTA — uses a tonal
/// background with inner border rather than a full gold fill, so the
/// screen's primary action remains visually dominant.
struct GuestGateCTA: View {
    enum Variant {
        case prominent
        case soft
        case strip
    }

    let variant: Variant
    let hasProgress: Bool
    let onSignUp: () -> Void
    var onDismiss: (() -> Void)? = nil

    @State private var dismissed = false

    // MARK: - Dynamic Copy

    private var title: String {
        hasProgress ? "Save Your Progress!" : "Playing as Guest"
    }

    private var subtitle: String {
        hasProgress
            ? "Don't lose your heroes. Create an account to keep them forever."
            : "Sign up to save heroes, unlock shop, and keep progress across devices."
    }

    private var ctaLabel: String {
        hasProgress ? "SAVE MY PROGRESS" : "CREATE ACCOUNT"
    }

    // MARK: - Body

    var body: some View {
        if variant == .soft && dismissed {
            EmptyView()
        } else {
            Group {
                switch variant {
                case .prominent:
                    prominentBody
                case .soft:
                    softBody
                case .strip:
                    stripBody
                }
            }
            .transition(.move(edge: .top).combined(with: .opacity))
        }
    }

    // MARK: - Prominent Variant

    private var prominentBody: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
                iconBadge

                VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                    Text(title)
                        .font(DarkFantasyTheme.body.weight(.semibold))
                        .foregroundStyle(DarkFantasyTheme.goldBright)

                    Text(subtitle)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 0)
            }

            Button {
                HapticManager.medium()
                SFXManager.shared.play(.uiTap)
                onSignUp()
            } label: {
                Text(ctaLabel)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .frame(maxWidth: .infinity)
                    .frame(height: 44)
            }
            .buttonStyle(.compactPrimary)
        }
        .padding(LayoutConstants.spaceMD)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.gold.opacity(0.08),
                glowIntensity: 0.5,
                cornerRadius: LayoutConstants.cardRadius
            )
        )
        .innerBorder(
            cornerRadius: LayoutConstants.cardRadius - 2,
            inset: 2,
            color: DarkFantasyTheme.gold.opacity(0.12)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(DarkFantasyTheme.gold.opacity(0.3), lineWidth: 1)
        )
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.3), radius: 4, y: 2)
    }

    // MARK: - Soft Variant

    private var softBody: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            iconBadge

            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(title)
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Text(subtitle)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(2)
            }

            Spacer(minLength: LayoutConstants.spaceXS)

            Button {
                HapticManager.medium()
                SFXManager.shared.play(.uiTap)
                onSignUp()
            } label: {
                Text(ctaLabel)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .buttonStyle(.compactPrimary)

            if onDismiss != nil {
                Button {
                    withAnimation { dismissed = true }
                    onDismiss?()
                } label: {
                    Image(systemName: "xmark")
                        .font(DarkFantasyTheme.body.bold())
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                        .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Dismiss")
            }
        }
        .padding(LayoutConstants.spaceSM)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .fill(DarkFantasyTheme.bgElevated)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(DarkFantasyTheme.gold.opacity(0.3), lineWidth: 1)
        )
    }

    // MARK: - Strip Variant

    /// The hero gate's nudge (Art, 2026-12-21: "незаметная и шаблонная"):
    /// a forged well with the key medal biting into its left edge, the ask in
    /// Pirata with one honest line under it, and a small gold plate to tap.
    /// Still smaller than ENTER, so ENTER stays the main action.
    private var stripBody: some View {
        Button {
            HapticManager.medium()
            SFXManager.shared.play(.uiTap)
            onSignUp()
        } label: {
            HStack(spacing: LayoutConstants.spaceSM) {
                Color.clear.frame(width: 44, height: 1)   // room for the medal (a bare Color.clear grew the strip to fill the screen)
                VStack(alignment: .leading, spacing: 1) {
                    Text(hasProgress ? "Save Your Progress" : "Playing as Guest")
                        .font(DarkFantasyTheme.cardTitle)
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                        .lineLimit(1)
                        .minimumScaleFactor(0.75)
                    Text(hasProgress ? "Guest heroes can be lost for good" : "Sign up to keep your heroes")
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                Spacer(minLength: LayoutConstants.spaceXS)
                Text(hasProgress ? "Save" : "Sign Up")
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.textOnGold)
                    .lineLimit(1)
                    .padding(.horizontal, LayoutConstants.spaceMD)
                    .frame(minWidth: 84, minHeight: 38)
                    .background(ForgedPlate(family: .gold))
            }
            .padding(.leading, LayoutConstants.spaceSM)
            .padding(.trailing, LayoutConstants.spaceSM)
            .padding(.vertical, LayoutConstants.spaceSM)
            .frame(minHeight: LayoutConstants.touchMin)
            .fixedSize(horizontal: false, vertical: true)
            .forgedWell(tint: DarkFantasyTheme.gold)
            .overlay(alignment: .leading) {
                GuestKeyMedal()
                    .frame(width: 62, height: 62)
                    .offset(x: -10)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(title) \(ctaLabel.capitalized)")
    }

    // MARK: - Icon Badge

    private var iconBadge: some View {
        Image("icon-padlock")
            .resizable()
            .aspectRatio(contentMode: .fit)
            .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
    }
}

// MARK: - Previews

#Preview("Prominent · No progress") {
    ZStack {
        DarkFantasyTheme.bgPrimary.ignoresSafeArea()
        GuestGateCTA(
            variant: .prominent,
            hasProgress: false,
            onSignUp: {}
        )
        .padding(LayoutConstants.spaceMD)
    }
}

#Preview("Prominent · Has progress") {
    ZStack {
        DarkFantasyTheme.bgPrimary.ignoresSafeArea()
        GuestGateCTA(
            variant: .prominent,
            hasProgress: true,
            onSignUp: {}
        )
        .padding(LayoutConstants.spaceMD)
    }
}

#Preview("Soft · Dismissible") {
    ZStack {
        DarkFantasyTheme.bgPrimary.ignoresSafeArea()
        GuestGateCTA(
            variant: .soft,
            hasProgress: true,
            onSignUp: {},
            onDismiss: {}
        )
        .padding(LayoutConstants.spaceMD)
    }
}

/// The key medal on the guest nudge, breathing a slow gold glint so the
/// strip catches the eye without shouting over ENTER.
private struct GuestKeyMedal: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false

    var body: some View {
        Image("dialog-medal-key")
            .resizable()
            .scaledToFit()
            .shadow(color: DarkFantasyTheme.gold.opacity(lit ? 0.55 : 0.15), radius: lit ? 10 : 4)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4, y: 3)
            .rotationEffect(.degrees(lit ? 4 : -4))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) { lit = true }
            }
            .accessibilityHidden(true)
    }
}
