import SwiftUI

// Every button here is a painted plate of the «Плита» kit (Art, 2026-12-18) —
// `ForgedPlate` in `ForgedKit.swift`. A style picks the plate's metal, its
// size and its lettering; `ForgedButtonChrome` does the rest the same way for
// all of them:
//   • pressed and disabled are their own painted plates — no brightness or
//     opacity tricks, and the caption sinks one point with the face;
//   • a press lights the plate (the dual shadow: accent glow + depth); at rest
//     it carries the depth shadow only;
//   • `.buttonLoading(true)` keeps the caption and turns a cog at each end;
//   • the tap sound, as before.
// Apple and Google sign-in keep their own look: their brand rules ask for it.

// MARK: - Shared chrome

/// The plate under a caption, with everything a painted button shares.
private struct ForgedButtonChrome: View {
    enum Layout {
        /// As wide as it is offered, at a fixed height.
        case fullWidth(height: CGFloat)
        /// Hugs its caption; never lower than `minHeight`.
        case hug(minHeight: CGFloat, horizontal: CGFloat)
        /// The caption sets its own frame (the plate just sits behind it).
        case natural
    }

    @Environment(\.isEnabled) private var environmentEnabled
    @Environment(\.forgedLoading) private var loading

    let configuration: ButtonStyleConfiguration
    var family: ForgedPlateFamily = .gold
    /// The style's own switch (`.primary(enabled:)`); `.disabled()` counts too.
    var styleEnabled: Bool = true
    var layout: Layout = .fullWidth(height: LayoutConstants.buttonHeightLG)
    var font: Font = DarkFantasyTheme.buttonLabel
    var fontSize: CGFloat = 18
    var tracking: CGFloat = 0.5
    /// Pirata One is a lowercase face: captions are title case (2026-12-21).
    var uppercase: Bool = false
    /// Caption colour; nil = the plate's own ink.
    var ink: Color? = nil
    /// A wash of colour over the plate's face (toggles that mean a colour).
    var faceTint: Color? = nil
    /// The light of a press. Clear = the depth shadow only.
    var glow: Color = .clear
    var sound: SFX = .uiTap
    /// Dims the whole button (an unselected toggle).
    var dimmed: Bool = false

    private var isHug: Bool {
        if case .hug = layout { return true }
        return false
    }

    var body: some View {
        // A busy button is usually also `.disabled`: it keeps its own plate, not the grey one.
        let enabled = loading || (styleEnabled && environmentEnabled)
        let pressed = configuration.isPressed && enabled
        let state: ForgedPlateState = enabled ? (pressed ? .pressed : .normal) : .disabled
        let colour = enabled ? (ink ?? family.ink) : family.disabledInk

        caption(colour: colour, pressed: pressed)
            .background { plate(state: state, pressed: pressed) }
            .contentShape(Rectangle())
            .opacity(dimmed ? 0.6 : 1)
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed && enabled { SFXManager.shared.play(sound) }
            }
    }

    @ViewBuilder
    private func caption(colour: Color, pressed: Bool) -> some View {
        let text = configuration.label
            .font(font)
            .textCase(uppercase ? .uppercase : nil)
            .tracking(tracking)
            .foregroundStyle(colour)
            // A caption never runs past the plate: one line, shrinking before it
            // reaches the end caps (Art, 2026-12-19 polish pass).
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .shadow(color: family.inkShadow, radius: 0, y: 1)
            // Pirata sits a touch low in its line box.
            .padding(.bottom, fontSize * 0.06)
            .offset(y: pressed ? 1 : 0)
        switch layout {
        case .fullWidth(let height):
            text
                // Clear of the end rivets.
                .padding(.horizontal, height * 0.3)
                .frame(maxWidth: .infinity)
                .frame(height: height)
        case .hug(let minHeight, let horizontal):
            text
                // A busy compact button has no room for cogs beside its caption:
                // the caption gives way to them and comes back, same width.
                .opacity(loading ? 0 : 1)
                .padding(.horizontal, max(horizontal, minHeight * 0.4))
                .frame(minHeight: minHeight)
        case .natural:
            text
        }
    }

    private func plate(state: ForgedPlateState, pressed: Bool) -> some View {
        ZStack {
            ForgedPlate(family: family, state: state)
            if let faceTint {
                GeometryReader { geo in
                    let h = geo.size.height
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                        .fill(faceTint)
                        .padding(.top, h * ForgedKitMetrics.plateFaceTop)
                        .padding(.bottom, h * ForgedKitMetrics.plateFaceBottom)
                        .padding(.horizontal, h * ForgedKitMetrics.plateFaceSide)
                }
            }
            if loading {
                ForgedBusyCogs(centred: isHug)
            }
        }
        .compositingGroup()
        .shadow(color: pressed ? glow : .clear, radius: 12)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 3, y: 2)
    }
}

