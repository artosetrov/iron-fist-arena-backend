import CoreGraphics
import Foundation
import simd

// MARK: - The life beyond the wall

/// One quad of the walkers' draw. Mirrors `FolkSprite` in OpenWorld.metal.
struct FolkSprite {
    /// The middle, world units.
    var position: SIMD2<Float>
    /// Half its width and height, world units.
    var half: SIMD2<Float>
    /// On the page, pixels: x, y, width, height. A width below zero turns it to the left.
    var source: SIMD4<Float> = .zero
    var color: SIMD4<Float>
    var kind: Float
    var angle: Float = 0
    /// As long as Metal makes it.
    private var spare: SIMD2<Float> = .zero

    static let picture: Float = 0, blob: Float = 1, dot: Float = 2, glow: Float = 3, ring: Float = 4

    init(_ kind: Float, x: Double, y: Double, width: Double, height: Double, color: SIMD3<Float> = SIMD3(1, 1, 1),
         strength: Double, source: SIMD4<Float> = .zero, angle: Double = 0) {
        self.kind = kind
        position = SIMD2(Float(x), Float(y))
        half = SIMD2(Float(width / 2), Float(height / 2))
        self.color = SIMD4(color, Float(min(1, max(0, strength))))
        self.source = source
        self.angle = Float(angle)
    }
}

/// Everybody who walks the open world and everything that opens there (`WorldFolkKind`): where
/// each is, what he does about the others and about a finger. The prototype's life, number for
/// number. Seen only near: from afar there is nobody, at the everyday zoom they walk, and a
/// pinch closer the finds lie between them (Art, 2026-12-28).
///
/// `WorldStageController` winds it, `WorldRenderer` draws `sprites`, `OpenWorldView` asks
/// `touch` who is under the finger.
@MainActor
final class WorldFolk {
    // MARK: How near is near (points of the screen per world unit)

    /// 0 = too far to see anybody, 1 = there they are.
    nonisolated static func walkersShow(at zoom: Double) -> Double { smooth(0.76, 1.0, zoom) }
    nonisolated static func findsShow(at zoom: Double) -> Double { smooth(1.25, 1.55, zoom) }

    nonisolated static func smooth(_ a: Double, _ b: Double, _ x: Double) -> Double {
        let t: Double = min(1, max(0, (x - a) / (b - a)))
        return t * t * (3 - 2 * t)
    }

    // MARK: Who

    /// What he is busy with, instead of walking his road.
    private struct Act {
        var left: Double
        /// A frame of the side strip that he holds.
        var frame: Int?
        /// Runs this many times faster, and does walk.
        var run: Double?
        /// What comes after it.
        var next: Next?
        /// How long he has held it: he starts at it.
        var age: Double = 0

        enum Next { case wakes, showsCoin(Double), freezes, comesOut, steps }
    }

    private enum Side: String {
        case profile = "", front = "-f", back = "-b", downhill = "-df", uphill = "-db"
        var isSlant: Bool { self == .downhill || self == .uphill }
        /// Seen straight from the front or from behind: never turned to the left.
        var isStraight: Bool { self == .front || self == .back }
    }

    private struct Walker {
        let kind: WorldFolkKind
        let index: Int
        let road: [CGPoint]
        var x: Double
        var y: Double
        /// Which point of the road is next, and which way he goes along it.
        var next: Int
        var way = 1
        var strays = SIMD2<Double>.zero
        var goal: SIMD2<Double>?
        var hurry: Double = 1
        let pace: Double
        var time: Double
        var walked: Double
        var wait: Double = 0
        var isMoving = false
        /// 0 = stands, 1 = in full stride: the sway of a step comes and goes, never cuts in.
        var stir: Double = 0
        var isLeftward = false
        var act: Act?
        /// Where he heads, a little late: a bend in the road turns him once.
        var heading = SIMD2<Double>(1, 0)
        var side = Side.profile
        var turnedAt: Double = -9
        /// Which of his lines is next.
        var line = 0
        /// The steps of whoever leads a file.
        var trail: [SIMD2<Double>] = []
        /// The thing in the sea: how far it is out, and that it has changed place.
        var rise: Double = 0
        var hasMoved = false
        var bowed: Double = 0

        var size: Double {
            let isMany = kind.id == "dog" || kind.id == "shaving" || kind.id == "crow"
            return kind.size * (isMany ? 0.85 + Double(index % 4) * 0.08 : 1)
        }
    }

    struct Find {
        let id: String
        let kind: WorldFolkKind
        let place: Int
        let x: Double
        let y: Double
        /// Taps on nobody: it itches and glints in its own time.
        let seed: Double
        var isOpen = false
        var age: Double = 0
    }

    private struct Crumb {
        var x: Double
        var y: Double
        var fall: SIMD2<Double>
        var age: Double = 0
        let life: Double
        let size: Double
        let color: SIMD3<Float>
    }

    private var walkers: [Walker] = []
    private(set) var finds: [Find] = []
    /// The walkers whose coin the server still holds today.
    private(set) var paying: Set<String> = []
    private var crumbs: [Crumb] = []
    private var clock: Double = 0
    private var untilChase: Double = 14
    /// Lamps a finger has put out: index in `WorldLife.fires`, seconds left.
    private var darkLamps: [Int: Double] = [:]
    var darkFires: Set<Int> { Set(darkLamps.keys) }

