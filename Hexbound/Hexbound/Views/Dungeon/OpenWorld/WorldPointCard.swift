import SwiftUI

// MARK: - The card of a point on the map

/// What the card shows above its text (2026-12-24, Art: "a beautiful sheet
/// at the bottom, only with more graphics: the monster sticks out of the
/// frame, and if it is a chest, the chest sticks out"; canvas "Hexbound:
/// панель точки на карте"). A forged panel with a window into the place, and
/// the figure standing on the window's sill, too big for the frame.
struct WorldPointCard<Figure: View, Window: View, Aside: View, Content: View>: View {
    let metrics: WorldCardMetrics
    let shape: WorldFigureShape
    /// The light of the land behind the figure.
    let tint: Color
    /// Changes with every new figure: it jumps out again.
    let turn: String
    /// Up on screen: nothing moves while the card is down.
    let isUp: Bool
    let onClose: () -> Void
    var isChained = false
    /// A place closed by level: the hero on his way there, across the sill.
    var chain: WorldLevelChain?
    @ViewBuilder let figure: Figure
    @ViewBuilder let window: Window
    /// Over the window, on the left: who the figure is.
    @ViewBuilder let aside: Aside
    @ViewBuilder let content: Content

    /// How far the finger has pulled the card down.
    @GestureState(resetTransaction: Transaction(animation: MotionConstants.sheetSpring)) private var pull: CGFloat = 0

    var body: some View {
        content
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, WorldCardMetrics.sidePadding)
            .padding(.top, metrics.sill + (chain == nil ? LayoutConstants.spaceMS : WorldLevelChain.hang))
            .padding(.bottom, WorldCardMetrics.sidePadding)
            .background(alignment: .top) { stageBack }
            .overlay(alignment: .top) { stageFront }
            .overlay(alignment: .topTrailing) { closeButton }
            .contentShape(Rectangle())
            .offset(y: pull)
            .gesture(
                DragGesture(minimumDistance: 12, coordinateSpace: .global)
                    .updating($pull) { drag, pull, _ in pull = max(0, drag.translation.height) }
                    .onEnded { drag in
                        if max(drag.translation.height, drag.predictedEndTranslation.height / 2) > 70 { onClose() }
                    }
            )
            .accessibilityAction(.escape, onClose)
    }

    /// On the frame's corner, over the figure.
    private var closeButton: some View {
        Button(action: onClose) {
            GameGlyph("xmark")
                .font(.system(size: 16, weight: .heavy))
                .foregroundStyle(DarkFantasyTheme.goldBright)
        }
        .buttonStyle(.forgedIcon(.round, size: 44))
        .offset(x: 2, y: -16)
        .accessibilityLabel("Close")
    }

    /// Under the text: the panel, the window, the sill.
    private var stageBack: some View {
        ZStack(alignment: .top) {
            // Fades out inside its own frame on every side. A round gradient in a flat
            // ellipse was cut at the top and drew a rim (Art, 2026-12-27).
            EllipticalGradient(stops: [
                .init(color: tint.opacity(0.5), location: 0),
                .init(color: tint.opacity(0.3), location: 0.35),
                .init(color: tint.opacity(0.09), location: 0.7),
                .init(color: tint.opacity(0), location: 1),
            ], center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5)
                .frame(width: 360, height: 340)
                .offset(x: shape == .boss ? 40 : shape == .object ? -50 : 0, y: -150)
                .allowsHitTesting(false)
            ForgedPanel()
            window
                .frame(maxWidth: .infinity)
                .frame(height: metrics.sill - WorldCardMetrics.rim)
                .clipShape(WindowShape())
                .padding(.horizontal, WorldCardMetrics.rim)
                .padding(.top, WorldCardMetrics.rim)
                // Clipping hides the picture's overflow but still lets it take
                // taps: the blurred land covered the whole map.
                .allowsHitTesting(false)
            Sill()
                .frame(height: WorldCardMetrics.sillHeight)
                .padding(.horizontal, WorldCardMetrics.rim - 1)
                .offset(y: metrics.sill - WorldCardMetrics.sillHeight / 2)
        }
        .accessibilityHidden(true)
    }

    /// Over the panel: the figure, its chains, its name.
    private var stageFront: some View {
        let side = metrics.figure(shape)
        return ZStack(alignment: .top) {
            WorldFigure(isUp: isUp, tint: tint) { figure }
                .id(turn)
                .frame(width: metrics.figureWidth(shape), height: side, alignment: .bottom)
                // What the hero wins at this place flies out of its figure.
                .flightAnchor(WorldCardMetrics.figureAnchor)
                .frame(maxWidth: .infinity, alignment: shape == .object ? .leading : .trailing)
                .offset(x: shape == .dragon ? WorldCardMetrics.margin : shape == .object ? -LayoutConstants.spaceXS : 0,
                        y: metrics.sill + shape.drop - side)
                .accessibilityHidden(true)
            if isChained {
                ChainCross()
                    .frame(height: metrics.sill - WorldCardMetrics.rim)
                    .clipShape(WindowShape())
                    .padding(.horizontal, WorldCardMetrics.rim)
                    .padding(.top, WorldCardMetrics.rim)
                Image("gate-seal-locked")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: ChainCross.lockSide, height: ChainCross.lockSide)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 5, y: 3)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.trailing, metrics.figure(.boss) / 2 - ChainCross.lockSide / 2)
                    .padding(.top, metrics.sill * 0.6 - ChainCross.lockSide / 2)
                    .accessibilityHidden(true)
            }
            if let chain {
                chain
                    .id(turn)
                    .padding(.horizontal, WorldCardMetrics.rim)
                    .padding(.top, metrics.sill - WorldLevelChain.hang)
            }
            aside
                .frame(width: WorldCardMetrics.asideWidth, alignment: .leading)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, WorldCardMetrics.sidePadding + LayoutConstants.spaceXS)
                .padding(.top, WorldCardMetrics.sidePadding + LayoutConstants.spaceXS)
        }
        .allowsHitTesting(false)
    }
}

