import SwiftUI

// MARK: - The beaten rival's coffin (the spoils card, 2026-12-28)
//
// Art on the bounty notice with the crossed-out rival: "I want a tombstone there, or
// a coffin with him in it; the coffin closes, gets nailed shut and a cross appears,
// an Orthodox one". Canvas: "Hexbound: карта победы на арене", board "Гроб вместо листа".
//
// The coffin drops in open, the rival in his shroud; the lid creaks and slams; one
// hammer drives four nails; the grave board with his name lands on the foot; the
// eight-pointed cross slams on the lid. Everything is read off one clock (`CoffinLook`),
// so Reduce Motion shows the last frame. The card owns the clock and the sounds
// (`BattleResultCardView.playCoffin`): its stage may swap this view for a smaller one
// half way. Pieces: `scripts/arena_coffin_assets.py`, `docs/08_prompts/ARENA_COFFIN_PROMPTS.md`.

/// When what lands, in seconds since the coffin starts to fall.
enum CoffinBeat {
    static let landed = 0.20
    static let creak = 0.56
    static let shut = 1.00
    static let nails = [1.14, 1.28, 1.48, 1.62]
    static let board = 1.77
    static let cross = 1.96
    static let end = 2.60
}

enum RivalCoffinLayout {
    /// The coffin's own box; every number below is in its points.
    static let box = CGSize(width: 164, height: 265)
    static let portrait = CGRect(x: 14, y: 20, width: 136, height: 136)
    static let shroud = CGRect(x: 24, y: 120, width: 116, height: 165)
    /// What lies inside is cut along the middle of the rim, which covers the cut.
    static let inside: [CGPoint] = [
        CGPoint(x: 0.24, y: 0.06), CGPoint(x: 0.76, y: 0.06), CGPoint(x: 0.93, y: 0.27),
        CGPoint(x: 0.74, y: 0.96), CGPoint(x: 0.26, y: 0.96), CGPoint(x: 0.07, y: 0.27),
    ]
    /// The ends of the lid's battens: the right side first, then the left.
    static let nails = [CGPoint(x: 147.5, y: 80.5), CGPoint(x: 136.5, y: 181.5),
                        CGPoint(x: 16.5, y: 80.5), CGPoint(x: 27.5, y: 181.5)]
    static let nail: CGFloat = 15
    static let hammer: CGFloat = 150
    /// Where on the hammer's square sprite its face and its grip are.
    static let hammerFace = CGPoint(x: 0.96, y: 0.31)
    static let hammerGrip = CGPoint(x: 0.12, y: 0.97)
    static let lidOpen = -112.0

    static let board = CGSize(width: 190, height: 61)
    /// The board keeps room for a long name on a small coffin.
    static let boardLeast = CGSize(width: 176, height: 46)
    /// Between the board's painted nails.
    static let boardText: CGFloat = 0.75
    /// Capitals of IM Fell English Italic, as a share of its size.
    static let lineCapHeight: CGFloat = 0.7
    /// The board hangs this far below the foot.
    static let boardDrop: CGFloat = 3
    static let crossAspect: CGFloat = 92.0 / 168.0
    /// The frame's crest covers this much of the coffin's top, whatever its size:
    /// the cross starts under it.
    static let crestReach: CGFloat = 32
    static let crossGap: CGFloat = 10
}

/// Every piece's state at a moment of the clock.
struct CoffinLook {
    let t: Double

    var opacity: Double { Cine.ramp(t, 0, 0.08, .linear) }

    /// Down from above, landing with a small rock.
    var fall: Double { let p = Cine.ramp(t, 0, CoffinBeat.landed, .linear); return p * p }
    var tilt: Double { (1 - fall) * -7 + wobble(CoffinBeat.landed, 0.26, 1.2) }

    /// Open towards the viewer, half way with a creak, then shut in a tenth of a second.
    var lidAngle: Double {
        let creak = Cine.ramp(t, CoffinBeat.creak, CoffinBeat.shut - 0.10, .linear)
        let slam = Cine.ramp(t, CoffinBeat.shut - 0.10, CoffinBeat.shut, .linear)
        let angle = RivalCoffinLayout.lidOpen + 34 * creak * creak * (3 - 2 * creak) + 78 * slam * slam
        return min(0, angle + wobble(CoffinBeat.landed, 0.36, 7))
    }
    /// How dark the lid is: its face turns away from the light as it stands open.
    /// A multiplier: `.brightness` turned the brown planks red.
    var lidLight: Double { 0.5 + 0.5 * pow(max(0, cos(lidAngle * .pi / 180)), 0.7) }