    private static let packs: Set<String> = ["dog", "shaving"]
    /// Go one behind another; how far apart, world units.
    private static let files: [String: Double] = ["miner": 34, "pilgrim": 25]
    /// Front and back strips of these hold a plain walk, a frame for so many units; a trick (an
    /// open mouth, a block of ice) is painted from the side only.
    private static let plainStep: [String: Double] = [
        "dead": 5, "stump": 5, "miner": 5, "beetle": 3, "thawed": 6, "crab": 3, "shadow": 7, "shaving": 6,
    ]
    /// Which frames of those strips, where not all four in a row.
    private static let plainOrder: [String: [Int]] = [
        "stump-f": [0, 1, 2, 1], "beetle-f": [0, 1], "beetle-b": [1, 2], "thawed-b": [0, 1, 3, 1],
    ]
    /// The front and back views stand a little taller or lower than the side one.
    private static let turnedSize: [String: Double] = [
        "dog": 1.12, "stump": 1.05, "beetle": 0.95, "shaving": 1.15, "crow": 0.8,
    ]
    /// So do the three-quarter ones. `scripts/world_folk_add_strips.py` cuts them to these: change the two together.
    private static let slantSize: [String: Double] = [
        "cart": 1.05, "dog": 1.06, "leg": 1.08, "stump": 1.03, "beetle": 0.97, "shaving": 1.07, "crow": 0.9,
    ]
    /// Whoever has three-quarter strips, `-df` and `-db`: between his profile and his front or
    /// back he shows those, so he turns in three steps and not in one.
    private static let slanted: Set<String> = Set(WorldFolkArt.strips.keys.compactMap { strip -> String? in
        guard strip.hasSuffix(Side.downhill.rawValue) else { return nil }
        let id = String(strip.dropLast(Side.downhill.rawValue.count))
        return WorldFolkArt.strips[id + Side.uphill.rawValue] == nil ? nil : id
    })
    /// The lamps on the painting: which of `WorldLife.fires` they are, and where.
    private static let lamps: [(fire: Int, x: Double, y: Double)] = [
        (2, 656, 320), (3, 862, 356), (4, 452, 446), (5, 908, 787), (6, 948, 1000), (7, 1032, 1192), (8, 943, 1548), (9, 1008, 1562),
    ]

    /// Not in `init`: SwiftUI makes a stage with every pass over the screen and keeps the first.
    private func wake() {
        for kind in WorldFolkKind.walkers {
            for index in 0..<kind.count { walkers.append(Self.settle(kind, index)) }
        }
        // They have been at it for a while when he comes.
        for _ in 0..<160 { step(0.05, isStill: false) }
    }

    private static func settle(_ kind: WorldFolkKind, _ index: Int) -> Walker {
        let road = WorldFolkKind.road(index > 0 && !kind.otherPoints.isEmpty ? kind.otherPoints : kind.points)
        let isTogether = packs.contains(kind.id) || files[kind.id] != nil || kind.id == "deep"
        let start = isTogether ? 0 : (index * 2) % road.count
        let isLoose = packs.contains(kind.id) || kind.id == "crow"
        var walker = Walker(
            kind: kind, index: index, road: road,
            x: Double(road[start].x) + .random(in: -6...6), y: Double(road[start].y) + .random(in: -3...3),
            next: start, pace: .random(in: 0.86...1.14), time: .random(in: 0...9), walked: .random(in: 0...50)
        )
        if isLoose { walker.strays = stray() }
        if kind.id == "stump" { walker.wait = .random(in: 2...6) }
        if kind.id == "pilgrim" { walker.wait = 1 }
        // A file starts as if it had just come back along its own road.
        if files[kind.id] != nil, index == 0, road.count > 1 {
            let a = SIMD2<Double>(Double(road[0].x), Double(road[0].y)), b = SIMD2<Double>(Double(road[1].x), Double(road[1].y))
            let length: Double = simd_distance(a, b)
            let steps = Int(length / 0.75)
            for n in stride(from: steps, through: 0, by: -1) {
                walker.trail.append(a + (b - a) * (Double(n) * 0.75 / length))
            }
        }
        return walker
    }

    private static func stray() -> SIMD2<Double> { SIMD2(.random(in: -26...26), .random(in: -13...13)) }

    // MARK: What lies about today

    /// What the server has dealt: `<kind>-<place>` for a find, a walker's id for one with a coin.
    func lay(_ dealt: [WorldFind]) {
        paying = Set(dealt.filter { !$0.taken && WorldFolkKind.named($0.id)?.isFind == false }.map(\.id))
        let lying: [Find] = dealt.compactMap { find in
            guard !find.taken, let dash = find.id.lastIndex(of: "-"), let place = Int(find.id[find.id.index(after: dash)...]),
                  let kind = WorldFolkKind.named(String(find.id[..<dash])), kind.isFind
            else { return nil }
            let places = WorldFolkKind.road(kind.points)
            guard places.indices.contains(place) else { return nil }
            let at = places[place]
            return Find(id: find.id, kind: kind, place: place, x: Double(at.x), y: Double(at.y),
                        seed: (Double(at.x) * 0.37 + Double(at.y) * 0.61).truncatingRemainder(dividingBy: 9))
        }
        // One that is just closing over an empty hand stays until it has gone.
        finds = lying.filter { new in !finds.contains { $0.id == new.id && $0.isOpen } } + finds.filter { $0.isOpen && $0.age < 4.5 }
    }

    /// The server did not hear of it: it shuts again, with what is in it.
    func shut(_ id: String) {
        guard let index = finds.firstIndex(where: { $0.id == id }) else { return }
        finds[index].isOpen = false
        finds[index].age = 0
    }

    func coinIsBack(with id: String) { paying.insert(id) }

