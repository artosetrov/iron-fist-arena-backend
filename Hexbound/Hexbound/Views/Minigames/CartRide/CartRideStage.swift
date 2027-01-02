import SwiftUI
import simd

/// The ride on screen: runs the engine on the canvas's clock, turns what
/// happens into sound, haptics, sparks and words, and publishes only what the
/// HUD shows, only when it changes.
@MainActor @Observable
final class CartRideStage {
    enum Phase { case loading, riding, lift, tipping, over }

    struct FloatingWord: Identifiable, Equatable {
        let id: Int
        let text: String
        let at: CGPoint
        let color: Color
        let size: CGFloat
    }

    struct Callout: Equatable {
        let id: Int
        let text: String
        let color: Color
    }

    // MARK: Shown

    private(set) var phase = Phase.loading
    private(set) var gold = 0
    private(set) var weightLeft = 0
    private(set) var weightRight = 0
    private(set) var depth = 0
    private(set) var secondsLeft = Int(CartTuning.legSeconds)
    private(set) var veinFill: Double = 0
    private(set) var isVein = false
    /// 0…1 in tenths: how close the cart is to going over.
    private(set) var danger: Double = 0
    private(set) var words: [FloatingWord] = []
    private(set) var callout: Callout?

    // MARK: Not drawn by SwiftUI

    @ObservationIgnored let engine: CartRideEngine
    @ObservationIgnored let isStill: Bool
    @ObservationIgnored var isPaused = false
    @ObservationIgnored private(set) var wasTipped = false

    private struct Fleck {
        var at: SIMD2<Float>
        var speed: SIMD2<Float>
        var age: Float = 0
        let life: Float
        let color: SIMD3<Float>
        let radius: Float
        var sprite: CartSprite?
        var angle = Float.random(in: 0...6)
        let spin = Float.random(in: -9...9)
    }

    @ObservationIgnored private var scene = CartRideScene()
    @ObservationIgnored private var flecks: [Fleck] = []
    @ObservationIgnored private var wordAges: [Int: Float] = [:]
    @ObservationIgnored private var time: Float = 0
    @ObservationIgnored private var shake: Float = 0
    @ObservationIgnored private var hop: Float = 0
    @ObservationIgnored private var flash: Float = 0
    @ObservationIgnored private var flashColor = SIMD3<Float>(1, 1, 1)
    @ObservationIgnored private var veinGlow: Float = 0
    @ObservationIgnored private var tipTime: Float = 0
    @ObservationIgnored private var tipSide: Float = 1
    @ObservationIgnored private var camera: CartCamera?
    @ObservationIgnored private var nextID = 0

    private static let coinGold = SIMD3<Float>(1, 0.84, 0.4)
    private static let stone = SIMD3<Float>(0.62, 0.59, 0.55)
    private static let fire = SIMD3<Float>(1, 0.6, 0.23)
    private static let blood = SIMD3<Float>(0.77, 0.15, 0.15)

    init(session: CartRideSession, tipKeepPercent: Int, isStill: Bool) {
        engine = CartRideEngine(secretWall: session.secretWall, keepShare: Double(tipKeepPercent) / 100, isStill: isStill)
        self.isStill = isStill
        SFXManager.shared.preload([.armorClink, .pickaxeHit, .pouchDrop])
        SFXManager.shared.preloadData([.finaleBurst, .rockCrumble, .woodSplinter, .chestOpen, .gongHit, .chainRattle])
    }

    // MARK: Commands

    func begin() {
        guard phase == .loading else { return }
        phase = .riding
        engine.start()
        SFXManager.shared.play(.goldMine)
    }

    func goDeeper() {
        guard phase == .lift else { return }
        engine.goDeeper()
        depth = engine.depth
        phase = .riding
        shake = 0.6
        SFXManager.shared.play(.chainRattle)
        call(Self.names[depth])
    }

    func haulUp() {
        guard phase == .lift else { return }
        phase = .over
    }

    /// Jumping off mid-ride spills the cart, like a tip.
    func jumpOff() {
        switch phase {
        case .riding:
            isPaused = false
            engine.tip()
        case .lift: haulUp()
        default: break
        }
    }

    static let names = [tr("Amethyst Cavern", "Аметистовая пещера"), tr("Bone Gallery", "Костяная галерея"), tr("Ember Deep", "Угольная глубь")]

