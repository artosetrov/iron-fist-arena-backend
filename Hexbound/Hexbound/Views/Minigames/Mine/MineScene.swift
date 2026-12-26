import CoreGraphics
import Foundation
import simd

// MARK: - The shader's structs (LivingMine.metal)

struct MineQuad {
    enum Kind: Float { case picture, glow, star, flame, solid }

    var center: SIMD2<Float>
    var size: SIMD2<Float>
    var source: SIMD4<Float> = .zero
    var color: SIMD4<Float>
    var angle: Float = 0
    var kind: Float
    var ownLight: Float = 0
    var pad: Float = 0
}

struct MineLamp {
    var place: SIMD4<Float>
    var color: SIMD4<Float>
}

struct MineFrameUniforms {
    var corner: SIMD2<Float> = .zero
    var span: SIMD2<Float> = .one
    var torch: SIMD2<Float> = .zero
    var torchLevel: Float = 0
    var time: Float = 0
    var wheel: Float = 0
    var lampCount: Float = 0
    var pad: SIMD2<Float> = .zero
}

// MARK: - The scene

/// Everything that moves in the mine: the camera, the carts, the cage, the
/// miners, the light. No views and no Metal; `MineStage` gives it time and
/// touches, `MineRenderer` draws what it lists.
@MainActor
final class MineScene {
    /// One tunnel as the picture needs it.
    enum Tunnel: Equatable {
        case sealed, idle, ready
        case mining(start: Date, end: Date)
    }

    struct Lens: Equatable {
        var x: Double
        var y: Double
        /// Mine units across the screen.
        var width: Double
    }

    /// What the picture asks the app for.
    enum Event {
        /// The cage is up with this tunnel's cart.
        case arrived(Int)
        case haulEnded
        /// The last boards are down.
        case gateFell
        case sound(SFX, Float)
        case thud
    }

    var onEvent: (Event) -> Void = { _ in }
    var isStill = false
    var found: Set<String> = []

    private(set) var tunnels: [Tunnel] = []
    private(set) var lens = Lens(x: 500, y: 0, width: 560)
    private var goal = Lens(x: 500, y: 0, width: 560)
    private var throwSpeed = SIMD2<Double>.zero
    /// The camera stands at something with a panel under it.
    private(set) var isFocused = false
    private var view = CGSize(width: 1, height: 1)

    private var now: Double = 0
    private var wheel: Double = 0
    private var wheelSpeed: Double = 0
    private var shake: Double = 0
    private var cageY = MineMap.top
    private var cageHasCart = false

    private struct Puff {
        enum Kind { case coin, dust, spark }
        let kind: Kind
        var x: Double
        var y: Double
        var vx: Double
        var vy: Double
        let size: Double
        let life: Double
        let phase: Double
        var age: Double = 0
    }
    private var puffs: [Puff] = []

    private struct Mote {
        let x = Double.random(in: 0...1000)
        let y = Double.random(in: 0...1300)
        let speed = Double.random(in: 0...1)
        let phase = Double.random(in: 0...9)
    }
    private let motes = (0..<46).map { _ in Mote() }
    private var wasHit = [Bool](repeating: false, count: 3)

    // MARK: Tunnels

    func set(_ next: [Tunnel]) {
        let old = tunnels
        tunnels = next
        guard !old.isEmpty else { return }
        for index in next.indices where index < MineMap.caves.count {
            if old.indices.contains(index), old[index] == .sealed, next[index] != .sealed { breakGate(index) }
        }
    }

    private func tunnel(_ index: Int) -> Tunnel { tunnels.indices.contains(index) ? tunnels[index] : .sealed }

    // MARK: Camera

    private func height(_ width: Double) -> Double { width * Double(view.height) / Double(max(view.width, 1)) }
    private var isWide: Bool { view.width > view.height }
    private var widest: Double {
        min(Double(MineMap.size.width), Double(MineMap.size.height) * Double(view.width) / Double(max(view.height, 1)))
    }
    private var restWidth: Double { min(widest, isWide ? 1000 : 770) }

    /// The mine always covers the screen.
    private func inside(_ lens: Lens) -> Lens {
        var lens = lens
        lens.width = max(230, min(widest, lens.width))
        let halfWidth = lens.width / 2, halfHeight = height(lens.width) / 2
        lens.x = min(max(lens.x, halfWidth), Double(MineMap.size.width) - halfWidth)
        lens.y = min(max(lens.y, halfHeight), max(halfHeight, Double(MineMap.size.height) - halfHeight))
        return lens
    }

