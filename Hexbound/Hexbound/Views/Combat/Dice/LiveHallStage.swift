//
//  LiveHallStage.swift
//  Hexbound
//
//  The hall of a live duel, painted (docs/06_game_systems/LIVE_DUELS.md, *The hall*;
//  prototype "Skargath: ожидание живого соперника", 2026-12-29): a cellar with two
//  stones, a wall something pounds on, and He Who Remembers behind it.
//
//  The prototype drew the wall and the titan in one shader. Here they are layers
//  of plain pictures (`Assets.xcassets/LiveHall`, cut by
//  `scripts/live_hall/build_assets.py`) under SwiftUI's own animation, and one
//  canvas for what flies: stones, dust, blue blood, and the rival himself on his
//  way out of the titan's mouth. Everything is laid out on the prototype's stage
//  of 402 x 874 points; `LiveDuelHall` scales that to the screen.
//
//  The stage only shows what it is told (`LiveHallLook`, `LiveHallFX`). When what
//  happens is decided in `LiveDuelHall`.
//

import SwiftUI
import UIKit

// MARK: - Where things stand

enum LiveHallLayout {
    static let size = CGSize(width: 402, height: 874)
    /// Points per unit of the wall's painting (900 x 1600 units).
    static let unit: CGFloat = 0.54625
    /// The painting on the stage: the stage shows its units 82…818.
    static let wall = CGRect(x: -82 * unit, y: 0, width: 900 * unit, height: 1600 * unit)
    /// The titan's picture at rest, and the point it leans and grows about (his chin).
    static let titan = CGRect(x: 3.15, y: 127.8, width: 411.2, height: 426.5)
    static let titanPivot = UnitPoint(x: 0.469, y: 0.512)
    /// The box of the titan's picture every layer of his face is cut to (`FACE` in build_assets.py).
    static let face = CGRect(x: 276.0 / 964, y: 256.0 / 1000, width: 376.0 / 964, height: 304.0 / 1000)
    /// His mouth, where the rival comes out and goes back in.
    static let mouth = CGPoint(x: 198, y: 452)
    /// The middle of a figurine standing on each stone, and a figurine's box.
    static let myStone = CGPoint(x: 72, y: 584)
    static let rivalStone = CGPoint(x: 330, y: 584)
    static let figure = CGSize(width: 146, height: 202)
    /// The foot of each torch's flame.
    static let leftTorch = CGPoint(x: 17, y: 388)
    static let rightTorch = CGPoint(x: 387, y: 388)
    /// The dark the words stand on, from the top, and the dark under the stones.
    static let wordsDark: CGFloat = 196
    static let dockDark: CGFloat = 176
    /// Where a figurine's feet are, and the front of the stone under them (a name goes there).
    static let feet: CGFloat = 685
    static let stoneFace: CGFloat = 712
    /// Where each finger's knuckle lies on the edge of the hole.
    static let fingers: [CGPoint] = [
        CGPoint(x: 274, y: 232), CGPoint(x: 277, y: 266), CGPoint(x: 275, y: 301), CGPoint(x: 271, y: 333),
    ]
}

// MARK: - The art

/// The hall's paintings, kept by the hall while it stands and let go with it:
/// the wall alone is nine megabytes once drawn. Read and unpacked off the main
/// thread (`LiveDuelHall` asks for it in a detached task); nothing in it changes after.
final class LiveHallArt: @unchecked Sendable {
    let wall: UIImage?
    let hole: UIImage?
    let titan: UIImage?
    let eyes: UIImage?
    let irises: UIImage?
    /// The shut lids, in the three groups that open in turn.
    let lids: [UIImage]
    /// The wall inside the hole, in the pieces it bursts into.
    let stones: [Stone]

    /// A stone of the wall, as it sat and as it flies (`stones()` in build_assets.py).
    struct Stone {
        let picture: UIImage
        let x: Double, y: Double
        let ox: Double, oy: Double
        let w: Double, h: Double
        let vx: Double, vy: Double, vz: Double
        let spin: Double, turn: Double
    }

    private struct StoneRecord: Decodable {
        let x: Double, y: Double
        let ox: Double, oy: Double
        let w: Double, h: Double
        let vx: Double, vy: Double, vz: Double
        let spin: Double, turn: Double
        let ax: Int, ay: Int, aw: Int, ah: Int
    }

