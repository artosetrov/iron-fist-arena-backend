import SwiftUI

/// The hero header: one forged-iron medallion layout in every context
/// (hub, arena, dungeon, hero) since 2026-12-17.
///
/// The portrait sits in a medallion whose ring is the XP bar, the level on a
/// shield under it, a red dot for unspent stat points; name + the hero's forged
/// HP bar beside it (its number only while wounded); gold / gems / stamina as chips on
/// the right (gems on hub and hero only, as before): the kit's smoke plates, one
/// width for the column, the icon standing over each plate's left end. Near a
/// level-up (≥90% XP) the ring glows. No card: on the hub it sits on the
/// screen's `bgPrimary`, the city map fading in from halfway down it
/// (`HubView`); in the other contexts the widget draws
/// `DarkFantasyTheme.hudFade` behind itself.
@MainActor
struct UnifiedHeroWidget: View {
    let character: Character
    let context: WidgetContext
    var showCurrencies: Bool = true
    var onTap: (() -> Void)? = nil

    @Environment(AppState.self) private var appState
    @State private var lowHPPulse = false
    @State private var levelReadyPulse = false

    enum WidgetContext {
        case hub
        case arena
        case dungeon
        case hero
    }

    private var hpPercent: Double { character.hpPercentage }
    private var isCriticalHP: Bool { hpPercent < 0.25 }
    private var isInjured: Bool { character.currentHp < character.maxHp }
    private var isStaminaLow: Bool { character.maxStamina > 0 && Double(character.currentStamina) / Double(character.maxStamina) < 0.15 }
    private var statPointsAvailable: Int { character.statPoints ?? 0 }

