import SwiftUI

// MARK: - Panel Card Modifier
// The painted panel of the «Плита» kit (`ForgedPanel`, 2026-12-18): an iron
// frame with cut corners and a gold hairline. A highlighted card glows gold.

struct PanelCardModifier: ViewModifier {
    var highlight: Bool = false

    func body(content: Content) -> some View {
        content
            .padding(LayoutConstants.cardPadding)
            .forgedPanel(small: true, glow: highlight ? DarkFantasyTheme.goldGlow : .clear)
    }
}

// MARK: - Rarity Card Modifier

struct RarityCardModifier: ViewModifier {
    let rarity: ItemRarity

    private var rarityColor: Color { DarkFantasyTheme.rarityColor(for: rarity) }
    private var isHighRarity: Bool { rarity == .epic || rarity == .legendary }

    func body(content: Content) -> some View {
        content
            .padding(LayoutConstants.cardPadding)
            .background(
                RadialGlowBackground(
                    baseColor: DarkFantasyTheme.bgTertiary,
                    glowColor: rarityColor,
                    glowIntensity: rarity == .legendary ? 0.15 : 0.10,
                    cornerRadius: LayoutConstants.cardRadius
                )
            )
            // Surface lighting — stronger for high rarity
            .surfaceLighting(
                cornerRadius: LayoutConstants.cardRadius,
                topHighlight: isHighRarity ? 0.10 : 0.06,
                bottomShadow: isHighRarity ? 0.15 : 0.10
            )
            .innerBorder(
                cornerRadius: LayoutConstants.cardRadius - 3,
                inset: 3,
                color: rarityColor.opacity(0.18)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                    .stroke(rarityColor, lineWidth: 2.5)
            )
            .cornerBrackets(color: rarityColor, length: isHighRarity ? 20 : 18)
            .cornerDiamonds(color: rarityColor, size: isHighRarity ? 7 : 6)
            // Flatten ornamental overlays into single GPU texture
            .compositingGroup()
            // Dual shadow
            .shadow(
                color: DarkFantasyTheme.rarityGlow(for: rarity),
                radius: rarity == .legendary ? 16 : 10,
                y: 2
            )
            .shadow(
                color: DarkFantasyTheme.bgAbyss.opacity(0.5),
                radius: 2,
                y: 1
            )
    }
}

// MARK: - Info Panel Modifier

struct InfoPanelModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .padding(LayoutConstants.cardPadding)
            .forgedPanel(small: true)
    }
}

// MARK: - Modal Overlay Modifier

struct ModalOverlayModifier: ViewModifier {
    /// Colour of the ornamental accents and the outer glow. Gold is the
    /// default; modals that mean something else (item rarity, danger, a
    /// stamina cost) pass their own. Hardcoding gold here is why this
    /// modifier sat unused while 34 modals hand-rolled the same frame.
    var accent: Color = DarkFantasyTheme.goldBright

    func body(content: Content) -> some View {
        content
            .padding(LayoutConstants.spaceLG)
            // The painted panel; the accent is the light around it.
            .forgedPanel(glow: accent.opacity(0.18))
    }
}

// MARK: - View Extensions

extension View {
    func panelCard(highlight: Bool = false) -> some View {
        modifier(PanelCardModifier(highlight: highlight))
    }

    func rarityCard(_ rarity: ItemRarity) -> some View {
        modifier(RarityCardModifier(rarity: rarity))
    }

    func infoPanel() -> some View {
        modifier(InfoPanelModifier())
    }

    func modalOverlay(accent: Color = DarkFantasyTheme.goldBright) -> some View {
        modifier(ModalOverlayModifier(accent: accent))
    }
}

// MARK: - Shadow Convenience Extensions

extension View {
    /// Standard card depth shadow (bgAbyss 0.4, radius 6, y 3).
    /// The most common single shadow in the codebase (~37 uses).
    func cardShadow() -> some View {
        shadow(color: DarkFantasyTheme.bgAbyss.opacity(ShadowDepth.card.abyssOpacity),
               radius: ShadowDepth.card.radius, y: ShadowDepth.card.yOffset)
    }

    /// Subtle text/stat readability shadow (bgAbyss 0.3, radius 2, y 1).
    func subtleShadow() -> some View {
        shadow(color: DarkFantasyTheme.bgAbyss.opacity(ShadowDepth.text.abyssOpacity),
               radius: ShadowDepth.text.radius, y: ShadowDepth.text.yOffset)
    }

    /// Badge capsule styling: padded capsule with tinted fill + stroke.
    func badgeCapsule(color: Color) -> some View {
        self
            .padding(.horizontal, LayoutConstants.spaceSM)
            .padding(.vertical, LayoutConstants.space2XS)
            .background(Capsule().fill(color.opacity(DarkFantasyTheme.opacityMild)))
            .overlay(Capsule().stroke(color.opacity(DarkFantasyTheme.opacityStrong), lineWidth: 1))
    }
}

// MARK: - Screen Background

struct ScreenBackground: ViewModifier {
    func body(content: Content) -> some View {
        content
            .background(DarkFantasyTheme.bgPrimary.ignoresSafeArea())
    }
}

extension View {
    func screenBackground() -> some View {
        modifier(ScreenBackground())
    }
}

// MARK: - Gold Divider (the forged rail with its gold boss)

struct GoldDivider: View {
    var body: some View {
        ForgedDivider()
    }
}

// MARK: - Ornamental Divider (the bare forged rail)

struct OrnamentalDivider: View {
    var body: some View {
        ForgedDivider(showsBoss: false, railHeight: 6)
    }
}
