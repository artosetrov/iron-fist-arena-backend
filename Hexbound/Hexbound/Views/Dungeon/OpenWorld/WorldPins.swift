import SwiftUI

// MARK: - Pins

/// How one place shows on the map.
struct WorldPin: Identifiable, Equatable {
    enum State: Equatable {
        case cleared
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

    var line: String {
        switch state {
        case .cleared: return "Cleared"
        case .open(let line), .closed(let line): return line
        case .unreachable: return "No road yet"
        case .dragon: return "Coming Soon"
        }
    }
}

/// Everything that stands on the ground: names, the hero and what can be tapped. Laid
/// out once in ground points; the scroll view moves and zooms the lot. Only the
/// zoom redraws it, to keep the names readable from afar.
struct WorldPins: View {
    let stage: WorldStage
    let pins: [WorldPin]
    let onPick: (WorldPin) -> Void
    let onPickSpot: (WorldSpot) -> Void
    let onGround: () -> Void

    var body: some View {
        ZStack(alignment: .topLeading) {
            Color.clear
                .contentShape(Rectangle())
                .onTapGesture(perform: onGround)
                .accessibilityHidden(true)

            ForEach(WorldMap.spots) { spot in
                SpotButton(spot: spot) { onPickSpot(spot) }
                    .scaleEffect(scale(floor: 0.8))
                    .position(ground(spot.point))
            }
            .opacity(stage.isFar ? 0 : 1)
            .allowsHitTesting(!stage.isFar)
            .accessibilityHidden(stage.isFar)
            .animation(.easeOut(duration: MotionConstants.fast), value: stage.isFar)

            ForEach(pins) { pin in
                Button { onPick(pin) } label: {
                    Color.clear
                        .frame(width: 190, height: 200)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(pin.name). \(pin.line)")
                .position(ground(CGPoint(x: pin.foot.x, y: pin.foot.y - 60)))

                PinName(pin: pin)
                    .scaleEffect(scale(floor: 0.74), anchor: .top)
                    .position(ground(CGPoint(x: pin.foot.x, y: pin.foot.y + PinName.height / 2 / WorldStage.unit)))

                if pin.isNext {
                    NextArrow()
                        .scaleEffect(scale(floor: 0.74), anchor: .bottom)
                        .position(ground(CGPoint(x: pin.foot.x, y: pin.foot.y - 178)))
                }
            }

            WorldHero(stage: stage, scale: scale(floor: 0.6))
        }
        .frame(width: WorldMap.size.width * WorldStage.unit, height: WorldMap.size.height * WorldStage.unit)
        .opacity(stage.showsPins ? 1 : 0)
        .animation(.easeOut(duration: MotionConstants.normal), value: stage.showsPins)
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

// MARK: - Name

private struct PinName: View {
    let pin: WorldPin
    static let height: CGFloat = 50

    private var ink: Color {
        switch pin.state {
        case .cleared, .open: return DarkFantasyTheme.goldBright
        case .closed, .unreachable: return DarkFantasyTheme.worldInk
        case .dragon: return DarkFantasyTheme.lairSpark
        }
    }

    private var lineInk: Color {
        switch pin.state {
        case .cleared: return DarkFantasyTheme.worldCleared
        case .open: return DarkFantasyTheme.gold
        case .closed, .unreachable: return DarkFantasyTheme.worldInkClosed
        case .dragon: return DarkFantasyTheme.lairSpark
        }
    }

    var body: some View {
        VStack(spacing: 0) {
            Text(pin.name)
                .font(DarkFantasyTheme.worldPin)
                .foregroundStyle(ink)
            HStack(spacing: LayoutConstants.spaceXS) {
                if case .closed = pin.state {
                    Image(systemName: "lock.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(DarkFantasyTheme.worldInkClosed)
                }
                Text(pin.line)
                    .font(DarkFantasyTheme.worldPinLine)
                    .foregroundStyle(lineInk)
            }
        }
        .fixedSize()
        // Read over snow, lava and water alike.
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 9)
        .frame(height: Self.height, alignment: .top)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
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

/// The painted figure from the Descent's map, on its feet along the road.
private struct WorldHero: View {
    let stage: WorldStage
    let scale: CGFloat

    var body: some View {
        TimelineView(.animation(paused: stage.walk == nil)) { timeline in
            let walk = stage.walk
            let step = stage.hero.step(at: walk?.progress(at: timeline.date) ?? 1)
            let isMoving = walk.map { !$0.isOver(at: timeline.date) } ?? false
            let hop = isMoving ? abs(sin(timeline.date.timeIntervalSinceReferenceDate * 9)) * 4 : 0
            figure(isLeftward: isMoving && step.isLeftward, hop: hop)
                .scaleEffect(scale, anchor: .bottom)
                .position(x: step.point.x * WorldStage.unit, y: step.point.y * WorldStage.unit - Self.height / 2 + 6)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static let height: CGFloat = 68

    private func figure(isLeftward: Bool, hop: Double) -> some View {
        Image("rush2-map-hero")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(height: Self.height)
            .scaleEffect(x: isLeftward ? -1 : 1)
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

/// No badge over it: the painted thing itself is the button, and it glints
/// (`WorldLife`). Art: "the icons in circles are too boring".
private struct SpotButton: View {
    let spot: WorldSpot
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Color.clear
                .frame(width: 72, height: 72)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(spot.name)
    }
}

// MARK: - Boss sockets

/// Ten sockets, one per boss: beaten ones crossed out in blood, the next one
/// ringed in gold, the rest still in the dark.
struct WorldBossRow: View {
    let bosses: [BossInfo]
    let defeated: Int
    var side: CGFloat = 32

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(bosses.enumerated()), id: \.offset) { index, boss in
                if index > 0 { Spacer(minLength: 2) }
                socket(boss, isSlain: index < defeated, isNext: index == defeated)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(min(defeated, bosses.count)) of \(bosses.count) bosses beaten")
    }

    private func socket(_ boss: BossInfo, isSlain: Bool, isNext: Bool) -> some View {
        ZStack {
            Circle().fill(DarkFantasyTheme.worldSocket)
            if isSlain || isNext {
                BossArtImage(boss: boss, kind: .portrait, style: isSlain ? .defeated : .lit, contentMode: .fill)
                    .frame(width: side, height: side)
                    .clipShape(Circle())
            }
            if isSlain {
                SlainCross()
                    .stroke(DarkFantasyTheme.worldSlain, style: StrokeStyle(lineWidth: 3.6, lineCap: .round))
                    .padding(6)
            }
        }
        .frame(width: side, height: side)
        .overlay(Circle().strokeBorder(isNext ? DarkFantasyTheme.gold : DarkFantasyTheme.worldSocketRim,
                                       lineWidth: isNext ? 2 : 1))
        .shadow(color: isNext ? DarkFantasyTheme.gold.opacity(0.7) : .clear, radius: 6)
    }
}

private struct SlainCross: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.move(to: CGPoint(x: rect.maxX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        return path
    }
}