    private func formatGold(_ n: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: n)) ?? "\(n)"
    }

    var body: some View {
        if context == .hub {
            // HubView: bgPrimary behind it, the city map fading in from its middle.
            hubMedallionLayout
        } else {
            hubMedallionLayout
                .background {
                    DarkFantasyTheme.hudFade
                        .padding(.horizontal, -LayoutConstants.screenPadding)
                        .padding(.top, -LayoutConstants.spaceMD)
                        .padding(.bottom, -LayoutConstants.space2XL)
                        .allowsHitTesting(false)
                }
        }
    }

    // MARK: - Hub Medallion Layout (2026-12-16)

    private var isNearLevelUp: Bool { character.xpPercentage >= 0.9 }

    private var hubMedallionLayout: some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
            Button {
                onTap?()
            } label: {
                medallion
            }
            .buttonStyle(.plain)
            .accessibilityLabel("\(character.characterName), level \(character.level)")
            .accessibilityValue(isNearLevelUp ? "Almost at the next level" : "\(Int(character.xpPercentage * 100)) percent to next level")
            .accessibilityHint(statPointsAvailable > 0 ? "\(statPointsAvailable) stat points to spend. Opens your hero." : "Opens your hero.")

            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(character.characterName)
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.medallionParchment)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)

                medallionHpBar
            }
            .padding(.top, LayoutConstants.spaceSM)
            .frame(maxWidth: .infinity, alignment: .leading)
            .contentShape(Rectangle())
            .onTapGesture { onTap?() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Health \(character.currentHp) of \(character.maxHp)")
            .accessibilityHint(isInjured ? "Wounded — use a health potion to recover" : "Health at full")

            VStack(alignment: .trailing, spacing: LayoutConstants.spaceXS + LayoutConstants.space2XS) {
                if showCurrencies {
                    medallionChip(
                        icon: "icon-gold",
                        text: compactAmount(character.gold),
                        color: DarkFantasyTheme.textGold,
                        label: "Gold \(formatGold(character.gold))",
                        word: "gold"
                    )
                    if context == .hub || context == .hero {
                    medallionChip(
                        icon: "icon-gems",
                        text: compactAmount(character.gems ?? 0),
                        color: DarkFantasyTheme.cyan,
                        label: "Gems \(character.gems ?? 0)",
                        word: "gems"
                    )
                    }
                }
                medallionChip(
                    icon: "icon-stamina",
                    text: "\(character.currentStamina)",
                    color: isStaminaLow ? DarkFantasyTheme.danger : DarkFantasyTheme.stamina,
                    label: "Stamina \(character.currentStamina) of \(character.maxStamina)",
                    word: "stamina"
                )
            }
            // One width for the column: the widest chip sets it.
            .fixedSize(horizontal: true, vertical: false)
        }
        .animation(MotionConstants.smooth, value: hpPercent)
        .onAppear {
            if isNearLevelUp { withAnimation(MotionConstants.pulse) { levelReadyPulse = true } }
            if isCriticalHP { withAnimation(MotionConstants.pulse) { lowHPPulse = true } }
        }
        .onChange(of: isNearLevelUp) { _, near in
            if near {
                withAnimation(MotionConstants.pulse) { levelReadyPulse = true }
            } else {
                withAnimation(MotionConstants.smooth) { levelReadyPulse = false }
            }
        }
        .onChange(of: isCriticalHP) { _, critical in
            if critical {
                withAnimation(MotionConstants.pulse) { lowHPPulse = true }
            } else {
                withAnimation(MotionConstants.smooth) { lowHPPulse = false }
            }
        }
        .onDisappear {
            // NavigationStack keeps the hub alive — stop the loops.
            levelReadyPulse = false
            lowHPPulse = false
        }
    }

    private var medallion: some View {
        let size = LayoutConstants.medallionSize
        let ring = LayoutConstants.medallionRingWidth
        let ringInset = ring / 2 + 3
        let portrait = size - (ring + 8) * 2

        return ZStack {
            Circle()
                .fill(DarkFantasyTheme.medallionIron)

            Circle()
                .stroke(DarkFantasyTheme.medallionIronTrack, lineWidth: ring + 2)
                .padding(ringInset)

            Circle()
                .trim(from: 0, to: character.xpPercentage)
                .stroke(
                    DarkFantasyTheme.medallionXp,
                    style: StrokeStyle(lineWidth: ring, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .padding(ringInset)
                .animation(.easeInOut(duration: MotionConstants.epic), value: character.xpPercentage)

            Circle()
                .stroke(DarkFantasyTheme.medallionRim, lineWidth: 1.5)

            AvatarImageView(
                skinKey: character.avatar,
                characterClass: character.characterClass,
                size: portrait,
                deterministicSeed: character.id
            )
            .clipShape(Circle())
            .overlay(Circle().stroke(DarkFantasyTheme.medallionRim, lineWidth: 1.5))

            if isCriticalHP {
                Circle()
                    .fill(DarkFantasyTheme.danger.opacity(lowHPPulse ? 0.3 : 0))
                    .frame(width: portrait, height: portrait)
            }

            if isNearLevelUp {
                Circle()
                    .stroke(DarkFantasyTheme.goldBright, lineWidth: 2)
                    .shadow(color: DarkFantasyTheme.goldGlow, radius: 10)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
                    .opacity(levelReadyPulse ? 1 : 0.35)
            }
        }
        .frame(width: size, height: size)
        // The gate arrival flies the hero into this medallion (hub only).
        .onGeometryChange(for: CGRect.self) { proxy in
            proxy.frame(in: .global)
        } action: { frame in
            if context == .hub { appState.heroMedallionFrame = frame }
        }
        // The guided tutorial lights the hub's medallion (and starts there).
        .guideAnchor(context == .hub ? GuideAnchorID.hubHero : nil)
        .overlay(alignment: .bottom) {
            levelShield
                .offset(y: LayoutConstants.medallionShieldOverhang)
        }
        .overlay(alignment: .topTrailing) {
            if statPointsAvailable > 0 {
                Text("\(statPointsAvailable)")
                    .font(DarkFantasyTheme.body.bold())
                    .monospacedDigit()
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .padding(.horizontal, LayoutConstants.spaceXS)
                    .frame(minWidth: LayoutConstants.medallionPipSize, minHeight: LayoutConstants.medallionPipSize)
                    .background(Capsule().fill(DarkFantasyTheme.medallionPip))
                    .overlay(Capsule().stroke(DarkFantasyTheme.medallionParchment, lineWidth: 2))
                    .offset(x: LayoutConstants.space2XS, y: -LayoutConstants.space2XS)
                    .accessibilityHidden(true)
            }
        }
        .padding(.bottom, LayoutConstants.medallionShieldOverhang)
        .compositingGroup()
    }

    private var levelShield: some View {
        ZStack {
            MedallionShieldShape()
                .fill(DarkFantasyTheme.medallionIron)
            MedallionShieldShape()
                .stroke(DarkFantasyTheme.gold, style: StrokeStyle(lineWidth: 1.5, lineJoin: .round))
            Text("\(character.level)")
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .foregroundStyle(DarkFantasyTheme.medallionParchment)
                .offset(y: -LayoutConstants.spaceXS)
        }
        .frame(width: LayoutConstants.medallionShieldWidth, height: LayoutConstants.medallionShieldHeight)
    }

    /// The hero's forged bar (heart ruby) under the name — the same bar as in the
    /// fight. Its number sits in the window, only while the hero is wounded; low
    /// HP darkens, cracks and pulses on its own.
    private var medallionHpBar: some View {
        ForgedHPBar(
            current: character.currentHp,
            maximum: character.maxHp,
            style: .hero,
            showsNumber: isInjured
        )
        .frame(maxWidth: LayoutConstants.medallionHpBarMaxWidth)
    }

    /// A counter on the kit's smoke plate (Art, 2026-12-26: "в стиле игры"; it was
    /// a code-drawn capsule). The icon is bigger than the plate and hangs over its
    /// left end; the number stands at the right end, so the column reads as a
    /// ledger. While the words are shown they sit between the two.
    private func medallionChip(icon: String, text: String, color: Color, label: String, word: String? = nil) -> some View {
        let iconSize = LayoutConstants.medallionChipIcon
        let overhang = LayoutConstants.medallionChipIconOverhang

        return HStack(spacing: LayoutConstants.spaceXS) {
            // The part of the icon that lies on the plate.
            Color.clear
                .frame(width: iconSize - overhang, height: 1)
            if let word, showsCurrencyWords {
                Text(word)
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .fixedSize()
            }
            Spacer(minLength: LayoutConstants.space2XS)
            Text(text)
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .foregroundStyle(color)
                .lineLimit(1)
                .fixedSize()
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
        }
        .padding(.trailing, LayoutConstants.spaceMS + LayoutConstants.space2XS)
        .frame(minWidth: LayoutConstants.medallionChipMinWidth, maxWidth: .infinity)
        .frame(height: LayoutConstants.medallionChipHeight)
        .background {
            ForgedPlate(family: .smoke)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.65), radius: 1.5, y: 1)
        }
        .overlay(alignment: .leading) {
            Image(icon)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: iconSize, height: iconSize)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 1.5, y: 1)
                .offset(x: -overhang)
        }
        // The overhang is part of the chip, so the name beside it keeps its gap.
        .padding(.leading, overhang)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    /// New heroes read the chips as three unlabeled numbers (gold vs stamina
    /// vs gems — QA 2026-12-16); the words go once the icons are familiar.
    private var showsCurrencyWords: Bool { character.level < 5 }

    /// 28712 → "28.7K", 1_250_000 → "1.2M", 3_400_000_000 → "3.4B"; below 10,000
    /// stays exact ("9,840"). Gold and gems have no ceiling (stamina has: its
    /// maximum), so the number never takes more than six characters and the
    /// plates keep their width. Cut, not rounded: the purse never shows more than it holds.
    private func compactAmount(_ n: Int) -> String {
        func short(_ unit: Int, _ suffix: String) -> String {
            let tenths = n / (unit / 10)
            let whole = tenths / 10
            let part = tenths % 10
            return part == 0 ? "\(whole)\(suffix)" : "\(whole).\(part)\(suffix)"
        }
        switch n {
        case 1_000_000_000...:
            return short(1_000_000_000, "B")
        case 1_000_000...:
            return short(1_000_000, "M")
        case 10_000...:
            return short(1_000, "K")
        default:
            return formatGold(n)
        }
    }

    // Pills removed — contextual actions now shown via NPC widget
}