    init() {
        wall = LiveHallArt.painting("live-hall-wall")
        hole = LiveHallArt.painting("live-hall-hole")
        titan = LiveHallArt.painting("live-hall-titan")
        eyes = LiveHallArt.painting("live-hall-titan-eyes")
        irises = LiveHallArt.painting("live-hall-titan-irises")
        lids = (1...3).compactMap { LiveHallArt.painting("live-hall-titan-lids-\($0)") }
        stones = LiveHallArt.cutStones()
    }

    private static func painting(_ name: String) -> UIImage? {
        guard let data = NSDataAsset(name: name)?.data, let image = UIImage(data: data) else { return nil }
        // Unpacked here, not at the first frame that shows it.
        return image.preparingForDisplay() ?? image
    }

    /// The wall's stones, cut out of their sheet (`live-hall-stones`) by its map.
    private static func cutStones() -> [Stone] {
        guard let sheet = painting("live-hall-stones")?.cgImage,
              let data = NSDataAsset(name: "live-hall-stones-map")?.data,
              let records = try? JSONDecoder().decode([StoneRecord].self, from: data) else { return [] }
        var cut: [Stone] = []
        for record in records {
            let box = CGRect(x: record.ax, y: record.ay, width: record.aw, height: record.ah)
            guard let piece = sheet.cropping(to: box) else { continue }
            cut.append(Stone(
                picture: UIImage(cgImage: piece),
                x: record.x, y: record.y, ox: record.ox, oy: record.oy, w: record.w, h: record.h,
                vx: record.vx, vy: record.vy, vz: record.vz, spin: record.spin, turn: record.turn
            ))
        }
        return cut
    }
}

// MARK: - What the stage shows

/// The hall at one moment. `LiveDuelHall` changes it inside `withAnimation`,
/// so every number here moves by itself.
struct LiveHallLook: Equatable {
    /// The wall is down: the hole, and the titan behind it.
    var broken = false
    /// The torchlight on the titan's body, 0…1. His eyes shine without it.
    var lit: Double = 0
    /// How many groups of his lids are open, 0…3.
    var eyesOpen = 0
    /// A group of lids shut for a blink.
    var blink: Int?
    /// He leans in to the hole (1) or draws back (below 0).
    var near: CGFloat = 0
    /// Where he looks: −1 left … 1 right, −1 up … 1 down.
    var gaze = CGSize.zero
    /// His fingers on the edge of the hole, 0…4.
    var fingers = 0
    var leftTorch = false
    var rightTorch = false
    /// The figurines, by asset name (`Character.figurineAsset`).
    var mine = "figurine-human-warrior"
    var rival = "figurine-human-warrior"
    /// The two face each other once the rival is here.
    var facing = false

    enum Rival: Equatable {
        /// Not here: his shadow keeps his stone.
        case shadow
        /// In the titan's mouth or in the air: nothing on the stone.
        case away
        /// Himself, on his stone.
        case standing
    }
    var rivalOnStone: Rival = .shadow
    /// The blue blood still on him, 1 → 0 as it runs off.
    var goo: CGFloat = 0
    /// Something is in the air: the canvas of stones, dust and blood runs. Still otherwise.
    var flies = false

    func lidsShut(_ group: Int) -> Bool { group >= eyesOpen || blink == group }
}

/// What flies in the hall. A plain box the canvas reads every frame; nothing
/// in it is SwiftUI state.
final class LiveHallFX {
    struct Puff {
        let x: Double, y: Double
        let radius: Double
        let life: Double
        /// Falls this far instead of rising (dust knocked off the wall).
        let fall: Double
        let born: Date
    }
    struct Drop {
        let x: Double, y: Double
        let vx: Double, vy: Double
        let radius: Double
        let born: Date
    }
    struct Splat {
        let x: Double, y: Double
        let radius: Double
        let angle: Double
        let born: Date
    }
    /// The rival in the air: out of the mouth onto his stone, or back into it.
    struct Flight {
        let asset: String
        let born: Date
        let back: Bool
    }

    /// A stone in the air, with its picture as the canvas draws it.
    struct Flying {
        let image: Image
        let stone: LiveHallArt.Stone
    }

    var stones: [Flying] = []
    var burst: Date?
    var puffs: [Puff] = []
    var drops: [Drop] = []
    var splats: [Splat] = []
    var flight: Flight?

