import SwiftUI

/// One tile on the Forge card: "+2" over "CHA".
struct ForgeCardTile: Identifiable, Equatable {
    let id: String
    let value: String
    let label: String
    let color: Color
}

/// The hero being forged, on the painted card the gate deck uses (`GateHeroCard`:
/// `CardFrames/card-frame-1`, `HeroCardTier.iron` geometry, level 1). It replaced
/// the round portrait on all three Forge steps (2026-12-17, Art: "тут уже должна
/// быть карточка героя как при выборе персонажа").
///
/// Origin step: the chosen look, NAMELESS, "MALE HUMAN", the origin's bonuses.
/// Class step: the class crest, the class colour, the class bonuses.
/// Name step: the name as it is typed.
///
/// Below 200 pt wide (the name step with the keyboard up) the stat block folds
/// away and the art takes the whole window.
struct ForgeHeroCard: View {
    let skin: AppearanceSkin?
    let origin: CharacterOrigin
    let gender: CharacterGender
    /// `nil` on the Origin step.
    let heroClass: CharacterClass?
    /// As typed; empty shows NAMELESS, dimmed.
    let name: String
    let tiles: [ForgeCardTile]
    let status: String
    let statusColor: Color


    /// Card art is 300 × 402 pt, like the gate deck.
    static let aspect: CGFloat = 402.0 / 300.0

    private let tier = HeroCardTier.iron

    private var accent: Color {
        heroClass.map { DarkFantasyTheme.classColor(for: $0) } ?? DarkFantasyTheme.gold
    }

    private var trimmedName: String { name.trimmingCharacters(in: .whitespaces) }

    private var line: String {
        if let heroClass { return "\(origin.displayName) \(heroClass.displayName)" }
        return "\(gender.displayName) \(origin.displayName)"
    }

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let g = tier.geometry
            let win = CGRect(x: g.windowL * w, y: g.windowT * h,
                             width: (g.windowR - g.windowL) * w, height: (g.windowB - g.windowT) * h)
            let compact = w < 200
            // Stats + status have a fixed height, the art takes the rest. The name
            // rides the iron ribbon across the seam (2026-12-19: it used to sit on
            // the hero's chin).
            let ribbonDrop: CGFloat = 16
            let bottomBlock: CGFloat = compact ? 0 : 76 + ribbonDrop
            let artRect = CGRect(x: win.minX, y: win.minY, width: win.width, height: win.height - bottomBlock)
            // The folded card is narrower than the ribbon's painted ends: its plate
            // spans the window and the tails go under the rails, so the name gets
            // the whole width.
            let ribbonWidth = compact ? max(HeroNameRibbon.minWidth, win.width + 40) : win.width + w * 0.06