    func resize(_ size: CGSize) {
        guard size != view, size.width > 0 else { return }
        let isFirst = view.width <= 1
        view = size
        if isFirst {
            goal = inside(Lens(x: 500, y: 0, width: min(widest, 560)))
            lens = goal
        } else if !isFocused {
            goal = inside(goal)
            lens = inside(lens)
        }
    }

    /// From the headframe down to where the carts are.
    func arrive() {
        guard !isFocused, haul == nil else { return }
        rest(at: CGPoint(x: 500, y: 820))
    }

    func rest(at point: CGPoint? = nil) {
        isFocused = false
        pinned = nil
        throwSpeed = .zero
        let center = point ?? CGPoint(x: goal.x, y: lens.y)
        goal = inside(Lens(x: Double(center.x), y: Double(center.y), width: restWidth))
    }

    /// The thing in the upper part of the screen, the panel under it.
    func look(at box: CGRect) {
        let width = max(Double(box.width) * (isWide ? 2.1 : 1.06), isWide ? 700 : 0)
        focus(x: Double(box.midX), y: Double(box.midY) + height(width) * (isWide ? 0.12 : 0.19), width: width)
    }

    func look(at find: MineFind) {
        focus(x: Double(find.point.x), y: Double(find.point.y) + height(330) * 0.2, width: 330)
        pinned = find.point
    }

    private func focus(x: Double, y: Double, width: Double) {
        isFocused = true
        pinned = nil
        throwSpeed = .zero
        let tall = height(width)
        goal = Lens(x: min(max(x, width / 2), 1000 - width / 2),
                    y: min(max(y, tall / 2), Double(MineMap.size.height) - tall * 0.24), width: width)
    }

    func place(at point: CGPoint) -> CGPoint {
        let tall = height(lens.width)
        return CGPoint(x: lens.x + (Double(point.x / view.width) - 0.5) * lens.width,
                       y: lens.y + (Double(point.y / view.height) - 0.5) * tall)
    }

    func screen(of place: CGPoint) -> CGPoint {
        let tall = height(lens.width)
        return CGPoint(x: ((Double(place.x) - lens.x) / lens.width + 0.5) * Double(view.width),
                       y: ((Double(place.y) - lens.y) / tall + 0.5) * Double(view.height))
    }

    // MARK: Fingers

    private(set) var isHeld = false
    private var torchPoint: CGPoint?
    private var torch = SIMD2<Double>(500, 900)
    private var torchLevel: Double = 0
    private var pinned: CGPoint?

    /// The fire stands above the finger, or the hand would cover it.
    func light(at point: CGPoint) {
        torchPoint = CGPoint(x: point.x, y: point.y - 54)
        isHeld = true
    }

    func release() { isHeld = false }

    func beginDrag() {
        throwSpeed = .zero
        goal = inside(Lens(x: lens.x, y: lens.y, width: lens.width))
        isFocused = false
        pinned = nil
    }

    func drag(by step: CGSize, seconds: Double) {
        let scale = lens.width / Double(view.width)
        let move = SIMD2(-Double(step.width) * scale, -Double(step.height) * scale)
        goal.x += move.x
        goal.y += move.y
        goal = inside(goal)
        lens.x = goal.x
        lens.y = goal.y
        if seconds > 0 { throwSpeed = throwSpeed * 0.5 + move / seconds * 0.5 }
    }

    func endDrag(isMoving: Bool) {
        if !isMoving { throwSpeed = .zero }
        // Back from a close look the mine opens up again.
        if lens.width < restWidth * 0.8 { goal.width = restWidth * 0.8 }
        goal = inside(goal)
    }

    func pinch(by factor: Double, moving step: CGSize) {
        throwSpeed = .zero
        goal.width /= max(factor, 0.01)
        goal.x -= Double(step.width / view.width) * goal.width
        goal.y -= Double(step.height / view.width) * goal.width
        goal = inside(goal)
    }

    var isMoving: Bool {
        isHeld || haul != nil || !gates.isEmpty || sending != nil || !puffs.isEmpty || simd_length(throwSpeed) > 1
            || abs(goal.x - lens.x) + abs(goal.y - lens.y) + abs(goal.width - lens.width) > 1
    }

    /// No tags over the picture while something is told or shown.
    var showsTags: Bool { !isFocused && haul == nil && sending == nil && gates.isEmpty && lens.width > 520 }

    // MARK: Hauling a cart up