// MARK: - Medallion level shield

/// Flat-topped heater shield the hub medallion hangs its level number on.
private struct MedallionShieldShape: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let inset: CGFloat = 1
        p.move(to: CGPoint(x: rect.minX + inset, y: rect.minY + inset))
        p.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.minY + inset))
        p.addLine(to: CGPoint(x: rect.maxX - inset, y: rect.height * 0.5))
        p.addLine(to: CGPoint(x: rect.midX, y: rect.maxY - inset))
        p.addLine(to: CGPoint(x: rect.minX + inset, y: rect.height * 0.5))
        p.closeSubpath()
        return p
    }
}

// MARK: - Preview

#if DEBUG
#Preview("Hub Context") {
    let mockChar = Character(
        id: "test-1",
        characterName: "Degon",
        characterClass: .warrior,
        origin: .human,
        avatar: "skin-warrior-001",
        level: 14,
        experience: 5500,
        gold: 18838,
        gems: 151,
        currentHp: 1030,
        maxHp: 1030,
        currentStamina: 180,
        maxStamina: 180,
        pvpRating: 1650,
        pvpWins: 42,
        pvpLosses: 18,
        pvpWinStreak: 3,
        firstWinToday: true,
        statPoints: 0
    )

    return UnifiedHeroWidget(
        character: mockChar,
        context: .hub,
        showCurrencies: true
    )
    .padding()
    .background(DarkFantasyTheme.bgPrimary)
    .environment(AppState())
}