    var report: CartRideReport {
        CartRideReport(depth: engine.depth + 1, goldCarried: Int(engine.gold), tipped: wasTipped,
                       gem: engine.hasGem, wallBroken: engine.hasChest)
    }

    func touch(at point: CGPoint) {
        guard phase == .riding, !isPaused, let camera else { return }
        let finger = SIMD2(Float(point.x), Float(point.y))
        var best: CartThing?
        var bestScore = Float.infinity
        for thing in engine.things where thing.isInTunnel && !thing.isOpen && thing.place.z > -34 {
            let spot = camera.spot(of: thing.place)
            // A keg has to be hit; gold only has to be meant.
            let reach = max(thing.kind == .keg ? 30 : 42, spot.scale * thing.width * 0.62)
            let miss = simd_distance(spot.point, finger)
            let score = miss / reach + spot.distance * 0.02
            if miss < reach, score < bestScore {
                bestScore = score
                best = thing
            }
        }
        if let best {
            engine.tap(.thing(best))
        } else if let side = cartSide(under: finger, camera: camera) {
            engine.tap(.side(side))
        }
    }

    /// The half of the cart a finger landed on, load included, with a little
    /// room around it.
    private func cartSide(under finger: SIMD2<Float>, camera: CartCamera) -> Float? {
        let foot = camera.spot(of: SIMD3(0, 0, CartTuning.cartZ))
        let away = finger - foot.point
        guard abs(away.x) < foot.scale * CartRideScene.cartWidth * 0.62,
              away.y < 24, away.y > -foot.scale * CartRideScene.cartHeight * 1.3 else { return nil }
        return away.x < 0 ? -1 : 1
    }

    // MARK: Frame

    func frame(step realStep: Double, view: CGSize) -> CartFrameState {
        let dt = isPaused ? 0 : Float(realStep)
        time += dt
        switch phase {
        case .riding: engine.step(dt)
        case .loading: engine.idle(dt)
        case .tipping:
            tipTime += dt
            if tipTime > 1.5 { phase = .over }
        case .lift, .over: break
        }

        let camera = aim(view: view, step: dt)
        self.camera = camera
        for event in engine.drainEvents() { play(event) }
        publish()

        scene.drift(to: engine.depth, step: dt)
        let isTipped = phase == .tipping || (phase == .over && wasTipped)
        let pose = isTipped
            ? CartRideScene.pose(tippedFor: tipTime, side: tipSide)
            : CartRideScene.pose(tilt: engine.tilt, hop: hop, scroll: engine.scroll)
        hop = max(0, hop - dt * 0.5)
        veinGlow += ((engine.isVein ? 1 : 0) - veinGlow) * min(1, dt * 5)
        shedSparks(step: dt, camera: camera)

        let flicker = sin(time * 11) * 0.03 + sin(time * 27) * 0.025
        let uniforms = CartFrameUniforms(
            viewProjection: camera.viewProjection, tint: SIMD4(scene.tint, 1), fog: SIMD4(scene.fog, 1),
            bend: camera.bend, scroll: engine.scroll, lamp: 1 + flicker, vein: veinGlow
        )
        let boards = scene.boards(engine: engine, pose: pose, time: time, spilled: isTipped)
        return CartFrameState(uniforms: uniforms, boards: boards, sparks: sparks(step: dt, view: camera.view))
    }

    private func aim(view: CGSize, step dt: Float) -> CartCamera {
        shake = max(0, shake - dt * 2.4)
        let kick = isStill || !GraphicsLoad.shakes ? 0 : shake * shake * 0.12
        let calm: Float = isStill ? 0.45 : 1
        let bend = SIMD2<Float>(engine.bend * 0.0065, sin(engine.scroll * 0.03) * 0.0018 - 0.0008)
        let eye = SIMD3<Float>(
            engine.tilt * 0.16 + jolt(kick),
            2.45 + sin(engine.scroll * 1.35) * 0.012 + jolt(kick),
            4.25
        )
        let target = SIMD3<Float>(bend.x * 160, 1.5, -7)
        let roll = (engine.tilt * 0.13 - bend.x * 9) * calm
        return CartCamera(eye: eye, target: target, roll: roll, bend: bend, view: view)
    }

    private func jolt(_ kick: Float) -> Float { kick > 0 ? Float.random(in: -kick...kick) : 0 }

