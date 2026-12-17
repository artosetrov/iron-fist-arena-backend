import SwiftUI

/// Unified hero widget replacing HubCharacterCard, StaminaBarView header, and currency displays.
/// Adapts layout and actions based on context (Hub, Arena, Dungeon, Hero).
///
/// Layout (hub — CRIT-03 fix, 2026-04-10):
/// ┌───────────────────────────────────────────────────┐
/// │ [Avatar]  Name                         ⚡ 120/120 │
/// │ [Lv.14]  ████████ LEVEL 14 · 420/800 XP ████████ │  ← primary progress
/// │           [HP 820/1030  (only when injured)]      │  ← reserved space
/// │           💰 18,838  💎 151                        │
/// └───────────────────────────────────────────────────┘
///
/// Layout (hub — medallion, 2026-12-16): no card. A forged-iron medallion whose
/// ring is the XP bar, the level on a shield under it, a red dot for unspent stat
/// points; name + blood-red HP bar beside it (HP numbers only when wounded);
/// gold / gems / stamina as chips on the right. Near a level-up (≥90% XP) the
/// ring glows instead of the old "READY" text.
///
/// Layout (arena / dungeon / hero — unchanged):
/// ┌───────────────────────────────────────────────────┐
/// │ [Avatar]  Name                         ⚡ 120/120 │
/// │ [Lv.14]  ████████████ HP 1,030/1,030 ████████████ │
/// │           💰 18,838  💎 151                        │
/// └───────────────────────────────────────────────────┘
@MainActor
struct UnifiedHeroWidget: View {
    let character: Character
    let context: WidgetContext
    var showCurrencies: Bool = true
    var onTap: (() -> Void)? = nil

