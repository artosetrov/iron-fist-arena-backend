import SwiftUI

/// The hero being forged, on the painted card the gate deck uses (`GateHeroCard`:
/// `CardFrames/card-frame-1`, `HeroCardTier.iron` geometry, level 1). It replaced
/// the round portrait on all three Forge steps (2026-12-17, Art: "тут уже должна
/// быть карточка героя как при выборе персонажа").
///
/// The card is the hero (2026-12-29, Art: "очень маленькая аватарка, сама картинка
/// в карте, можно сделать крупнее"): the art takes the whole window and his head
/// comes over the top rail. What a choice gives hangs under the card as medals
/// (`ForgeMedalRow`); every number he stands at is on the card's back
/// (`ForgeHeroSheet`), turned by the round button on its corner.
///
/// Origin step: the chosen look, NAMELESS, "Male Human".
/// Class step: the class's room, crest and colour, "Orc Warrior".
/// Name step: the name as it is typed; the card does not turn there.
struct ForgeHeroCard: View {
    let skin: AppearanceSkin?
    let origin: CharacterOrigin
    let gender: CharacterGender
    /// `nil` on the Origin step.
    let heroClass: CharacterClass?
    /// As typed; empty shows NAMELESS, dimmed.
    let name: String
    /// The card's back. `nil`: the card does not turn.
    var sheet: ForgeSheet? = nil
    /// The back is up.
    var isTurned: Binding<Bool> = .constant(false)

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Card art is 300 × 402 pt, like the gate deck.
    static let aspect: CGFloat = 402.0 / 300.0
    /// The hero's square against the window's height. At 1 the bust fills the
    /// window; above it the head and hair come over the top rail. Every look is
    /// on the avatar grid (eyes at 0.375), so one number seats them all.
    static let lean: CGFloat = 1.18
    /// How much of the window, from its top, the hero is drawn over the frame.
    private static let leanBand: CGFloat = 0.3
    /// Narrower than this the sheet's lines do not fit the card's back.
    static let sheetMinWidth: CGFloat = 280
    /// The iron frame's outer edge, measured on `card-frame-1@3x` (fractions of
    /// width / height): the art has a clear margin round it.
    static let frameEdge = (left: CGFloat(0.0525), right: CGFloat(0.9483), top: CGFloat(0.0286), bottom: CGFloat(0.967))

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
            let turns = sheet != nil && w >= Self.sheetMinWidth
            let backUp = turns && isTurned.wrappedValue

            ZStack(alignment: .topLeading) {
                ForgeCardTurn(turn: backUp ? 1 : 0, still: reduceMotion) {
                    face(w: w, h: h)
                        .accessibilityElement(children: .ignore)
                        .accessibilityLabel(accessibilityText)
                } back: {
                    if let sheet, turns {
                        ForgeHeroSheet(sheet: sheet, origin: origin, cardSize: CGSize(width: w, height: h))
                    }
                }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 14, y: 8)