    private func publish() {
        set(\.gold, Int(engine.gold))
        set(\.weightLeft, Int(engine.weightLeft))
        set(\.weightRight, Int(engine.weightRight))
        set(\.secondsLeft, Int(engine.secondsLeft.rounded(.up)))
        set(\.isVein, engine.isVein)
        let fill = engine.isVein
            ? Double((engine.veinLeft / CartTuning.veinSeconds * 40).rounded() / 40)
            : Double(engine.veinFill) / Double(CartTuning.veinNeed)
        set(\.veinFill, fill)
        let near = phase == .riding ? max(0, (abs(engine.tilt) - 0.62) * 2) : 0
        set(\.danger, Double((min(1, near) * 10).rounded() / 10))
    }

    /// `@Observable` tells the views on every write, changed or not.
    private func set<Value: Equatable>(_ path: ReferenceWritableKeyPath<CartRideStage, Value>, _ value: Value) {
        if self[keyPath: path] != value { self[keyPath: path] = value }
    }

    // MARK: Events

    private func play(_ event: CartEvent) {
        let sfx = SFXManager.shared
        switch event {
        case .took(let kind, let place, let gold, let run):
            let spot = spot(place)
            if kind == .gem {
                sfx.play(.magicShimmer)
                say(tr("+1 Gem", "+1 камень"), at: spot, DarkFantasyTheme.cyan, 26)
                burst(spot, 24, SIMD3(0.78, 0.6, 1))
            } else {
                sfx.play(filename: "cart_coin_\(min(max(run, 1), 6)).caf")
                HapticManager.light()
                if kind != .coin { sfx.play(.armorClink, level: 0.5) }
                say("+\(Self.amount(gold))", at: spot, DarkFantasyTheme.goldBright, 20 + CGFloat(kind.weight) * 2.5)
                burst(spot, 7 + Int(kind.weight) * 2, Self.coinGold, speed: 240)
            }
        case .landed(let kind):
            hop = kind == .chest ? 0.12 : 0.05 + kind.weight * 0.02
            if kind == .chest || kind == .bars { sfx.play(.pouchDrop, level: 0.6) }
        case .veinOpened(let kegs):
            sfx.play(.gongHit)
            sfx.play(.coinsJingle)
            blink(SIMD3(1, 0.81, 0.29), 0.6)
            shake = 0.5
            for keg in kegs { burst(spot(keg), 10, Self.coinGold) }
            call(tr("Golden Vein!", "Золотая жила!"), DarkFantasyTheme.goldBright)
        case .kegBurst(let place, let lost):
            sfx.play(.finaleBurst)
            sfx.play(.woodSplinter)
            HapticManager.shake()
            blink(Self.fire, 0.85)
            shake = 1.3
            burst(spot(place), 60, Self.fire, speed: 620)
            burst(spot(place), 24, SIMD3(0.36, 0.29, 0.27), speed: 380, radius: 3)
            spill(lost)
            call(tr("Never Tap a Keg", "Бочки не трогай"), DarkFantasyTheme.textDanger)
        case .rockHit(let place, _), .wallHit(let place, _):
            sfx.play(.pickaxeHit)
            HapticManager.medium()
            shake = 0.35
            burst(spot(place), 14, Self.stone, speed: 340, radius: 1.8)
        case .rockBroken(let place, let gold):
            sfx.play(.rockCrumble)
            burst(spot(place), 40, Self.stone, speed: 480, radius: 3)
            coins(spot(place), 12)
            say("+\(Self.amount(gold))", at: spot(place), DarkFantasyTheme.goldBright, 26)
        case .rockCrash(let lost):
            sfx.play(.rockCrumble)
            sfx.play(.woodSplinter)
            HapticManager.shake()
            blink(SIMD3(1, 1, 1), 0.35)
            shake = 1.2
            burst(cartSpot, 44, Self.stone, speed: 560, radius: 3)
            spill(lost)
        case .wallBroken(let place):
            sfx.play(.rockCrumble)
            sfx.play(.chestOpen)
            HapticManager.success()
            blink(SIMD3(1, 0.91, 0.63), 0.7)
            shake = 0.8
            burst(spot(place), 50, Self.stone, speed: 520, radius: 3)
            call(tr("Secret Chest!", "Тайный сундук!"), DarkFantasyTheme.goldBright)
        case .batSwatted(let place):
            sfx.play(.creatureGrowl, level: 0.5)
            burst(spot(place), 20, SIMD3(0.54, 0.48, 0.56), speed: 360)
        case .batStole:
            sfx.play(.creatureGrowl, level: 0.7)
            call(tr("Thief!", "Вор!"), DarkFantasyTheme.textDanger)
        case .threwOut(let kind, let side, let gold):
            sfx.play(.pouchDrop, level: 0.7)
            let from = spot(SIMD3(side * 0.6, CartRideScene.cartHeight, CartTuning.cartZ))
            fling(kind.sprite, from: from, side: side)
            say("−\(Self.amount(gold))", at: from, DarkFantasyTheme.textDanger, 20)
        case .leaning:
            sfx.play(.doorCreak)
            HapticManager.warning()
        case .tipped(let side, let lost):
            wasTipped = true
            tipSide = side
            tipTime = 0
            phase = .tipping
            sfx.play(.woodSplinter)
            sfx.play(.coinsJingle)
            sfx.play(.chainRattle)
            HapticManager.defeat()
            blink(Self.blood, 0.6)
            shake = 1.5
            coins(cartSpot, 60)
            if lost >= 1 { say("−\(Int(lost.rounded(.up)))", at: cartSpot, DarkFantasyTheme.textDanger, 34) }
            call(tr("She Tipped!", "Перевернулась!"), DarkFantasyTheme.textDanger)
        case .lift:
            phase = .lift
            sfx.play(.chainRattle)
            sfx.play(.gongHit)
        case .bottom:
            phase = .over
            sfx.play(.epicHornFanfare)
        case .sees(let hint):
            call(hint.line)
        }
    }

