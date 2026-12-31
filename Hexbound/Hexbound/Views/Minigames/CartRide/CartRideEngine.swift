import Foundation
import simd

// MARK: - Numbers

/// Everything a balance pass of the ride needs. The payout's cap, the share
/// left after a tip and the chest odds are the server's
/// (backend/src/lib/game/runaway-cart.ts); so is `legSeconds`, which it uses
/// to refuse rides that ended too soon. Keep that one in step.
enum CartTuning {
    static let legSeconds: Float = 20
    static let depthCount = 3
    static let speed: [Float] = [9, 11, 13]
    static let worth: [Double] = [1, 1.5, 2]
    /// Difference of weight between the sides that tips the cart.
    static let balance: [Float] = [15, 13, 11]
    static let beat: [Float] = [0.62, 0.55, 0.48]
    static let mix: [[(CartKind, Float)]] = [
        [(.coin, 52), (.nugget, 30), (.bars, 10), (.keg, 8)],
        [(.coin, 38), (.nugget, 30), (.bars, 14), (.keg, 18)],
        [(.coin, 30), (.nugget, 28), (.bars, 20), (.keg, 22)],
    ]
    static let veinNeed = 18
    static let veinSeconds: Float = 6
    /// How long the cart hangs past the edge before it goes.
    static let tipGrace: Float = 0.45
    static let wallHits = 6
    static let kegLoss = 0.3
    static let boulderLoss = 0.25
    static let boulderGold = 3.0
    /// Where things come out of the dark.
    static let horizon: Float = -46
    /// Where the cart stands: ahead of the camera's foot, so it does not fill
    /// the screen.
    static let cartZ: Float = -1
}

enum CartKind {
    case coin, nugget, bars, gem, keg, boulder, wall, bat, chest

    var weight: Float {
        switch self {
        case .coin: return 1
        case .nugget: return 3
        case .bars: return 6
        default: return 0
        }
    }

    var gold: Double {
        switch self {
        case .coin: return 1
        case .nugget: return 2
        case .bars: return 5
        default: return 0
        }
    }

    var width: Float {
        switch self {
        case .coin: return 0.62
        case .nugget: return 0.95
        case .bars: return 1.15
        case .gem: return 0.8
        case .keg: return 0.8
        case .boulder: return 1.6
        case .wall: return 1.9
        case .bat: return 1.3
        case .chest: return 1
        }
    }

    var sprite: CartSprite {
        switch self {
        case .coin: return CartAtlas.coin
        case .nugget: return CartAtlas.nugget
        case .bars: return CartAtlas.bars
        case .gem: return CartAtlas.gem
        case .keg: return CartAtlas.keg
        case .boulder: return CartAtlas.boulder
        case .wall: return CartAtlas.wall
        case .bat: return CartAtlas.bat
        case .chest: return CartAtlas.chest
        }
    }
}

/// One thing in the tunnel, on its way into the cart, or in it.
final class CartThing {
    var kind: CartKind
    /// -1 left, 1 right, 0 the middle.
    let side: Float
    var place: SIMD3<Float>
    var width: Float
    var hits: Int
    let phase = Float.random(in: 0...6)
    /// Swells for a moment when hit.
    var pop: Float = 0
    var isOpen = false
    var isGone = false
    /// 0…1 on the way into the cart; nil in the tunnel.
    var flight: Float?
    var from = SIMD3<Float>.zero
    var weight: Float = 0
    var gold: Double = 0
    /// Where it lies in the cart.
    var seat = SIMD2<Float>.zero
    var seatTurn: Float = 0

    init(_ kind: CartKind, side: Float, place: SIMD3<Float>, hits: Int = 1) {
        self.kind = kind
        self.side = side
        self.place = place
        self.hits = hits
        width = kind.width
    }

    var isInTunnel: Bool { flight == nil && !isGone }
}