    /// A nail's blow moves the whole box a little.
    var knock: CGFloat { CGFloat(CoffinBeat.nails.reduce(0) { $0 + wobble($1, 0.09, 1.6) }) }

    func isDriven(_ nail: Int) -> Bool { t >= CoffinBeat.nails[nail] - 0.02 }

    var board: Double { let p = Cine.ramp(t, CoffinBeat.board - 0.08, CoffinBeat.board, .linear); return p * p }
    var boardOpacity: Double { Cine.ramp(t, CoffinBeat.board - 0.08, CoffinBeat.board - 0.05, .linear) }
    var cross: Double { let p = Cine.ramp(t, CoffinBeat.cross - 0.11, CoffinBeat.cross, .linear); return p * p }
    var crossOpacity: Double { Cine.ramp(t, CoffinBeat.cross - 0.11, CoffinBeat.cross - 0.07, .linear) }

    // MARK: The hammer

    /// The nail the hammer is at.
    var nail: Int { CoffinBeat.nails.firstIndex { t <= $0 + 0.06 } ?? CoffinBeat.nails.count - 1 }
    /// The second and the fourth nail are reached by sliding down from the one above.
    private var slides: Bool { nail % 2 == 1 }
    private var way: Double {
        let at = CoffinBeat.nails[nail]
        return Cine.ramp(t, at - (slides ? 0.08 : 0.12), at - 0.05)
    }
    var hammerAt: CGPoint {
        let to = RivalCoffinLayout.nails[nail]
        guard slides else { return to }
        let from = RivalCoffinLayout.nails[nail - 1]
        return CGPoint(x: Cine.mix(from.x, to.x, way), y: Cine.mix(from.y, to.y, way))
    }
    /// The right side is struck from the left, the left side from the right.
    var isMirrored: Bool { nail >= 2 }
    /// How far the hammer is drawn back, in degrees.
    var hammerRaise: Double {
        let at = CoffinBeat.nails[nail]
        let raised = slides ? 10 + 34 * way : 44
        let swing = Cine.ramp(t, at - 0.06, at, .linear)
        return raised * (1 - swing * swing) + 10 * Cine.ramp(t, at, at + 0.06, .linear)
    }
    var hammerOpacity: Double {
        let first = CoffinBeat.nails[0], last = CoffinBeat.nails[3]
        // It changes hands between the sides.
        let turn = (CoffinBeat.nails[1] + CoffinBeat.nails[2]) / 2 - 0.01
        return min(Cine.ramp(t, first - 0.13, first - 0.08, .linear),
                   1 - Cine.ramp(t, last + 0.03, last + 0.09, .linear),
                   min(1, abs(t - turn) / 0.03))
    }

    /// The last thing that struck iron: where, and how much of its flash is left.
    func spark(cross centre: CGPoint) -> (at: CGPoint, left: Double, turn: Double)? {
        if t >= CoffinBeat.cross {
            return (centre, 1 - Cine.ramp(t, CoffinBeat.cross, CoffinBeat.cross + 0.13, .linear), 141)
        }
        guard let last = CoffinBeat.nails.lastIndex(where: { t >= $0 }) else { return nil }
        let at = CoffinBeat.nails[last]
        return (RivalCoffinLayout.nails[last], 1 - Cine.ramp(t, at, at + 0.13, .linear), Double(last) * 47)
    }

    /// Dust from under the foot: the fall, the lid, the cross. 0 → 1 as it spreads.
    var dust: Double? {
        guard let from = [CoffinBeat.cross, CoffinBeat.shut, CoffinBeat.landed].first(where: { t >= $0 }) else { return nil }
        let p = Cine.ramp(t, from, from + 0.52, .linear)
        return p < 1 ? p : nil
    }

    private func wobble(_ at: Double, _ length: Double, _ amount: Double) -> Double {
        let dt = t - at
        guard dt > 0, dt < length else { return 0 }
        return sin(dt / length * .pi * 5) * amount * (1 - dt / length)
    }
}

struct RivalCoffin: View {
    let info: ArenaSpoilsInfo
    /// The coffin's height; its width follows the painting.
    let height: CGFloat
    /// When it began to fall; nil = not yet.
    var start: Date?
    /// The ceremony has played: the clock stands on the last frame.
    var isOver = false
    /// The pictures of `DuelPreviewView` hold it at a moment.
    var held: Double? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias Plan = RivalCoffinLayout

    /// Points on the screen for one of the coffin's own.
    private var unit: CGFloat { height / Plan.box.height }
    private var width: CGFloat { Plan.box.width * unit }
    private var hasBoard: Bool { height >= ArenaSpoilsLayout.roomForName }
    private var boardWidth: CGFloat { max(Plan.board.width * unit, Plan.boardLeast.width) }
    private var boardHeight: CGFloat { max(Plan.board.height * unit, Plan.boardLeast.height) }