/// The cogs of a busy button: one at each end of the plate, turning against
/// each other, or — on a compact button — the pair meshed in the middle.
private struct ForgedBusyCogs: View {
    var centred: Bool

    var body: some View {
        GeometryReader { geo in
            let h = geo.size.height
            let diameter = h * 0.58
            Group {
                if centred {
                    // Meshed: centres one pitch circle apart, the second cog half a tooth round.
                    HStack(spacing: -diameter * 0.055) {
                        ForgedCog(diameter: diameter, clockwise: true)
                        ForgedCog(diameter: diameter, clockwise: false, phase: 7.5)
                    }
                } else {
                    HStack(spacing: 0) {
                        ForgedCog(diameter: diameter, clockwise: true)
                        Spacer(minLength: 0)
                        ForgedCog(diameter: diameter, clockwise: false)
                    }
                    .padding(.horizontal, h * 0.42 - diameter / 2)
                }
            }
            .frame(width: geo.size.width, height: h)
        }
        .allowsHitTesting(false)
    }
}

// MARK: - Primary Button (the one gold call to action)
// Full width, 56 pt, gold plate, dark lettering.

struct PrimaryButtonStyle: ButtonStyle {
    var isEnabled: Bool = true

    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .gold,
            styleEnabled: isEnabled,
            glow: DarkFantasyTheme.goldGlow,
            sound: .uiTapHeavy
        )
    }
}

// MARK: - Secondary Button (blued iron)

struct SecondaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .iron,
            layout: .fullWidth(height: LayoutConstants.buttonHeightMD),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16
        )
    }
}

// MARK: - Danger Button (crimson enamel)

struct DangerButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .crimson,
            layout: .fullWidth(height: LayoutConstants.buttonHeightMD),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            glow: DarkFantasyTheme.dangerGlow,
            sound: .uiTapHeavy
        )
    }
}

// MARK: - Ghost Button (the quiet outline — tertiary)

struct GhostButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .smoke,
            layout: .fullWidth(height: LayoutConstants.buttonHeightMD),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16
        )
    }
}

// MARK: - Nav Grid Button (Hub navigation tiles)

struct NavGridButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .iron,
            layout: .fullWidth(height: LayoutConstants.navButtonHeight),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            tracking: 1
        )
    }
}

// MARK: - Combat Toggle Button (1X / 2X speed, AUTO — gold when on)

struct CombatToggleButtonStyle: ButtonStyle {
    var isActive: Bool
    var height: CGFloat = LayoutConstants.buttonHeightMD

    func makeBody(configuration: Configuration) -> some View {
        let family: ForgedPlateFamily = isActive ? .gold : .iron
        ForgedButtonChrome(
            configuration: configuration,
            family: family,
            layout: .fullWidth(height: height),
            tracking: 0,
            uppercase: false
        )
    }
}

// MARK: - Combat Control Button (SKIP — neutral action)

struct CombatControlButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .iron,
            layout: .fullWidth(height: LayoutConstants.buttonHeightMD),
            tracking: 0,
            uppercase: false
        )
    }
}

// MARK: - Combat Forfeit Button (icon on the square iron plate, danger accent)

struct CombatForfeitButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .foregroundStyle(DarkFantasyTheme.danger)
            .offset(y: pressed ? 1 : 0)
            .frame(width: LayoutConstants.buttonHeightMD, height: LayoutConstants.buttonHeightMD)
            .background(
                ForgedIconPlate(kind: .iron, state: pressed ? .pressed : .normal)
                    .shadow(color: pressed ? DarkFantasyTheme.dangerGlow : .clear, radius: 10)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 3, y: 2)
            )
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { SFXManager.shared.play(.uiTapHeavy) }
            }
    }
}

// MARK: - Close Button (X — modal dismiss)
// The round iron stud with a forged cross. Call sites still pass
// `GameGlyph("xmark")` as the label; it keeps the layout and the
// accessibility, the painted cross is what shows.