/// What the stage turns into sound, sparks and words.
enum CartEvent {
    case took(CartKind, at: SIMD3<Float>, gold: Double, run: Int)
    case landed(CartKind)
    case veinOpened([SIMD3<Float>])
    case kegBurst(SIMD3<Float>, lost: Double)
    case rockHit(SIMD3<Float>, run: Int)
    case rockBroken(SIMD3<Float>, gold: Double)
    case rockCrash(lost: Double)
    case wallHit(SIMD3<Float>, run: Int)
    case wallBroken(SIMD3<Float>)
    case batSwatted(SIMD3<Float>)
    case batStole
    case threwOut(CartKind, side: Float, gold: Double)
    case leaning
    case tipped(side: Float, lost: Double)
    case lift
    case bottom
    case sees(CartHint)
}

/// Said once a ride, when its subject first shows up.
enum CartHint: Hashable {
    case start, balance, keg, boulder, bat, wall, bend

    var line: String {
        switch self {
        case .start: return tr("Tap the Gold", "Жми на золото")
        case .balance: return tr("Left Loads Left. Keep It Level", "Левое грузит влево. Держи ровно")
        case .keg: return tr("Kegs: Hands Off", "Бочки: руки прочь")
        case .boulder: return tr("Smash the Boulder!", "Разбей валун!")
        case .bat: return tr("Swat the Thief!", "Сбей вора!")
        case .wall: return tr("A Secret Wall! Break It!", "Тайная стена! Ломай!")
        case .bend: return tr("Bends Throw the Load Outwards", "На повороте груз несёт наружу")
        }
    }
}

// MARK: - The ride

/// The rules of the ride: no drawing, no sound, no clock of its own.
final class CartRideEngine {
    private(set) var depth = 0
    /// Seconds into this depth.
    private(set) var legTime: Float = 0
    private(set) var scroll: Float = 0
    private(set) var things: [CartThing] = []
    private(set) var load: [CartThing] = []
    private(set) var gold: Double = 0
    private(set) var hasGem = false
    private(set) var hasChest = false
    private(set) var weightLeft: Float = 0
    private(set) var weightRight: Float = 0
    /// Past ±1 the cart is going over.
    private(set) var tilt: Float = 0
    private(set) var bend: Float = 0
    private(set) var veinFill = 0
    private(set) var veinLeft: Float = 0
    private(set) var pieces = 0
    private(set) var boulders = 0
    private(set) var isRunning = false
    /// 1 = full speed; a secret wall slows the world down.
    private(set) var pace: Float = 1

    private let isStill: Bool
    private let keepShare: Double
    private var tiltSpeed: Float = 0
    private var overTime: Float = 0
    private var sway: Float = 0
    private var nextBeat: Float = 1
    private var bendTarget: Float = 0
    private var bendTime: Float = 6
    private var run = 0
    private var runTime: Float = 0
    private var wallAt: Float?
    private var boulderAt = Float.random(in: 10...13)
    private var batAt = Float.random(in: 24...28)
    private var gemAt: Float? = Float.random(in: 44...54)
    private var seen: Set<CartHint> = []
    private var events: [CartEvent] = []

    init(secretWall: Bool, keepShare: Double, isStill: Bool) {
        self.keepShare = keepShare
        self.isStill = isStill
        // In the first depth more often than not: turning back there must not
        // mean never seeing it.
        if secretWall {
            wallAt = Bool.random() ? Float.random(in: 5...12) : Float.random(in: 24...32)
        }
    }

    var isVein: Bool { veinLeft > 0 }
    var secondsLeft: Float { max(0, CartTuning.legSeconds - legTime) }
    var weight: Float { weightLeft + weightRight }

    func start() {
        isRunning = true
        see(.start)
    }

    func drainEvents() -> [CartEvent] {
        defer { events.removeAll(keepingCapacity: true) }
        return events
    }

    /// The still world behind the cart before the ride.
    func idle(_ dt: Float) { scroll += 1.6 * dt }