                if turns {
                    turnButton(backUp: backUp)
                        .position(x: w * 0.89, y: h * 0.062)
                }
            }
            .frame(width: w, height: h, alignment: .topLeading)
            .cardShade()
            .animation(MotionConstants.smooth, value: heroClass)
        }
        .accessibilityElement(children: .contain)
    }

    // MARK: - Face

    private func face(w: CGFloat, h: CGFloat) -> some View {
        let g = tier.geometry
        let win = CGRect(x: g.windowL * w, y: g.windowT * h,
                         width: (g.windowR - g.windowL) * w, height: (g.windowB - g.windowT) * h)
        // The name step with the keyboard up: a small card keeps only the name.
        let compact = w < 200
        // The name rides the iron ribbon on the lower rail, across the window's
        // edge. The folded card is narrower than the ribbon's painted ends: there
        // its plate spans the window and the whole ribbon stands inside it (hung
        // over the edge it lost the lower half of the name under the rail,
        // iPhone SE, 2026-12-28).
        let ribbonWidth = compact ? max(HeroNameRibbon.minWidth, win.width + 40) : win.width + w * 0.06
        let ribbonTop = compact
            ? win.maxY - HeroNameRibbon.paintedHeight - LayoutConstants.space2XS
            : win.maxY - Self.ribbonRise
        let socket = CGRect(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w,
                            width: g.socketR * 2 * w, height: g.socketR * 2 * w)

        return ForgeLook(skin: skin) { image in
            let seat = Self.seat(of: image, in: win)
            ZStack(alignment: .topLeading) {
                HeroCardWell(tier: tier, width: w, height: h)
                // 1. Card body under the frame (a little larger than the window so no seam shows).
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(DarkFantasyTheme.bgSecondary)
                    .frame(width: win.width + w * 0.04, height: win.height + w * 0.04)
                    .offset(x: win.minX - w * 0.02, y: win.minY - w * 0.02)

                // 2. His room and the hero, the whole window.
                ZStack(alignment: .bottom) {
                    room(size: win.size)
                    CardBackLight(size: win.size)
                    if let image {
                        hero(image, seat: seat)
                            .frame(width: win.width, height: win.height, alignment: .bottom)
                    } else {
                        HexPulseLoader(.standard)
                            .frame(width: win.width, height: win.height)
                    }
                    // Dark under the line and the ribbon; the face stays lit.
                    LinearGradient(stops: [
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0), location: 0),
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0.78), location: 0.58),
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0.96), location: 1),
                    ], startPoint: .top, endPoint: .bottom)
                        .frame(height: win.height * 0.38)
                    if !compact {
                        linePlate
                            .padding(.bottom, Self.ribbonRise + LayoutConstants.spaceXS)
                    }
                }
                .frame(width: win.width, height: win.height)
                .clipped()
                .offset(x: win.minX, y: win.minY)
                .animation(MotionConstants.smooth, value: skin?.skinKey)

                // 3. Level socket backing and the frame.
                Circle()
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: socket.width, height: socket.height)
                    .offset(x: socket.minX, y: socket.minY)
                Image(tier.asset)
                    .resizable()
                    .frame(width: w, height: h)
                    .allowsHitTesting(false)

                // 4. His head over the top rail, and the socket back on top of it.
                if let image, seat.leans {
                    hero(image, seat: seat)
                        .offset(x: seat.rect.minX, y: seat.rect.minY)
                        .frame(width: w, height: h, alignment: .topLeading)
                        .mask(alignment: .topLeading) { leanMask(w: w, h: h, win: win) }
                        .allowsHitTesting(false)
                        .animation(MotionConstants.smooth, value: skin?.skinKey)
                    ZStack(alignment: .topLeading) {
                        Circle()
                            .fill(DarkFantasyTheme.bgAbyss)
                            .frame(width: socket.width, height: socket.height)
                            .offset(x: socket.minX, y: socket.minY)
                        Image(tier.asset)
                            .resizable()
                            .frame(width: w, height: h)
                    }
                    .frame(width: w, height: h, alignment: .topLeading)
                    .mask(alignment: .topLeading) {
                        // The socket with its iron ring.
                        Circle()
                            .frame(width: socket.width * Self.socketRing, height: socket.height * Self.socketRing)
                            .offset(x: socket.midX - socket.width * Self.socketRing / 2,
                                    y: socket.midY - socket.height * Self.socketRing / 2)
                    }
                    .allowsHitTesting(false)
                }
                Text("1")
                    .font(DarkFantasyTheme.cardTitle.weight(.bold))
                    .foregroundStyle(tier.levelColor)
                    .frame(width: socket.width, height: socket.height)
                    .offset(x: socket.minX, y: socket.minY)

                // 5. The name on the iron ribbon, on the lower rail.
                HeroNameRibbon(text: trimmedName.isEmpty ? tr("Nameless", "Безымянный") : trimmedName, width: ribbonWidth)
                    // Nothing sticks out past the rails.
                    .mask { Rectangle().frame(width: min(ribbonWidth, win.width + w * 0.1)).padding(.vertical, -20) }
                    .opacity(trimmedName.isEmpty ? 0.8 : 1)
                    .contentTransition(.opacity)
                    .offset(x: win.midX - ribbonWidth / 2, y: ribbonTop)

                // 6. Class crest, top-right of the window, once a class is chosen.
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
            }
            .frame(width: w, height: h, alignment: .topLeading)
        }
    }

    /// How far above the window's lower edge the ribbon's plate starts: it lies
    /// across the edge, its tails on the rail.
    private static let ribbonRise: CGFloat = 22
    /// The socket's iron ring against its hollow.
    private static let socketRing: CGFloat = 1.42

    // MARK: - The hero in his window

    /// Where the look's picture stands.
    private struct Seat {
        /// The picture's square, in the card's own coordinates.
        let rect: CGRect
        /// A cutout large enough to come over the top rail.
        let leans: Bool
        /// A picture with its own painted backdrop: it fills the window instead.
        let fills: Bool
    }

    private static func seat(of image: UIImage?, in win: CGRect) -> Seat {
        guard let image else { return Seat(rect: win, leans: false, fills: false) }
        let fit = image.portraitFit
        if fit.hasBackdrop { return Seat(rect: win, leans: false, fills: true) }
        // Art chopped off flat at its top edge would show the cut over the rail:
        // it stays under the frame, its top on the window's.
        let scale: CGFloat = fit.cutTop == nil ? lean : 1
        let side = (win.height * scale).rounded()
        return Seat(rect: CGRect(x: win.midX - side / 2, y: win.maxY - side, width: side, height: side),
                    leans: scale > 1, fills: false)
    }

    @ViewBuilder
    private func hero(_ image: UIImage, seat: Seat) -> some View {
        if seat.fills {
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: seat.rect.width, height: seat.rect.height)
                .clipped()
                .id(skin?.skinKey)
                .transition(.opacity)
        } else {
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: seat.rect.width, height: seat.rect.height, alignment: .bottom)
                .id(skin?.skinKey)
                .transition(.opacity)
        }
    }

    /// The part of the card where the hero is drawn over the frame: from the
    /// frame's top edge down into the window, fading out so that nothing is cut
    /// on the side rails. Under it, in the window, the same picture stands in
    /// the same place.
    private func leanMask(w: CGFloat, h: CGFloat, win: CGRect) -> some View {
        let edge = Self.frameEdge
        let top = h * edge.top
        let height = win.minY + win.height * Self.leanBand - top
        return LinearGradient(stops: [
            .init(color: .black, location: 0),
            .init(color: .black, location: 0.7),
            .init(color: .clear, location: 1),
        ], startPoint: .top, endPoint: .bottom)
            .frame(width: w * (edge.right - edge.left), height: max(0, height))
            .offset(x: w * edge.left, y: top)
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

    /// "Male Human", then "Orc Warrior" in the class's colour.
    private var linePlate: some View {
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
        .padding(.horizontal, LayoutConstants.spaceXS)
    }

    // MARK: - Turning

    private func turnButton(backUp: Bool) -> some View {
        Button {
            SFXManager.shared.play(.uiSlide)
            withAnimation(.easeInOut(duration: MotionConstants.normal)) {
                isTurned.wrappedValue.toggle()
            }
        } label: {
            GameGlyph("arrow.triangle.2.circlepath")
                .resizable()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                .foregroundStyle(DarkFantasyTheme.forgedInkIron)
        }
        .buttonStyle(.forgedIcon(.round, size: 40))
        .accessibilityLabel(backUp ? "Back to the portrait" : "All stats")
    }

    private var accessibilityText: String {
        let shown = trimmedName.isEmpty ? tr("Nameless", "Безымянный") : trimmedName
        return tr("\(shown), level 1 \(line)", "\(shown), уровень 1, \(line)")
    }
}

