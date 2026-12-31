//
//  DuelStands.swift
//  Hexbound
//
//  The townsfolk on both sides of the duel table (Art, 2026-12-25: "different
//  people of the city at the sides, reacting to hits and blocks"). One solid block
//  of all five races behind a long rail on each side, a third of it past the screen's
//  edge. Your race cheers for you, the rival's for the rival, the other three came for
//  the blood: they roar at every hit and boo every block. Whoever lets a crit through
//  is pelted with rotten greens, each thrown by somebody you can see.
//
//  Arena duels only: nobody comes down into a dungeon, and Reduce Motion has the flat
//  lanes. Art: `DuelStands/stands-<race>` (ten people wide, three moods tall), cut by
//  scripts/duel_stands_assets.py; prompts in DUEL_STAGE_PROMPTS.md.
//

import SwiftUI
import UIKit

private extension DuelSide {
    var other: DuelSide { self == .player ? .enemy : .player }
}

/// One person in the stands. Places are the left stand's; the right one is its mirror.
struct StandSeat: Sendable {
    let right: Bool
    let near: Bool
    let race: CharacterOrigin
    /// Column of the race's atlas.
    let column: Int
    let x: CGFloat
    let y: CGFloat
    /// The crowd answers one after another, not as one man.
    let wave: Double
    let phase: Double
}

/// Something in the air, or already on somebody's portrait.
struct StandShot: Identifiable, Sendable {
    enum Thing: String, Sendable { case tomato, cabbage, bone }

    let id = UUID()
    let seat: Int
    let thing: Thing
    let at: DuelSide
    /// Where on the portrait it lands.
    let spot: UnitPoint
    let turn: Double
    let start = Date()

    /// The fist goes back, the thing flies, it lands.
    static let windUp = 0.44
    static let flight = 0.55
    static let lands = windUp + flight
}

@MainActor
@Observable
final class DuelStands {
    enum Mood: Int, Sendable { case calm, roar, boo }

    struct Blow {
        let from: DuelSide
        let landed: Bool
        let hold: Double
        let at = Date()
    }

    nonisolated static let cell = CGSize(width: 77, height: 86)
    /// How far the whole block is pushed past the screen's edge (Art: "push it in by a third").
    static let hidden: CGFloat = 21
    static let railWidth: CGFloat = 15
    /// What is left of a stand on the screen, up to the rail's inner edge.
    nonisolated static let visible: CGFloat = 40
    private static let rowStep: CGFloat = 45
    private static let maxRows = 12
    private static let races: [CharacterOrigin] = [.human, .orc, .skeleton, .demon, .dogfolk]
    /// Two tomatoes to everything else, spread over the portrait.
    private static let volley: [(StandShot.Thing, UnitPoint)] = [
        (.tomato, UnitPoint(x: 0.27, y: 0.28)), (.cabbage, UnitPoint(x: 0.6, y: 0.4)),
        (.tomato, UnitPoint(x: 0.68, y: 0.6)), (.bone, UnitPoint(x: 0.4, y: 0.25)),
        (.tomato, UnitPoint(x: 0.64, y: 0.2)), (.cabbage, UnitPoint(x: 0.3, y: 0.5)),
        (.tomato, UnitPoint(x: 0.24, y: 0.68)), (.tomato, UnitPoint(x: 0.46, y: 0.44)),
    ]
    private static let gap = 0.19

    let mine: CharacterOrigin?
    let theirs: CharacterOrigin?

    private(set) var seats: [StandSeat] = []
    /// Who sits in front of whom: back to front, each stand on its own.
    private(set) var order: [Int] = []
    private(set) var span: ClosedRange<CGFloat> = 0...0
    private(set) var blow: Blow?
    private(set) var shots: [StandShot] = []
    private(set) var poked: (seat: Int, at: Date)?
    /// They lean in while the dice are still to be thrown.
    private(set) var lean: (on: Bool, at: Date) = (false, .distantPast)
    /// Something quick is going on: the clock runs at full speed.
    private(set) var lively = false
    /// Three faces a seat, ready to draw (`face`).
    private(set) var faces: [UIImage] = []