    // MARK: The clock

    /// `isStill` (Reduce Motion): nobody walks, a finger still gets its answer.
    func step(_ dt: Double, isStill: Bool) {
        guard dt > 0 else { return }
        if walkers.isEmpty { wake() }
        if !isStill { clock += dt }
        for index in finds.indices { finds[index].age += dt }
        finds.removeAll { $0.isOpen && $0.age > 4.5 }
        for (lamp, left) in darkLamps { darkLamps[lamp] = left > dt ? left - dt : nil }
        for index in walkers.indices {
            if isStill {
                walkers[index].rise = 0.9
                _ = tend(index, dt)
            } else {
                walk(index, dt)
            }
        }
        if !isStill { meet(dt) }
        for index in crumbs.indices {
            crumbs[index].age += dt
            crumbs[index].x += crumbs[index].fall.x * dt
            crumbs[index].y += crumbs[index].fall.y * dt
            crumbs[index].fall.y += 70 * dt
        }
        crumbs.removeAll { $0.age >= $0.life }
    }

    /// Winds on what he is busy with. False while it keeps him from walking.
    private func tend(_ index: Int, _ dt: Double) -> Bool {
        guard var act = walkers[index].act else { return true }
        act.left -= dt
        act.age += dt
        guard act.left <= 0 else {
            walkers[index].act = act
            return act.run != nil
        }
        walkers[index].act = nil
        let x = walkers[index].x, y = walkers[index].y
        switch act.next {
        case .none: break
        case .wakes: walkers[index].wait = 0
        case .showsCoin(let seconds): walkers[index].act = Act(left: seconds, frame: 3)
        case .freezes:
            crumble(x, y - 18, 14, SIMD3(0.75, 0.9, 0.96))
            walkers[index].act = Act(left: 6, frame: 3)
        case .comesOut: walkers[index].act = Act(left: 1.4, frame: 2)
        case .steps:
            // Gone from here, and there it stands.
            let road = walkers[index].road
            let next = (walkers[index].next + 2) % road.count
            crumble(x, y - 20, 16, SIMD3(0.6, 0.37, 0.88))
            walkers[index].next = next
            walkers[index].x = Double(road[next].x)
            walkers[index].y = Double(road[next].y)
            crumble(walkers[index].x, walkers[index].y - 20, 16, SIMD3(0.6, 0.37, 0.88))
        }
        return walkers[index].act == nil
    }

    private func walk(_ index: Int, _ dt: Double) {
        walkers[index].time += dt
        walkers[index].bowed -= dt
        let stir: Double = walkers[index].isMoving ? 1 : 0
        walkers[index].stir += (stir - walkers[index].stir) * min(1, dt * 8)
        guard tend(index, dt) else { return }
        let kind = walkers[index].kind
        if kind.id == "deep" { return surface(index) }
        if let gap = Self.files[kind.id], walkers[index].index > 0 { return follow(index, gap, dt) }

        if kind.id == "pilgrim", walkers[index].wait > 0, walkers[index].wait < 0.5 {
            // They set off only when the wagon is well down the road, and will not be back
            // before they are over it.
            if let cart = first("cart") {
                let isClear = cart.y > 760 || (cart.y > 470 && cart.way > 0)
                if !isClear { walkers[index].wait = 0.5 }
            }
        }
        if walkers[index].wait > 0 {
            walkers[index].wait -= dt
            walkers[index].isMoving = false
            return
        }
        advance(index, dt)
    }

    /// One step along his road. `isLate`: the second try within a frame, after a bend.
    private func advance(_ index: Int, _ dt: Double, isLate: Bool = false) {
        let walker = walkers[index], kind = walker.kind
        let goal = target(of: walker)
        let gapX: Double = goal.x - walker.x, gapY: Double = goal.y - walker.y
        let distance: Double = (gapX * gapX + gapY * gapY).squareRoot()
        var speed: Double = kind.speed * walker.pace * walker.hurry * (walker.act?.run ?? 1)
        if distance < max(2, speed * dt) {
            arrive(index)
            // Nothing to wait for: on he goes in the same frame, or he would stall at every bend.
            if walkers[index].wait <= 0, !isLate { advance(index, dt, isLate: true) }
            return
        }
        if kind.id == "leg" {
            // It hops: stands, flies, lands.
            let beat: Double = (walker.time * 1.5).truncatingRemainder(dividingBy: 1)
            speed *= beat < 0.3 ? 0.05 : beat < 0.85 ? 1.7 : 0.1
        }
        walkers[index].x += gapX / distance * speed * dt
        walkers[index].y += gapY / distance * speed * dt
        walkers[index].walked += speed * dt
        walkers[index].isMoving = true
        turn(index, gapX, gapY, dt)
        if abs(gapX) > 1.5 { walkers[index].isLeftward = gapX < 0 }
        if Self.files[kind.id] != nil {
            let here = SIMD2<Double>(walkers[index].x, walkers[index].y)
            if let last = walkers[index].trail.last, simd_distance(last, here) <= 0.75 { return }
            walkers[index].trail.append(here)
            if walkers[index].trail.count > 160 { walkers[index].trail.removeFirst() }
        }
    }

    private func first(_ id: String) -> Walker? { walkers.first { $0.kind.id == id } }

    private func target(of walker: Walker) -> SIMD2<Double> {
        if let goal = walker.goal { return goal }
        let point = walker.road[walker.next]
        return SIMD2(Double(point.x), Double(point.y)) + walker.strays
    }