// MARK: - The look's picture

/// The chosen look's picture, found once for the card's two layers (the hero in
/// the window and his head over the rail): bundle and caches at once, the
/// network if it is only there, then the big copy when it is decoded
/// (`SharpHeroPortrait`: at this size the 768 px copy is stretched).
private struct ForgeLook<Content: View>: View {
    let skin: AppearanceSkin?
    @ViewBuilder let content: (UIImage?) -> Content

    @State private var fetched: UIImage?
    @State private var fetchedKey: String?

    var body: some View {
        let key = skin?.resolvedImageKey
        let small = (fetchedKey == key ? fetched : nil) ?? AssetManager.shared.image(forKey: key)
        Group {
            if let small {
                SharpHeroPortrait(key: key, small: small) { content($0) }
            } else {
                content(nil)
            }
        }
        .task(id: key) {
            guard let skin, AssetManager.shared.image(forKey: key) == nil else { return }
            let image = await AssetManager.shared.fetchIfNeeded(key: key, url: skin.imageUrl)
            guard !Task.isCancelled else { return }
            fetched = image
            fetchedKey = key
        }
    }
}

// MARK: - The turn

/// The card on its upright axis: the face for the first quarter turn, the back
/// after it. `turn` runs 0 … 1 inside `withAnimation`. With Reduce Motion the
/// two sides cross-fade and nothing turns.
private struct ForgeCardTurn<Face: View, Back: View>: View, Animatable {
    var turn: Double
    let still: Bool
    @ViewBuilder let face: () -> Face
    @ViewBuilder let back: () -> Back