/// How a figure stands on the sill.
enum WorldFigureShape {
    /// On the right, its name on the left.
    case boss
    /// On the left; what goes on at the place is painted on the right of the window.
    case object
    /// Head and claws, off the right edge of the screen.
    case dragon

    /// How far below the sill's middle it reaches: feet stand in front of
    /// it, the dragon's claws hang over it.
    var drop: CGFloat {
        switch self {
        case .boss, .object: return 4
        case .dragon: return 14
        }
    }
}

struct WorldCardMetrics: Equatable {
    /// From the panel's top to the middle of the sill.
    let sill: CGFloat

    static let rim: CGFloat = 8
    static let sillHeight: CGFloat = 12
    static let sidePadding: CGFloat = 20
    /// From the card to the edge of the screen.
    static let margin: CGFloat = 10
    static let asideWidth: CGFloat = 122
    /// The figure's place on screen, for what flies out of it (`FlightAnchors`).
    static let figureAnchor = "world-card-figure"

    /// A short phone keeps more of the map: the window and the figure shrink.
    init(screenHeight: CGFloat) {
        sill = screenHeight < 750 ? 132 : 171
    }

    /// Side of the square the figure fits in.
    func figure(_ shape: WorldFigureShape) -> CGFloat {
        switch shape {
        case .boss: return sill * 1.53
        case .object: return sill * 1.65
        case .dragon: return sill * 1.86
        }
    }

    /// A thing leaves the right third of the window to the place.
    func figureWidth(_ shape: WorldFigureShape) -> CGFloat {
        shape == .object ? sill * 1.5 : figure(shape)
    }
}

// MARK: - The way into the Book