    /// In the footsteps of whoever leads, so far behind him along his trail. Between two steps of
    /// the trail too: from step to step he stood every other frame and twitched.
    private func follow(_ index: Int, _ gap: Double, _ dt: Double) {
        guard let leader = first(walkers[index].kind.id), !leader.trail.isEmpty else { return }
        var left: Double = Double(walkers[index].index) * gap
        var place = SIMD2<Double>(leader.x, leader.y)
        for step in leader.trail.reversed() {
            let span: Double = simd_distance(place, step)
            if span >= left {
                if span > 0 { place += (step - place) * (left / span) }
                break
            }
            left -= span
            place = step
        }
        let gapX: Double = place.x - walkers[index].x, gapY: Double = place.y - walkers[index].y
        let distance: Double = (gapX * gapX + gapY * gapY).squareRoot()
        // They stop with him, not whenever a frame brings them nowhere.
        walkers[index].isMoving = leader.isMoving
        if distance > 0.001 {
            turn(index, gapX, gapY, dt)
            let across: Double = walkers[index].heading.x
            if abs(across) > 0.15 { walkers[index].isLeftward = across < 0 }
            walkers[index].walked += distance
        }
        walkers[index].x = place.x
        walkers[index].y = place.y
    }

    /// Which side of him is seen: down the road his front, up the road his back. A few degrees
    /// of grip at each border, or he would flicker between two.
    private func turn(_ index: Int, _ dx: Double, _ dy: Double, _ dt: Double) {
        let id = walkers[index].kind.id
        let length: Double = max(0.001, (dx * dx + dy * dy).squareRoot())
        let ease: Double = min(1, dt * (Self.packs.contains(id) ? 9 : 3.5))
        let before = walkers[index].heading
        walkers[index].heading = before + (SIMD2<Double>(dx / length, dy / length) - before) * ease
        let heading = walkers[index].heading, was = walkers[index].side
        // Turning right round he passes through nowhere: no side to show there.
        guard simd_length(heading) > 0.55 else { return }
        let isDown = heading.y > 0
        let angle: Double = atan2(abs(heading.y), abs(heading.x)) * 180 / .pi
        let side: Side
        if Self.slanted.contains(id) {
            if angle > (was.isStraight ? 60 : 68) {
                side = isDown ? .front : .back
            } else if angle > (was.isSlant ? 14 : 20) {
                side = isDown ? .downhill : .uphill
            } else {
                side = .profile
            }
        } else {
            side = angle > (was == .profile ? 40 : 32) ? (isDown ? .front : .back) : .profile
        }
        if side != was {
            walkers[index].side = side
            walkers[index].turnedAt = walkers[index].time
        }
    }

    private func arrive(_ index: Int) {
        let id = walkers[index].kind.id
        if walkers[index].goal != nil {
            walkers[index].goal = nil
            walkers[index].hurry = 1
            walkers[index].wait = .random(in: 0.5...1.5)
            return
        }
        let count = walkers[index].road.count
        let isPack = Self.packs.contains(id)
        if isPack || id == "crow" {
            walkers[index].next = (walkers[index].next + 1) % count
        } else {
            let next = walkers[index].next + walkers[index].way
            if next < 0 || next >= count {
                walkers[index].way *= -1
                walkers[index].wait = id == "pilgrim" ? 5 : id == "cart" ? 4 : 2
            }
            walkers[index].next += walkers[index].way
        }
        if isPack {
            walkers[index].wait = Double.random(in: 0...1) < 0.35 ? .random(in: 0.4...2.6) : 0
            walkers[index].strays = Self.stray()
        } else if id == "stump" {
            walkers[index].wait = .random(in: 5...11)
        } else if id != "crow", id != "cart", Self.files[id] == nil, Double.random(in: 0...1) < 0.4 {
            walkers[index].wait = .random(in: 1...3.5)
        }
    }

    private static let tide: Double = 26

    /// The thing in the sea comes up, looks, goes down, and is somewhere else.
    private func surface(_ index: Int) {
        let at: Double = walkers[index].time.truncatingRemainder(dividingBy: Self.tide)
        walkers[index].rise = Self.smooth(1, 4, at) * (1 - Self.smooth(17, 21, at))
        if at > 22, !walkers[index].hasMoved {
            let next = (walkers[index].next + 1) % walkers[index].road.count
            walkers[index].hasMoved = true
            walkers[index].next = next
            walkers[index].x = Double(walkers[index].road[next].x)
            walkers[index].y = Double(walkers[index].road[next].y)
        }
        if at < 2 { walkers[index].hasMoved = false }
    }

    // MARK: What they are to one another