    var animatableData: Double {
        get { turn }
        set { turn = newValue }
    }

    var body: some View {
        let backUp = turn >= 0.5
        ZStack {
            face()
                .opacity(still ? 1 - turn : (backUp ? 0 : 1))
                .allowsHitTesting(!backUp)
                .accessibilityHidden(backUp)
            back()
                // Its own half turn, so it reads the right way round when up.
                .rotation3DEffect(.degrees(still ? 0 : 180), axis: (x: 0, y: 1, z: 0))
                .opacity(still ? turn : (backUp ? 1 : 0))
                .allowsHitTesting(backUp)
                .accessibilityHidden(!backUp)
        }
        .rotation3DEffect(.degrees(still ? 0 : turn * 180), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
    }
}

// MARK: - The back: the hero's sheet

/// What the card's back shows. The eight stats are the server's tables added up
/// (base + origin + class); the four numbers over them are the server's own
/// (`CreationOptions.preview`): the client keeps no formula of them.
struct ForgeSheet: Equatable {
    struct Stat: Identifiable, Equatable {
        let key: String
        let total: Int
        let base: Int
        var id: String { key }
    }

    /// "Orc Warrior", "Male Human".
    let title: String
    /// One line under it.
    let note: String
    /// `nil` until the server's answer has them (an older server never does):
    /// the sheet then shows the stats alone.
    let vitals: CreationOptions.Vitals?
    /// In `ForgeStat.order`.
    let stats: [Stat]
}

/// The card turned over: an iron panel the size of the frame with the hero's
/// numbers at level 1, before any gear.
struct ForgeHeroSheet: View {
    let sheet: ForgeSheet
    let origin: CharacterOrigin
    /// The card it is the back of.
    let cardSize: CGSize

    /// A plate of the four numbers.
    private static let vitalPlate: CGFloat = 44