struct CloseButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .font(.system(size: 14, weight: .bold))
            .opacity(0)
            .frame(width: 32, height: 32)
            .background(
                ForgedIconPlate(kind: .round, state: pressed ? .pressed : .normal)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 2, y: 1)
            )
            .overlay(
                Image("fk-mark-cross")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 13, height: 13)
                    .offset(y: pressed ? 1 : 0)
                    .accessibilityHidden(true)
            )
            // 32 to the eye, 48 to the finger.
            .contentShape(Rectangle().inset(by: -8))
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { SFXManager.shared.play(.uiClose) }
            }
    }
}

// MARK: - Icon button (a glyph on a forged plate)

/// A glyph on the kit's square iron, square gold or round plate: back, settings
/// and other header buttons. The pressed plate is painted; the glyph sinks 1 pt.
/// The touch area stays at least `LayoutConstants.touchMin`.
struct ForgedIconButtonStyle: ButtonStyle {
    var kind: ForgedIconPlateKind = .iron
    var size: CGFloat = 40

    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .offset(y: pressed ? 1 : 0)
            .frame(width: size, height: size)
            .background(
                ForgedIconPlate(kind: kind, state: pressed ? .pressed : .normal)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 2, y: 1)
            )
            .frame(minWidth: LayoutConstants.touchMin, minHeight: LayoutConstants.touchMin)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == ForgedIconButtonStyle {
    /// A header glyph on a forged plate (`.iron`, `.gold`, `.round`).
    static func forgedIcon(_ kind: ForgedIconPlateKind = .iron, size: CGFloat = 40) -> ForgedIconButtonStyle {
        ForgedIconButtonStyle(kind: kind, size: size)
    }
}

// MARK: - Back (the painted gold arrow)

/// Back: the painted gold arrow (`ui-back-gold`) on its own, no plate under it
/// (2026-12-19, Art: the thin arrow on the iron plate was hard to see and the
/// plate read as a second background). An ink drop and a dark halo lift it off
/// busy backdrops; pressed it dims and sinks 1 pt. Touch area `touchMin`.
struct ForgedBackButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 2)
            .dualShadow(glowColor: DarkFantasyTheme.bgAbyss.opacity(0.55), glowRadius: 6, depth: .text)
            .opacity(pressed ? 0.8 : 1)
            .offset(y: pressed ? 1 : 0)
            .frame(minWidth: LayoutConstants.touchMin, minHeight: LayoutConstants.touchMin)
            .contentShape(Rectangle())
    }
}

extension ButtonStyle where Self == ForgedBackButtonStyle {
    /// The painted gold back arrow, no plate.
    static var forgedBack: ForgedBackButtonStyle { ForgedBackButtonStyle() }
}

/// The painted gold back arrow at its header size. Use with `.forgedBack`.
struct ForgedBackArrow: View {
    var body: some View {
        Image("ui-back-gold")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: 34, height: 30)
            .accessibilityHidden(true)
    }
}

// MARK: - Social Auth Button (Apple / Google sign-in)
// Not painted: both brands set the look of their own sign-in button.

struct SocialAuthButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 22, weight: .bold))
            .foregroundStyle(.white)
            .frame(maxWidth: .infinity)
            .frame(height: LayoutConstants.buttonHeightLG)
            .background(
                RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius)
                    .fill(DarkFantasyTheme.bgAbyss)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius)
                    .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
            )
            .opacity(configuration.isPressed ? 0.85 : 1)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { SFXManager.shared.play(.uiTapHeavy) }
            }
    }
}

// MARK: - Compact Primary Button (inline gold action — purchases, claims)
// Hugs its caption instead of filling the width.

struct CompactPrimaryButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .gold,
            layout: .hug(minHeight: LayoutConstants.buttonHeightSM, horizontal: LayoutConstants.spaceMD),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            tracking: 0,
            uppercase: false,
            glow: DarkFantasyTheme.goldGlow,
            sound: .uiTapHeavy
        )
    }
}

// MARK: - Danger Compact Button (inline danger action — REVENGE, delete)

struct DangerCompactButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .crimson,
            // "Reset · 50 Gems" ran from rivet to rivet at 12.
            layout: .hug(minHeight: 32, horizontal: LayoutConstants.spaceMD),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            tracking: 0,
            uppercase: false,
            glow: DarkFantasyTheme.dangerGlow,
            sound: .uiTapHeavy
        )
        // The plate stays 32 pt; the tap area reaches the 48 pt floor.
        .contentShape(Rectangle().inset(by: -8))
    }
}