    /// A haul is a pure line of time: a tap may jump to its end.
    private struct Haul {
        let tunnels: [Int]
        var turn = 0
        var time: Double = 0
        var done: Set<Int> = []
        var index: Int { tunnels[min(turn, tunnels.count - 1)] }
        var isLast: Bool { turn == tunnels.count - 1 }
    }
    private var haul: Haul?
    var isHauling: Bool { haul != nil }
    /// The cart's place while the scene moves it; nil = it stands where its tunnel says.
    private var rolling: (tunnel: Int, x: Double)?
    /// Carts already in the cage or away: their tunnels do not know yet.
    private var taken: Set<Int> = []

    func startHaul(_ tunnels: [Int]) {
        let painted = tunnels.filter { $0 < MineMap.caves.count }
        let hidden = tunnels.filter { $0 >= MineMap.caves.count }
        for index in hidden { onEvent(.arrived(index)) }
        guard !painted.isEmpty, !isStill else {
            for index in painted { onEvent(.arrived(index)) }
            onEvent(.haulEnded)
            return
        }
        haul = Haul(tunnels: painted)
        look(at: MineMap.caves[painted[0]].box)
    }

    /// The tap of someone who has seen it a hundred times.
    func skipHaul() {
        guard var run = haul, run.turn < run.tunnels.count else { return }
        while !run.isLast {
            taken.insert(run.index)
            onEvent(.arrived(run.index))
            run.turn += 1
            run.done = []
        }
        guard run.time < HaulTime.up else { return }
        run.time = HaulTime.up - 0.01
        run.done = Set(0...3)
        taken.insert(run.index)
        rolling = nil
        cageHasCart = true
        haul = run
        focus(x: 500, y: 330, width: 560)
    }

    private enum HaulTime {
        static let look = 0.55, down = 1.6, roll = 1.7, inside = 2.35, lift = 2.5, up = 3.8, end = 4.7
    }

    private static func ease(_ k: Double) -> Double {
        let k = min(1, max(0, k))
        return k * k * (3 - 2 * k)
    }

    private static func part(_ time: Double, _ from: Double, _ to: Double) -> Double { ease((time - from) / (to - from)) }

    private func stepHaul(_ dt: Double) {
        guard var run = haul else { return }
        run.time += dt * (run.tunnels.count > 1 ? 1.35 : 1)
        let index = run.index, cave = MineMap.caves[index], time = run.time
        func once(_ step: Int, _ action: () -> Void) {
            if run.done.insert(step).inserted { action() }
        }
        if time > HaulTime.look {
            once(0) { onEvent(.sound(.chainRattle, 0.8)) }
            let down = Self.part(time, HaulTime.look, HaulTime.down)
            if time < HaulTime.lift { cageY = MineMap.top + (cave.floor - MineMap.top) * down }
            if time < HaulTime.down { wheelSpeed = 5 }
        }
        if time > HaulTime.roll {
            once(1) { onEvent(.sound(.doorCreak, 0.35)) }
            let k = Self.part(time, HaulTime.roll, HaulTime.inside)
            if k < 1 { rolling = (index, cave.near + (MineMap.shaft - cave.near) * k) }
        }
        if time > HaulTime.inside {
            once(2) {
                rolling = nil
                taken.insert(index)
                cageHasCart = true
                onEvent(.sound(.pouchDrop, 0.8))
            }
        }
        if time > HaulTime.lift {
            once(3) {
                onEvent(.sound(.chainRattle, 0.8))
                focus(x: 500, y: 330, width: 560)
            }
            cageY = cave.floor + (MineMap.top - cave.floor) * Self.part(time, HaulTime.lift, HaulTime.up)
            if time < HaulTime.up { wheelSpeed = -5 }
        }
        if time > HaulTime.up {
            once(4) {
                pour(at: CGPoint(x: MineMap.shaft, y: MineMap.top - 70), coins: 26)
                onEvent(.sound(.coinsJingle, 1))
                onEvent(.arrived(index))
            }
        }
        if time > (run.isLast ? HaulTime.end : HaulTime.up + 0.45) {
            cageHasCart = false
            guard !run.isLast else {
                haul = nil
                taken = []
                cageY = MineMap.top
                rest(at: CGPoint(x: 500, y: 560))
                onEvent(.haulEnded)
                return
            }
            run.turn += 1
            run.time = 0
            run.done = []
            look(at: MineMap.caves[run.index].box)
        }
        haul = run
    }

    // MARK: Sending a cart down

    private var sending: (tunnel: Int, time: Double)?

    /// The app has already sent it: this only shows the miner pushing.
    func showSending(_ index: Int) {
        guard index < MineMap.caves.count, !isStill else { return }
        sending = (index, 0)
        look(at: MineMap.caves[index].box)
        onEvent(.sound(.chainRattle, 0.5))
    }