    @ObservationIgnored private var livelyUntil = Date.distantPast

    init(mine: CharacterOrigin?, theirs: CharacterOrigin?) {
        self.mine = mine
        self.theirs = theirs
    }

    // MARK: Seats

    /// Fills the block between two heights of the screen, shoulder to shoulder.
    func lay(top: CGFloat, bottom: CGFloat) {
        guard bottom - top > Self.cell.height, span != top...bottom else { return }
        let rows = min(Self.maxRows, Int((bottom - top) / Self.rowStep))
        let step = (bottom - top) / CGFloat(rows)
        var list: [StandSeat] = []
        for side in 0..<2 {
            for k in 0..<(rows * 2) {
                let i = side * rows * 2 + k, person = i * 7 % 50, row = k / 2
                let near = k % 2 == (row + side) % 2
                list.append(StandSeat(
                    right: side == 1, near: near,
                    race: Self.races[person % 5], column: person / 5,
                    x: (near ? -8 : -31) + CGFloat(i * 3 % 5) - 2 - Self.hidden,
                    y: top + CGFloat(row) * step + (near ? 14 : 0) + CGFloat(i * 5 % 7) - 3,
                    wave: Double(i * 5 % 6), phase: Double(i) * 0.73
                ))
            }
        }
        if list.count != seats.count { faces = [] }
        shots = []
        poked = nil
        seats = list
        order = list.indices.sorted { list[$0].y < list[$1].y }
        span = top...bottom
    }

    /// Cut out of the atlases once, darkened for the back row: a filter per head per
    /// frame is dear.
    func prepare(scale: CGFloat) async {
        let list = seats
        guard !list.isEmpty, faces.isEmpty else { return }
        let ready = await Task.detached(priority: .userInitiated) { Self.cut(list, scale: scale) }.value
        if list.count == seats.count { faces = ready }
    }

    private nonisolated static func cut(_ seats: [StandSeat], scale: CGFloat) -> [UIImage] {
        let size = cell
        let night = UIColor(DarkFantasyTheme.bgAbyss).withAlphaComponent(0.4).cgColor
        let format = UIGraphicsImageRendererFormat()
        format.scale = min(3, scale)
        format.opaque = false
        var atlases: [CharacterOrigin: UIImage] = [:]
        for race in CharacterOrigin.allCases { atlases[race] = UIImage(named: "stands-\(race.rawValue)") }
        return seats.flatMap { seat in
            (0..<3).map { mood in
                UIGraphicsImageRenderer(size: size, format: format).image { ctx in
                    atlases[seat.race]?.draw(at: CGPoint(x: -CGFloat(seat.column) * size.width, y: -CGFloat(mood) * size.height))
                    guard !seat.near else { return }
                    ctx.cgContext.setBlendMode(.sourceAtop)
                    ctx.cgContext.setFillColor(night)
                    ctx.cgContext.fill(CGRect(origin: .zero, size: size))
                }
            }
        }
    }

    func face(_ seat: Int, _ mood: Mood) -> UIImage? {
        let i = seat * 3 + mood.rawValue
        return faces.indices.contains(i) ? faces[i] : nil
    }

    // MARK: Whom they are for

    /// nil: he came for the blood. Two fighters of one race split it: the left stand
    /// is yours, the right one the rival's.
    func camp(_ seat: StandSeat) -> DuelSide? {
        if seat.race == mine {
            return mine == theirs && seat.right ? .enemy : .player
        }
        return seat.race == theirs ? .enemy : nil
    }