    private func meet(_ dt: Double) {
        guard let cartIndex = walkers.firstIndex(where: { $0.kind.id == "cart" }),
              let legIndex = walkers.firstIndex(where: { $0.kind.id == "leg" }) else { return }
        let cart = walkers[cartIndex]
        let dogs = walkers.indices.filter { walkers[$0].kind.id == "dog" }

        // Once a week it leaks.
        for index in dogs where walkers[index].act == nil && walkers[index].goal == nil && cart.isMoving {
            if hypot(walkers[index].x - cart.x, walkers[index].y - cart.y) < 120 {
                let behind: Double = .random(in: 26...52) * (cart.isLeftward ? 1 : -1)
                walkers[index].goal = SIMD2(cart.x + behind, cart.y + .random(in: -10...14))
            }
        }
        // The king's water waits for the pilgrims on its road, unwillingly.
        let ahead = target(of: cart)
        let length: Double = max(1, hypot(ahead.x - cart.x, ahead.y - cart.y))
        let along = SIMD2<Double>((ahead.x - cart.x) / length, (ahead.y - cart.y) / length)
        let isBlocked = walkers.contains { walker in
            guard walker.kind.id == "pilgrim" else { return false }
            let x: Double = walker.x - cart.x, y: Double = walker.y - cart.y
            let on: Double = x * along.x + y * along.y
            let off: Double = abs(x * along.y - y * along.x)
            return on > 0 && on < 50 && off < 15
        }
        if isBlocked { walkers[cartIndex].wait = max(walkers[cartIndex].wait, 0.4) }
        // The pack remembers whose leg it is.
        untilChase -= dt
        if untilChase < 0 {
            untilChase = .random(in: 34...50)
            let leg = walkers[legIndex]
            for (place, index) in dogs.prefix(3).enumerated() {
                let n = Double(place)
                walkers[index].goal = SIMD2(leg.x + 30 + n * 13, leg.y + n * 6 - 4)
                walkers[index].hurry = 1.5
                walkers[index].wait = 0
            }
            walkers[legIndex].act = Act(left: 6, run: 2.1)
        }
        if let index = walkers.firstIndex(where: { $0.kind.id == "pilgrim" }), walkers[index].act == nil,
           walkers[index].bowed <= 0, cart.isMoving, hypot(walkers[index].x - cart.x, walkers[index].y - cart.y) < 46 {
            walkers[index].bowed = 9
            walkers[index].wait = 3
        }
    }

    private func crumble(_ x: Double, _ y: Double, _ count: Int, _ color: SIMD3<Float>) {
        for _ in 0..<count {
            crumbs.append(Crumb(x: x, y: y, fall: SIMD2(.random(in: -26...26), .random(in: -30 ... -5)),
                                life: .random(in: 0.5...1), size: .random(in: 0.5...1.7), color: color))
        }
    }

    // MARK: A finger

    enum Touch {
        /// `paid`: a walker with a coin, or a find, that the server is to be asked about.
        case folk(WorldFolkKind, line: Int, claim: String?)
        case thing(WorldPaintedThing)
        case lamp
    }

    /// Who is under the finger, and what he does about it. nil: nobody. `zoom`: points per unit.
    func touch(at point: CGPoint, zoom: Double) -> Touch? {
        guard zoom > 0 else { return nil }
        let px = Double(point.x), py = Double(point.y)
        /// Never smaller under the finger than half a fair button.
        func reach(_ radius: Double) -> Double { max(23 / zoom, radius) }
        var best: (distance: Double, answer: () -> Touch?)?
        func offer(_ distance: Double, within reach: Double, handicap: Double = 0, _ answer: @escaping () -> Touch?) {
            let far: Double = distance + handicap / zoom
            guard distance < reach, far < best?.distance ?? .infinity else { return }
            best = (far, answer)
        }
        if Self.walkersShow(at: zoom) > 0.5 {
            for index in walkers.indices {
                let walker = walkers[index]
                let isDeep = walker.kind.id == "deep"
                if isDeep, walker.rise < 0.3 { continue }
                let tall: Double = walker.size * (isDeep ? walker.rise : 1)
                let middle: Double = walker.y - tall / 2 - (walker.kind.id == "crow" ? 50 : 0)
                offer(hypot(walker.x - px, middle - py), within: reach(tall * 0.62)) { [weak self] in self?.poke(index) }
            }
            for thing in WorldPaintedThing.all {
                offer(hypot(thing.x - px, thing.y - py), within: reach(thing.reach), handicap: 8) { [weak self] in
                    self?.crumble(thing.x, thing.y, 6, SIMD3(0.8, 0.74, 0.61))
                    return .thing(thing)
                }
            }
            for lamp in Self.lamps {
                offer(hypot(lamp.x - px, lamp.y - py), within: reach(13), handicap: 10) { [weak self] in
                    self?.darkLamps[lamp.fire] = self?.darkLamps[lamp.fire] == nil ? 7 : nil
                    return .lamp
                }
            }
        }
        if Self.findsShow(at: zoom) > 0.5 {
            for index in finds.indices where !finds[index].isOpen {
                let find = finds[index]
                offer(hypot(find.x - px, find.y - find.kind.size / 2 - py), within: reach(find.kind.size * 0.6), handicap: -6) { [weak self] in
                    self?.open(index)
                }
            }
        }
        return best?.answer()
    }

    private func open(_ index: Int) -> Touch {
        finds[index].isOpen = true
        finds[index].age = 0
        let find = finds[index]
        crumble(find.x, find.y - 6, 10, find.kind.id == "ice" ? SIMD3(0.8, 0.92, 0.96) : SIMD3(0.63, 0.55, 0.4))
        return .folk(find.kind, line: find.place, claim: find.id)
    }