    private var spoken: String {
        tr("Victory. You beat \(info.rivalName), level \(info.rivalLevel) \(info.rivalClass.displayName)", "Победа над \(info.rivalName): уровень \(info.rivalLevel), \(info.rivalClass.displayName)")
    }

    var body: some View {
        Group {
            if let open = info.onViewRival {
                Button {
                    HapticManager.light()
                    open()
                } label: {
                    clocked
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(spoken))
                .accessibilityHint(Text("Opens their profile"))
            } else {
                clocked
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(spoken))
            }
        }
        .accessibilityAddTraits(.isHeader)
    }

    private var clocked: some View {
        let isStill = isOver || reduceMotion || held != nil
        return TimelineView(.animation(paused: start == nil || isStill)) { timeline in
            scene(CoffinLook(t: moment(timeline.date, isStill: isStill)))
        }
        .frame(width: width, height: height)
        .contentShape(Rectangle())
    }

    private func moment(_ now: Date, isStill: Bool) -> Double {
        if let held { return held }
        guard let start else { return 0 }
        return isStill ? CoffinBeat.end : min(CoffinBeat.end, max(0, now.timeIntervalSince(start)))
    }

    private func scene(_ look: CoffinLook) -> some View {
        ZStack(alignment: .topLeading) {
            box(look)
                .compositingGroup()
                .depthShadow(.card)
                .rotationEffect(.degrees(look.tilt), anchor: .bottom)
                .offset(y: (look.knock - 70 * CGFloat(1 - look.fall)) * unit)
                .opacity(look.opacity)
            effects(look)
                .allowsHitTesting(false)
        }
        .frame(width: width, height: height, alignment: .topLeading)
    }

    // MARK: The box

    private func box(_ look: CoffinLook) -> some View {
        ZStack(alignment: .topLeading) {
            painting("reward-coffin-box")
            if look.lidAngle < 0 {
                rival
                painting("reward-coffin-rim")
            }
            painting("reward-coffin-lid")
                .colorMultiply(Color(white: look.lidLight))
                .rotation3DEffect(.degrees(look.lidAngle), axis: (x: 0, y: 1, z: 0), anchor: .leading, perspective: 0.4)
            ForEach(Plan.nails.indices, id: \.self) { index in
                sprite("reward-coffin-nail", CGSize(width: Plan.nail, height: Plan.nail), at: Plan.nails[index])
                    .opacity(look.isDriven(index) ? 1 : 0)
            }
            if hasBoard { board(look) }
            cross(look)
        }
        .frame(width: width, height: height, alignment: .topLeading)
    }

    private func painting(_ name: String) -> some View {
        Image(decorative: name)
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: height)
    }

    /// Dead: the colour gone out of him, wrapped to the chest.
    private var rival: some View {
        ZStack(alignment: .topLeading) {
            AvatarImageView(
                skinKey: info.rivalSkinKey,
                characterClass: info.rivalClass,
                size: Plan.portrait.width * unit,
                deterministicSeed: info.rivalSeed,
                showsFallbackPlate: false
            )
            .scaleEffect(x: -1, y: 1)
            .saturation(0.35)
            .brightness(-0.08)
            .offset(x: Plan.portrait.minX * unit, y: Plan.portrait.minY * unit)

            Image(decorative: "reward-coffin-shroud")
                .resizable()
                .interpolation(.high)
                .frame(width: Plan.shroud.width * unit, height: Plan.shroud.height * unit)
                .offset(x: Plan.shroud.minX * unit, y: Plan.shroud.minY * unit)
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .clipShape(CoffinInside())
    }

    /// The grave board: his name and, where there is room, his level and class.
    private func board(_ look: CoffinLook) -> some View {
        ZStack {
            Image(decorative: "reward-coffin-board")
                .resizable()
                .interpolation(.high)
            VStack(spacing: LayoutConstants.spaceXS + 2) {
                Text(info.rivalName)
                    .font(DarkFantasyTheme.bountyName)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                    .inkLine(25 * DarkFantasyTheme.displayCapHeight)
                if height >= ArenaSpoilsLayout.roomForLine {
                    Text(tr("Lv \(info.rivalLevel) · \(info.rivalClass.displayName)", "Ур \(info.rivalLevel) · \(info.rivalClass.displayName)"))
                        .font(DarkFantasyTheme.bountyLine)
                        .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                        .inkLine(16 * Plan.lineCapHeight)
                }
            }
            .frame(width: boardWidth * Plan.boardText)
        }
        .frame(width: boardWidth, height: boardHeight)
        .rotationEffect(.degrees(-1.5 + 9 * (1 - look.board)))
        // The board, the cross: the stamp pattern, a scale on purpose.
        .scaleEffect(1 + 0.7 * (1 - look.board))
        .opacity(look.boardOpacity)
        .offset(x: (width - boardWidth) / 2, y: height - boardHeight + Plan.boardDrop)
    }

    /// The cross stands between the frame's crest and the board.
    private var crossFrame: CGRect {
        let top = Plan.crestReach + 4 * unit
        let foot = hasBoard ? height - boardHeight - Plan.crossGap * unit : height * 0.94
        let tall = max(0, foot - top), wide = min(tall * Plan.crossAspect, width * 0.62)
        return CGRect(x: (width - wide) / 2, y: top, width: wide, height: wide / Plan.crossAspect)
    }

    private func cross(_ look: CoffinLook) -> some View {
        let frame = crossFrame
        return Image(decorative: "reward-coffin-cross")
            .resizable()
            .interpolation(.high)
            .frame(width: frame.width, height: frame.height)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 3, y: 2)
            .scaleEffect(1 + 1.5 * (1 - look.cross))
            .opacity(look.crossOpacity)
            .offset(x: frame.minX, y: frame.minY)
    }

    /// A sprite centred on a point of the coffin's own box.
    private func sprite(_ name: String, _ size: CGSize, at point: CGPoint) -> some View {
        Image(decorative: name)
            .resizable()
            .interpolation(.high)
            .frame(width: size.width * unit, height: size.height * unit)
            .offset(x: (point.x - size.width / 2) * unit, y: (point.y - size.height / 2) * unit)
    }

    // MARK: Dust, sparks, the hammer

    private func effects(_ look: CoffinLook) -> some View {
        ZStack(alignment: .topLeading) {
            if let dust = look.dust {
                ForEach(0..<3, id: \.self) { index in
                    let side = CGFloat(index - 1)
                    let spread = CGFloat(Cine.ramp(dust, 0, 1))
                    let size: CGFloat = 84 * (0.6 + 0.5 * spread)
                    let x: CGFloat = 82 + side * (86 + 22 * spread)
                    sprite("fx-dust-\(index + 1)", CGSize(width: size, height: size * 0.95),
                           at: CGPoint(x: x, y: 250 - 8 * CGFloat(dust)))
                        .opacity(0.8 * (1 - dust))
                }
            }
            if let spark = look.spark(cross: sparkOnCross), spark.left > 0 {
                let size: CGFloat = 76 * (0.7 + 0.5 * CGFloat(1 - spark.left))
                Image(decorative: "fx-sparks")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: size * unit, height: size * unit)
                    .rotationEffect(.degrees(spark.turn))
                    .opacity(spark.left)
                    .blendMode(.plusLighter)
                    .offset(x: (spark.at.x - size / 2) * unit, y: (spark.at.y - size / 2) * unit)
            }
            if look.hammerOpacity > 0 { hammer(look) }
        }
        .frame(width: width, height: height, alignment: .topLeading)
    }

    private var sparkOnCross: CGPoint {
        CGPoint(x: Plan.box.width / 2, y: (crossFrame.minY + crossFrame.height * 0.36) / max(unit, 0.01))
    }

    private func hammer(_ look: CoffinLook) -> some View {
        let side = Plan.hammer, mirrored = look.isMirrored
        let faceX = mirrored ? 1 - Plan.hammerFace.x : Plan.hammerFace.x
        let gripX = mirrored ? 1 - Plan.hammerGrip.x : Plan.hammerGrip.x
        return Image(decorative: "fx-forge-hammer")
            .resizable()
            .interpolation(.high)
            .frame(width: side * unit, height: side * unit)
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .rotationEffect(.degrees(mirrored ? look.hammerRaise : -look.hammerRaise),
                            anchor: UnitPoint(x: gripX, y: Plan.hammerGrip.y))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 5, x: 4, y: 7)
            .opacity(look.hammerOpacity)
            .offset(x: (look.hammerAt.x - side * faceX) * unit,
                    y: (look.hammerAt.y - side * Plan.hammerFace.y) * unit)
    }
}

/// The coffin's inside, cut along the middle of its rim.
private struct CoffinInside: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.addLines(RivalCoffinLayout.inside.map {
            CGPoint(x: rect.minX + $0.x * rect.width, y: rect.minY + $0.y * rect.height)
        })
        path.closeSubpath()
        return path
    }
}