    /// What is on his face now, and for how long already.
    func mood(_ index: Int, at now: Date) -> (Mood, Double) {
        if let poked, poked.seat == index {
            let age = now.timeIntervalSince(poked.at)
            if age < 0.6 { return (index % 2 == 0 ? .roar : .boo, age) }
        }
        guard let blow, seats.indices.contains(index) else { return (.calm, 0) }
        let seat = seats[index]
        let age = now.timeIntervalSince(blow.at) - seat.wave * 0.045
        guard age >= 0, age < blow.hold else { return (.calm, 0) }
        // A hit is the striker's people's joy, a block the defender's.
        let happy = blow.landed ? blow.from : blow.from.other
        guard let camp = camp(seat) else { return (blow.landed ? .roar : .boo, age) }
        return (camp == happy ? .roar : .boo, age)
    }

    // MARK: What happens

    func react(from side: DuelSide, landed: Bool, crit: Bool) {
        let hold = crit ? 3.4 : 1.5
        blow = Blow(from: side, landed: landed, hold: hold)
        stir(for: hold + 0.3)
        SFXManager.shared.play((landed ? side : side.other) == .player ? .standsCheer : .standsBoo, level: crit ? 1 : 0.7)
    }

    /// The fight is over: they stay on their feet until the screen goes.
    func celebrate(_ winner: DuelSide) {
        blow = Blow(from: winner, landed: true, hold: .infinity)
        stir(for: 8)
    }

    func leanIn(_ on: Bool) {
        guard lean.on != on else { return }
        lean = (on, Date())
        // The next throw wipes the portraits clean.
        if !on { shots = [] }
    }

    /// A tap on somebody: he jerks. Returns whether anyone sits there.
    @discardableResult
    func poke(at point: CGPoint, width: CGFloat) -> Bool {
        let right = point.x > width / 2
        let x = right ? width - point.x : point.x
        // The one drawn on top of the others takes it.
        guard let hit = order.last(where: {
            seats[$0].right == right
                && CGRect(x: seats[$0].x, y: seats[$0].y + 8, width: Self.cell.width - 12, height: Self.rowStep)
                    .contains(CGPoint(x: x, y: point.y))
        }) else { return false }
        poked = (hit, Date())
        stir(for: 0.8)
        HapticManager.light()
        SFXManager.shared.play(hit % 2 == 0 ? .standsCheer : .standsBoo, level: 0.35)
        return true
    }

    /// The greens, one after another from any seat of either stand; his own people do
    /// not throw. Returns once the last one has landed.
    func pelt(_ side: DuelSide, theirCard: CGRect, myCard: CGRect, onHit: @escaping @MainActor () -> Void) async {
        var free = seats.indices.filter { i in
            let seat = seats[i], fist = seat.y + 4
            guard camp(seat) != side else { return false }
            // Somebody you can see: clear of the portraits on the left and of the shades.
            let top = seat.right ? span.lowerBound + 40 : max(theirCard.maxY, span.lowerBound + 40)
            let foot = seat.right ? span.upperBound - 90 : min(myCard.minY - 40, span.upperBound - 90)
            return fist > top && fist < foot
        }
        stir(for: Double(Self.volley.count) * Self.gap + StandShot.lands + 1.2)
        for (thing, spot) in Self.volley {
            guard !Task.isCancelled, let pick = free.indices.randomElement() else { return }
            let shot = StandShot(seat: free.remove(at: pick), thing: thing, at: side, spot: spot, turn: .random(in: 0...6))
            shots.append(shot)
            Task { @MainActor [weak self] in
                try? await Task.sleep(for: .seconds(StandShot.windUp))
                SFXManager.shared.play(.vegToss)
                try? await Task.sleep(for: .seconds(StandShot.flight))
                // The table was cleared, or the fight closed, under it.
                guard let self, self.shots.contains(where: { $0.id == shot.id }) else { return }
                switch thing {
                case .tomato: SFXManager.shared.play(.vegSplat)
                case .cabbage: SFXManager.shared.play(.vegThud)
                case .bone: SFXManager.shared.play(.vegBone)
                }
                onHit()
            }
            try? await Task.sleep(for: .seconds(Self.gap))
        }
        try? await Task.sleep(for: .seconds(StandShot.lands - Self.gap + 0.2))
    }

