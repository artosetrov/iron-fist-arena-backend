import SwiftUI

// MARK: - Pins

/// How one place shows on the map.
struct WorldPin: Identifiable, Equatable {
    enum State: Equatable {
        case cleared
        /// Cleared once, and this many bosses stand again.
        case risen(Int)
        case open(line: String)
        case closed(line: String)
        /// Painted, but the server has no such dungeon open.
        case unreachable
        case dragon
    }

    let id: String
    let name: String
    let foot: CGPoint
    let state: State
    /// The next fight: the arrow hangs over it.
    let isNext: Bool
    /// Who guards the way: the face on the plate.
    var boss: BossInfo?

    var line: String {
        switch state {
        case .cleared: return tr("Cleared", "Пройдено")
        case .risen(let count): return count == 1 ? tr("1 stands again", "1 стоит снова") : tr("\(count) stand again", "Стоят снова: \(count)")
        case .open(let line), .closed(let line): return line
        case .unreachable: return tr("No road yet", "Дороги пока нет")
        case .dragon: return tr("Coming Soon", "Скоро")
        }
    }
}

/// Everything that stands on the ground: names, the hero and what can be tapped. Laid
/// out once in ground points; the scroll view moves and zooms the lot. Only the
/// zoom redraws it, to keep the names readable from afar.
struct WorldPins: View {
    let stage: WorldStage
    let pins: [WorldPin]
    /// Where the quests and the next fight are: a bubble stands on each (`QuestMarks`).
    let goals: [QuestGoal]
    let boss: (QuestGoal) -> BossInfo?
    let onPickGoal: (QuestGoal) -> Void
    /// His wooden figure (`Character.figurineAsset`).
    let figurine: String
    /// Its card is up: the plate would only repeat the name.
    let selectedId: String?
    let onPick: (WorldPin) -> Void
    let onPickSpot: (WorldSpot) -> Void
    let onGround: () -> Void
    /// A finger on the land, world units, before anything else hears of it: somebody walks
    /// there (`WorldFolk`), over a building's ground too. True when he has answered.
    let onFolk: (CGPoint) -> Bool
    /// Back into the city through the painted gate.
    let onGate: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture { tap($0, from: .zero, else: onGround) }
                .accessibilityHidden(true)

            Color.clear
                .frame(width: WorldMap.gateBody.width * WorldStage.unit, height: WorldMap.gateBody.height * WorldStage.unit)
                .contentShape(Rectangle())
                .onTapGesture { tap($0, from: WorldMap.gateBody.origin, else: onGate) }
                .position(ground(CGPoint(x: WorldMap.gateBody.midX, y: WorldMap.gateBody.midY)))
                // VoiceOver has the "To the city" button.
                .accessibilityHidden(true)

            ForEach(WorldMap.spots) { spot in
                SpotMarker(spot: spot, isNear: stage.nearSpots.contains(spot.id),
                           hasQuest: hasQuest(.spot(spot.name))) { onPickSpot(spot) }
                    .scaleEffect(scale(floor: 0.8))
                    .position(ground(spot.point))
                    // The thing itself stands on the card. A tap here meets the land and closes it.
                    .opacity("spot-" + spot.id == selectedId ? 0 : 1 - 0.45 * closeness)
            }

            ForEach(pins) { pin in
                Color.clear
                .frame(width: Self.building.width, height: Self.building.height)
                .contentShape(Rectangle())
                .onTapGesture { point in
                    let corner = CGPoint(x: pin.foot.x - Self.building.width / 2 / WorldStage.unit,
                                         y: pin.foot.y - 60 - Self.building.height / 2 / WorldStage.unit)
                    tap(point, from: corner) { onPick(pin) }
                }
                // The building itself; the plate under it speaks for both.
                .accessibilityHidden(true)
                .position(ground(CGPoint(x: pin.foot.x, y: pin.foot.y - 60)))

                DungeonPlate(pin: pin, isFar: stage.isFar, hasQuest: hasQuest(.dungeon(pin.id))) { onPick(pin) }
                    .scaleEffect(scale(floor: 0.8))
                    .position(ground(CGPoint(x: pin.foot.x, y: pin.foot.y + DungeonPlate.height / 2 / WorldStage.unit)))
                    .opacity(pin.id == selectedId ? 0 : 1 - 0.25 * closeness)
                    .allowsHitTesting(pin.id != selectedId)

                // The bubble there is an arrow too.
                if pin.isNext, !goals.contains(where: { $0.place == .dungeon(pin.id) }) {
                    NextArrow()
                        .scaleEffect(scale(floor: 0.74), anchor: .bottom)
                        .position(ground(CGPoint(x: pin.foot.x, y: pin.foot.y - 178)))
                }
            }

