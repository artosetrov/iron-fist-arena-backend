import SwiftUI

/// The map of the whole world, laid over the city or the open world and under their
/// header and circles (Art, 2026-12-27: "the circles and the widget on every page, the
/// big map too"). The map circle opens and closes it. A tap on the other open land:
/// the hero walks there and the camera goes down into it. A closed land shows its
/// card: its story, its page in the Book, no road.
struct WorldAtlasView: View {
    let atlas: AtlasStage
    let here: HeroPlace
    /// Where the quest book sends the hero, in both open lands.
    let goals: [QuestGoal]
    let onQuest: (QuestGoal) -> Void
    /// Into the other land, in the dark.
    let onTravel: () -> Void

    @Environment(AppState.self) private var appState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The last card shown, so it doesn't go blank on its way down.
    @State private var shownLand = AtlasLand.dry
    @State private var bookLink: LoreLink?

    var body: some View {
        ZStack {
            if atlas.isOpen {
                world
                    .opacity(atlas.isReady ? 1 : 0)
                    .animation(.easeOut(duration: MotionConstants.fast), value: atlas.isReady)
                    // Nothing underneath takes a tap while the pictures are read.
                    .contentShape(Rectangle())
                    .transition(.identity)
            }
            DarkFantasyTheme.bgAbyss
                .opacity(atlas.isDark ? 1 : 0)
                .allowsHitTesting(atlas.isDark)
                .accessibilityHidden(true)
        }
        .onGeometryChange(for: CGSize.self) { $0.size } action: { atlas.layout.size = $0 }
        .onChange(of: reduceMotion, initial: true) { _, still in atlas.isStill = still }
        .onChange(of: atlas.land) { _, land in if let land { shownLand = land } }
        .onChange(of: appState.worldGoal) { _, goal in if goal != nil { atlas.shut() } }
        .fullScreenCover(item: $bookLink) { link in
            LoreLibraryView(opening: link.id, isOnWorldMap: here == .map).environment(appState)
        }
    }

    private var world: some View {
        ZStack(alignment: .topLeading) {
            DarkFantasyTheme.worldDark
            AtlasLayer(stage: atlas)
                .accessibilityHidden(true)
            Color.clear
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 8)
                        .onChanged { atlas.lean(by: CGSize(width: $0.velocity.width / 60, height: $0.velocity.height / 60)) }
                        .onEnded { _ in atlas.letGo() }
                )
                .simultaneousGesture(SpatialTapGesture().onEnded { tapped(at: $0.location) })
                .accessibilityHidden(true)

            // The clock and the hero's counters read over the waves.
            LinearGradient(colors: [DarkFantasyTheme.worldDock.opacity(0.88), DarkFantasyTheme.worldDock.opacity(0)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: atlas.layout.top + LayoutConstants.spaceLG)
                .allowsHitTesting(false)
                .accessibilityHidden(true)

            plates
            card
        }
    }

    // MARK: - Plates and the hero

    private var plates: some View {
        ZStack(alignment: .topLeading) {
            ForEach(AtlasLand.allCases.filter { $0.plate != nil }) { land in
                AtlasPlate(land: land, layout: atlas.layout) { pick(land) }
            }
            ForEach([AtlasLand.city, .wild]) { land in
                let row = goals.filter { ($0.building != nil) == (land == .city) }
                let width = CGFloat(min(row.count, AtlasQuestRow.limit)) * AtlasQuestRow.height
                AtlasQuestRow(goals: row, onPick: onQuest)
                    .position(atlas.layout.quests(land, width: width))
            }
            if let hero = appState.currentCharacter {
                AtlasHero(figurine: hero.figurineAsset, isOutward: here == .city, layout: atlas.layout, step: atlas.step)
            }
        }
        .opacity(showsPlates ? 1 : 0)
        .allowsHitTesting(atlas.phase == .home)
        .accessibilityHidden(atlas.phase != .home)
        .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.fast), value: showsPlates)
    }

    /// They stand still, so they are gone while the camera moves; the hero's walk is not a camera's.
    private var showsPlates: Bool {
        atlas.phase == .home || (atlas.phase == .flying && atlas.step != (here == .city ? 0 : 1) && !atlas.isDark)
    }

    private func tapped(at point: CGPoint) {
        if atlas.land != nil { return stepBack() }
        guard atlas.phase == .home, let land = WorldAtlas.land(at: atlas.map(point)) else { return }
        pick(land)
    }

    private func pick(_ land: AtlasLand) {
        guard atlas.phase == .home else { return }
        HapticManager.selection()
        if let place = land.place {
            SFXManager.shared.play(place == here ? .uiTap : .footstepStone)
            atlas.walk(to: place) { if place != here { onTravel() } }
        } else {
            SFXManager.shared.play(land == .hand || land == .scream ? .boneCrunch : .chainRattle)
            atlas.approach(land)
        }
    }

    private func stepBack() {
        SFXManager.shared.play(.uiTap)
        atlas.stepBack()
    }

    // MARK: - Card

    private var card: some View {
        VStack(spacing: 0) {
            Spacer(minLength: 0)
            AtlasCard(land: shownLand, onBook: openBook, onClose: stepBack)
                .padding(.horizontal, WorldCardMetrics.margin)
                .padding(.bottom, LayoutConstants.spaceLG)
        }
        .offset(y: atlas.land == nil && !reduceMotion ? 80 : 0)
        .opacity(atlas.land == nil ? 0 : 1)
        .allowsHitTesting(atlas.land != nil)
        .accessibilityHidden(atlas.land == nil)
        .animation(reduceMotion ? nil : MotionConstants.sheetSpring, value: atlas.land)
    }

    /// Standing before a land is enough to have its page written down, as on the open world.
    private func openBook(_ page: String) {
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
        LoreKnown.learn(page)
        bookLink = LoreLink(id: page)
    }
}