    /// Nothing is left in the air when the duel closes.
    func clear() { shots = [] }

    private func stir(for seconds: Double) {
        livelyUntil = max(livelyUntil, Date().addingTimeInterval(seconds))
        guard !lively else { return }
        lively = true
        Task { @MainActor [weak self] in
            while let self {
                let left = self.livelyUntil.timeIntervalSinceNow
                guard left > 0 else {
                    self.lively = false
                    return
                }
                try? await Task.sleep(for: .seconds(left + 0.05))
            }
        }
    }
}

// MARK: - Moves

/// Where a figure is against his seat.
private struct StandPose {
    var x = 0.0, y = 0.0, angle = 0.0, size = 1.0

    /// Between the frames of a move: (moment, pose), the moments rising from 0 to 1.
    static func along(_ frames: [(Double, StandPose)], _ k: Double) -> StandPose {
        guard let next = frames.firstIndex(where: { $0.0 >= k }), next > 0 else {
            return k <= 0 ? frames[0].1 : frames[frames.count - 1].1
        }
        let (t0, a) = frames[next - 1], (t1, b) = frames[next]
        let q = (k - t0) / (t1 - t0), e = q * q * (3 - 2 * q)
        return StandPose(x: a.x + (b.x - a.x) * e, y: a.y + (b.y - a.y) * e,
                         angle: a.angle + (b.angle - a.angle) * e, size: a.size + (b.size - a.size) * e)
    }

    private static let roar: [(Double, StandPose)] = [
        (0, .init(x: -8, y: 6, size: 0.95)), (0.35, .init(x: 10, y: -18, angle: 7, size: 1.06)),
        (0.7, .init(x: 3, y: 2, angle: -3)), (1, .init(x: 8, y: -13, angle: 4, size: 1.04)),
    ]
    private static let throwing: [(Double, StandPose)] = [
        (0, .init()), (0.16, .init(x: 24, y: -4, size: 1.12)), (0.34, .init(x: 17, y: -2, angle: -13, size: 1.14)),
        (0.44, .init(x: 36, y: -6, angle: 15, size: 1.18)), (0.7, .init(x: 30, y: -3, angle: 8, size: 1.12)), (1, .init()),
    ]
    private static let jerk: [(Double, StandPose)] = [
        (0, .init()), (0.2, .init(x: -16, angle: -12)), (0.45, .init(x: 9, y: -10, angle: 9)), (0.7, .init(angle: -6)), (1, .init()),
    ]

    static func calm(_ t: Double, phase: Double, lean: Double) -> StandPose {
        let s = sin(t * 2 * .pi / 3.2 + phase)
        return StandPose(x: 2 + 2 * s + 9 * lean, y: -1.5 - 1.5 * s, angle: 0.25 + 1.75 * s + 4 * lean)
    }
    static func roaring(_ age: Double, phase: Double) -> StandPose {
        let beat = (age / 0.42 + phase.truncatingRemainder(dividingBy: 0.3)).truncatingRemainder(dividingBy: 2)
        return along(roar, beat > 1 ? 2 - beat : beat)
    }
    static func booing(_ age: Double, phase: Double) -> StandPose {
        let back = max(0, 1 - age / 0.3), s = sin(age * 2 * .pi / 0.7 + phase)
        return StandPose(x: 1.5 + 1.5 * s - 20 * back * back, y: 1 + s, angle: 3 * s - 9 * back * back)
    }
    static func hurling(_ age: Double, near: Bool) -> StandPose {
        var pose = along(throwing, age / 1.05)
        // From the back row he has farther to lean.
        if !near { pose.x += 22 * min(1, age / 0.17) * min(1, max(0, 1.05 - age) / 0.3) }
        return pose
    }
    static func jerked(_ age: Double) -> StandPose { along(jerk, age / 0.6) }
}