    private func stepSending(_ dt: Double) {
        guard var run = sending else { return }
        run.time += dt
        sending = run.time < 2.0 ? run : nil
        guard sending == nil else { return }
        onEvent(.sound(.pickaxeHit, 0.7))
        rest(at: CGPoint(x: 500, y: 620))
    }

    // MARK: Breaking a gate

    private var gates: [Int: Double] = [:]

    private func breakGate(_ index: Int) {
        guard !isStill else { return }
        gates[index] = 0
        look(at: MineMap.caves[index].box)
    }

    private func stepGates(_ dt: Double) {
        for (index, time) in gates {
            let next = time + dt
            let cave = MineMap.caves[index]
            for blow in 0..<3 {
                let at = 0.35 + Double(blow) * 0.42
                guard time < at, next >= at else { continue }
                onEvent(.sound(.pickaxeHit, 1))
                onEvent(.thud)
                shake = 8
                dust(x: Double(cave.gate.x), y: cave.floor - 78, count: 8)
            }
            let fall = 1.61
            if time < fall, next >= fall {
                onEvent(.sound(.rockCrumble, 1))
                onEvent(.sound(.woodSplinter, 1))
                onEvent(.thud)
                shake = 16
                dust(x: Double(cave.gate.x), y: cave.floor - 58, count: 26)
            }
            gates[index] = next < fall + 0.7 ? next : nil
            if gates.isEmpty { onEvent(.gateFell) }
        }
    }

    /// 1 = the boards stand, 0 = they are gone.
    private func gate(_ index: Int) -> Double {
        if tunnel(index) == .sealed { return 1 }
        guard let time = gates[index] else { return 0 }
        return 1 - Self.part(time, 1.61, 2.31)
    }

    private func isOpen(_ index: Int) -> Bool { gate(index) < 0.5 }

    // MARK: Small things in the air

    private func pour(at point: CGPoint, coins: Int) {
        for _ in 0..<coins {
            puffs.append(Puff(kind: .coin, x: Double(point.x), y: Double(point.y), vx: .random(in: -130...130),
                              vy: .random(in: -370 ... -150), size: .random(in: 15...22), life: .random(in: 1.1...1.6),
                              phase: .random(in: 0...6)))
        }
    }

    private func dust(x: Double, y: Double, count: Int) {
        for _ in 0..<count {
            puffs.append(Puff(kind: .dust, x: x + .random(in: -30...30), y: y, vx: .random(in: -30...30),
                              vy: .random(in: -60 ... -20), size: .random(in: 30...80), life: .random(in: 0.8...1.5), phase: 0))
        }
    }

    private func sparks(x: Double, y: Double, facing: Double) {
        for _ in 0..<4 {
            puffs.append(Puff(kind: .spark, x: x, y: y, vx: -facing * .random(in: 0...90), vy: .random(in: -150 ... -60),
                              size: 7, life: 0.4, phase: 0))
        }
    }

    // MARK: Time

    func step(_ dt: Double) {
        now += dt
        stepHaul(dt)
        stepSending(dt)
        stepGates(dt)

        if !isHeld, !isFocused, throwSpeed != .zero {
            goal.x += throwSpeed.x * dt
            goal.y += throwSpeed.y * dt
            goal = inside(goal)
            lens.x = goal.x
            lens.y = goal.y
            throwSpeed *= exp(-dt * 4)
            if simd_length(throwSpeed) < 4 { throwSpeed = .zero }
        }
        let ease = isStill ? 1 : 1 - exp(-dt * (haul != nil ? 5.5 : 6.5))
        lens.x += (goal.x - lens.x) * ease
        lens.y += (goal.y - lens.y) * ease
        lens.width += (goal.width - lens.width) * ease
        if !isFocused { lens = inside(lens) }

        shake = max(0, shake - dt * 22)
        wheelSpeed *= exp(-dt * 3)
        wheel += (wheelSpeed + (isStill ? 0 : 0.12)) * dt

        if let pinned {
            torch += (SIMD2(Double(pinned.x), Double(pinned.y)) - torch) * min(1, dt * 9)
            torchLevel += (1.05 - torchLevel) * min(1, dt * 6)
        } else {
            if let torchPoint {
                let at = place(at: torchPoint)
                torch = SIMD2(Double(at.x), Double(at.y))
            }
            torchLevel += ((isHeld ? 1 : 0) - torchLevel) * (1 - exp(-dt * 6))
        }

        for index in puffs.indices {
            puffs[index].age += dt
            puffs[index].x += puffs[index].vx * dt
            puffs[index].y += puffs[index].vy * dt
            if puffs[index].kind != .dust { puffs[index].vy += 520 * dt }
        }
        puffs.removeAll { $0.age > $0.life }
        swingPicks()
    }

