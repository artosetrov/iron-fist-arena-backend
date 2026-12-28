import SwiftUI

/// The hero header: one widget, the same size and place on every screen that has
/// it (hub, open world, hero, arena, dungeon). Since 2026-12-27 (Art: "the widget
/// as on the hub, only instead of the avatar the hub or the map") it is laid out
/// as a medallion, a row of counters beside it and the hero's forged HP bar under
/// them, as wide as the row.
///
/// - **Medallion:** the hero (the ring is his XP, the level on a shield, a red dot
///   for unspent stat points); a tap opens him. On his own screen (`place`) it is
///   the place he came from, named on a plate with the way back; a tap goes there.
/// - **Counters:** gold / gems / stamina on the kit's smoke plates.
/// - **HP bar:** while he is wounded and has a potion, the flask stands at its end;
///   a tap drinks it (`HeroPotion`).
///
/// No card: on the hub the city shows behind it, over the open world the map's own
/// shade (`OpenWorldView.scrims`), on the hero's screen his stage; elsewhere the
/// widget draws `DarkFantasyTheme.hudFade` behind itself.
///
/// Over the open world and on the hero's screen it is the wallet: coins
/// land on its counters (`CurrencyFlightCenter`), everything else on the medallion
/// (`FlightAnchors.hero`).
@MainActor
struct UnifiedHeroWidget: View {
    let character: Character
    let context: WidgetContext
    var showCurrencies: Bool = true
    /// The hero's own screen: the place the medallion leads back to.
    var place: HeroPlace? = nil
    var onTap: (() -> Void)? = nil

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lowHPPulse = false
    @State private var levelReadyPulse = false
    /// A spoil has just landed on the medallion.
    @State private var catches = false

    enum WidgetContext {
        case hub
        case arena
        case dungeon
        case hero
        /// The open world, the hub's other half: every counter, no shade of its
        /// own, and what the hero wins out there flies into it.
        case world
    }

    /// Coins and spoils fly to this widget.
    private var isHome: Bool { context == .world || context == .hero }
    /// The screen shades the widget itself and has room for every counter.
    private var isFull: Bool { isHome || context == .hub }

    private var hpPercent: Double { character.hpPercentage }
    private var isCriticalHP: Bool { hpPercent < 0.25 }
    private var isInjured: Bool { character.currentHp < character.maxHp }
    private var isStaminaLow: Bool { character.maxStamina > 0 && Double(character.currentStamina) / Double(character.maxStamina) < 0.15 }
    private var statPointsAvailable: Int { character.statPoints ?? 0 }