            ZStack(alignment: .topLeading) {
                HeroCardWell(tier: tier, width: w, height: h)
                // 1. Card body under the frame (a little larger than the window so no seam shows).
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(DarkFantasyTheme.bgSecondary)
                    .frame(width: win.width + w * 0.04, height: win.height + w * 0.04)
                    .offset(x: win.minX - w * 0.02, y: win.minY - w * 0.02)

                // 2. Portrait + name plate, clipped to the art area.
                ZStack(alignment: .bottom) {
                    portrait(size: artRect.size)
                    LinearGradient(colors: [.clear, DarkFantasyTheme.bgSecondary], startPoint: .top, endPoint: .bottom)
                        .frame(height: artRect.height * 0.3)
                    namePlate(compact: compact)
                        .padding(.bottom, compact ? 0 : 18)
                }
                .frame(width: artRect.width, height: artRect.height)
                .clipped()
                .offset(x: artRect.minX, y: artRect.minY)

                // 2b. The name on the iron ribbon, across the seam under the art.
                // The folded card has no seam: there the whole ribbon, tails too,
                // stands inside the window. Hung over its edge it lost the lower
                // half of the name under the frame's rail (iPhone SE, 2026-12-28).
                HeroNameRibbon(text: trimmedName.isEmpty ? "Nameless" : trimmedName, width: ribbonWidth)
                    // Nothing sticks out past the rails.
                    .mask { Rectangle().frame(width: min(ribbonWidth, win.width + w * 0.1)).padding(.vertical, -20) }
                    .opacity(trimmedName.isEmpty ? 0.8 : 1)
                    .contentTransition(.opacity)
                    .offset(x: win.midX - ribbonWidth / 2,
                            y: compact ? win.maxY - HeroNameRibbon.paintedHeight - LayoutConstants.space2XS : artRect.maxY - 18)

                // 3. Class crest, top-right of the window, once a class is chosen.
                if let heroClass {
                    Image(heroClass.iconAsset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                        .offset(x: win.maxX - LayoutConstants.iconXL - LayoutConstants.spaceXS,
                                y: win.minY + LayoutConstants.spaceXS)
                        .id(heroClass)
                        .transition(.opacity)
                }

                // 4. Tiles + status: fixed slots, never move.
                if !compact {
                    VStack(spacing: 2) {
                        HStack(spacing: LayoutConstants.spaceXS) {
                            ForEach(tiles.prefix(3)) { tile($0) }
                        }
                        .frame(height: 46)
                        HStack(spacing: LayoutConstants.spaceXS) {
                            Circle().fill(statusColor).frame(width: 6, height: 6)
                            Text(status)
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(statusColor)
                                .lineLimit(1)
                                .minimumScaleFactor(0.8)
                                .contentTransition(.opacity)
                        }
                        .frame(height: 20)
                    }
                    .padding(.horizontal, LayoutConstants.spaceXS)
                    .frame(width: win.width, height: bottomBlock - LayoutConstants.spaceXS, alignment: .top)
                    .offset(x: win.minX, y: artRect.maxY + ribbonDrop + LayoutConstants.spaceXS)
                    .animation(MotionConstants.snappy, value: tiles)
                }

                // 5. Level socket backing, the frame, level 1.
                Circle()
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)
                Image(tier.asset)
                    .resizable()
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)
                Text("1")
                    .font(DarkFantasyTheme.cardTitle.weight(.bold))
                    .foregroundStyle(tier.levelColor)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 14, y: 8)
            .cardShade()
            .animation(MotionConstants.smooth, value: heroClass)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
    }

    // MARK: - Pieces

    private func portrait(size: CGSize) -> some View {
        ZStack {
            room(size: size)
            CardBackLight(size: size)
            if let skin {
                CachedAssetImage(
                    key: skin.resolvedImageKey,
                    url: skin.imageUrl,
                    systemIcon: "person.fill",
                    contentMode: .fill
                )
                .frame(width: size.width, height: size.height)
                .clipped()
                .id(skin.skinKey)
                .transition(.opacity)
            } else {
                HexPulseLoader(.standard)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(MotionConstants.smooth, value: skin?.skinKey)
    }

    /// Where he stands: his people's land until he has a class, then the class's
    /// room, as on his finished card (Art, 2026-12-25: a plain colour before).
    private func room(size: CGSize) -> some View {
        ZStack {
            if let heroClass {
                HeroClassScene(characterClass: heroClass, size: size)
                    .id(heroClass)
                    .transition(.opacity)
            } else {
                Image(decorative: "forge-scene-\(origin.rawValue)")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .clipped()
                    .id(origin)
                    .transition(.opacity)
            }
            // The face stays the brightest thing on the card.
            DarkFantasyTheme.bgAbyss.opacity(0.28)
        }
        .frame(width: size.width, height: size.height)
        .animation(MotionConstants.smooth, value: origin)
    }

    private func namePlate(compact: Bool) -> some View {
        VStack(spacing: 0) {
            if !compact {
                HStack(spacing: LayoutConstants.spaceXS) {
                    Image(origin.iconAsset)
                        .resizable()
                        .scaledToFit()
                        .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
                    Text(line)
                        .font(DarkFantasyTheme.buttonLabelCompact)
                        .foregroundStyle(heroClass == nil ? DarkFantasyTheme.textSecondary : accent)
                        .lineLimit(1)
                        // The name step shrinks the card: "HUMAN WARRIOR" ran to
                        // "HUMAN WAR…" (QA 2026-12-21).
                        .minimumScaleFactor(0.5)
                        .allowsTightening(true)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                }
            }
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
        .padding(.bottom, LayoutConstants.spaceXS)
    }

    /// One line on the kit's smoke plate (2026-12-19, Art: "the text runs out
    /// of the frames" — two lines in a 46 pt small panel put the label on its rim).
    private func tile(_ tile: ForgeCardTile) -> some View {
        // One Text, so number and label shrink together: as two they each
        // truncated to "… I…" on the origin step (Art, 2026-12-21).
        (Text(tile.value)
            .font(DarkFantasyTheme.numeral)
            .foregroundColor(tile.color)
         + Text(" " + tile.label)
            .font(DarkFantasyTheme.uiLabel.weight(.semibold))
            .foregroundColor(DarkFantasyTheme.textSecondary))
        .monospacedDigit()
        .lineLimit(1)
        .minimumScaleFactor(0.45)
        .allowsTightening(true)
        // 14 pt of side padding left "+3 S…" on the small name-step card.
        .padding(.horizontal, LayoutConstants.spaceSM)
        .frame(maxWidth: .infinity)
        .frame(height: 38)
        .background(ForgedPlate(family: .smoke))
    }

    private var accessibilityText: String {
        let shown = trimmedName.isEmpty ? "Nameless" : trimmedName
        let bonuses = tiles.map { "\($0.label) \($0.value)" }.joined(separator: ", ")
        return "\(shown), level 1 \(line.capitalized). \(bonuses). \(status)"
    }
}