#Preview("Arena Context") {
    let mockChar = Character(
        id: "test-2",
        characterName: "Shadowblade",
        characterClass: .rogue,
        origin: .orc,
        avatar: "skin-rogue-002",
        level: 22,
        experience: 8200,
        gold: 75000,
        gems: 320,
        currentHp: 95,
        maxHp: 95,
        currentStamina: 30,
        maxStamina: 30,
        pvpRating: 2150,
        pvpWins: 87,
        pvpLosses: 25,
        pvpWinStreak: 7,
        firstWinToday: false,
        statPoints: 0
    )

    return UnifiedHeroWidget(
        character: mockChar,
        context: .arena,
        showCurrencies: false
    )
    .padding()
    .background(DarkFantasyTheme.bgPrimary)
    .environment(AppState())
}

#Preview("Low HP + Potions") {
    let mockChar = Character(
        id: "test-3",
        characterName: "Grimhold",
        characterClass: .warrior,
        origin: .human,
        avatar: "skin-warrior-001",
        level: 15,
        experience: 5500,
        gold: 42500,
        gems: 150,
        currentHp: 35,
        maxHp: 180,
        currentStamina: 8,
        maxStamina: 30,
        pvpRating: 1650,
        pvpWins: 42,
        pvpLosses: 18,
        pvpWinStreak: 0,
        firstWinToday: false,
        statPoints: 2
    )

    return UnifiedHeroWidget(
        character: mockChar,
        context: .hub,
        showCurrencies: true
    )
    .padding()
    .background(DarkFantasyTheme.bgPrimary)
    .environment(AppState())
}

#Preview("Zero Stamina") {
    let mockChar = Character(
        id: "test-4",
        characterName: "Exhausted",
        characterClass: .mage,
        origin: .skeleton,
        avatar: "skin-mage-001",
        level: 10,
        experience: 3000,
        gold: 5000,
        gems: 20,
        currentHp: 200,
        maxHp: 200,
        currentStamina: 0,
        maxStamina: 180,
        pvpRating: 1200,
        pvpWins: 5,
        pvpLosses: 3,
        pvpWinStreak: 0,
        firstWinToday: false,
        statPoints: 0
    )

    return UnifiedHeroWidget(
        character: mockChar,
        context: .hub,
        showCurrencies: true
    )
    .padding()
    .background(DarkFantasyTheme.bgPrimary)
    .environment(AppState())
}
#endif