    private func isSwung(_ index: Int) -> Bool {
        let turn = (now * 0.9 + Double(index) * 0.37).truncatingRemainder(dividingBy: 1)
        return turn >= 0.62
    }

    private func swingPicks() {
        guard !isStill else { return }
        for (index, cave) in MineMap.caves.enumerated() {
            guard case .mining = tunnel(index), sending?.tunnel != index else { continue }
            let isHit = isSwung(index)
            if isHit, !wasHit[index] {
                sparks(x: cave.miner + cave.minerFacing * 46, y: cave.floor - 28, facing: cave.minerFacing)
                let near = 1 - hypot(lens.x - cave.miner, lens.y - cave.floor) / 520
                if near > 0.05, haul == nil { onEvent(.sound(.pickaxeHit, Float(near * 0.3))) }
            }
            wasHit[index] = isHit
        }
    }

    // MARK: The frame

    func uniforms(lamps: Int) -> MineFrameUniforms {
        let tall = height(lens.width)
        let jolt = isStill || !GraphicsLoad.shakes ? 0 : shake
        var frame = MineFrameUniforms()
        frame.corner = SIMD2(Float(lens.x - lens.width / 2 + .random(in: -0.5...0.5) * jolt),
                             Float(lens.y - tall / 2 + .random(in: -0.5...0.5) * jolt))
        frame.span = SIMD2(Float(lens.width), Float(tall))
        frame.torch = SIMD2(Float(torch.x), Float(torch.y))
        frame.torchLevel = Float(torchLevel)
        // An hour is plenty; a day would run a Float out of digits.
        frame.time = Float(now.truncatingRemainder(dividingBy: 3600))
        frame.wheel = Float(wheel.truncatingRemainder(dividingBy: 2.667))
        frame.lampCount = Float(lamps)
        return frame
    }

    private func flicker(_ seed: Double) -> Double {
        isStill ? 0.95 : 0.93 + 0.09 * sin(now * 9 + seed * 2.1) + 0.05 * sin(now * 23 + seed * 5)
    }

    func lamps() -> [MineLamp] {
        let warm = SIMD3<Double>(1.02, 0.72, 0.44)
        let blue = SIMD3<Double>(0.12, 0.55, 0.95)
        let violet = SIMD3<Double>(0.62, 0.34, 0.95)
        var list: [MineLamp] = []
        func lamp(_ x: Double, _ y: Double, _ radius: Double, _ strength: Double, _ color: SIMD3<Double>) {
            list.append(MineLamp(place: SIMD4(Float(x), Float(y), Float(radius), Float(strength)),
                                 color: SIMD4(Float(color.x), Float(color.y), Float(color.z), 0)))
        }
        func mood(_ index: Int) -> Double {
            switch tunnel(index) {
            case .ready: return 1.18
            case .mining: return 1
            case .idle: return 0.72
            case .sealed: return isOpen(index) ? 0.72 : 0.3
            }
        }
        lamp(785, 528, 205, 1.02 * flicker(0) * mood(0), warm)
        lamp(240, 770, 205, flicker(1) * mood(1), warm)
        lamp(790, 920, 185, 0.95 * flicker(2) * mood(2), warm)
        lamp(235, 1183, 180, flicker(3), warm)
        lamp(301, 331, 110, 0.8 * flicker(4), warm)
        lamp(250, 1690, 260, 0.4, blue)
        lamp(680, 1030, 165, (isOpen(2) ? 0.95 : 0.6) * (0.9 + 0.16 * sin(now * 1.7)), SIMD3(1.15, 0.42, 0.14))
        lamp(650, 690, 150, 0.42, violet)
        lamp(900, 690, 150, 0.42, violet)
        lamp(70, 900, 140, 0.42, SIMD3(0.2, 0.75, 0.5))
        lamp(480, 1690, 400, 0.62 + 0.1 * sin(now * 2.1), blue)
        lamp(760, 1590, 120, 0.75 * flicker(10), warm)
        lamp(870, 1620, 130, 0.8 * flicker(11), warm)
        lamp(MineMap.shaft, cageY - 50, 100, 0.55 * flicker(12), warm)
        return list
    }

    /// Back to front.
    func quads() -> [MineQuad] {
        var list: [MineQuad] = []
        list.reserveCapacity(260)
        drawTunnels(into: &list)
        drawShaft(into: &list)
        drawAir(into: &list)
        drawLights(into: &list)
        return list
    }