/// From a place to its page in the Book (Art, 2026-12-26: "the link is hard to
/// see; make it an asset, so it reads as a link into the lore and the library").
/// The Library's own ribbon, in the colour of the volume the page stands in,
/// pulled out of the painted Book that lies on its end. The same ribbon hangs in
/// a boss's lair (`BossLair`).
struct WorldBookLink: View {
    /// The page's volume on the shelves (`LoreVolume.id`): its ribbon.
    let volume: Int
    /// Beside a place's name instead of a row of its own.
    var isCompact = false
    var title = tr("In the Book", "В Книге")
    /// The letters `title` is written in: Russian only where the card it hangs on is.
    var language = GameLanguage.en
    let action: () -> Void

    static let height: CGFloat = 58
    private var side: CGFloat { isCompact ? LayoutConstants.touchMin : Self.height }
    private var ribbon: CGFloat { isCompact ? 32 : 40 }
    /// How far the Book hangs past the ribbon's end.
    private static let overhang: CGFloat = 12
    /// The Places volume has the pale ribbon: written in ink, not in gilt.
    private var isPale: Bool { volume == 5 }
    private var face: Font {
        if language == .ru { return isCompact ? DarkFantasyTheme.loreSpineCyrillic : DarkFantasyTheme.sectionCyrillic }
        return isCompact ? DarkFantasyTheme.worldMarker : DarkFantasyTheme.cardTitle
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(face)
                .foregroundStyle(isPale ? DarkFantasyTheme.bgAbyss : DarkFantasyTheme.loreRibbonInk)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(isPale ? 0 : 0.7), radius: 1, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                // Ruslan sits high in its line.
                .padding(.top, language == .en ? 0 : LayoutConstants.spaceXS)
                .padding(.leading, side - Self.overhang + (isCompact ? LayoutConstants.spaceXS : LayoutConstants.spaceSM))
                // The ribbon's torn end.
                .padding(.trailing, isCompact ? LayoutConstants.spaceMD : LayoutConstants.spaceXL)
                .frame(height: ribbon)
                .background {
                    Image(decorative: "lore-ribbon-\(volume)")
                        .resizable()
                        // The Places cloth is grey: ink was lost on it.
                        .brightness(isPale ? 0.22 : 0)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 3, y: 3)
                }
                .padding(.leading, Self.overhang)
                .overlay(alignment: .leading) {
                    Image(decorative: "lore-book")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: side, height: side)
                        .rotationEffect(.degrees(-8))
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 3)
                }
                .frame(height: side, alignment: .leading)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}

// MARK: - Figure

/// Jumps out of the window, then breathes. Moves on purpose while the card is
/// up (an exception to the motion rules, like the land behind it).
private struct WorldFigure<Art: View>: View {
    let isUp: Bool
    let tint: Color
    @ViewBuilder let art: Art

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOut = false

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 30, paused: reduceMotion || !isUp)) { timeline in
            let time = timeline.date.timeIntervalSinceReferenceDate
            let breath: CGFloat = reduceMotion ? 0 : CGFloat(1 - cos(time * 1.75)) / 2
            art
                .scaleEffect(x: 1 + breath * 0.01, y: 1 + breath * 0.026, anchor: .bottom)
                .overlay { if !reduceMotion { WorldSparks(time: time, tint: tint) } }
        }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 6, y: 5)
        .scaleEffect(isOut || reduceMotion ? 1 : 0.6, anchor: .bottom)
        .offset(y: isOut || reduceMotion ? 0 : 90)
        .opacity(isOut ? 1 : 0)
        .onAppear {
            withAnimation(reduceMotion ? .easeOut(duration: MotionConstants.fast) : MotionConstants.springBouncy) { isOut = true }
        }
    }
}

/// A few sparks of the land's colour rising past the figure.
private struct WorldSparks: View {
    let time: Double
    let tint: Color