    // MARK: Lift

    func goDeeper() {
        guard !isRunning, depth < CartTuning.depthCount - 1 else { return }
        depth += 1
        legTime = 0
        nextBeat = 0.6
        overTime = 0
        isRunning = true
    }

    // MARK: Step

    func step(_ realStep: Float) {
        guard isRunning else { return }
        let dt = realStep * pace
        let speed = CartTuning.speed[depth] * (isVein ? 1.25 : 1)
        legTime += dt
        sway += dt
        scroll += speed * dt
        runTime -= dt
        if runTime <= 0 { run = 0 }
        if isVein { veinLeft = max(0, veinLeft - dt) }

        spawn(dt)
        turn(dt)
        let wantsSlow = move(dt, by: speed * dt)
        settleArrivals()
        lean(dt)
        guard isRunning else { return }
        pace += ((wantsSlow ? 0.34 : 1) - pace) * min(1, dt * 9)

        if legTime >= CartTuning.legSeconds {
            isRunning = false
            pace = 1
            things.removeAll()
            events.append(depth == CartTuning.depthCount - 1 ? .bottom : .lift)
        }
    }

    private func spawn(_ dt: Float) {
        let left = CartTuning.legSeconds - legTime
        let total = Float(depth) * CartTuning.legSeconds + legTime
        nextBeat -= dt
        if nextBeat <= 0, left > 4.2 { nextBeat = beat() }

        // Rare things need the road to reach the cart before the lift does.
        guard left > 5.2 else { return }
        if let at = wallAt, total > at {
            wallAt = nil
            let side: Float = Bool.random() ? -1 : 1
            put(CartThing(.wall, side: side, place: SIMD3(side * 1.95, 1.9, CartTuning.horizon), hits: CartTuning.wallHits))
        }
        if total > boulderAt {
            boulderAt = total + Float.random(in: 9...13)
            put(CartThing(.boulder, side: 0, place: SIMD3(0, 0.75, CartTuning.horizon), hits: depth == 2 ? 4 : 3))
        }
        if total > batAt {
            batAt = total + Float.random(in: 7...10)
            let side: Float = Bool.random() ? -1 : 1
            put(CartThing(.bat, side: side, place: SIMD3(side * 2, 3, CartTuning.horizon)))
        }
        if let at = gemAt, total > at {
            gemAt = nil
            putLoot(.gem, side: Bool.random() ? -1 : 1)
        }
    }

    /// One beat of the road; returns the time to the next.
    private func beat() -> Float {
        let pause = CartTuning.beat[depth]
        if isVein {
            putLoot(.coin, side: -1)
            putLoot(Float.random(in: 0...1) < 0.4 ? .nugget : .coin, side: 1)
            return pause * 0.48
        }
        let kind = roll()
        let side: Float = Bool.random() ? -1 : 1
        putLoot(kind, side: side)
        if Float.random(in: 0...1) < 0.34 {
            // Across a keg lies something worth the risk.
            let other: CartKind = kind == .keg ? (Bool.random() ? .bars : .nugget) : roll()
            putLoot(other, side: -side, back: Float.random(in: 0...1.5))
        }
        return pause * Float.random(in: 0.8...1.25)
    }

    private func roll() -> CartKind {
        let mix = CartTuning.mix[depth]
        var left = Float.random(in: 0..<mix.reduce(0) { $0 + $1.1 })
        for (kind, share) in mix {
            left -= share
            if left < 0 { return kind }
        }
        return .coin
    }

    private func putLoot(_ kind: CartKind, side: Float, back: Float = 0) {
        let x = side * Float.random(in: 1.2...1.75)
        let y = Float.random(in: 0.95...2.5)
        put(CartThing(kind, side: side, place: SIMD3(x, y, CartTuning.horizon - back)))
    }

    private func put(_ thing: CartThing) { things.append(thing) }