    // MARK: Pictures

    /// `y` is where the feet stand.
    private func put(_ source: SIMD4<Float>, x: Double, y: Double, width: Double, into list: inout [MineQuad],
                     mirrored: Bool = false, turn: Double = 0, alpha: Double = 1, ownLight: Double = 0, centered: Bool = false) {
        let tall = width * Double(source.w / source.z)
        var source = source
        if mirrored { source = SIMD4(source.x + source.z, source.y, -source.z, source.w) }
        list.append(MineQuad(center: SIMD2(Float(x), Float(centered ? y : y - tall / 2)), size: SIMD2(Float(width), Float(tall)),
                             source: source, color: SIMD4(1, 1, 1, Float(alpha)), angle: Float(turn),
                             kind: MineQuad.Kind.picture.rawValue, ownLight: Float(ownLight)))
    }

    private func drawTunnels(into list: inout [MineQuad]) {
        for (index, cave) in MineMap.caves.enumerated() where gate(index) < 1 {
            drawRails(cave, into: &list)
            drawMiner(index, cave, into: &list)
            drawCart(index, cave, into: &list)
        }
        for (index, cave) in MineMap.caves.enumerated() {
            let stands = gate(index)
            guard stands > 0 else { continue }
            put(MineAtlas.gate, x: Double(cave.gate.x), y: Double(cave.gate.y) + (1 - stands) * 120, width: cave.gateWidth,
                into: &list, turn: (1 - stands) * 0.25, alpha: stands)
        }
        put(MineAtlas.chestClosed, x: Double(MineMap.chest.x), y: Double(MineMap.chest.y) + 17, width: 118, into: &list)
    }

    private func drawRails(_ cave: MineMap.Cave, into list: inout [MineQuad]) {
        let isLeft = cave.near < MineMap.shaft
        let from = isLeft ? min(cave.far, cave.near) - 46 : max(566, min(cave.far, cave.near) - 66)
        let to = isLeft ? 442 : max(cave.far, cave.near) + 46
        let count = Int(((to - from) / 27).rounded())
        let step = (to - from) / Double(count)
        for tie in 0..<count {
            put(MineAtlas.rail, x: from + (Double(tie) + 0.5) * step, y: cave.floor + 15, width: step + 0.6, into: &list)
        }
    }

    private func drawMiner(_ index: Int, _ cave: MineMap.Cave, into list: inout [MineQuad]) {
        if sending?.tunnel == index { return }
        let looksLeft = cave.minerFacing < 0
        if case .mining = tunnel(index) {
            let isHit = !isStill && isSwung(index)
            put(isHit ? MineAtlas.minerHit : MineAtlas.minerSwing, x: cave.miner + (isHit ? cave.minerFacing * 10 : 0),
                y: cave.floor + 2, width: isHit ? 70 : 56, into: &list, mirrored: looksLeft)
        } else {
            put(MineAtlas.minerSleep, x: cave.miner - cave.minerFacing * 8, y: cave.floor + 3, width: 58, into: &list,
                mirrored: !looksLeft)
        }
    }

    private func drawCart(_ index: Int, _ cave: MineMap.Cave, into list: inout [MineQuad]) {
        if let run = sending, run.tunnel == index {
            let x = cave.near + (cave.far - cave.near) * Self.part(run.time, 0.35, 2.0)
            let way: Double = cave.far > cave.near ? 1 : -1
            put(MineAtlas.cartEmpty, x: x, y: cave.floor + 2, width: 86, into: &list, turn: sin(x * 0.4) * 0.02)
            put(MineAtlas.minerPush, x: x - way * 62, y: cave.floor + 3 - abs(sin(now * 9)) * 3, width: 58, into: &list,
                mirrored: way < 0)
            return
        }
        guard !taken.contains(index) else { return }
        if let rolling, rolling.tunnel == index {
            put(MineAtlas.cartFull, x: rolling.x, y: cave.floor + 2, width: 86, into: &list, turn: sin(rolling.x * 0.4) * 0.02)
            return
        }
        switch tunnel(index) {
        case .mining(let start, let end):
            let whole = max(1, end.timeIntervalSince(start))
            let gone = min(1, max(0, Date().timeIntervalSince(start) / whole))
            put(MineAtlas.cartFull, x: cave.far + (cave.near - cave.far) * (0.16 + gone * 0.84), y: cave.floor + 2, width: 86, into: &list)
        case .ready:
            put(MineAtlas.cartFull, x: cave.near, y: cave.floor + 2, width: 86, into: &list)
        case .idle, .sealed:
            put(MineAtlas.cartEmpty, x: cave.near, y: cave.floor + 2, width: 86, into: &list)
        }
    }