    private func poke(_ index: Int) -> Touch {
        let kind = walkers[index].kind
        let mates = walkers.indices.filter { walkers[$0].kind.id == kind.id }
        let claim = paying.remove(kind.id)
        let hasCoin = claim != nil
        func scatter(_ run: Double, _ seconds: Double) {
            for mate in mates {
                walkers[mate].wait = 0
                walkers[mate].goal = SIMD2(walkers[mate].x + .random(in: -70...70), walkers[mate].y + .random(in: -30...30))
                walkers[mate].act = Act(left: seconds, run: run)
            }
        }
        switch kind.id {
        case "dog": scatter(2.3, 1.6)
        case "crow": scatter(2.2, 2)
        case "leg":
            walkers[index].act = Act(left: 2.4, run: 3)
            walkers[index].wait = 0
            crumble(walkers[index].x, walkers[index].y, 8, SIMD3(0.43, 0.35, 0.24))
        case "stump":
            walkers[index].act = hasCoin ? Act(left: 2.6, frame: 3, next: .wakes) : Act(left: 2.2, frame: 1)
        case "beetle":
            walkers[index].act = Act(left: 0.7, frame: 2, next: hasCoin ? .showsCoin(1.8) : nil)
        case "thawed": walkers[index].act = Act(left: 0.8, frame: 2, next: .freezes)
        case "crab": walkers[index].act = Act(left: 2.4, frame: 3, next: .comesOut)
        case "shaving":
            for (place, mate) in mates.enumerated() {
                walkers[mate].act = Act(left: 2 + Double(place) * 0.22, frame: 3)
                crumble(walkers[mate].x, walkers[mate].y - 4, 5, SIMD3(0.91, 0.86, 0.75))
            }
        case "pilgrim":
            for mate in mates { walkers[mate].act = Act(left: 2.6, frame: 3) }
            if let leader = mates.first { walkers[leader].wait = 2.8 }
        case "miner":
            if let leader = mates.first { walkers[leader].wait = 2.4 }
        case "shadow": walkers[index].act = Act(left: 1.8, frame: 3, next: .steps)
        case "deep":
            // Up already: it stays to look at him.
            let past: Double = walkers[index].time.truncatingRemainder(dividingBy: Self.tide)
            walkers[index].time += 7 - past
        default:
            walkers[index].wait = 2.2
            walkers[index].act = Act(left: 2.2, frame: 1)
        }
        let line = walkers[mates.first ?? index].line
        walkers[mates.first ?? index].line += 1
        return .folk(kind, line: line, claim: claim)
    }

    /// Where one of this kind is now, for the journal. The thing in the sea comes up for it.
    func whereabouts(of kind: WorldFolkKind) -> CGPoint? {
        if kind.isFind {
            return finds.first { $0.kind == kind && !$0.isOpen }.map { CGPoint(x: $0.x, y: $0.y - $0.kind.size * 0.4) }
        }
        guard let index = walkers.firstIndex(where: { $0.kind == kind }) else { return nil }
        if kind.id == "deep" {
            let past: Double = walkers[index].time.truncatingRemainder(dividingBy: Self.tide)
            walkers[index].time += 3 - past + (past > 3 ? Self.tide : 0)
        }
        return CGPoint(x: walkers[index].x, y: walkers[index].y - kind.size * 0.4)
    }

    // MARK: The picture

    /// Everybody on the screen, back to front.
    func sprites(camera: WorldCamera, view: CGSize, veils: [SIMD4<Float>]) -> [FolkSprite] {
        let zoom = Double(camera.zoom)
        let near = Self.walkersShow(at: zoom), nearest = Self.findsShow(at: zoom)
        guard near > 0.01 else { return [] }
        let left: Double = Double(camera.center.x) - Double(view.width) / 2 / zoom
        let top: Double = Double(camera.center.y) - Double(view.height) / 2 / zoom
        let right: Double = left + Double(view.width) / zoom, bottom: Double = top + Double(view.height) / zoom
        func isSeen(_ x: Double, _ y: Double) -> Bool {
            x > left - 90 && x < right + 90 && y > top - 10 && y < bottom + 130
        }
        /// The mist over a closed land takes half of whoever walks in it.
        func through(_ x: Double, _ y: Double) -> Double {
            var mist: Double = 0
            for veil in veils {
                let dx: Double = (x - Double(veil.x)) / Double(veil.z)
                let dy: Double = (y - Double(veil.y)) / (Double(veil.z) * 0.8)
                let away: Double = (dx * dx + dy * dy).squareRoot()
                mist = max(mist, (1 - Self.smooth(0.45, 1.15, away)) * Double(veil.w))
            }
            return 1 - 0.5 * mist
        }

        var list: [FolkSprite] = []
        for (fire, left) in darkLamps {
            guard let lamp = Self.lamps.first(where: { $0.fire == fire }) else { continue }
            list.append(FolkSprite(FolkSprite.blob, x: lamp.x, y: lamp.y, width: 104, height: 104, color: SIMD3(0.015, 0.02, 0.04),
                                   strength: 0.78 * min(1, left)))
        }
        // By where their feet are; what flies, over all of them.
        var ranks: [(foot: Double, isFind: Bool, index: Int)] = []
        for index in walkers.indices where isSeen(walkers[index].x, walkers[index].y) {
            ranks.append((walkers[index].y + (walkers[index].kind.id == "crow" ? 9000 : 0), false, index))
        }
        for index in finds.indices where isSeen(finds[index].x, finds[index].y) {
            ranks.append((finds[index].y, true, index))
        }
        ranks.sort { $0.foot < $1.foot }
        for rank in ranks {
            if rank.isFind {
                let find = finds[rank.index]
                draw(find, near: near, nearest: nearest, mist: through(find.x, find.y), into: &list)
            } else {
                let walker = walkers[rank.index]
                draw(walker, strength: near * through(walker.x, walker.y), into: &list)
            }
        }
        for crumb in crumbs {
            list.append(FolkSprite(FolkSprite.dot, x: crumb.x, y: crumb.y, width: crumb.size * 2, height: crumb.size * 2,
                                   color: crumb.color, strength: (1 - crumb.age / crumb.life) * near))
        }
        return list
    }