// MARK: - Plate

/// A land's name: ember where one can go, smoke with the seal where no road leads.
private struct AtlasPlate: View {
    let land: AtlasLand
    let layout: AtlasLayout
    let action: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var width: CGFloat = 0

    private static let height: CGFloat = 38
    private static let sealSide: CGFloat = 26

    private var isClosed: Bool { land.place == nil }
    private var name: String { land.name(in: language) }

    var body: some View {
        Button(action: action) {
            HStack(spacing: LayoutConstants.spaceXS) {
                if isClosed {
                    Image("gate-seal-locked")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: Self.sealSide, height: Self.sealSide)
                }
                Text(name)
                    .font(language.worldPlateFont)
                    .foregroundStyle(isClosed ? DarkFantasyTheme.worldInkClosed : DarkFantasyTheme.worldInk)
                    .inkLine(language.worldPlateCap)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
            }
            .fixedSize()
            .padding(.leading, isClosed ? LayoutConstants.spaceSM : LayoutConstants.spaceMD)
            .padding(.trailing, isClosed ? LayoutConstants.spaceMS : LayoutConstants.spaceMD)
        }
        .buttonStyle(MapPlateStyle(family: isClosed ? .smoke : .ember, height: Self.height))
        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { width = $0 }
        .scaleEffect(layout.plateScale)
        .position(layout.plate(land, width: width * layout.plateScale))
        .accessibilityLabel(isClosed ? "\(name). \(language("No road yet", "Дороги пока нет"))" : name)
    }
}

// MARK: - Hero

/// His wooden figure between the two open lands.
private struct AtlasHero: View, Animatable {
    let figurine: String
    /// From the city to the wild; the other way he comes home.
    let isOutward: Bool
    let layout: AtlasLayout
    var step: CGFloat

    var animatableData: CGFloat {
        get { step }
        set { step = newValue }
    }

    /// On the road he is seen from the side the road turns him to.
    private var turn: FigurineTurn {
        guard step > 0, step < 1 else { return .standing }
        let reach: CGFloat = isOutward ? 0.02 : -0.02
        let a = WorldAtlas.onRoad(step - reach), b = WorldAtlas.onRoad(step + reach)
        return FigurineTurn(along: CGVector(dx: b.x - a.x, dy: b.y - a.y))
    }

    private static let height: CGFloat = 62

    var body: some View {
        let at = layout.screen(WorldAtlas.onRoad(step), by: layout.home)
        FigurinePiece(figurine: figurine, turn: turn)
            .frame(height: Self.height)
            .background(alignment: .bottom) {
                Ellipse()
                    .fill(DarkFantasyTheme.bgAbyss.opacity(0.55))
                    .frame(width: 32, height: 9)
            }
            .background {
                Circle()
                    .fill(RadialGradient(colors: [DarkFantasyTheme.worldLantern.opacity(0.5), DarkFantasyTheme.worldLantern.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: 46))
                    .frame(width: 92, height: 92)
                    .blendMode(.screen)
            }
            .offset(y: -Self.height / 2 + 6)
            .scaleEffect(layout.plateScale)
            // Along the road, a hop for every pace.
            .position(x: at.x, y: at.y - abs(sin(step * .pi * 5)) * 6)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Card

private struct AtlasCard: View {
    let land: AtlasLand
    let onBook: (String) -> Void
    let onClose: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    private static let sealSide: CGFloat = 30

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(land.name(in: language))
                    .font(language == .en ? DarkFantasyTheme.worldCardName : DarkFantasyTheme.worldNameCyrillic)
                    .foregroundStyle(DarkFantasyTheme.worldInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .subtleShadow()
                    .accessibilityAddTraits(.isHeader)
                Text(land.line(in: language))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let page = land.page {
                WorldBookLink(volume: page.volume, title: language("In the Book", "В Книге"), language: language) { onBook(page.id) }
                    .accessibilityHint("Opens this land in the Book")
            }
            // The hand is no land: nobody would look for a road to it.
            if land != .hand {
                HStack(spacing: LayoutConstants.spaceSM) {
                    Image("gate-seal-locked")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: Self.sealSide, height: Self.sealSide)
                        .accessibilityHidden(true)
                    Text(language("No road yet", "Дороги пока нет"))
                        .font(DarkFantasyTheme.worldLevel)
                        .foregroundStyle(DarkFantasyTheme.worldLine)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(WorldCardMetrics.sidePadding)
        .forgedPanel()
        .overlay(alignment: .topTrailing) {
            Button(action: onClose) {
                GameGlyph("xmark")
                    .font(.system(size: 16, weight: .heavy))
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
            .buttonStyle(.forgedIcon(.round, size: 44))
            .offset(x: 2, y: -16)
            .accessibilityLabel("Close")
        }
        .contentShape(Rectangle())
        .accessibilityAction(.escape, onClose)
    }
}