// MARK: - Compact Outline Button (BOOST, UNLOCK — the outline plate, lettered in a colour)

struct CompactOutlineButtonStyle: ButtonStyle {
    var color: Color = DarkFantasyTheme.textSecondary
    /// Kept for its call sites; the plate brings its own fill.
    var fillOpacity: Double = 0.08

    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .smoke,
            layout: .hug(minHeight: LayoutConstants.buttonHeightSM, horizontal: LayoutConstants.spaceMD),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            tracking: 0,
            uppercase: false,
            ink: color
        )
    }
}

// MARK: - Danger Outline Button (full-width outline, danger lettering — Logout)

struct DangerOutlineButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .smoke,
            layout: .fullWidth(height: LayoutConstants.buttonHeightMD),
            ink: DarkFantasyTheme.danger,
            glow: DarkFantasyTheme.dangerGlow,
            sound: .uiTapHeavy
        )
    }
}

// MARK: - Neutral Button (full-width iron — Link Account, settings actions)

struct NeutralButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .iron,
            layout: .fullWidth(height: LayoutConstants.buttonHeightMD),
            tracking: 0,
            uppercase: false
        )
    }
}

// MARK: - Color Toggle Button (bets, zone selectors — on = lit)
// Gold when its colour is gold; any other colour washes the outline plate's
// face and letters it, so a zone keeps the colour that names it.

struct ColorToggleButtonStyle: ButtonStyle {
    var isActive: Bool
    var activeColor: Color = DarkFantasyTheme.gold
    var height: CGFloat = LayoutConstants.buttonHeightSM

    func makeBody(configuration: Configuration) -> some View {
        let gold = activeColor == DarkFantasyTheme.gold
        let family: ForgedPlateFamily = (isActive && gold) ? .gold : .smoke
        let ink: Color? = isActive ? (gold ? nil : DarkFantasyTheme.textPrimary) : DarkFantasyTheme.textSecondary
        let wash: Color? = (isActive && !gold) ? activeColor.opacity(0.45) : nil
        ForgedButtonChrome(
            configuration: configuration,
            family: family,
            layout: .fullWidth(height: height),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            tracking: 0,
            uppercase: false,
            ink: ink,
            faceTint: wash,
            dimmed: !isActive
        )
    }
}

// MARK: - Fight Button (the combat call to action — ember enamel)
// Used in: Arena opponent sheet, Dungeon boss card. No animation: the press is
// the painted pressed plate and the light under it.

struct FightButtonStyle: ButtonStyle {
    var accentColor: Color = DarkFantasyTheme.arenaRankGold

    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .ember,
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            uppercase: false,
            glow: accentColor.opacity(0.55),
            sound: .uiTapHeavy
        )
    }
}

// MARK: - Compact Fight Button (hugging ember action — Refresh, secondary combat actions)

struct CompactFightButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .ember,
            layout: .hug(minHeight: LayoutConstants.buttonHeightSM, horizontal: LayoutConstants.spaceMD),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            tracking: 1,
            sound: .uiTapHeavy
        )
    }
}

// MARK: - Scale Press Style (pure press feedback — no chrome)
// Replaces: AppearanceButtonStyle, EditorAppearanceButtonStyle, CardTapStyle
// Uses opacity instead of scale for consistency

struct ScalePressStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.9  // kept for API compat, ignored

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { SFXManager.shared.play(.uiTap) }
            }
    }
}

// MARK: - Convenience Extensions

extension ButtonStyle where Self == PrimaryButtonStyle {
    static var primary: PrimaryButtonStyle { PrimaryButtonStyle() }
    static func primary(enabled: Bool) -> PrimaryButtonStyle { PrimaryButtonStyle(isEnabled: enabled) }
}

extension ButtonStyle where Self == SecondaryButtonStyle {
    static var secondary: SecondaryButtonStyle { SecondaryButtonStyle() }
}

extension ButtonStyle where Self == GhostButtonStyle {
    static var ghost: GhostButtonStyle { GhostButtonStyle() }
}

extension ButtonStyle where Self == NavGridButtonStyle {
    static var navGrid: NavGridButtonStyle { NavGridButtonStyle() }
}

extension ButtonStyle where Self == DangerButtonStyle {
    static var danger: DangerButtonStyle { DangerButtonStyle() }
}