    private func drawShaft(into list: inout [MineQuad]) {
        put(MineAtlas.cage, x: MineMap.shaft, y: cageY + 8, width: 122, into: &list)
        if cageHasCart { put(MineAtlas.cartFull, x: MineMap.shaft, y: cageY - 2, width: 80, into: &list) }
    }

    private static let bats: [(phase: Double, speed: Double)] = [(0, 0.6), (1.7, 0.85), (3.4, 0.55), (5.1, 0.7), (6.8, 0.9)]

    private func drawAir(into list: inout [MineQuad]) {
        if !isStill {
            for bat in Self.bats {
                let u = (now * 0.05 * bat.speed + bat.phase).truncatingRemainder(dividingBy: 1.6)
                guard u < 1 else { continue }
                let y = 1470 + sin(now * 1.3 + bat.phase * 7) * 34 + sin(u * 9) * 20
                put(sin(now * 17 + bat.phase) > 0 ? MineAtlas.batUp : MineAtlas.batDown, x: 60 + u * 900, y: y, width: 30,
                    into: &list, centered: true)
            }
        }
        for puff in puffs where puff.kind == .coin {
            let flip = max(0.25, abs(cos(puff.phase + puff.age * 9)))
            put(MineAtlas.coin, x: puff.x, y: puff.y, width: puff.size * flip, into: &list,
                alpha: min(1, (puff.life - puff.age) * 4), ownLight: 0.6, centered: true)
        }
    }

    // MARK: Light in the air

    private func glow(_ x: Double, _ y: Double, _ width: Double, _ height: Double, _ color: SIMD3<Double>, _ strength: Double,
                      into list: inout [MineQuad], kind: MineQuad.Kind = .glow) {
        guard strength > 0.004 else { return }
        list.append(MineQuad(center: SIMD2(Float(x), Float(y)), size: SIMD2(Float(width), Float(height)),
                             color: SIMD4(Float(color.x), Float(color.y), Float(color.z), Float(strength)), kind: kind.rawValue))
    }

    /// Where the blue drips: x, from the ceiling, to the water.
    private static let drips: [(x: Double, top: Double, bottom: Double)] = [
        (222, 1580, 1650), (262, 1560, 1655), (380, 1530, 1632), (553, 1500, 1630), (618, 1560, 1640), (646, 1580, 1645), (812, 1500, 1610),
    ]
    /// Flies: over what, and how wide they circle.
    private static let swarms: [(x: Double, y: Double, reach: Double)] = [
        (674, 250, 24), (674, 285, 20), (45, 835, 26), (60, 560, 18), (362, 362, 22), (235, 1300, 34), (600, 680, 26),
    ]

    private func drawLights(into list: inout [MineQuad]) {
        // The rope from the wheel to the cage.
        glow(MineMap.shaft, (cageY - 104 + 118) / 2, 2.4, max(0, cageY - 104 - 118), SIMD3(0.2, 0.15, 0.11), 0.95, into: &list, kind: .solid)
        for puff in puffs where puff.kind != .coin {
            let left = 1 - puff.age / puff.life
            let isDust = puff.kind == .dust
            let color: SIMD3<Double> = isDust ? SIMD3(0.35, 0.3, 0.26) : SIMD3(1, 0.7, 0.3)
            glow(puff.x, puff.y, puff.size, puff.size, color, isDust ? 0.35 * left : left, into: &list)
        }
        if !isStill {
            drawDrips(into: &list)
            drawFlies(into: &list)
            drawMotes(into: &list)
        }
        let halo = SIMD3<Double>(1, 0.56, 0.22)
        let lanterns: [(Double, Double, Double)] = [(785, 528, 180), (240, 770, 180), (790, 920, isOpen(2) ? 180 : 90), (235, 1183, 165), (301, 331, 90)]
        for (x, y, size) in lanterns { glow(x, y, size, size, halo, 0.2 * flicker(x), into: &list) }
        glow(660, 1010, 260, 330, SIMD3(1, 0.34, 0.08), 0.15 + 0.04 * sin(now * 2), into: &list)
        for (index, cave) in MineMap.caves.enumerated() where tunnel(index) == .ready && !taken.contains(index) {
            glow(cave.near, cave.floor - 66, 150, 110, SIMD3(1, 0.75, 0.2), 0.22 + 0.1 * sin(now * 3), into: &list)
        }
        drawFinds(into: &list)
        drawTorch(into: &list)
    }