            WorldHero(stage: stage, figurine: figurine, scale: scale(floor: 0.6))

            marks
        }
        .frame(width: WorldMap.size.width * WorldStage.unit, height: WorldMap.size.height * WorldStage.unit)
        .opacity(stage.showsPins ? 1 : 0)
        .animation(.easeOut(duration: MotionConstants.normal), value: stage.showsPins)
    }

    // MARK: The quests' bubbles

    /// Before the painted gate, on the bridge: what is to be done in the city.
    static let gateMark = CGPoint(x: 752, y: 236)
    /// In a dungeon's doorway: over the roof it went under the header on a short phone.
    static func dungeonMark(_ foot: CGPoint) -> CGPoint { CGPoint(x: foot.x, y: foot.y - 130) }

    private func hasQuest(_ place: LorePlace) -> Bool { goals.contains { $0.place == place && !$0.jobs.isEmpty } }

    @ViewBuilder
    private var marks: some View {
        ForEach(goals.filter { $0.building == nil }) { goal in
            switch goal.place {
            case .spot(let name):
                if let spot = WorldMap.spots.first(where: { $0.name == name }) {
                    // Over the marker, or over the stud it is from afar.
                    mark([goal])
                        .offset(y: stage.nearSpots.contains(spot.id) ? -66 : -42)
                        .scaleEffect(scale(floor: 0.8))
                        .position(ground(spot.point))
                }
            case .dungeon(let id):
                if let foot = pins.first(where: { $0.id == id })?.foot {
                    mark([goal])
                        .scaleEffect(scale(floor: 0.8))
                        .position(ground(Self.dungeonMark(foot)))
                }
            case .building, .dragon, .page:
                EmptyView()
            }
        }
        mark(goals.filter { $0.building != nil })
            .scaleEffect(scale(floor: 0.8))
            .position(ground(Self.gateMark))
    }

    private func mark(_ goals: [QuestGoal]) -> some View {
        QuestMarks(goals: goals, away: stage.signposted, boss: boss, isUnder: goals.first?.building != nil, onPick: onPickGoal)
    }

    /// The ground a dungeon's building stands on, pt.
    private static let building = CGSize(width: 190, height: 200)

    /// How close he has come to look at the small things: the names give way to them.
    private var closeness: Double { WorldFolk.smooth(1.4, 1.9, Double(stage.zoom * WorldStage.unit)) }

    /// `point` in a piece of the ground whose corner is at `corner`, world units.
    private func tap(_ point: CGPoint, from corner: CGPoint, else action: () -> Void) {
        let world = CGPoint(x: corner.x + point.x / WorldStage.unit, y: corner.y + point.y / WorldStage.unit)
        if !onFolk(world) { action() }
    }

    private func ground(_ point: CGPoint) -> CGPoint {
        CGPoint(x: point.x * WorldStage.unit, y: point.y * WorldStage.unit)
    }

    /// Undoes part of the zoom: never smaller on screen than `floor`, never
    /// much bigger than life.
    private func scale(floor: CGFloat) -> CGFloat {
        let zoom = max(stage.zoom, 0.01)
        return min(1.15, max(floor, zoom)) / zoom
    }
}

// MARK: - Dungeon plate

/// A dungeon's name is a button and looks like one: a forged plate with who
/// or what waits there. From afar only the name fits.
private struct DungeonPlate: View {
    let pin: WorldPin
    let isFar: Bool
    let hasQuest: Bool
    let action: () -> Void

    /// Near: two lines of ink (15.9 + 13 pt) with the same 5.5 pt above,
    /// between and below them on the plate's face, which is 76.5 % of its
    /// height. At 52 pt the level line stood on the bottom rim (Art,
    /// 2026-12-26: "the level sticks out past the edge").
    static let height: CGFloat = 60
    /// Far: the name alone.
    static let farHeight: CGFloat = 38
    private static let lineGap: CGFloat = 5.5
    private static let nameCap = DarkFantasyTheme.worldPlateSize * DarkFantasyTheme.displayCapHeight
    private static let lineCap = DarkFantasyTheme.worldPinLineSize * DarkFantasyTheme.numeralCapHeight