extension ButtonStyle where Self == ScalePressStyle {
    static var scalePress: ScalePressStyle { ScalePressStyle() }
    static func scalePress(_ scale: CGFloat) -> ScalePressStyle { ScalePressStyle(pressedScale: scale) }
}

extension ButtonStyle where Self == CombatToggleButtonStyle {
    static func combatToggle(isActive: Bool, height: CGFloat = LayoutConstants.buttonHeightMD) -> CombatToggleButtonStyle {
        CombatToggleButtonStyle(isActive: isActive, height: height)
    }
}

extension ButtonStyle where Self == CombatControlButtonStyle {
    static var combatControl: CombatControlButtonStyle { CombatControlButtonStyle() }
}

extension ButtonStyle where Self == CombatForfeitButtonStyle {
    static var combatForfeit: CombatForfeitButtonStyle { CombatForfeitButtonStyle() }
}

extension ButtonStyle where Self == CloseButtonStyle {
    static var closeButton: CloseButtonStyle { CloseButtonStyle() }
}

extension ButtonStyle where Self == SocialAuthButtonStyle {
    static var socialAuth: SocialAuthButtonStyle { SocialAuthButtonStyle() }
}

extension ButtonStyle where Self == FightButtonStyle {
    static var fight: FightButtonStyle { FightButtonStyle() }
    static func fight(accent: Color) -> FightButtonStyle { FightButtonStyle(accentColor: accent) }
}

extension ButtonStyle where Self == CompactPrimaryButtonStyle {
    static var compactPrimary: CompactPrimaryButtonStyle { CompactPrimaryButtonStyle() }
}

extension ButtonStyle where Self == DangerCompactButtonStyle {
    static var dangerCompact: DangerCompactButtonStyle { DangerCompactButtonStyle() }
}

extension ButtonStyle where Self == CompactFightButtonStyle {
    static var compactFight: CompactFightButtonStyle { CompactFightButtonStyle() }
}

extension ButtonStyle where Self == CompactOutlineButtonStyle {
    static func compactOutline(color: Color, fillOpacity: Double = 0.08) -> CompactOutlineButtonStyle {
        CompactOutlineButtonStyle(color: color, fillOpacity: fillOpacity)
    }
}

extension ButtonStyle where Self == DangerOutlineButtonStyle {
    static var dangerOutline: DangerOutlineButtonStyle { DangerOutlineButtonStyle() }
}

extension ButtonStyle where Self == NeutralButtonStyle {
    static var neutral: NeutralButtonStyle { NeutralButtonStyle() }
}

extension ButtonStyle where Self == ColorToggleButtonStyle {
    static func colorToggle(isActive: Bool, color: Color = DarkFantasyTheme.gold, height: CGFloat = LayoutConstants.buttonHeightSM) -> ColorToggleButtonStyle {
        ColorToggleButtonStyle(isActive: isActive, activeColor: color, height: height)
    }
}

// MARK: - Get More Button (currency purchase — the ember plate: on the outline
// plate it sank into the counter, Art 2026-12-24; gold is taken by the tab below)
// Used in: Shop currency bar

struct GetMoreButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .ember,
            layout: .hug(minHeight: 44, horizontal: LayoutConstants.spaceMD),
            font: DarkFantasyTheme.buttonLabelCompact,
            fontSize: 16,
            tracking: 1,
            glow: DarkFantasyTheme.goldGlow,
            sound: .uiTapHeavy
        )
    }
}

extension ButtonStyle where Self == GetMoreButtonStyle {
    static var getMore: GetMoreButtonStyle { GetMoreButtonStyle() }
}

// MARK: - Premium Button (amethyst enamel — special offers)
// The caption sets its own frame, as its call sites always have.
// Used in: CurrencyPurchaseView Special tab, PremiumPurchaseView

struct PremiumButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        ForgedButtonChrome(
            configuration: configuration,
            family: .amethyst,
            // Was `.natural`: callers that set no frame let the caption run
            // into the end caps ("BUY POINTS", 2026-12-19).
            layout: .fullWidth(height: LayoutConstants.buttonHeightLG),
            glow: DarkFantasyTheme.premiumPink.opacity(0.35),
            sound: .uiTapHeavy
        )
    }
}

extension ButtonStyle where Self == PremiumButtonStyle {
    static var premium: PremiumButtonStyle { PremiumButtonStyle() }
}