    @Environment(AppState.self) private var appState
    @State private var lowHPPulse = false
    @State private var statBadgePulse = false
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
            hubMedallionLayout
        } else {
            cardLayout
        }
    }

    private var cardLayout: some View {
        HStack(spacing: LayoutConstants.widgetGap) {
            // MARK: Left — Avatar with XP Ring + Level Badge
            avatarSection

            // MARK: Right — Name, HP bar, Resources
            VStack(alignment: .leading, spacing: LayoutConstants.widgetRowGap) {
                // Row 1: Name + Stamina
                HStack(spacing: LayoutConstants.spaceSM) {
                    Text(character.characterName)
                        .font(DarkFantasyTheme.section)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .lineLimit(1)

                    Spacer(minLength: 0)

                    staminaInlineView
                }

                // Row 2: Primary progress bar
                // - Hub: XP bar (primary) + conditional HP bar below (reserved space)
                // - Arena/Dungeon/Hero: HP bar (existing behaviour)
                if context == .hub {
                    xpBarSection
                    hubHpRow
                } else {
                    hpBarSection
                }

                // Row 3: Resources (gold + gems + stamina)
                resourcesRow
            }
        }
        .frame(minHeight: LayoutConstants.widgetMinHeight)
        .padding(.vertical, LayoutConstants.widgetPadding)
        .padding(.horizontal, LayoutConstants.widgetPaddingH)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.bgTertiary,
                glowIntensity: 0.4,
                cornerRadius: LayoutConstants.widgetRadius
            )
        )
        .surfaceLighting(cornerRadius: LayoutConstants.widgetRadius, topHighlight: 0.08, bottomShadow: 0.12)
        .innerBorder(cornerRadius: LayoutConstants.widgetRadius - 2, inset: 2, color: DarkFantasyTheme.borderMedium.opacity(0.15))
        .cornerBrackets(color: DarkFantasyTheme.gold.opacity(0.3), length: 14, thickness: 1.5)
        .compositingGroup()
        .cardShadow()
        .contentShape(Rectangle())
        .onTapGesture {
            onTap?()
        }
        .animation(MotionConstants.smooth, value: hpPercent)
        .onChange(of: isCriticalHP) { _, critical in
            if critical {
                withAnimation(MotionConstants.pulse) {
                    lowHPPulse = true
                }
            } else {
                withAnimation(MotionConstants.smooth) {
                    lowHPPulse = false
                }
            }
        }
        .onAppear {
            if isCriticalHP {
                withAnimation(MotionConstants.pulse) {
                    lowHPPulse = true
                }
            }
        }
        .onDisappear {
            // Stop continuous animations when widget leaves screen
            lowHPPulse = false
            statBadgePulse = false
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

                if isInjured {
                    Text("HP \(character.currentHp) / \(character.maxHp)")
                        .font(DarkFantasyTheme.body)
                        .monospacedDigit()
                        .foregroundStyle(isCriticalHP ? DarkFantasyTheme.textDanger : DarkFantasyTheme.medallionParchmentDim)
                }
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
                    medallionChip(
                        icon: "icon-gems",
                        text: "\(character.gems ?? 0)",
                        color: DarkFantasyTheme.cyan,
                        label: "Gems \(character.gems ?? 0)",
                        word: "gems"
                    )
                }
                medallionChip(
                    icon: "icon-stamina",
                    text: "\(character.currentStamina)",
                    color: isStaminaLow ? DarkFantasyTheme.danger : DarkFantasyTheme.stamina,
                    label: "Stamina \(character.currentStamina) of \(character.maxStamina)",
                    word: "stamina"
                )
            }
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
                .font(DarkFantasyTheme.buttonLabelCompact)
                .monospacedDigit()
                .foregroundStyle(DarkFantasyTheme.medallionParchment)
                .offset(y: -LayoutConstants.spaceXS)
        }
        .frame(width: LayoutConstants.medallionShieldWidth, height: LayoutConstants.medallionShieldHeight)
    }

    private var medallionHpBar: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                    .fill(DarkFantasyTheme.hpBloodTrack)
                RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                    .fill(DarkFantasyTheme.hpBloodFill)
                    .overlay(alignment: .top) {
                        Rectangle()
                            .fill(DarkFantasyTheme.hpBloodHighlight)
                            .frame(height: 3)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS))
                    .frame(width: geo.size.width * max(0, min(hpPercent, 1)))
            }
        }
        .frame(maxWidth: LayoutConstants.medallionHpBarMaxWidth)
        .frame(height: LayoutConstants.medallionHpBarHeight)
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .stroke(DarkFantasyTheme.medallionRim, lineWidth: 1)
        )
    }

    private func medallionChip(icon: String, text: String, color: Color, label: String, word: String? = nil) -> some View {
        HStack(spacing: LayoutConstants.spaceXS + LayoutConstants.space2XS) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.medallionChipIcon, height: LayoutConstants.medallionChipIcon)
            Text(text)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .monospacedDigit()
                .foregroundStyle(color)
            if let word, showsCurrencyWords {
                Text(word)
                    .font(DarkFantasyTheme.caption)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
            }
        }
        .padding(.leading, LayoutConstants.spaceXS + LayoutConstants.space2XS)
        .padding(.trailing, LayoutConstants.spaceMS)
        .frame(height: LayoutConstants.medallionChipHeight)
        .background(Capsule().fill(DarkFantasyTheme.medallionChipFill))
        .overlay(Capsule().stroke(DarkFantasyTheme.medallionChipBorder, lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }

    /// New heroes read the chips as three unlabeled numbers (gold vs stamina
    /// vs gems — QA 2026-12-16); the words go once the icons are familiar.
    private var showsCurrencyWords: Bool { character.level < 5 }

    /// 28712 → "28.7K", 1_250_000 → "1.2M"; below 10,000 stays exact ("9,840").
    private func compactAmount(_ n: Int) -> String {
        switch n {
        case 1_000_000...:
            return String(format: "%.1fM", Double(n) / 1_000_000).replacingOccurrences(of: ".0M", with: "M")
        case 10_000...:
            return String(format: "%.1fK", Double(n) / 1_000).replacingOccurrences(of: ".0K", with: "K")
        default:
            return formatGold(n)
        }
    }

    // MARK: - Avatar Section (fixed 72×72 square with XP Ring + Stat Badge)

    private var avatarSection: some View {
        let size = LayoutConstants.widgetAvatarFullSize
        let innerSize = size - LayoutConstants.widgetXpRingInset * 2

        return ZStack(alignment: .bottom) {
            // XP Ring background
            RoundedRectangle(cornerRadius: LayoutConstants.widgetAvatarRadius + 2)
                .stroke(DarkFantasyTheme.xpRingTrack, lineWidth: LayoutConstants.widgetXpRingWidth)

            // XP Ring fill
            XPRingShape()
                .trim(from: 0, to: character.xpPercentage)
                .stroke(
                    DarkFantasyTheme.xpRing,
                    style: StrokeStyle(lineWidth: LayoutConstants.widgetXpRingWidth, lineCap: .round)
                )
                .shadow(color: DarkFantasyTheme.xpRing.opacity(0.4), radius: 4)
                .animation(.easeInOut(duration: 1.0), value: character.xpPercentage)

            // Avatar image
            AvatarImageView(
                skinKey: character.avatar,
                characterClass: character.characterClass,
                size: innerSize
            )
            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.widgetAvatarRadius))

            // Corner diamond accents on avatar frame
            CornerDiamondOverlay(color: DarkFantasyTheme.xpRing.opacity(0.6), size: 3)

            // Level badge (bottom-left) with glow
            Text("Lv. \(character.level)")
                .font(DarkFantasyTheme.body.bold())
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .padding(.horizontal, LayoutConstants.spaceXS)
                .padding(.vertical, LayoutConstants.space2XS)
                .background(
                    Capsule()
                        .fill(DarkFantasyTheme.bgElevated)
                )
                .overlay(
                    Capsule()
                        .stroke(
                            LinearGradient(
                                colors: [DarkFantasyTheme.xpRing, DarkFantasyTheme.xpRing.opacity(0.5)],
                                startPoint: .top,
                                endPoint: .bottom
                            ),
                            lineWidth: 1
                        )
                )
                .shadow(color: DarkFantasyTheme.xpRing.opacity(0.3), radius: 4)
                .offset(y: LayoutConstants.space2XS)

            // Low HP red pulsing overlay
            if isCriticalHP {
                Circle()
                    .fill(DarkFantasyTheme.danger.opacity(lowHPPulse ? 0.3 : 0))
                    .animation(MotionConstants.pulse, value: lowHPPulse)
            }
        }
        .frame(width: size, height: size)
        // Stat points badge (top-right of avatar, pulsing)
        .overlay(alignment: .topTrailing) {
            if statPointsAvailable > 0 {
                Text("+\(statPointsAvailable)")
                    .font(DarkFantasyTheme.body.bold())
                .foregroundStyle(DarkFantasyTheme.textOnGold)
                .padding(.horizontal, LayoutConstants.spaceXS)
                .padding(.vertical, LayoutConstants.space2XS)
                .background(
                    Capsule()
                        .fill(DarkFantasyTheme.goldBright)
                )
                .overlay(
                    Capsule()
                        .stroke(DarkFantasyTheme.bgAbyss, lineWidth: 1.5)
                )
                .shadow(
                    color: DarkFantasyTheme.goldBright.opacity(statBadgePulse ? 0.8 : 0.2),
                    radius: statBadgePulse ? 8 : 3
                )
                .offset(x: 4, y: -4)
                .accessibilityLabel("\(statPointsAvailable) stat points available")
            }
        }
        .onAppear {
            if statPointsAvailable > 0 {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    statBadgePulse = true
                }
            }
        }
        .onChange(of: statPointsAvailable) { _, newVal in
            if newVal > 0 && !statBadgePulse {
                withAnimation(.easeInOut(duration: 1.0).repeatForever(autoreverses: true)) {
                    statBadgePulse = true
                }
            } else if newVal == 0 {
                statBadgePulse = false
            }
        }
    }

    // MARK: - Row 3: Resources (Gold + Gems + Stamina)

    private var resourcesRow: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            // Currencies (widget size — larger than compact for readability)
            if showCurrencies {
                CurrencyDisplay(
                    gold: character.gold,
                    gems: character.gems,
                    size: .widget,
                    showGems: context == .hub || context == .hero,
                    animated: false
                )
            }

            Spacer(minLength: 0)
        }
    }

    // MARK: - Stamina Inline Display (⚡ 85/120)

    private var staminaInlineView: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image("icon-stamina")
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)

            HStack(spacing: 0) {
                NumberTickUpText(
                    value: character.currentStamina,
                    color: isStaminaLow ? DarkFantasyTheme.danger : DarkFantasyTheme.stamina,
                    font: DarkFantasyTheme.section
                )
                Text("/\(character.maxStamina)")
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(
                        (isStaminaLow ? DarkFantasyTheme.danger : DarkFantasyTheme.stamina)
                            .opacity(0.6)
                    )
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Stamina \(character.currentStamina) of \(character.maxStamina)")
    }

    // MARK: - Row 2: HP Bar (unified component, widget size)

    private var hpBarSection: some View {
        HPBarView(
            currentHp: character.currentHp,
            maxHp: character.maxHp,
            size: .widget,
            pulseOnCritical: isCriticalHP
        )
    }

    // MARK: - Row 2: XP Bar (hub primary — CRIT-03, 2026-04-10)

    private var xpBarSection: some View {
        XPBarView(
            currentXp: character.experience ?? 0,
            xpNeeded: character.xpNeeded,
            size: .widget,
            levelLabel: "LEVEL \(character.level)"
        )
    }

    // MARK: - Row 2.5: Hub HP Row (always visible — BUG-30/52 fix)
    //
    // Previously rendered HP bar only when `isInjured` to reduce clutter,
    // but QA 2026-04-10 (BUG-13/30/52) proved the opposite: with HP hidden
    // at full health, players saw only the ⚡ stamina pill and mistook
    // stamina values for HP ("HP 120/120"). Always showing the HP bar
    // gives a permanent visual anchor and the "HP" text prefix (see
    // HPBarView .widget) removes all ambiguity between HP and stamina.
    private var hubHpRow: some View {
        HPBarView(
            currentHp: character.currentHp,
            maxHp: character.maxHp,
            size: .widget,
            pulseOnCritical: isCriticalHP
        )
        .frame(height: LayoutConstants.widgetBarHeight)
        .accessibilityHint(isInjured ? "Wounded — use a health potion to recover" : "Health at full")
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