    var body: some View {
        let edge = ForgeHeroCard.frameEdge
        let panel = CGRect(x: cardSize.width * edge.left, y: cardSize.height * edge.top,
                           width: cardSize.width * (edge.right - edge.left),
                           height: cardSize.height * (edge.bottom - edge.top))
        // A card under about 287 pt wide: the same lines, closer together.
        let tight = panel.height < 360
        let gap: CGFloat = tight ? LayoutConstants.spaceSM : LayoutConstants.spaceMS

        VStack(spacing: 0) {
            header
            if let vitals = sheet.vitals {
                vitalsGrid(vitals)
                    .padding(.top, gap)
            }
            ForgedDivider()
                .padding(.top, gap)
            statColumns
                .padding(.top, LayoutConstants.spaceSM)
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        // Clear of the turn button on the panel's corner.
        .padding(.top, tight ? 30 : 34)
        .padding(.bottom, LayoutConstants.spaceMD)
        .frame(width: panel.width, height: panel.height, alignment: .top)
        // The bare panel: the card it is the back of casts the shadow.
        .background(ForgedPanel())
        .offset(x: panel.minX, y: panel.minY)
        .frame(width: cardSize.width, height: cardSize.height, alignment: .topLeading)
        .accessibilityElement(children: .combine)
    }

    private var header: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Image(decorative: origin.iconAsset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                Text(sheet.title)
                    .font(DarkFantasyTheme.section)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
            Text(sheet.note)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
        // Lines that shrink for a width, never for the height the stack deals out.
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Max HP, Strike, Armor, Resist

    private func vitalsGrid(_ vitals: CreationOptions.Vitals) -> some View {
        VStack(spacing: 6) {
            HStack(spacing: 6) {
                vital(tr("Max HP", "Макс. здоровье"), "\(vitals.maxHp)")
                // Strike comes with the class.
                vital(tr("Strike", "Удар"), vitals.strike.map { "\($0)" } ?? "?", known: vitals.strike != nil)
            }
            HStack(spacing: 6) {
                vital(tr("Armor", "Броня"), "\(vitals.armor)")
                vital(tr("Resist", "Сопрот."), "\(vitals.magicResist)")
            }
        }
    }

    private func vital(_ label: String, _ value: String, known: Bool = true) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text(label)
                .font(DarkFantasyTheme.statPlateEffect)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Spacer(minLength: LayoutConstants.space2XS)
            Text(value)
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .foregroundStyle(known ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.textSecondary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .padding(.horizontal, LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity)
        .frame(height: Self.vitalPlate)
        .background(ForgedPlate(family: .smoke))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(known ? "\(label) \(value)" : "\(label): comes with the class")
    }

    // MARK: The eight stats

    private var statColumns: some View {
        let half = (sheet.stats.count + 1) / 2
        return HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
            statColumn(Array(sheet.stats.prefix(half)))
            statColumn(Array(sheet.stats.dropFirst(half)))
        }
    }

    private func statColumn(_ stats: [ForgeSheet.Stat]) -> some View {
        VStack(spacing: LayoutConstants.space2XS) {
            ForEach(stats) { stat in
                statRow(stat)
            }
        }
        .frame(maxWidth: .infinity)
    }

    /// Sign, name, total. The longest, "Endurance 14", takes 105 pt: a column of
    /// the narrowest card that turns.
    private func statRow(_ stat: ForgeSheet.Stat) -> some View {
        let touched = stat.total != stat.base
        return HStack(spacing: 0) {
            if let type = ForgeStat.type(stat.key) {
                Image(decorative: type.iconAsset)
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                    .opacity(touched ? 1 : 0.55)
                    .padding(.trailing, 5)
            }
            Text(ForgeStat.name(stat.key))
                .font(DarkFantasyTheme.forgeSheetStat)
                .foregroundStyle(touched ? DarkFantasyTheme.textPrimary : DarkFantasyTheme.textSecondary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            Spacer(minLength: LayoutConstants.spaceXS)
            Text("\(stat.total)")
                .font(DarkFantasyTheme.forgeSheetValue)
                .monospacedDigit()
                .foregroundStyle(Self.totalColor(stat))
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(ForgeStat.name(stat.key)) \(stat.total)")
    }

    /// Gold above a blank hero's ten, red under it, quiet at it.
    private static func totalColor(_ stat: ForgeSheet.Stat) -> Color {
        if stat.total > stat.base { return DarkFantasyTheme.statBoosted }
        if stat.total < stat.base { return DarkFantasyTheme.textDanger }
        return DarkFantasyTheme.textSecondary
    }
}