    private var ink: Color {
        switch pin.state {
        case .cleared, .risen, .open: return DarkFantasyTheme.worldInk
        case .closed, .unreachable: return DarkFantasyTheme.worldInkClosed
        case .dragon: return DarkFantasyTheme.lairSpark
        }
    }

    private var lineInk: Color {
        switch pin.state {
        case .cleared: return DarkFantasyTheme.worldCleared
        case .risen: return DarkFantasyTheme.goldBright
        case .open: return DarkFantasyTheme.worldInk
        case .closed, .unreachable: return DarkFantasyTheme.worldInkClosed
        case .dragon: return DarkFantasyTheme.lairSpark
        }
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: LayoutConstants.spaceSM) {
                if !isFar { badge.frame(width: 34, height: 34) }
                // Set by their ink, not by their line boxes: Oswald's box is
                // half again as tall as its capitals and pushed the level
                // onto the rim.
                VStack(alignment: .leading, spacing: Self.lineGap) {
                    Text(pin.name)
                        .font(DarkFantasyTheme.worldPlate)
                        .foregroundStyle(ink)
                        .inkLine(Self.nameCap)
                    if !isFar {
                        Text(pin.line)
                            .font(DarkFantasyTheme.worldPinLine)
                            .foregroundStyle(lineInk)
                            .inkLine(Self.lineCap)
                    }
                }
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                if !isFar {
                    GameGlyph("chevron.right")
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(DarkFantasyTheme.goldBright)
                }
            }
            .fixedSize()
            .padding(.horizontal, isFar ? LayoutConstants.spaceMS : LayoutConstants.spaceMD)
        }
        .buttonStyle(MapPlateStyle(family: pin.isNext ? .ember : .smoke, height: isFar ? Self.farHeight : Self.height))
        .accessibilityLabel("\(pin.name). \(pin.line)" + (hasQuest ? ". Quest here" : ""))
    }

    @ViewBuilder
    private var badge: some View {
        switch pin.state {
        case .open, .risen:
            if let boss = pin.boss {
                BossArtImage(boss: boss, kind: .portrait, style: .lit, contentMode: .fill)
                    .frame(width: 34, height: 34)
                    .background(DarkFantasyTheme.worldSocket)
                    .clipShape(Circle())
                    .overlay(Circle().strokeBorder(DarkFantasyTheme.gold, lineWidth: 1.5))
            }
        case .cleared:
            Image("herald-mark-check").resizable().interpolation(.high).scaledToFit()
        case .closed, .unreachable:
            Image("gate-seal-locked").resizable().interpolation(.high).scaledToFit()
        case .dragon:
            Image("world-dragon-face").resizable().interpolation(.high).scaledToFill()
                .frame(width: 34, height: 34)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(DarkFantasyTheme.lairSpark, lineWidth: 1.5))
        }
    }
}

/// The kit's plate at a height of its own, dark behind the outline one: the
/// land must not show through the name.
struct MapPlateStyle: ButtonStyle {
    let family: ForgedPlateFamily
    let height: CGFloat

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .frame(height: height)
            .background {
                PlateBed().fill(DarkFantasyTheme.worldDock)
                ForgedPlate(family: family, state: configuration.isPressed ? .pressed : .normal)
            }
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 4, y: 3)
            .frame(minHeight: 60)
            .contentShape(Rectangle())
    }
}

private struct PlateBed: Shape {
    func path(in rect: CGRect) -> Path {
        let box = rect.insetBy(dx: rect.height * 0.07, dy: rect.height * 0.07)
        let cut = rect.height * 0.2
        return Path { path in
            path.move(to: CGPoint(x: box.minX + cut, y: box.minY))
            path.addLine(to: CGPoint(x: box.maxX - cut, y: box.minY))
            path.addLine(to: CGPoint(x: box.maxX, y: box.minY + cut))
            path.addLine(to: CGPoint(x: box.maxX, y: box.maxY - cut))
            path.addLine(to: CGPoint(x: box.maxX - cut, y: box.maxY))
            path.addLine(to: CGPoint(x: box.minX + cut, y: box.maxY))
            path.addLine(to: CGPoint(x: box.minX, y: box.maxY - cut))
            path.addLine(to: CGPoint(x: box.minX, y: box.minY + cut))
            path.closeSubpath()
        }
    }
}