    var body: some View {
        Canvas { context, size in
            for index in 0..<7 {
                // Typed all the way, for the compiler's sake.
                let seed = Double(index)
                let life: Double = 2.6 + Double(index % 4) * 0.5
                let age: Double = (time / life + seed * 0.37).truncatingRemainder(dividingBy: 1)
                let across: Double = (seed * 0.319 + 0.08).truncatingRemainder(dividingBy: 1)
                let x: Double = Double(size.width) * across + age * 14
                let y: Double = Double(size.height) * (1 - age * 0.62)
                let side: Double = 2.5 + Double(index % 3)
                context.opacity = min(1, age * 6) * (1 - age)
                context.fill(Path(ellipseIn: CGRect(x: x, y: y, width: side, height: side)), with: .color(tint))
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Pieces

/// The window follows the panel's cut corners.
private struct WindowShape: Shape {
    func path(in rect: CGRect) -> Path {
        let cut = ForgedKitMetrics.panelCorner - WorldCardMetrics.rim
        return Path { path in
            path.move(to: CGPoint(x: rect.minX + cut, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX - cut, y: rect.minY))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + cut))
            path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
            path.addLine(to: CGPoint(x: rect.minX, y: rect.minY + cut))
            path.closeSubpath()
        }
    }
}

private struct Sill: View {
    var body: some View {
        Canvas { context, size in
            ForgedThreePart.tile("fk-divider-m", aspect: ForgedKitMetrics.dividerTile,
                                 in: CGRect(origin: .zero, size: size), context: &context)
        }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 3)
    }
}

/// Two chains across a closed dungeon's boss, bolted behind the frame.
private struct ChainCross: View {
    static let lockSide: CGFloat = 68

    var body: some View {
        GeometryReader { proxy in
            // Where the boss's middle is: the lock hangs there.
            let center = CGPoint(x: proxy.size.width - (proxy.size.height + WorldCardMetrics.rim) * 1.53 / 2 + WorldCardMetrics.rim,
                                 y: (proxy.size.height + WorldCardMetrics.rim) * 0.6 - WorldCardMetrics.rim)
            ForEach([66.0, -66.0], id: \.self) { angle in
                Canvas { context, size in
                    let link = context.resolve(Image("lair-chain"))
                    let step = size.width * 1.5
                    var y: CGFloat = 0
                    while y < size.height {
                        context.draw(link, in: CGRect(x: 0, y: y, width: size.width, height: step + 0.5))
                        y += step
                    }
                }
                .frame(width: 24, height: 380)
                .rotationEffect(.degrees(angle))
                .position(center)
            }
            .accessibilityHidden(true)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 3)
        }
    }
}

// MARK: - Windows

/// The dungeon's hall, dark on the left where the name stands.
struct WorldHallWindow: View {
    let asset: String?

    var body: some View {
        Color.clear
            .overlay {
                if let asset {
                    Image(decorative: asset).resizable().interpolation(.high).scaledToFill()
                }
            }
            .background(DarkFantasyTheme.worldSocket)
            .overlay {
                LinearGradient(colors: [DarkFantasyTheme.worldDock.opacity(0.8), DarkFantasyTheme.worldDock.opacity(0.1)],
                               startPoint: .leading, endPoint: UnitPoint(x: 0.62, y: 0.5))
            }
            .overlay {
                LinearGradient(colors: [DarkFantasyTheme.worldDock.opacity(0), DarkFantasyTheme.worldDock.opacity(0.7)],
                               startPoint: UnitPoint(x: 0.5, y: 0.55), endPoint: .bottom)
            }
            .clipped()
    }
}

/// The land a thing stands on, out of focus.
struct WorldLandWindow: View {
    let point: CGPoint
    /// Points per world unit.
    private static let zoom: CGFloat = 1.5

    private static func slide(_ window: CGFloat, to point: CGFloat, of land: CGFloat) -> CGFloat {
        min(0, max(window - land * zoom, window / 2 - point * zoom))
    }