    private func turn(_ dt: Float) {
        bendTime -= dt
        if bendTime < 0 {
            if bendTarget == 0 {
                bendTarget = Bool.random() ? -1 : 1
                bendTime = Float.random(in: 3...4.5)
                see(.bend)
            } else {
                bendTarget = 0
                bendTime = Float.random(in: 3...6)
            }
        }
        bend += (bendTarget - bend) * min(1, dt * 1.1)
    }

    /// Slides the world past the cart. True while a secret wall is in reach.
    private func move(_ dt: Float, by distance: Float) -> Bool {
        var wantsSlow = false
        for thing in things {
            thing.pop = max(0, thing.pop - dt * 6)
            if let flight = thing.flight {
                thing.flight = flight + dt / 0.34
                continue
            }
            thing.place.z += distance
            let away = CartTuning.cartZ - thing.place.z
            switch thing.kind {
            case .keg where away < 26: see(.keg)
            case .boulder:
                if away < 24 { see(.boulder) }
                if away < 0.7 { crash(thing) }
            case .bat:
                if away < 22 { see(.bat) }
                if away < 14 {
                    let pull = min(1, dt * 1.6)
                    thing.place.x += (0 - thing.place.x) * pull
                    thing.place.y += (1.5 - thing.place.y) * pull
                }
                if away < 0.8 { steal(thing) }
            case .wall where !thing.isOpen && away < 17 && away > -0.5:
                wantsSlow = true
                see(.wall)
            default: break
            }
            if thing.place.z > 3.2 { thing.isGone = true }
        }
        return wantsSlow
    }

    private func settleArrivals() {
        for thing in things {
            guard let flight = thing.flight, flight >= 1 else { continue }
            thing.isGone = true
            events.append(.landed(thing.kind))
            guard thing.kind != .gem else { continue }
            seat(thing)
            if thing.side < 0 { weightLeft += thing.weight } else { weightRight += thing.weight }
            if thing.weight > 0 { see(.balance) }
        }
        things.removeAll { $0.isGone }
    }

    private func seat(_ thing: CartThing) {
        let isChest = thing.kind == .chest
        let below = load.filter { $0.side == thing.side }.count
        thing.width = isChest ? CartRideScene.chestWidth : thing.width * CartRideScene.loadShare
        thing.seat = isChest ? CartRideScene.chestSeat : CartRideScene.seat(side: thing.side, below: below)
        thing.seatTurn = isChest ? 0 : Float.random(in: -0.5...0.5)
        load.append(thing)
    }

    private func lean(_ dt: Float) {
        let limit = CartTuning.balance[depth]
        var want = (weightRight - weightLeft) / limit
        want -= bend * (0.16 + 0.1 * Float(depth))
        want += sin(sway * 1.9) * min(0.16, weight * 0.0022) * (isStill ? 0.5 : 1)
        let pull = (want - tilt) * 9 - tiltSpeed * 3.4
        tiltSpeed += pull * dt
        tilt = min(1.5, max(-1.5, tilt + tiltSpeed * dt))

        guard abs(tilt) > 1, !isVein else {
            overTime = max(0, overTime - dt * 2)
            return
        }
        if overTime == 0 { events.append(.leaning) }
        overTime += dt
        if overTime > CartTuning.tipGrace { tip() }
    }

    /// Also what jumping off the cart comes to.
    func tip() {
        guard isRunning else { return }
        isRunning = false
        pace = 1
        let kept = (gold.rounded(.down) * keepShare).rounded(.down)
        events.append(.tipped(side: tilt < 0 ? -1 : 1, lost: gold - kept))
    }

    // MARK: Taps

    enum Reach { case thing(CartThing), side(Float) }