private struct NextArrow: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDown = false

    var body: some View {
        Image("ui-arrow-down")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: 34, height: 34)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 2)
            .offset(y: isDown ? 4 : -4)
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.75).repeatForever(autoreverses: true), value: isDown)
            .onAppear { isDown = true }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}

// MARK: - Hero

/// The hero's wooden figure, on its feet along the road.
private struct WorldHero: View {
    let stage: WorldStage
    let figurine: String
    let scale: CGFloat

    var body: some View {
        TimelineView(.animation(paused: stage.walk == nil)) { timeline in
            let walk = stage.walk
            let step = stage.hero.step(at: walk?.progress(at: timeline.date) ?? 1)
            let isMoving = walk.map { !$0.isOver(at: timeline.date) } ?? false
            let hop = isMoving ? abs(sin(timeline.date.timeIntervalSinceReferenceDate * 9)) * 4 : 0
            figure(turn: isMoving ? FigurineTurn(along: step.heading) : .standing, hop: hop)
                .scaleEffect(scale, anchor: .bottom)
                .position(x: step.point.x * WorldStage.unit, y: step.point.y * WorldStage.unit - Self.height / 2 + 6)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let height: CGFloat = 68

    private func figure(turn: FigurineTurn, hop: Double) -> some View {
        FigurinePiece(figurine: figurine, turn: turn)
            .frame(height: Self.height)
            .offset(y: -hop)
            .background(alignment: .bottom) {
                Ellipse()
                    .fill(DarkFantasyTheme.bgAbyss.opacity(0.5))
                    .frame(width: 34, height: 10)
            }
            .background {
                Circle()
                    .fill(RadialGradient(colors: [DarkFantasyTheme.worldLantern.opacity(0.45), DarkFantasyTheme.worldLantern.opacity(0)],
                                         center: .center, startRadius: 0, endRadius: 50))
                    .frame(width: 100, height: 100)
                    .blendMode(.screen)
            }
    }
}

// MARK: - Spots

/// A gold stud from afar and at the screen's edge; closer it opens into a
/// forged hexagon with the thing itself in it and its name (Art, 2026-12-24:
/// "just dots from afar, icons when you come near"). Never a circle: he
/// turned those down.
private struct SpotMarker: View {
    let spot: WorldSpot
    let isNear: Bool
    let hasQuest: Bool
    let action: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Button(action: action) {
            ZStack {
                stud
                    .scaleEffect(isNear ? 0.3 : 1)
                    .opacity(isNear ? 0 : 1)
                marker
                    .scaleEffect(isNear ? 1 : 0.3)
                    .opacity(isNear ? 1 : 0)
            }
            .animation(reduceMotion ? nil : MotionConstants.springBouncy, value: isNear)
            .frame(width: 64, height: 72)
            .contentShape(Rectangle())
        }
        .buttonStyle(ScalePressStyle())
        .accessibilityLabel(hasQuest ? spot.name + ". Quest here" : spot.name)
    }

    private var stud: some View {
        Rectangle()
            .fill(DarkFantasyTheme.goldBright)
            .overlay(Rectangle().strokeBorder(DarkFantasyTheme.bgAbyss, lineWidth: 2))
            .frame(width: 14, height: 14)
            .rotationEffect(.degrees(45))
            .shadow(color: DarkFantasyTheme.goldBright.opacity(0.8), radius: 6)
    }

    private var marker: some View {
        ZStack {
            Image("spot-pin")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: 66)
                .shadow(color: DarkFantasyTheme.worldLantern.opacity(0.6), radius: 5)
            Image(spot.iconAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: 56, height: 56)
        }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 4)
        .overlay(alignment: .bottom) {
            Text(spot.name.tr)
                .font(DarkFantasyTheme.worldMarker)
                .foregroundStyle(DarkFantasyTheme.worldInk)
                .fixedSize()
                // Read over snow, lava and water alike.
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 5)
                .offset(y: 20)
        }
    }
}