    private static func amount(_ gold: Double) -> String {
        gold.formatted(.number.precision(.fractionLength(0...1)))
    }

    private func spill(_ lost: Double) {
        guard lost >= 1 else { return }
        coins(cartSpot, min(26, 6 + Int(lost / 2)))
        say("−\(Int(lost.rounded()))", at: cartSpot, DarkFantasyTheme.textDanger, 30)
    }

    // MARK: Words

    private func call(_ text: String, _ color: Color = DarkFantasyTheme.textPrimary) {
        nextID += 1
        callout = Callout(id: nextID, text: text, color: color)
    }

    private func say(_ text: String, at spot: SIMD2<Float>, _ color: Color, _ size: CGFloat) {
        nextID += 1
        let width = camera?.view.x ?? 390
        let at = CGPoint(x: CGFloat(min(width - 40, max(40, spot.x))), y: CGFloat(spot.y - 16))
        words.append(FloatingWord(id: nextID, text: text, at: at, color: color, size: size))
        wordAges[nextID] = 0
        if words.count > 7, let first = words.first { forget(first.id) }
    }

    private func forget(_ id: Int) {
        words.removeAll { $0.id == id }
        wordAges[id] = nil
    }

    // MARK: Sparks

    private func spot(_ place: SIMD3<Float>) -> SIMD2<Float> { camera?.spot(of: place).point ?? .zero }
    private var cartSpot: SIMD2<Float> { spot(SIMD3(0, 1, CartTuning.cartZ)) }

    private func blink(_ color: SIMD3<Float>, _ strength: Float) {
        flashColor = color
        flash = isStill ? strength * 0.3 : strength
    }

    private func burst(_ at: SIMD2<Float>, _ count: Int, _ color: SIMD3<Float>, speed: Float = 260, radius: Float = 1) {
        for _ in 0..<count where flecks.count < 420 {
            let angle = Float.random(in: 0...(2 * .pi))
            let pace = Float.random(in: 0.3...1) * speed
            flecks.append(Fleck(at: at, speed: SIMD2(cos(angle), sin(angle)) * pace, life: Float.random(in: 0.35...0.8),
                                color: color, radius: Float.random(in: 1.5...4) * radius, sprite: nil))
        }
    }

    private func coins(_ at: SIMD2<Float>, _ count: Int) {
        for _ in 0..<count where flecks.count < 420 {
            let angle = Float.random(in: 0...(2 * .pi))
            let pace = Float.random(in: 0.3...1) * 480
            let speed = SIMD2(cos(angle) * pace, sin(angle) * pace - 220)
            flecks.append(Fleck(at: at, speed: speed, life: Float.random(in: 0.6...1.4), color: SIMD3(1, 1, 1),
                                radius: Float.random(in: 9...14), sprite: CartAtlas.coin))
        }
    }