    func tap(_ reach: Reach) {
        guard isRunning else { return }
        switch reach {
        case .side(let side): throwOut(side: side)
        case .thing(let thing):
            guard thing.isInTunnel, !thing.isOpen else { return }
            switch thing.kind {
            case .keg: burst(thing)
            case .boulder: strike(thing)
            case .wall: chip(thing)
            case .bat:
                thing.isGone = true
                feedVein(2)
                events.append(.batSwatted(thing.place))
            case .coin, .nugget, .bars, .gem: take(thing)
            case .chest: break
            }
        }
    }

    private func take(_ thing: CartThing) {
        run += 1
        runTime = 2.2
        pieces += 1
        thing.from = thing.place
        thing.flight = 0
        thing.weight = isVein ? 0 : thing.kind.weight
        if thing.kind == .gem {
            hasGem = true
        } else {
            thing.gold = thing.kind.gold * CartTuning.worth[depth]
            gold += thing.gold
        }
        events.append(.took(thing.kind, at: thing.place, gold: thing.gold, run: run))
        feedVein(1)
    }

    private func feedVein(_ amount: Int) {
        guard !isVein else { return }
        veinFill += amount
        guard veinFill >= CartTuning.veinNeed else { return }
        veinFill = 0
        veinLeft = CartTuning.veinSeconds
        // Every keg on the road turns to gold.
        var turned: [SIMD3<Float>] = []
        for thing in things where thing.kind == .keg && thing.isInTunnel {
            thing.kind = .nugget
            thing.width = CartKind.nugget.width
            turned.append(thing.place)
        }
        events.append(.veinOpened(turned))
    }

    private func burst(_ keg: CartThing) {
        keg.isGone = true
        let lost = gold * CartTuning.kegLoss
        gold -= lost
        tiltSpeed += keg.side * 2.6
        run = 0
        if !isVein { veinFill = max(0, veinFill - 6) }
        events.append(.kegBurst(keg.place, lost: lost))
    }

    private func strike(_ rock: CartThing) {
        rock.hits -= 1
        rock.pop = 1
        guard rock.hits <= 0 else {
            events.append(.rockHit(rock.place, run: rock.hits))
            return
        }
        rock.isGone = true
        boulders += 1
        let found = CartTuning.boulderGold * CartTuning.worth[depth]
        gold += found
        events.append(.rockBroken(rock.place, gold: found))
        feedVein(3)
    }

    private func crash(_ rock: CartThing) {
        rock.isGone = true
        let lost = gold * CartTuning.boulderLoss
        gold -= lost
        tiltSpeed += Bool.random() ? 2.4 : -2.4
        run = 0
        events.append(.rockCrash(lost: lost))
    }

    private func chip(_ wall: CartThing) {
        wall.hits -= 1
        wall.pop = 1
        guard wall.hits <= 0 else {
            events.append(.wallHit(wall.place, run: CartTuning.wallHits - wall.hits))
            return
        }
        wall.isOpen = true
        hasChest = true
        let chest = CartThing(.chest, side: 0, place: wall.place)
        chest.from = wall.place
        chest.flight = 0
        put(chest)
        events.append(.wallBroken(wall.place))
    }

    private func steal(_ bat: CartThing) {
        bat.isGone = true
        let side: Float = weightLeft > weightRight ? -1 : 1
        if drop(side: side) != nil { events.append(.batStole) }
    }

    private func throwOut(side: Float) {
        guard let thing = drop(side: side) else { return }
        events.append(.threwOut(thing.kind, side: side, gold: thing.gold))
    }

    /// The last heavy piece on that side leaves the cart, and its gold with it.
    private func drop(side: Float) -> CartThing? {
        guard let index = load.lastIndex(where: { $0.side == side && $0.weight > 0 }) else { return nil }
        let thing = load.remove(at: index)
        gold = max(0, gold - thing.gold)
        if side < 0 { weightLeft -= thing.weight } else { weightRight -= thing.weight }
        return thing
    }

    private func see(_ hint: CartHint) {
        guard seen.insert(hint).inserted else { return }
        events.append(.sees(hint))
    }
}