    var body: some View {
        if isFull {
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
        HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
            medallionButton

            VStack(spacing: LayoutConstants.space2XS) {
                counters
                healthRow
            }
            .padding(.top, LayoutConstants.spaceXS)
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

    private var medallionButton: some View {
        Button {
            onTap?()
        } label: {
            medallion
        }
        .buttonStyle(.plain)
        .accessibilityLabel(place.map { "Back to the \($0.spokenName)" } ?? "\(character.characterName), level \(character.level)")
        .accessibilityValue(isNearLevelUp ? "Almost at the next level" : "\(Int(character.xpPercentage * 100)) percent to next level")
        .accessibilityHint(place != nil ? "" : statPointsAvailable > 0 ? "\(statPointsAvailable) stat points to spend. Opens your hero." : "Opens your hero.")
    }

    // MARK: - Counters

    private var showsGems: Bool { showCurrencies && isFull }

    /// Every counter takes the room its number needs, the rest is shared.
    private var counters: some View {
        HStack(spacing: LayoutConstants.spaceXS + LayoutConstants.space2XS) {
            if showCurrencies {
                MedallionCounter(
                    icon: "icon-gold",
                    text: MedallionCounter.short(inPurse(.gold, character.gold)),
                    color: DarkFantasyTheme.textGold,
                    label: "Gold \(character.gold.formatted())",
                    purse: isHome ? .gold : nil
                )
            }
            if showsGems {
                MedallionCounter(
                    icon: "icon-gems",
                    text: MedallionCounter.short(inPurse(.gems, character.gems ?? 0)),
                    color: DarkFantasyTheme.cyan,
                    label: "Gems \(character.gems ?? 0)",
                    purse: isHome ? .gems : nil
                )
            }
            MedallionCounter(
                icon: "icon-stamina",
                text: "\(character.currentStamina)",
                color: isStaminaLow ? DarkFantasyTheme.danger : DarkFantasyTheme.stamina,
                label: "Stamina \(character.currentStamina) of \(character.maxStamina)"
            )
            // Alone in the row it stays a counter, not a rail.
            .frame(maxWidth: showCurrencies ? .infinity : LayoutConstants.medallionChipAloneWidth)
            if !showCurrencies { Spacer(minLength: 0) }
        }
    }

    // MARK: - Health

    private var potions: Int { HeroPotion.count(in: appState.cachedInventory) }
    private var canDrink: Bool { isInjured && potions > 0 }

    /// The hero's forged bar (heart ruby), the same as in the fight; low HP darkens,
    /// cracks and pulses on its own.
    private var healthRow: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            ForgedHPBar(current: character.currentHp, maximum: character.maxHp, style: .hero)
                .contentShape(Rectangle())
                .onTapGesture { if place == nil { onTap?() } }
                .accessibilityHint(isInjured ? "Wounded" : "Health at full")
            if canDrink {
                HeroPotionButton(count: potions) { HeroPotion.drink(appState) }
                    .transition(.scale(scale: 0.6).combined(with: .opacity))
            }
        }
        .animation(reduceMotion ? nil : MotionConstants.smooth, value: canDrink)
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

            Group {
                if let place {
                    ZStack {
                        DarkFantasyTheme.bgAbyss
                        Image(decorative: place.art)
                            .resizable()
                            .interpolation(.high)
                            .scaledToFit()
                            .padding(portrait * 0.1)
                    }
                    .frame(width: portrait, height: portrait)
                } else {
                    AvatarImageView(
                        skinKey: character.avatar,
                        characterClass: character.characterClass,
                        size: portrait,
                        deterministicSeed: character.id
                    )
                }
            }
            .clipShape(Circle())
            .overlay(Circle().stroke(DarkFantasyTheme.medallionRim, lineWidth: 1.5))

            if isCriticalHP && place == nil {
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
        // What the hero carries off in the open world lands here.
        .landing(isHome ? FlightAnchors.hero : nil)
        .overlay(alignment: .bottom) {
            if let place {
                placePlate(place)
                    .offset(y: LayoutConstants.medallionShieldOverhang - LayoutConstants.space2XS)
            } else {
                levelShield
                    .offset(y: LayoutConstants.medallionShieldOverhang)
            }
        }
        .overlay(alignment: .topTrailing) {
            if statPointsAvailable > 0 && place == nil {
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
        .scaleEffect(catches && !reduceMotion ? 1.06 : 1)
        .brightness(catches ? 0.14 : 0)
        .onChange(of: isHome ? appState.currencyFlights.heroBeat : 0) { _, _ in catchSpoil() }
    }

    /// A spoil landed: the medallion swells and lights up for a moment.
    private func catchSpoil() {
        withAnimation(.easeOut(duration: MotionConstants.heroCatch * 0.5)) { catches = true }
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(MotionConstants.heroCatch))
            withAnimation(.easeIn(duration: MotionConstants.heroCatch)) { catches = false }
        }
    }

    /// What a counter shows. Where the widget is the wallet the number waits for
    /// the coins still in the air (`CurrencyFlightCenter.offset`).
    private func inPurse(_ currency: FlightCurrency, _ amount: Int) -> Int {
        guard isHome else { return amount }
        return max(0, amount + (appState.currencyFlights.offset[currency] ?? 0))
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

    /// Where the medallion leads, with the arrow of the way back.
    private func placePlate(_ place: HeroPlace) -> some View {
        HStack(spacing: LayoutConstants.space2XS) {
            Image(decorative: "ui-back-gold")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 16, height: 14)
            Text(place.name)
                .font(DarkFantasyTheme.heroRibbonName)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .fixedSize()
        }
        .frame(width: LayoutConstants.medallionPlaceWidth, height: LayoutConstants.medallionPlaceHeight)
        .background {
            ForgedPlate(family: .smoke)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.65), radius: 1.5, y: 1)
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