    var body: some View {
        GeometryReader { proxy in
            Image(decorative: "open-world-blur")
                .resizable()
                .frame(width: WorldMap.size.width * Self.zoom, height: WorldMap.size.height * Self.zoom)
                // Near the edge of the world the land stops short of the frame: it never slides past its end.
                .offset(x: Self.slide(proxy.size.width, to: point.x, of: WorldMap.size.width),
                        y: Self.slide(proxy.size.height, to: point.y, of: WorldMap.size.height))
        }
        .background(DarkFantasyTheme.worldSocket)
        .overlay {
            RadialGradient(colors: [DarkFantasyTheme.worldLantern.opacity(0.18), DarkFantasyTheme.worldDock.opacity(0.62)],
                           center: .center, startRadius: 0, endRadius: 190)
        }
        .clipped()
    }
}

// MARK: - Boss sockets

/// The green check of a boss the hero has beaten, now or on a lap before (Art, 2026-12-29:
/// the dungeons fill up again, a red cross said he was gone for good). Whether he can be
/// fought is said by his face: in colour he stands, grey he lies until the dungeon refills.
struct BeatenCheck: View {
    var side: CGFloat = 16

    var body: some View {
        GameGlyph("checkmark")
            .resizable()
            .scaledToFit()
            .foregroundStyle(DarkFantasyTheme.bgAbyss)
            .padding(side * 0.2)
            .frame(width: side, height: side)
            .background(Circle().fill(DarkFantasyTheme.success))
            .overlay(Circle().strokeBorder(DarkFantasyTheme.bgAbyss, lineWidth: 1.5))
            .accessibilityHidden(true)
    }
}

/// Ten sockets, one per boss: a check on the beaten, the next one lit, the rest
/// still in the dark. A tap calls that boss into the window.
struct WorldBossRow: View {
    let bosses: [BossInfo]
    /// Who lies now. Places 1…10, as everywhere in a dungeon.
    let slain: Set<Int>
    /// Who was ever beaten, those who stand again too: the check stays on them.
    let beaten: Set<Int>
    /// Up to this place they have been met; the others wait in the dark.
    let met: Int
    let shown: Int
    /// Inside the dungeon everybody is seen on his place: those not met yet are only grey.
    var showsUnmet = false
    let onPick: (Int) -> Void
    private let side: CGFloat = 32