    private func fling(_ sprite: CartSprite, from: SIMD2<Float>, side: Float) {
        let speed = SIMD2<Float>(side * 260, -320)
        flecks.append(Fleck(at: from, speed: speed, life: 0.9, color: SIMD3(1, 1, 1), radius: 26, sprite: sprite))
    }

    /// Wheels, fuses, and light through the secret wall.
    private func shedSparks(step dt: Float, camera: CartCamera) {
        guard phase == .riding, dt > 0 else { return }
        let isHeavy = abs(engine.tilt) > 0.45
        if Float.random(in: 0...1) < dt * (isHeavy ? 60 : 10) {
            let side: Float = isHeavy ? (engine.tilt < 0 ? -1 : 1) : (Bool.random() ? -1 : 1)
            let at = camera.spot(of: SIMD3(side * CartRideScene.gauge, 0.04, CartTuning.cartZ)).point
            let speed = SIMD2(side * Float.random(in: 60...(isHeavy ? 300 : 150)), -Float.random(in: 40...160))
            flecks.append(Fleck(at: at, speed: speed, life: 0.5, color: Self.coinGold,
                                radius: Float.random(in: 1...3), sprite: nil))
        }
        for thing in engine.things where thing.isInTunnel && thing.place.z > -26 {
            if thing.kind == .keg, Float.random(in: 0...1) < dt * 22 {
                let spot = camera.spot(of: thing.place)
                burst(spot.point + SIMD2(0.12, -0.62) * spot.scale, 1, Self.fire, speed: 70, radius: 0.7)
            } else if thing.kind == .wall, !thing.isOpen, Float.random(in: 0...1) < dt * 20 {
                let spot = camera.spot(of: thing.place)
                let offset = SIMD2(Float.random(in: -0.6...0.6), Float.random(in: -0.6...0.6))
                burst(spot.point + offset * spot.scale, 1, SIMD3(1, 0.89, 0.54), speed: 50, radius: 0.9)
            }
        }
    }

    private func sparks(step dt: Float, view: SIMD2<Float>) -> [CartSpark] {
        for (id, age) in wordAges {
            wordAges[id] = age + dt
            if age + dt > 1 { forget(id) }
        }
        var sparks: [CartSpark] = []
        sparks.reserveCapacity(flecks.count + 1)
        for index in flecks.indices {
            var fleck = flecks[index]
            fleck.age += dt
            fleck.speed.y += (fleck.sprite == nil ? 520 : 900) * dt
            fleck.at += fleck.speed * dt
            fleck.angle += fleck.spin * dt
            flecks[index] = fleck
            let left = max(0, 1 - fleck.age / fleck.life)
            guard left > 0 else { continue }
            let strength = min(1, left * 1.6)
            if let sprite = fleck.sprite {
                sparks.append(CartSpark(center: fleck.at, reach: SIMD2(fleck.radius, fleck.radius * sprite.aspect),
                                        color: SIMD4(1, 1, 1, strength), source: sprite.source, angle: fleck.angle,
                                        kind: CartSpark.picture, view: view))
            } else {
                let radius = fleck.radius * (0.4 + left * 0.6)
                sparks.append(CartSpark(center: fleck.at, reach: SIMD2(radius, radius),
                                        color: SIMD4(fleck.color, strength), source: .zero, angle: 0,
                                        kind: CartSpark.dot, view: view))
            }
        }
        flecks.removeAll { $0.age >= $0.life }
        if flash > 0 {
            sparks.append(CartSpark(center: view / 2, reach: view / 2, color: SIMD4(flashColor, min(0.75, flash)),
                                    source: .zero, angle: 0, kind: CartSpark.solid, view: view))
            flash = max(0, flash - dt * 2.6)
        }
        return sparks
    }
}

// MARK: - SwiftUI bridge

struct CartCanvasView: UIViewRepresentable {
    let stage: CartRideStage
    /// No Metal, no ride.
    let onUnavailable: () -> Void

    func makeUIView(context: Context) -> CartCanvas {
        let canvas = CartCanvas()
        canvas.onFrame = { [weak stage] step, view in
            stage?.frame(step: step, view: view)
        }
        canvas.onTouch = { [weak stage] point in stage?.touch(at: point) }
        Task { @MainActor [weak canvas, weak stage] in
            guard let renderer = await CartRideRenderer.load() else {
                onUnavailable()
                return
            }
            canvas?.renderer = renderer
            stage?.begin()
        }
        return canvas
    }

    func updateUIView(_ canvas: CartCanvas, context: Context) {}
}