    /// How far a frame moves for the body to stay where it was (`WorldFolkArt.anchors`), world units.
    private func shift(_ strip: String, _ frame: Int, height: Double, isLeftward: Bool) -> SIMD2<Double> {
        guard let cell = WorldFolkArt.strips[strip], let anchors = WorldFolkArt.anchors[strip],
              anchors.indices.contains(frame) else { return .zero }
        let unit: Double = height / Double(cell.w)
        let across: Double = Double(anchors[frame].x) * unit
        return SIMD2(isLeftward ? -across : across, Double(anchors[frame].y) * unit)
    }

    /// A frame on its feet at `x`, `y`; `share`: how much of it, from the top, is out of the water.
    private func figure(_ strip: String, _ frame: Int, x: Double, y: Double, height: Double, strength: Double,
                        isLeftward: Bool = false, angle: Double = 0, stretch: Double = 1, share: Double = 1) -> FolkSprite? {
        guard let cell = WorldFolkArt.strips[strip] else { return nil }
        let tall: Double = height * stretch * share
        let wide: Double = height * Double(cell.z / cell.w) / stretch.squareRoot()
        let across: Float = cell.x + Float(frame) * (cell.z + WorldFolkArt.gap)
        let source = SIMD4<Float>(across, cell.y, isLeftward ? -cell.z : cell.z, cell.w * Float(share))
        let moved = shift(strip, frame, height: height, isLeftward: isLeftward)
        // Leans about his feet.
        let middleX: Double = x + moved.x + sin(angle) * tall / 2, middleY: Double = y + moved.y - cos(angle) * tall / 2
        return FolkSprite(FolkSprite.picture, x: middleX, y: middleY, width: wide, height: tall, strength: strength,
                          source: source, angle: angle)
    }

    private func shade(_ x: Double, _ y: Double, _ width: Double, _ strength: Double) -> FolkSprite {
        FolkSprite(FolkSprite.blob, x: x, y: y, width: width, height: width * 0.32, color: SIMD3(0.015, 0.02, 0.04), strength: strength)
    }

    private func draw(_ find: Find, near: Double, nearest: Double, mist: Double, into list: inout [FolkSprite]) {
        let height = find.kind.size
        let glint: Double = find.isOpen ? 0 : pow(max(0, sin(clock * 1.1 + find.seed * 3)), 18)
        // From the everyday zoom only the glint is there: come closer.
        if glint > 0.05 {
            let x: Double = find.x + height * 0.18, y: Double = find.y - height * 0.6
            list.append(FolkSprite(FolkSprite.glow, x: x, y: y, width: 26, height: 26, color: SIMD3(1, 0.78, 0.42), strength: near * mist * glint * 0.8))
            list.append(FolkSprite(FolkSprite.glow, x: x, y: y, width: 7, height: 7, color: SIMD3(1, 0.97, 0.88), strength: near * mist * glint))
        }
        let strength: Double = nearest * mist * (find.isOpen ? 1 - Self.smooth(3.2, 4.4, find.age) : 1)
        guard strength > 0.01 else { return }
        let pop: Double = find.isOpen && find.age < 0.35 ? 1 + sin(find.age / 0.35 * .pi) * 0.2 : 1
        let itch: Double = find.isOpen ? 0 : max(0, sin(clock * 0.9 + find.seed * 4) - 0.93) * sin(clock * 34) * 1.2
        guard let body = figure("f-" + find.kind.id, find.isOpen ? 1 : 0, x: find.x, y: find.y, height: height,
                                strength: strength, angle: itch, stretch: pop) else { return }
        list.append(shade(find.x, find.y - 1, Double(body.half.x) * 1.9, strength * 0.5))
        list.append(body)
    }

    /// Tricks are painted from the side only.
    private func shownSide(_ walker: Walker) -> Side {
        // A pilgrim bows in his profile, front or back: the three-quarter strips are a plain walk.
        if walker.side.isSlant, walker.kind.id == "pilgrim", walker.bowed > 6 { return .profile }
        guard walker.side != .profile, Self.plainStep[walker.kind.id] != nil else { return walker.side }
        if walker.act?.frame != nil { return .profile }
        return walker.kind.id == "stump" && !walker.isMoving ? .profile : walker.side
    }

    private func frame(of walker: Walker, _ side: Side) -> Int {
        if let held = walker.act?.frame { return held }
        let id = walker.kind.id, moves = walker.isMoving
        func every(_ units: Double, _ order: [Int]) -> Int { order[Int(walker.walked / units) % order.count] }
        if side != .profile, let step = Self.plainStep[id] {
            let order = Self.plainOrder[id + side.rawValue] ?? [0, 1, 2, 3]
            return moves ? every(step, order) : order[1]
        }
        switch id {
        case "shadow": return moves ? every(7, [0, 1, 2, 1]) : 3
        case "dog": return moves ? every(9, [0, 1, 2, 3]) : 3
        case "shaving": return moves ? every(6, [0, 1, 2]) : 0
        case "leg":
            guard moves else { return 0 }
            let beat: Double = (walker.time * 1.5).truncatingRemainder(dividingBy: 1)
            return beat < 0.3 ? 0 : beat < 0.42 ? 1 : beat < 0.8 ? 2 : 3
        case "stump": return moves ? 2 : walker.wait < 1.6 ? 1 : 0
        case "pilgrim": return walker.bowed > 6 ? 3 : moves ? every(5, [0, 1, 2, 1]) : 3
        case "thawed": return moves ? every(6, [0, 1]) : 1
        case "beetle", "crab": return moves ? every(3, [0, 1]) : 0
        case "crow": return (Int(walker.time * 9) + walker.index) % 4
        case "deep":
            let at: Double = walker.time.truncatingRemainder(dividingBy: Self.tide)
            if walker.rise < 0.45 { return 0 }
            if at < 6 { return 1 }
            let blinks = at.truncatingRemainder(dividingBy: 5) < 0.22
            return at < 14 && !blinks ? 2 : 3
        default: return moves ? every(5, [0, 1, 2, 3]) : 1
        }
    }