    static let flightOut: Double = 0.58
    static let flightBack: Double = 0.5

    func dust(_ count: Int, x: ClosedRange<Double>, y: ClosedRange<Double>, radius: ClosedRange<Double>,
              life: Double = 0.9, fall: Double = 0, at now: Date = Date()) {
        for _ in 0..<count {
            puffs.append(Puff(x: .random(in: x), y: .random(in: y), radius: .random(in: radius),
                              life: life, fall: fall, born: now.addingTimeInterval(.random(in: 0...0.2))))
        }
        if puffs.count > 60 { puffs.removeFirst(puffs.count - 60) }
    }

    func blood(_ count: Int, x: Double, y: Double, power: Double, at now: Date = Date()) {
        for _ in 0..<count {
            let angle = Double.random(in: 0..<(2 * Double.pi))
            let speed = Double.random(in: 40...230) * power
            drops.append(Drop(x: x, y: y, vx: cos(angle) * speed, vy: sin(angle) * speed - 90 * power,
                              radius: .random(in: 2...8.5), born: now))
        }
        if drops.count > 120 { drops.removeFirst(drops.count - 120) }
    }

    func splat(x: Double, y: Double, radius: Double, at now: Date = Date()) {
        splats.append(Splat(x: x, y: y, radius: radius, angle: .random(in: -0.5...0.5), born: now))
        if splats.count > 6 { splats.removeFirst(splats.count - 6) }
    }

    /// Whatever has landed, faded or left the stage is dropped.
    func sweep(at now: Date = Date()) {
        puffs.removeAll { now.timeIntervalSince($0.born) > $0.life }
        drops.removeAll { now.timeIntervalSince($0.born) > 1.3 }
        splats.removeAll { now.timeIntervalSince($0.born) > 3 }
        if let burst, now.timeIntervalSince(burst) > 2 {
            self.burst = nil
            stones = []
        }
        if let flight, now.timeIntervalSince(flight.born) > 1 { self.flight = nil }
    }
}

// MARK: - The stage

struct LiveHallStage: View {
    let art: LiveHallArt
    let look: LiveHallLook
    let fx: LiveHallFX

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private typealias Plan = LiveHallLayout