// MARK: - The stands

/// Both stands, over the table and under the shades and the fighters' columns. Fills
/// the whole screen: places are the screen's own.
struct DuelStandsView: View {
    let stands: DuelStands
    var paused = false
    /// The faces are cut off the main thread; the body has to notice them arrive.
    private var ready: Bool { !stands.faces.isEmpty }

    @Environment(\.displayScale) private var displayScale

    /// The farthest anybody leans out over the table: one who throws from the front row, 121.
    private static let reach: CGFloat = 132

    var body: some View {
        GeometryReader { screen in
            TimelineView(.animation(minimumInterval: stands.lively ? 1.0 / 60 : 1.0 / 24, paused: paused || !ready)) { timeline in
                strip(false, screen.size, timeline.date)
                    .overlay(alignment: .topLeading) { strip(true, screen.size, timeline.date) }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task(id: stands.seats.count) { await stands.prepare(scale: displayScale) }
    }

    /// One stand on a canvas no larger than it needs, not one as large as the screen: what is drawn
    /// here is laid over the table anew in every frame. Above and below nothing is seen (`fadeEnds`).
    private func strip(_ right: Bool, _ screen: CGSize, _ now: Date) -> some View {
        let top = (stands.span.lowerBound - 10).rounded(.down), left = right ? screen.width - Self.reach : 0
        return Canvas { context, _ in
            var ctx = context
            ctx.translateBy(x: -left, y: -top)
            stand(right, ctx, screen, now)
            fadeEnds(ctx, screen)
        }
        .frame(width: Self.reach, height: max(1, stands.span.upperBound - top))
        .offset(x: left, y: top)
        .frame(width: screen.width, height: screen.height, alignment: .topLeading)
    }

    private func stand(_ right: Bool, _ context: GraphicsContext, _ size: CGSize, _ now: Date) {
        guard !stands.faces.isEmpty else { return }
        var ctx = context
        if right {
            ctx.translateBy(x: size.width, y: 0)
            ctx.scaleBy(x: -1, y: 1)
        }
        let top = stands.span.lowerBound, height = stands.span.upperBound - top
        let railX = DuelStands.visible - DuelStands.railWidth
        // The dark under the stand and its shadow on the table.
        ctx.fill(Path(CGRect(x: 0, y: top, width: railX + 4, height: height)), with: .color(DarkFantasyTheme.bgAbyss))
        ctx.fill(Path(CGRect(x: DuelStands.visible - 2, y: top, width: 14, height: height)),
                 with: .linearGradient(Gradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.75), .clear]),
                                       startPoint: CGPoint(x: DuelStands.visible - 2, y: 0),
                                       endPoint: CGPoint(x: DuelStands.visible + 12, y: 0)))
        // The rail runs under the people (Art: "they should be over it, not under it").
        ctx.draw(DuelArt.image("stands-rail"), in: CGRect(x: railX, y: top, width: DuelStands.railWidth, height: height))