    private func drawDrips(into list: inout [MineQuad]) {
        for (index, drip) in Self.drips.enumerated() {
            let u = (now * 0.42 + Double(index) * 0.37).truncatingRemainder(dividingBy: 1.6)
            if u < 1 {
                glow(drip.x, drip.top + (drip.bottom - drip.top) * u * u, 7, 15, SIMD3(0.2, 0.75, 1), 0.9, into: &list)
            } else if u < 1.35 {
                let k = (u - 1) / 0.35
                glow(drip.x, drip.bottom + 2, 20 + 46 * k, 7 + 12 * k, SIMD3(0.25, 0.75, 1), 0.55 * (1 - k), into: &list)
            }
        }
    }

    private func drawFlies(into list: inout [MineQuad]) {
        for swarm in Self.swarms {
            for fly in 0..<3 {
                let phase = Double(fly) * 2.1 + swarm.x
                let angle = now * (1.7 + phase.truncatingRemainder(dividingBy: 1)) + phase
                let x = swarm.x + cos(angle) * swarm.reach + sin(angle * 3.1) * 6
                let y = swarm.y + sin(angle * 1.4) * swarm.reach * 0.6 + cos(angle * 4.3) * 4
                glow(x, y, 2.6, 2.2, SIMD3(0.03, 0.03, 0.02), 0.9, into: &list, kind: .solid)
            }
        }
    }

    private func drawMotes(into list: inout [MineQuad]) {
        for mote in motes {
            var rise = (mote.y - now * (4 + mote.speed * 6)).truncatingRemainder(dividingBy: 1300)
            if rise < 0 { rise += 1300 }
            let x = mote.x + sin(now * 0.4 + mote.phase) * 14, y = 400 + rise
            let away = simd_length_squared(SIMD2(x, y) - torch)
            let strength = (0.12 + 0.75 * exp(-away / 9000) * torchLevel) * (0.5 + 0.5 * sin(now + mote.phase))
            glow(x, y, 4 + mote.speed * 3, 4 + mote.speed * 3, SIMD3(1, 0.82, 0.55), strength, into: &list)
        }
    }

    /// Whether there is anything to find here yet.
    func canSee(_ find: MineFind) -> Bool { find.tunnel.map { isOpen($0) } ?? true }

    private func drawFinds(into list: inout [MineQuad]) {
        for (index, find) in MineFind.all.enumerated() where !found.contains(find.id) && canSee(find) {
            let x = Double(find.point.x), y = Double(find.point.y)
            let away = simd_length_squared(SIMD2(x, y) - torch)
            let near = exp(-away / 12000) * torchLevel
            let wink = isStill ? 0.35 : pow(max(0, sin(now * 0.55 + Double(index) * 2.4)), 26) * 0.8
            let shine = max(near, wink)
            guard shine > 0.03 else { continue }
            glow(x, y, 26 + 20 * shine, 26 + 20 * shine, SIMD3(1, 0.9, 0.6), shine * (0.75 + 0.25 * sin(now * 7 + Double(index))),
                 into: &list, kind: .star)
        }
    }

    private func drawTorch(into list: inout [MineQuad]) {
        guard torchLevel > 0.02, pinned == nil else { return }
        let scale = lens.width / Double(view.width)
        glow(torch.x, torch.y, 170, 170, SIMD3(1, 0.5, 0.18), 0.28 * torchLevel, into: &list)
        glow(torch.x, torch.y - 14 * scale, 34 * scale, 64 * scale, SIMD3(1, 0.45, 0.12), 0.95 * torchLevel, into: &list, kind: .flame)
        glow(torch.x, torch.y - 4 * scale, 17 * scale, 38 * scale, SIMD3(0.7, 0.6, 0.35), torchLevel, into: &list, kind: .flame)
    }

    // MARK: What a tap means

    enum Hit: Equatable { case tunnel(Int), vault, foreman, find(String) }

    func hit(at point: CGPoint) -> Hit? {
        let spot = place(at: point)
        let reach = 26 * lens.width / Double(view.width)
        var best: (id: String, away: Double)?
        for find in MineFind.all where canSee(find) {
            let away = Double(hypot(find.point.x - spot.x, find.point.y - spot.y))
            if away < max(Double(find.radius), reach), away < best?.away ?? .infinity { best = (find.id, away) }
        }
        if let best { return .find(best.id) }
        for (index, cave) in MineMap.caves.enumerated() where cave.box.contains(spot) { return .tunnel(index) }
        if MineMap.vault.contains(spot) { return .vault }
        return MineMap.foreman.contains(spot) ? .foreman : nil
    }
}