    private func draw(_ walker: Walker, strength: Double, into list: inout [FolkSprite]) {
        let id = walker.kind.id, side = shownSide(walker)
        let pose = frame(of: walker, side)
        let scale: Double = side == .profile ? 1 : side.isSlant ? Self.slantSize[id] ?? 1 : Self.turnedSize[id] ?? 1
        let height: Double = walker.size * scale
        let x = walker.x
        var y = walker.y, angle: Double = 0, stretch: Double = 1

        if id == "deep" { return drawDeep(walker, pose, strength, into: &list) }
        if id == "crow" {
            list.append(shade(x, y, 12, strength * 0.4))
            y -= 50 + sin(walker.time * 2 + Double(walker.index)) * 5
        } else {
            if id == "leg", walker.isMoving {
                let beat: Double = (walker.time * 1.5).truncatingRemainder(dividingBy: 1)
                if beat > 0.3, beat < 0.85 { y -= max(0, sin((beat - 0.3) / 0.55 * .pi)) * 9 }
            } else if id != "leg", id != "dog", id != "shaving", id != "cart" {
                // Down with each foot, in time with the frames.
                y -= abs(sin(walker.walked / (Self.plainStep[id] ?? 5) * .pi / 2)) * 1.1 * walker.stir
            }
            stretch = 1 + sin(walker.time * 2.4) * 0.012 * (1 - walker.stir)
            if id == "cart", walker.isMoving { angle = sin(walker.time * 5) * 0.008 }
            if let act = walker.act, act.frame != nil, act.age < 0.3 { stretch *= 1 + sin(act.age / 0.3 * .pi) * 0.14 }
            let turning: Double = walker.time - walker.turnedAt
            if turning < 0.22 { stretch *= 1 - sin(turning / 0.22 * .pi) * 0.05 }
        }
        var isLeftward = walker.isLeftward && !side.isStraight
        // Standing, the outline is painted with the axe in the other hand: turned, it keeps it.
        if id == "shadow", side == .profile, pose == 3 { isLeftward = walker.side.isStraight || !walker.isLeftward }
        guard let body = figure(id + side.rawValue, pose, x: x, y: y, height: height, strength: strength,
                                isLeftward: isLeftward, angle: angle, stretch: stretch) else { return }
        let width = Double(body.half.x) * 2
        if id == "shadow" {
            let flicker: Double = 0.3 + 0.1 * sin(walker.time * 5)
            list.append(FolkSprite(FolkSprite.glow, x: x, y: y - height / 2, width: height * 1.5, height: height * 1.5,
                                   color: SIMD3(0.64, 0.36, 1), strength: strength * flicker))
        } else if id != "crow" {
            list.append(shade(x, walker.y, width * (id == "cart" ? 1 : 0.8), strength * 0.55))
        }
        list.append(body)
        if id == "pilgrim" { list.append(candle(walker, side, pose, x: x, y: y, height: height, width: width, strength)) }
    }

    /// The flame in a pilgrim's hand.
    private func candle(_ walker: Walker, _ side: Side, _ frame: Int, x: Double, y: Double, height: Double, width: Double,
                        _ strength: Double) -> FolkSprite {
        let isBowed = frame == 3 && !side.isSlant
        var across: Double, up: Double
        switch side {
        case .front: (across, up) = isBowed ? (0.17, 0.6) : (0.21, 0.8)
        case .back: (across, up) = isBowed ? (-0.2, 0.69) : (-0.24, 0.84)
        default:
            across = width / height * 0.36 * (walker.isLeftward ? -1 : 1)
            up = isBowed ? 0.5 : 0.82
        }
        let flicker: Double = 0.5 + 0.12 * sin(walker.time * 9 + Double(walker.index))
        let moved = shift(walker.kind.id + side.rawValue, frame, height: height, isLeftward: walker.isLeftward && !side.isStraight)
        return FolkSprite(FolkSprite.glow, x: x + moved.x + across * height, y: y + moved.y - up * height, width: 22, height: 22,
                          color: SIMD3(1, 0.62, 0.28), strength: strength * flicker)
    }

    /// Cut off by the water it comes out of, with rings around it.
    private func drawDeep(_ walker: Walker, _ frame: Int, _ strength: Double, into list: inout [FolkSprite]) {
        guard walker.rise > 0.02 else { return }
        let share: Double = 0.1 + 0.9 * walker.rise
        guard let body = figure("deep", frame, x: walker.x, y: walker.y, height: walker.size,
                                strength: strength * Self.smooth(0, 0.25, walker.rise),
                                angle: sin(walker.time * 0.7) * 0.012, share: share) else { return }
        list.append(body)
        for ring in 0..<3 {
            let grown: Double = (walker.time * 0.3 + Double(ring) / 3).truncatingRemainder(dividingBy: 1)
            let width: Double = (Double(body.half.x) * 0.84 + grown * 34) * 2
            list.append(FolkSprite(FolkSprite.ring, x: walker.x, y: walker.y, width: width, height: (9 + grown * 9) * 2,
                                   color: SIMD3(0.81, 0.9, 0.89), strength: strength * 0.4 * walker.rise * (1 - grown)))
        }
    }
}