    var body: some View {
        ZStack(alignment: .topLeading) {
            if look.broken { titan }
            wall
            darkness
            torches
            figures
            fingers
            if look.flies, !reduceMotion { effects }
        }
        // Not cut at its own sides: the wall is painted wider than the stage, and a
        // phone that is wider for its height (the smallest one) shows that part too.
        .frame(width: Plan.size.width, height: Plan.size.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    // MARK: The wall and what is behind it

    @ViewBuilder
    private func painting(_ image: UIImage?) -> some View {
        if let image {
            Image(uiImage: image)
                .resizable()
                .interpolation(.high)
        }
    }

    private var wall: some View {
        painting(look.broken ? art.hole : art.wall)
            .frame(width: Plan.wall.width, height: Plan.wall.height)
            .offset(x: Plan.wall.minX, y: Plan.wall.minY)
    }

    /// A layer of his face: the same box of his picture for every one of them.
    private func face(_ image: UIImage?) -> some View {
        painting(image)
            .frame(width: Plan.face.width * Plan.titan.width, height: Plan.face.height * Plan.titan.height)
            .offset(x: Plan.face.minX * Plan.titan.width, y: Plan.face.minY * Plan.titan.height)
    }

    private var titan: some View {
        ZStack(alignment: .topLeading) {
            // His body takes the torchlight; in the dark there are only the eyes.
            painting(art.titan)
                .frame(width: Plan.titan.width, height: Plan.titan.height)
                .opacity(look.lit)
            face(art.eyes)
            face(art.irises)
                .offset(x: look.gaze.width * 5, y: look.gaze.height * 3.2)
            ForEach(0..<art.lids.count, id: \.self) { group in
                face(art.lids[group])
                    .brightness(-0.8 * (1 - look.lit))
                    .opacity(look.lidsShut(group) ? 1 : 0)
            }
        }
        .frame(width: Plan.titan.width, height: Plan.titan.height, alignment: .topLeading)
        .scaleEffect(1 + look.near * 0.17, anchor: Plan.titanPivot)
        .rotationEffect(.radians(Double(look.gaze.width) * 0.056), anchor: Plan.titanPivot)
        .modifier(HallSway(kind: .floats))
        .offset(x: Plan.titan.minX + look.gaze.width * 11.4, y: Plan.titan.minY + look.near * 12)
    }

    /// The cellar is dark until a torch burns, and the words above and below want a dark ground.
    private var darkness: some View {
        let lit = (look.leftTorch ? 1.0 : 0) + (look.rightTorch ? 1.0 : 0)
        return ZStack(alignment: .topLeading) {
            DarkFantasyTheme.bgAbyss
                .opacity(0.44 - 0.19 * lit)
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.96), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.82), location: 0.72),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: Plan.wordsDark)
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.85), location: 0.45),
                    .init(color: DarkFantasyTheme.bgAbyss, location: 1),
                ],
                startPoint: .top, endPoint: .bottom
            )
            .frame(height: Plan.dockDark)
            .offset(y: Plan.size.height - Plan.dockDark)
        }
        .frame(width: Plan.wall.width, height: Plan.size.height, alignment: .topLeading)
        .offset(x: Plan.wall.minX)
        .animation(.easeOut(duration: 0.6), value: lit)
        .allowsHitTesting(false)
    }

    // MARK: Torches

    private var torches: some View {
        // The clock runs only while a torch burns.
        let burns = (look.leftTorch || look.rightTorch) && !reduceMotion
        return TimelineView(.periodic(from: .now, by: burns ? 0.11 : 60)) { timeline in
            let frame = burns ? Int(timeline.date.timeIntervalSinceReferenceDate * 9) % 4 : 0
            ZStack(alignment: .topLeading) {
                flame(frame, lit: look.leftTorch, at: Plan.leftTorch)
                flame((frame + 2) % 4, lit: look.rightTorch, at: Plan.rightTorch)
            }
        }
        .frame(width: Plan.size.width, height: Plan.size.height)
        .allowsHitTesting(false)
    }

    private func flame(_ frame: Int, lit: Bool, at foot: CGPoint) -> some View {
        ZStack {
            Circle()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.glowEmber.opacity(0.5), DarkFantasyTheme.glowEmber.opacity(0)],
                    center: .center, startRadius: 0, endRadius: 95
                ))
                .frame(width: 190, height: 190)
                .blendMode(.plusLighter)
            Image(decorative: "live-hall-flame-\(frame + 1)")
                .resizable()
                .frame(width: 38, height: 74)
        }
        .opacity(lit ? 1 : 0)
        .position(x: foot.x, y: foot.y - 37)
    }

    // MARK: The figurines

    private var figures: some View {
        ZStack(alignment: .topLeading) {
            figure(look.facing ? Self.side(of: look.mine) : look.mine, at: Plan.myStone)
            switch look.rivalOnStone {
            case .shadow:
                // Whoever is not here himself is a shadow on his stone.
                figure(look.rival, at: Plan.rivalStone, mirrored: true)
                    .brightness(-0.5)
                    .saturation(0.25)
                    .opacity(0.85)
                    .transition(.opacity)
            case .standing:
                figure(Self.side(of: look.rival), at: Plan.rivalStone, mirrored: true, goo: look.goo)
            case .away:
                EmptyView()
            }
        }
        .frame(width: Plan.size.width, height: Plan.size.height, alignment: .topLeading)
    }

    /// A piece seen from the side, looking right as painted. The hooded piece has only its face.
    static func side(of figurine: String) -> String {
        FigurineTurn(along: CGVector(dx: 1, dy: 0)).asset(of: figurine)
    }

    /// A piece on its stone. `goo`: how much of it is still under the blue blood,
    /// which runs off from the head down.
    private func figure(_ asset: String, at stone: CGPoint, mirrored: Bool = false, goo: CGFloat? = nil) -> some View {
        ZStack {
            Ellipse()
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.5))
                .frame(width: 86, height: 16)
                .blur(radius: 5)
                .offset(y: Plan.figure.height / 2 - 10)
            ZStack {
                Image(decorative: asset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: Plan.figure.width, height: Plan.figure.height)
                if let goo {
                    // The same piece in the blood's colour, uncovered from the head down.
                    Image(decorative: asset)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .colorMultiply(DarkFantasyTheme.hallBlood)
                        .frame(width: Plan.figure.width, height: Plan.figure.height)
                        .mask(alignment: .bottom) {
                            Rectangle().frame(height: Plan.figure.height * max(0, min(1, goo)))
                        }
                }
            }
            .scaleEffect(x: mirrored ? -1 : 1, y: 1)
            .modifier(HallSway(kind: .rocks))
        }
        .frame(width: Plan.figure.width, height: Plan.figure.height)
        .position(stone)
    }

    // MARK: His fingers

    private var fingers: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<Plan.fingers.count, id: \.self) { index in
                let lies = index < look.fingers
                let knuckle = Plan.fingers[index]
                Image(decorative: "live-hall-finger-\(index + 1)")
                    .resizable()
                    .frame(width: 127, height: 45)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 0, x: 4, y: 7)
                    .rotationEffect(.radians(lies ? -0.02 : -1.1), anchor: UnitPoint(x: 8.0 / 127, y: 20.0 / 45))
                    .opacity(lies ? 1 : 0)
                    .position(x: knuckle.x - 8 + 63.5 - (lies ? 0 : 46), y: knuckle.y - 20 + 22.5)
            }
        }
    }

    // MARK: What flies

    private var effects: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60)) { timeline in
            Canvas { context, _ in
                let now = timeline.date
                drawStones(context, now)
                drawFlight(context, now)
                drawDrops(context, now)
                drawDust(context, now)
                drawSplats(context, now)
            }
        }
        .frame(width: Plan.size.width, height: Plan.size.height)
        .allowsHitTesting(false)
    }

    /// The wall, in pieces, coming at the screen.
    private func drawStones(_ context: GraphicsContext, _ now: Date) {
        guard let burst = fx.burst else { return }
        let age = now.timeIntervalSince(burst)
        guard age >= 0, age < 2 else { return }
        for flying in fx.stones {
            let stone = flying.stone
            let depth = 1 + stone.vz * age * 1.25
            let x = stone.x + stone.vx * age * depth * 0.8
            let y = stone.y + (stone.vy * age + 520 * age * age) * (0.7 + depth * 0.3)
            guard y < 1100 else { continue }
            let flat = 0.35 + 0.65 * abs(cos(stone.turn * age))
            var ctx = context
            ctx.translateBy(x: CGFloat(x), y: CGFloat(y))
            ctx.rotate(by: .radians(stone.spin * age))
            ctx.scaleBy(x: CGFloat(depth * flat), y: CGFloat(depth))
            ctx.opacity = max(0, min(1, (2 - age) * 3))
            ctx.draw(flying.image, in: CGRect(x: -stone.ox, y: -stone.oy, width: stone.w, height: stone.h))
        }
    }

    /// The rival in the air. Out of the mouth he turns over, comes at the glass and
    /// lands as large as the piece that takes his place, under the blood he came out
    /// in; back into it he shrinks.
    private func drawFlight(_ context: GraphicsContext, _ now: Date) {
        guard let flight = fx.flight else { return }
        let age = now.timeIntervalSince(flight.born)
        let length = flight.back ? LiveHallFX.flightBack : LiveHallFX.flightOut
        // Landed, he holds his last pose for a moment: the piece on the stone comes under him.
        guard age >= 0, age < length + (flight.back ? 0 : 0.15) else { return }
        let part = min(1, age / length)
        let mouthX = Double(Plan.mouth.x), mouthY = Double(Plan.mouth.y)
        let stoneX = Double(Plan.rivalStone.x), stoneY = Double(Plan.rivalStone.y)
        var ctx = context
        if flight.back {
            let pull = part * part
            let size = 1 - 0.8 * pull
            let x = stoneX + (mouthX - stoneX) * pull
            let y = stoneY + (mouthY - stoneY) * pull
            ctx.translateBy(x: CGFloat(x), y: CGFloat(y))
            ctx.rotate(by: .degrees(-260 * pull))
            ctx.scaleBy(x: CGFloat(-size), y: CGFloat(size))
            ctx.opacity = min(1, (1 - part) * 4)
        } else {
            let arc = sin(part * Double.pi)
            let size = 0.16 + 0.84 * part + 0.35 * arc
            let x = mouthX + (stoneX - mouthX) * part
            let y = mouthY + (stoneY - mouthY) * part - arc * 70
            let turn = -690 * (1 - part) * (1 - part * 0.35)
            ctx.translateBy(x: CGFloat(x), y: CGFloat(y))
            ctx.rotate(by: .degrees(turn))
            ctx.scaleBy(x: CGFloat(-size), y: CGFloat(size))
            ctx.addFilter(.colorMultiply(DarkFantasyTheme.hallBlood))
        }
        let box = CGRect(x: -Plan.figure.width / 2, y: -Plan.figure.height / 2,
                         width: Plan.figure.width, height: Plan.figure.height)
        ctx.draw(Image(decorative: Self.side(of: flight.asset)), in: box)
    }

    private func drawDrops(_ context: GraphicsContext, _ now: Date) {
        for drop in fx.drops {
            let age = now.timeIntervalSince(drop.born)
            guard age >= 0, age < 1.3 else { continue }
            let fall = drop.vy + 620 * age
            let x = drop.x + drop.vx * age
            let y = drop.y + drop.vy * age + 310 * age * age
            guard y < 900 else { continue }
            let stretch = min(2.2, 1 + abs(fall) / 260)
            let long = drop.radius * stretch, thick = drop.radius * 0.6
            var ctx = context
            ctx.translateBy(x: CGFloat(x), y: CGFloat(y))
            ctx.rotate(by: .radians(atan2(fall, drop.vx)))
            ctx.opacity = min(1, (1.3 - age) * 4)
            ctx.fill(Path(ellipseIn: CGRect(x: -long, y: -thick, width: long * 2, height: thick * 2)),
                     with: .color(DarkFantasyTheme.hallBlood))
        }
    }

    private func drawDust(_ context: GraphicsContext, _ now: Date) {
        for puff in fx.puffs {
            let part = now.timeIntervalSince(puff.born) / puff.life
            guard part >= 0, part < 1 else { continue }
            let side = puff.radius * (0.6 + part * 1.1)
            let drift = puff.fall > 0 ? puff.fall * part * part * 2 : -part * 24
            var ctx = context
            ctx.opacity = 0.62 * (1 - part) * min(1, part * 8)
            ctx.draw(Image(decorative: "live-hall-dust"),
                     in: CGRect(x: puff.x - side / 2, y: puff.y - side / 2 + drift, width: side, height: side))
        }
    }

    /// Blue blood on the glass between the hall and the player. It creeps down and fades.
    private func drawSplats(_ context: GraphicsContext, _ now: Date) {
        for splat in fx.splats {
            let age = now.timeIntervalSince(splat.born)
            guard age >= 0, age < 3 else { continue }
            let half = splat.radius * (1 + 0.12 * max(0, 1 - age * 8))
            let tall = half * 233 / 131
            let y = splat.y + max(0, age - 0.4) * 9
            var ctx = context
            ctx.translateBy(x: CGFloat(splat.x), y: CGFloat(y))
            ctx.rotate(by: .radians(splat.angle))
            ctx.opacity = min(0.95, (3 - age) / 1.4)
            ctx.draw(Image(decorative: "live-hall-blood"),
                     in: CGRect(x: -half, y: -tall, width: half * 2, height: tall * 2))
        }
    }
}

// MARK: - Idle motion

/// A slow sway that begins when its piece comes on and ends when it goes: a
/// figurine rocks on its base, the titan floats in his hole. Each piece has its
/// own, so one that comes late (the rival, the titan) moves like the rest.
private struct HallSway: ViewModifier {
    enum Kind { case rocks, floats }
    let kind: Kind

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOver = false

    private var beat: Animation? {
        guard !reduceMotion else { return nil }
        return Animation.easeInOut(duration: kind == .rocks ? 2.6 : 3.4).repeatForever(autoreverses: true)
    }

    func body(content: Content) -> some View {
        let turn: Double = reduceMotion ? 0 : isOver ? 1.2 : -1.2
        let lift: CGFloat = reduceMotion ? 0 : isOver ? 1.4 : -1.4
        return content
            .rotationEffect(.degrees(kind == .rocks ? turn : 0), anchor: UnitPoint(x: 0.5, y: 0.96))
            .offset(y: kind == .floats ? lift : 0)
            .animation(beat, value: isOver)
            .onAppear { isOver = true }
            .onDisappear { isOver = false }
    }
}