    var body: some View {
        HStack(spacing: 0) {
            ForEach(bosses) { boss in
                let isSlain = slain.contains(boss.id), isKnown = boss.id <= met || isSlain || showsUnmet
                Button { onPick(boss.id) } label: {
                    socket(boss, isSlain: isSlain, isKnown: isKnown, isMet: boss.id <= met || isSlain, isShown: boss.id == shown)
                        .frame(maxWidth: .infinity)
                        .frame(height: LayoutConstants.touchMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Boss \(boss.id), \(isKnown ? boss.name : "unknown")")
                .accessibilityValue(isSlain ? "Beaten" : beaten.contains(boss.id) ? "Beaten before, stands again" : boss.id <= met ? tr("Next", "Дальше") : tr("Waits", "Ждёт"))
                .accessibilityAddTraits(boss.id == shown ? .isSelected : [])
            }
        }
    }

    private func socket(_ boss: BossInfo, isSlain: Bool, isKnown: Bool, isMet: Bool, isShown: Bool) -> some View {
        ZStack {
            Circle().fill(DarkFantasyTheme.worldSocket)
            if isKnown {
                BossArtImage(boss: boss, kind: .portrait, style: isSlain ? .defeated : .lit, contentMode: .fill)
                    .frame(width: side, height: side)
                    .clipShape(Circle())
                    .saturation(isMet ? 1 : 0)
                    .opacity(isMet ? 1 : DarkFantasyTheme.opacityDense)
            }
        }
        .frame(width: side, height: side)
        .overlay(Circle().strokeBorder(isShown ? DarkFantasyTheme.gold : DarkFantasyTheme.worldSocketRim,
                                       lineWidth: isShown ? 2 : 1))
        .shadow(color: isShown ? DarkFantasyTheme.gold.opacity(0.7) : .clear, radius: 6)
        // On the rim, off his face.
        .overlay(alignment: .bottomTrailing) {
            if isSlain || beaten.contains(boss.id) { BeatenCheck().offset(x: 3, y: 4) }
        }
    }
}

/// What the shown boss drops, with the server's chances. A tap on a thing opens its
/// card (Art, 2026-12-29: the row led to the dungeon's page, like two buttons beside it).
struct WorldDropRow: View {
    let boss: BossInfo
    let onItem: (LootPreview) -> Void
    /// The dungeon's page, all its bosses and loot. nil where another button leads there.
    var onAll: (() -> Void)?

    /// His own things, or the chance of any gear when he holds none.
    private var things: [LootPreview] {
        boss.trophies.isEmpty ? [boss.randomGear].compactMap { $0 } : boss.trophies
    }

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if things.count == 1, let only = things.first {
                Button { onItem(only) } label: {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        LootSlot(loot: only, side: Self.side)
                        words
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: LayoutConstants.touchMin)
                    .contentShape(Rectangle())
                }
                .buttonStyle(ItemSlotPressStyle())
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Text("Drops: \(Self.named(only)), \(line)"))
                .accessibilityHint("Shows the item")
                .accessibilityAddTraits(.isButton)
            } else {
                // Two things: each square opens its own card.
                ForEach(things) { loot in
                    Button { onItem(loot) } label: {
                        LootSlot(loot: loot, side: Self.side)
                            .frame(minWidth: LayoutConstants.touchMin, minHeight: LayoutConstants.touchMin)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(ItemSlotPressStyle())
                    .accessibilityLabel(Text("Drops: \(Self.named(loot))"))
                    .accessibilityHint("Shows the item")
                }
                words
                Spacer(minLength: 0)
            }
            if let onAll {
                Button(action: onAll) {
                    ForgedTag(text: tr("Loot & lore", "Добыча и история"), ink: DarkFantasyTheme.goldBright, height: 32)
                        .fixedSize()
                        .frame(minHeight: LayoutConstants.touchMin)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("Opens the dungeon's loot and lore")
            }
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: 0) {
            // A line each: two names on one were cut short.
            ForEach(things) { loot in
                Text(Self.named(loot))
                    .font(DarkFantasyTheme.worldLevel)
                    .foregroundStyle(boss.trophies.isEmpty ? DarkFantasyTheme.worldInk : loot.rarity.color)
            }
            Text(line)
                .font(DarkFantasyTheme.worldPinLine)
                .foregroundStyle(DarkFantasyTheme.worldInkClosed)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
    }

    private static let side: CGFloat = 38

    private static func named(_ loot: LootPreview) -> String {
        "\(loot.isRandomGear ? "Random gear" : loot.name) \(loot.chanceText ?? "")"
    }

    private var line: String {
        boss.trophies.isEmpty ? tr("This boss holds no item of his own", "Своей вещи у этого босса нет")
                              : tr("and random gear \(boss.randomGear?.chanceText ?? "")", "и случайная вещь \(boss.randomGear?.chanceText ?? "")")
    }
}

/// A drop whose card is open, and who holds it.
struct OpenDrop: Equatable {
    let loot: LootPreview
    let boss: BossInfo

    static func == (a: OpenDrop, b: OpenDrop) -> Bool { a.loot.id == b.loot.id && a.boss.id == b.boss.id }
}

extension View {
    /// The item's card over the whole screen: until it is closed nothing under it answers.
    func dropCard(_ drop: Binding<OpenDrop?>) -> some View {
        overlay {
            if let open = drop.wrappedValue {
                LootPreviewSheet(loot: open.loot, boss: open.boss) {
                    withAnimation(MotionConstants.snappy) { drop.wrappedValue = nil }
                }
                .transition(.opacity)
            }
        }
    }
}