        var throwing: [Int: Double] = [:]
        for shot in stands.shots {
            let age = now.timeIntervalSince(shot.start)
            if age >= 0, age < 1.05 { throwing[shot.seat] = age }
        }
        for i in stands.order where stands.seats[i].right == right && throwing[i] == nil { person(i, nil, ctx, now) }
        guard !throwing.isEmpty else { return }
        // Everybody else dims, so you see who threw it.
        ctx.fill(Path(CGRect(x: 0, y: top, width: 64, height: height)),
                 with: .linearGradient(Gradient(stops: [.init(color: DarkFantasyTheme.bgAbyss.opacity(0.35), location: 0.6),
                                                        .init(color: .clear, location: 1)]),
                                       startPoint: .zero, endPoint: CGPoint(x: 64, y: 0)))
        for i in stands.order where stands.seats[i].right == right {
            guard let age = throwing[i] else { continue }
            let seat = stands.seats[i]
            let glow = min(1, age / 0.15) * min(1, max(0, 1.05 - age) / 0.25)
            let c = CGPoint(x: seat.x + 60, y: seat.y + 40)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - 56, y: c.y - 56, width: 112, height: 112)),
                     with: .radialGradient(Gradient(colors: [DarkFantasyTheme.glowEmber.opacity(0.6 * glow), DarkFantasyTheme.glowEmber.opacity(0.22 * glow),
                                                             DarkFantasyTheme.glowEmber.opacity(0)]),
                                           center: c, startRadius: 0, endRadius: 56))
            person(i, age, ctx, now)
        }
    }

    /// The block has no ends: it melts into the dark above and below.
    private func fadeEnds(_ context: GraphicsContext, _ size: CGSize) {
        var ctx = context
        ctx.blendMode = .destinationOut
        let top = stands.span.lowerBound, bottom = stands.span.upperBound
        let solid = DarkFantasyTheme.bgAbyss
        ctx.fill(Path(CGRect(x: 0, y: 0, width: size.width, height: top + 45)),
                 with: .linearGradient(Gradient(colors: [solid, solid.opacity(0)]),
                                       startPoint: CGPoint(x: 0, y: top - 10), endPoint: CGPoint(x: 0, y: top + 45)))
        ctx.fill(Path(CGRect(x: 0, y: bottom - 70, width: size.width, height: max(0, size.height - bottom + 70))),
                 with: .linearGradient(Gradient(colors: [solid.opacity(0), solid]),
                                       startPoint: CGPoint(x: 0, y: bottom - 70), endPoint: CGPoint(x: 0, y: bottom)))
    }

    private func person(_ i: Int, _ throwing: Double?, _ context: GraphicsContext, _ now: Date) {
        let seat = stands.seats[i]
        var (mood, age) = stands.mood(i, at: now)
        let pose: StandPose
        if let throwing {
            mood = .roar
            pose = .hurling(throwing, near: seat.near)
        } else if let poked = stands.poked, poked.seat == i, now.timeIntervalSince(poked.at) < 0.6 {
            age = now.timeIntervalSince(poked.at)
            pose = .jerked(age)
        } else {
            switch mood {
            case .calm:
                let k = min(1, now.timeIntervalSince(stands.lean.at) / 0.35), eased = k * k * (3 - 2 * k)
                pose = .calm(now.timeIntervalSinceReferenceDate, phase: seat.phase, lean: stands.lean.on ? eased : 1 - eased)
            case .roar: pose = .roaring(age, phase: seat.phase)
            case .boo: pose = .booing(age, phase: seat.phase)
            }
        }
        guard let face = stands.face(i, mood) else { return }
        let cell = DuelStands.cell
        // He turns on his seat: a fifth in from his back, at the waist.
        let pivot = CGPoint(x: cell.width * 0.2, y: cell.height)
        var ctx = context
        ctx.translateBy(x: seat.x + pivot.x + pose.x, y: seat.y + pivot.y + pose.y)
        ctx.rotate(by: .degrees(pose.angle))
        ctx.scaleBy(x: pose.size, y: pose.size)
        ctx.draw(Image(uiImage: face), in: CGRect(x: -pivot.x, y: -pivot.y, width: cell.width, height: cell.height))
    }
}

// MARK: - The greens

/// What is in the air and what has stuck to a portrait, over the fighters' cards.
struct DuelStandsShots: View {
    let stands: DuelStands
    /// The portraits in window coordinates.
    let frame: (DuelSide) -> CGRect?

    var body: some View {
        GeometryReader { geo in
            let origin = geo.frame(in: .global).origin
            TimelineView(.animation(minimumInterval: 1.0 / 60, paused: !stands.lively)) { timeline in
                Canvas { ctx, size in
                    for shot in stands.shots {
                        guard let card = frame(shot.at)?.offsetBy(dx: -origin.x, dy: -origin.y) else { continue }
                        draw(shot, on: card, ctx, size, timeline.date.timeIntervalSince(shot.start))
                    }
                } symbols: {
                    ForEach(["tomato", "splat", "bone", "cabbage"], id: \.self) { name in
                        DuelArt.image("crowd-\(name)").tag(name)
                    }
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ shot: StandShot, on card: CGRect, _ ctx: GraphicsContext, _ size: CGSize, _ age: Double) {
        guard age >= 0, let thing = ctx.resolveSymbol(id: shot.thing.rawValue) else { return }
        let end = CGPoint(x: card.minX + card.width * shot.spot.x, y: card.minY + card.height * shot.spot.y)
        guard age >= StandShot.lands else {
            guard let fist = fist(shot, size) else { return }
            if age < StandShot.windUp {
                let k = age / 0.13
                let grown = k < 1 ? 0.1 + 1.05 * k : 1.15 - 0.15 * min(1, (k - 1) / 0.5)
                put(thing, ctx, at: fist, width: 38 * grown, angle: shot.turn - age)
                return
            }
            let k = (age - StandShot.windUp) / StandShot.flight
            for (lag, opacity) in [(0.12, 0.22), (0.06, 0.4), (0, 1)] where k >= lag {
                let q = k - lag
                var c = ctx
                c.opacity = opacity
                put(thing, c, at: point(q, fist, end, size), width: 38 * (1 + 0.7 * sin(.pi * q)), angle: shot.turn + q * 9)
            }
            return
        }
        let q = CGFloat(age - StandShot.lands)
        if shot.thing == .tomato {
            guard let splat = ctx.resolveSymbol(id: "splat") else { return }
            let pop = q < 0.08 ? 0.4 + 0.85 * q / 0.08 : max(1, 1.25 - 0.25 * (q - 0.08) / 0.08)
            put(splat, ctx, at: CGPoint(x: end.x, y: end.y + min(5, q * 12)), width: card.width * 0.36 * pop, angle: shot.turn)
        } else if q < 0.7 {
            // Bounces off and drops.
            var c = ctx
            c.opacity = Double(min(1, (0.7 - q) / 0.25))
            put(thing, c, at: CGPoint(x: end.x + 62 * q, y: end.y - 210 * q + 760 * q * q), width: 38, angle: shot.turn + 9 + Double(q) * 8)
        }
    }

    /// His raised fist: in front of him for men and orcs, behind the head for the rest.
    private func fist(_ shot: StandShot, _ size: CGSize) -> CGPoint? {
        guard stands.seats.indices.contains(shot.seat) else { return nil }
        let seat = stands.seats[shot.seat]
        let front = seat.race == .human || seat.race == .orc
        let x = max(16, seat.x + (seat.near ? 22 : 44) + (front ? 68 : 12))
        return CGPoint(x: seat.right ? size.width - x : x, y: seat.y + 4)
    }

    /// Up over the table and down onto the portrait.
    private func point(_ k: Double, _ a: CGPoint, _ b: CGPoint, _ size: CGSize) -> CGPoint {
        let bend = CGPoint(x: a.x > size.width / 2 ? (a.x + b.x) / 2 : max(a.x, b.x) + 120, y: (a.y + b.y) / 2 - 90)
        let k = CGFloat(k), n = 1 - k
        return CGPoint(x: n * n * a.x + 2 * n * k * bend.x + k * k * b.x,
                       y: n * n * a.y + 2 * n * k * bend.y + k * k * b.y)
    }

    private func put(_ symbol: GraphicsContext.ResolvedSymbol, _ ctx: GraphicsContext, at p: CGPoint, width: CGFloat, angle: Double) {
        guard symbol.size.width > 0 else { return }
        let h = width * symbol.size.height / symbol.size.width
        var c = ctx
        c.translateBy(x: p.x, y: p.y)
        c.rotate(by: .radians(angle))
        c.draw(symbol, in: CGRect(x: -width / 2, y: -h / 2, width: width, height: h))
    }
}
