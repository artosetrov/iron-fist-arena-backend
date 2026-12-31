import MetalKit
import SwiftUI

/// The living rooms of the Descent's first depth (2026-12-25, prototype "Greed
/// feeds the guardian"; Art, 2026-12-24: "every scene with a cool animation and
/// an interesting choice"): the doors, the altar, the hole in the wall, the
/// sleeping troll, the chest and the guardian's belly, lit by the torch under
/// the player's finger. Drawn by the lair's engine (`LairEngine`).
///
/// It decides nothing. A held button or door becomes one `DescentAction`; the
/// server rolls, and the next snapshot tells the scene what happened. The troll
/// is no exception: after a handful the server says he has stopped snoring, the
/// player has a moment to let go, and only a hand still in the gold sends the
/// next grab, the one that wakes him.
@MainActor @Observable
final class DescentScene {
    enum Kind: Equatable { case fork, altar, hole, troll, chest, belly }

    // MARK: What the screen reads

    private(set) var kind: Kind?
    /// The room is up: its words and buttons may show.
    private(set) var isLit = false
    /// The door in the light.
    private(set) var aimed: String?
    /// 0…1 of the hold under way, in steps the eye can follow.
    private(set) var grip: Double = 0
    /// A line the room says over the server's own.
    private(set) var whisper: String?
    /// The relic under the finger.
    private(set) var held: String?

    /// The hand is down on the room's hold button.
    @ObservationIgnored var isHolding = false
    @ObservationIgnored var act: ((DescentAction, TimeInterval) -> Void)?
    @ObservationIgnored var onAim: ((String) -> Void)?

    @ObservationIgnored let engine: LairEngine
    @ObservationIgnored let device: MTLDevice

    // MARK: Private

    private struct Door { let id: String; let arch: DescentArch; let prop: String? }

    @ObservationIgnored private var snapshot: DescentSnapshot?
    @ObservationIgnored private var key: String?
    @ObservationIgnored private var roomArt: Set<String> = []
    @ObservationIgnored private var hasBaseArt = false
    @ObservationIgnored private var doors: [Door] = []
    @ObservationIgnored private var pressed: String?
    @ObservationIgnored private var hold: Float = 0
    /// An action is with the server.
    @ObservationIgnored private var isWaiting = false
    @ObservationIgnored private var isDiving = false
    @ObservationIgnored private var hunger: Float = 0
    @ObservationIgnored private var armBase: Float = 1.4
    @ObservationIgnored private var armShiver: Float = 0
    @ObservationIgnored private var quiet: Float = 0
    @ObservationIgnored private var quietEnds: Float = 2.2
    @ObservationIgnored private var beat: Float = 0
    @ObservationIgnored private var loading: Task<Void, Never>?
    /// The rush through a door; the next room waits for its end.
    @ObservationIgnored private var dive: Task<Void, Never>?

    static let pixelFormat: MTLPixelFormat = .bgra8Unorm

    /// The room this snapshot is drawn as; nil = the painted screen and its panel.
    static func kind(of s: DescentSnapshot) -> Kind? {
        guard s.living != nil else { return nil }
        switch s.screenKind {
        case .fork: return .fork
        case .chest: return .chest
        case .relic: return .belly
        case .event:
            switch s.event?.id {
            case "altar": return .altar
            case "cache": return .hole
            case "troll": return .troll
            default: return nil
            }
        default: return nil
        }
    }

    /// nil where Metal can't run it: the run stays on the painted screens.
    init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let library = device.makeDefaultLibrary(),
              let engine = LairEngine(device: device, library: library, pixelFormat: Self.pixelFormat) else { return nil }
        self.device = device
        self.engine = engine
        engine.stage.torchLeads = true
        engine.figure.alpha = 0
        engine.strays = 0
        engine.walls = 0
        engine.lamp.strength = 0
        engine.dark = 1
        engine.onTick = { [weak self] dt in self?.tick(dt) }
        engine.onCue = { cue in
            switch cue {
            case .maggotLands: break
            case .maggotBursts: SFXManager.shared.play(.combatPoison, level: 0.35)
            }
        }
    }

    // MARK: - Rooms

    func show(_ s: DescentSnapshot) {
        guard let k = Self.kind(of: s) else { return rest() }
        let before = snapshot
        snapshot = s
        hunger = Float(s.living?.hunger ?? 0)
        engine.strays = Int(hunger) * 3
        engine.woundRest = s.hero.isLow ? 0.2 : 0
        isWaiting = false
        let place = "\(k)-\(s.map.rows.joined().first { $0.current }?.id ?? "S")"
        guard place != key else {
            if before != s { moved(from: before, to: s) }
            return
        }
        key = place
        // Dark at once: the answer is in, the pictures may take a moment.
        isLit = false
        isDiving = false
        engine.dark = 1
        loading?.cancel()
        loading = Task { await enter(k, s) }
    }

    /// Another screen took over (a fight, the campfire): the room is let go.
    func rest() {
        loading?.cancel()
        key = nil
        kind = nil
        isLit = false
        isDiving = false
        engine.dark = 1
        engine.props = []
        engine.eyes = nil
        engine.maggots = []
        engine.clearBlood()
        engine.dropTextures(roomArt)
        roomArt = []
    }

    /// The server did not answer: back to where the hand was.
    func recover() {
        guard isWaiting || isDiving else { return }
        isWaiting = false
        guard isDiving else { return }
        isDiving = false
        engine.zoom = 1
        engine.dark = 0
    }

    private func enter(_ k: Kind, _ s: DescentSnapshot) async {
        isLit = false
        whisper = nil
        engine.dark = 1
        engine.props = []
        engine.eyes = nil
        engine.clearBlood()
        engine.lamp.strength = 0
        pressed = nil
        held = nil
        aimed = nil
        setHold(0)

        var art = Self.art(for: k, s)
        let names = Set(art.keys)
        if !hasBaseArt {
            art.merge(["torch": "rush2-icon-torch", "maggot": "lair-maggot-1", "mutant": "lair-maggot-2",
                       "blood1": "lair-blood-1", "blood2": "lair-blood-2"]) { a, _ in a }
        }
        let wanted = art
        let pictures = await Task.detached(priority: .userInitiated) {
            wanted.map { name, asset -> (String, CGImage?) in
                let image = UIImage(named: asset)
                return (name, image?.preparingForDisplay()?.cgImage ?? image?.cgImage)
            }
        }.value
        await dive?.value
        guard !Task.isCancelled else { return }
        engine.dropTextures(roomArt.subtracting(names))
        for (name, picture) in pictures { engine.setTexture(name, picture) }
        roomArt = names
        hasBaseArt = true

        kind = k
        isDiving = false
        engine.zoom = 1
        var stage = LairEngine.Stage()
        stage.torchLeads = true
        engine.hearthTarget = 230
        let size = engine.size
        engine.fire = [size.x * 0.5, size.y * 0.4]
        switch k {
        case .fork: stageFork(s, &stage)
        case .altar: stageAltar(&stage)
        case .hole: stageHole(s, &stage)
        case .troll: stageTroll(s, &stage)
        case .chest: stageChest(s, &stage)
        case .belly: stageBelly(s, &stage)
        }
        engine.stage = stage
        if k == .fork { standInDoors(s) }
        engine.hearthRadius = 60
        SFXManager.shared.play(.torchIgnite, level: 0.5)
        isLit = true
        await engine.tween(0.7, ease: LairEase.out) { [engine] k in engine.dark = 1 - k }
    }

    private static func art(for k: Kind, _ s: DescentSnapshot) -> [String: String] {
        switch k {
        case .fork:
            var out = ["room": "rush2-fork-\(s.depthKey)-\(max(1, min(3, s.fork?.options.count ?? 1)))"]
            for option in s.fork?.options ?? [] {
                if let figure = option.door?.art { out["door-\(option.id)"] = figure }
            }
            return out
        case .altar: return ["room": "rush2-ev-altar"]
        case .hole: return ["room": "rush2-ev-cache", "arm": "lair-arm", "rat": "rush2-mob-rat"]
        case .troll: return ["room": "rush2-ev-troll"]
        case .chest:
            let tier = s.chest?.tier ?? "iron"
            return ["room": "rush2-bg-treasure", "chest": "rush2-chest-\(tier)-closed",
                    "open": "rush2-chest-\(tier)-open", "mimic": "rush2-mimic"]
        case .belly:
            var out = ["room": "lair-room-belly", "arm": "lair-arm"]
            for relic in s.relicChoice?.choices ?? [] { out["relic-\(relic.key)"] = relic.icon }
            return out
        }
    }

    private func moved(from old: DescentSnapshot?, to s: DescentSnapshot) {
        switch kind {
        case .fork:
            // A torch was lit in a dark doorway, or a potion drunk: the doors are read again.
            if old?.fork != s.fork {
                key = nil
                show(s)
            }
        case .altar: bled(from: old, to: s)
        case .hole: reached(from: old, to: s)
        case .troll: grabbed(from: old, to: s)
        case .chest: struck(from: old, to: s)
        case .belly: if old?.relicChoice != s.relicChoice { tore(to: s) }
        case nil: break
        }
    }

    // MARK: Doors

    private func stageFork(_ s: DescentSnapshot, _ stage: inout LairEngine.Stage) {
        let options = (s.fork?.options ?? []).sorted { $0.lane < $1.lane }
        let arches = DescentGeometry.arches(depthKey: s.depthKey, count: options.count)
        doors = zip(options, arches).map { option, arch in
            Door(id: option.id, arch: arch, prop: option.door?.art == nil ? nil : "door-\(option.id)")
        }
        let left = arches.map(\.x0).min() ?? 0.2, right = arches.map(\.x1).max() ?? 0.8
        stage.width = options.count > 2 ? 0.8 : 0.74
        stage.centre = Float(left + right) / 2
        stage.rise = -0.03
        stage.focus = [stage.centre, 0.5]
        stage.exposure = 1
        stage.mist = [0.3, 0.33, 0.42, 0.7]
        engine.hearthTarget = 215
        engine.lamp.color = [0.75, 0.4, 0.1]
    }

    /// Needs the pictures' own shapes, so it runs once they and the stage are set.
    private func standInDoors(_ s: DescentSnapshot) {
        engine.props = doors.compactMap { door in
            guard let id = door.prop else { return nil }
            let wide = Float(door.arch.x1 - door.arch.x0) * 0.96, tall = Float(door.arch.y1 - door.arch.y0) * 0.66
            let height = min(tall, wide * engine.paintingAspect / max(engine.aspect(of: id), 0.05))
            let spot = LairEngine.Prop.Spot.room(u: Self.middle(door).x, v: Float(door.arch.y1) - 0.006, height: height)
            return LairEngine.Prop(id: id, art: id, spot: spot, shade: 1, breath: 1, ambient: 0.25)
        }
        if let first = s.fork?.options.first(where: { $0.revealed })?.id ?? (doors.count == 1 ? doors.first?.id : nil),
           let door = doors.first(where: { $0.id == first }) {
            let m = Self.middle(door)
            engine.fire = engine.onScreen(u: m.x, v: m.y)
        }
    }

    private static func middle(_ door: Door) -> LairPoint {
        LairPoint(Float(door.arch.x0 + door.arch.x1) / 2, Float(door.arch.y0 + door.arch.y1) / 2)
    }

    /// The doorway on screen, a little generous to a thumb.
    func doorFrame(_ id: String) -> CGRect? {
        guard let door = doors.first(where: { $0.id == id }) else { return nil }
        let a = engine.onScreen(u: Float(door.arch.x0), v: Float(door.arch.y0))
        let b = engine.onScreen(u: Float(door.arch.x1), v: Float(door.arch.y1))
        return CGRect(x: CGFloat(a.x), y: CGFloat(a.y), width: CGFloat(b.x - a.x), height: CGFloat(b.y - a.y))
    }

    private func tickFork(_ dt: Float) {
        guard !isDiving else { return }
        let light = engine.fire ?? engine.size / 2
        let nearest = doors.min { abs(engine.onScreen(u: Self.middle($0).x, v: 0.5).x - light.x) < abs(engine.onScreen(u: Self.middle($1).x, v: 0.5).x - light.x) }
        let lit = pressed ?? nearest.flatMap { abs(engine.onScreen(u: Self.middle($0).x, v: 0.5).x - light.x) < 74 ? $0.id : nil }
        if lit != aimed {
            aimed = lit
            if let lit {
                onAim?(lit)
                SFXManager.shared.play(.clothRustle, level: 0.3)
            }
        }
        for door in doors {
            let on = door.id == lit
            guard let id = door.prop else { continue }
            engine.prop(id) { p in
                p.shade += ((on ? 0.08 : 0.94) - p.shade) * min(1, dt * 3)
                p.ambient += ((on ? 0.5 : 0.25) - p.ambient) * min(1, dt * 3)
            }
        }
        if let door = doors.first(where: { $0.id == lit }) {
            let m = Self.middle(door)
            engine.lamp.at = engine.onScreen(u: m.x, v: Float(door.arch.y1) - 0.05)
            engine.lamp.radius = 130
            engine.lamp.strength += (0.9 - engine.lamp.strength) * min(1, dt * 3)
        } else {
            engine.lamp.strength += (0 - engine.lamp.strength) * min(1, dt * 3)
        }
        if let id = pressed, !isWaiting {
            setHold(hold + dt / 0.95)
            engine.shake = max(engine.shake, hold * 2.5)
            heart(dt, every: 0.5)
            if hold >= 1 { rush(through: id) }
        } else {
            setHold(max(0, hold - dt * 3))
        }
        engine.zoom = 1 + hold * hold * (3 - 2 * hold) * 0.42
        engine.hearthTarget = 215 + hold * 115
    }

    /// Through the door: the painting rushes past while the server draws the room.
    private func rush(through id: String) {
        pressed = nil
        isDiving = true
        isWaiting = true
        SFXManager.shared.play(.doorCreak)
        SFXManager.shared.play(.footstepStone)
        HapticManager.medium()
        act?(.move(nodeId: id), 0.95)
        let from = engine.zoom
        dive = Task { [weak self, engine] in
            await engine.tween(0.95) { k in
                engine.zoom = from * pow(9 / from, k * k)
                engine.dark = max(0, (k - 0.5) * 2)
            }
            self?.setHold(0)
        }
    }

    // MARK: The altar

    private static let bowl = LairPoint(0.493, 0.342)

    private func stageAltar(_ stage: inout LairEngine.Stage) {
        stage.width = 0.72
        stage.focus = [0.495, 0.42]
        stage.exposure = 0.85
        stage.slate = 0.15
        stage.mist = [0.4, 0.1, 0.12, 0.6]
        engine.hearthTarget = 200
        engine.fire = [engine.size.x * 0.24, engine.size.y * 0.42]
        engine.lamp = .init(at: .zero, radius: 150, strength: 0.4, color: [1, 0.1, 0.06])
    }

    private func tickAltar(_ dt: Float) {
        let step = Float(snapshot?.event?.dare?.step ?? 0)
        engine.lamp.at = engine.onScreen(u: 0.493, v: 0.526)
        let bleeding = isHolding && canDare && !isWaiting
        engine.lamp.strength += ((bleeding ? 1.5 + 0.4 * sin(engine.clock * 18) : 0.4 + step * 0.2) - engine.lamp.strength) * min(1, dt * 5)
        engine.lamp.radius = 150 + (step + hold) * 40
        engine.zoom = 1 + (step + hold) * 0.07
        guard bleeding else { return setHold(isWaiting ? hold : max(0, hold - dt * 1.6)) }
        setHold(hold + dt / 1.05)
        engine.wound = max(engine.wound, 0.35 + hold * 0.3)
        engine.shake = max(engine.shake, 1 + step)
        if Float.random(in: 0...1) < dt * 30 {
            engine.spray(at: engine.onScreen(u: Self.bowl.x, v: Self.bowl.y), count: 2, speed: 190, radius: 4, up: true)
        }
        heart(dt, every: 0.5)
        if hold >= 1 { send(.choose(0), 0) }
    }

    private func bled(from old: DescentSnapshot?, to s: DescentSnapshot) {
        setHold(0)
        guard s.hero.hp < old?.hero.hp ?? 0 else { return }
        engine.flash = 0.16
        engine.splat(at: [.random(in: 70...max(71, engine.size.x - 70)), .random(in: 200...max(201, engine.size.y * 0.5))], size: 34)
        SFXManager.shared.play(.magicShimmer)
        HapticManager.medium()
        whisper = s.event?.done == true ? nil : ["", tr("The mouth opens wider.", "Пасть открывается шире."), tr("It licks its teeth. One more, it says.", "Оно облизывает зубы. Ещё одну, говорит.")][min(2, s.event?.dare?.step ?? 0)]
    }

    // MARK: The hole in the wall

    private func stageHole(_ s: DescentSnapshot, _ stage: inout LairEngine.Stage) {
        stage.width = 0.72
        stage.centre = 0.53
        stage.focus = [0.52, 0.38]
        stage.exposure = 1.15
        stage.slate = 0.25
        stage.mist = [0.3, 0.33, 0.42, 0.3]
        engine.fire = [engine.size.x * 0.2, engine.size.y * 0.42]
        armBase = 1.4
        armShiver = 0
        let step = s.event?.dare?.step ?? 0
        if s.event?.done != true {
            let arm = LairEngine.Prop(id: "arm", art: "arm", spot: .glass([0, 9999], height: 1), breath: 0.3, ambient: 0.85)
            engine.props = [arm]
            armTo(Self.depth(of: step))
        }
    }

    /// Where the elbow is, as a share of the screen's height: the deeper, the higher.
    private static func depth(of step: Int) -> Float { step == 0 ? 1.16 : 1.04 - Float(step - 1) * 0.09 }

    private func armTo(_ base: Float, seconds: Float = 0.7) {
        let from = armBase
        Task { [weak self, engine] in
            await engine.tween(seconds, ease: { $0 * $0 * (3 - 2 * $0) }) { [weak self] k in self?.armBase = from + (base - from) * k }
        }
    }

    /// The arm goes in at once; what it finds comes when it is there.
    func reach() {
        guard canDare, !isWaiting, let step = snapshot?.event?.dare?.step else { return }
        whisper = ""
        armShiver = 1 + Float(step) * 1.6
        SFXManager.shared.play(.clothRustle)
        let seconds = 0.8 + Double(step) * 0.55
        armTo(Self.depth(of: step + 1), seconds: Float(seconds) * 0.7)
        send(.choose(0), seconds)
    }

    private func tickHole(_ dt: Float) {
        let size = engine.size, t = engine.clock
        let at = LairPoint(size.x * 0.56 + sin(t * 9) * armShiver, size.y * armBase + sin(t * 13) * armShiver)
        engine.prop("arm") { p in
            p.spot = .glass(at, height: size.y * 0.6)
            p.turn = -0.06 + sin(t * 2) * 0.012
        }
        if isWaiting { heart(dt, every: 0.42) }
    }

    private func reached(from old: DescentSnapshot?, to s: DescentSnapshot) {
        guard let event = s.event else { return }
        whisper = nil
        if s.fx.contains(where: { $0.kind == "bite" }) { return bite() }
        if event.done {
            armShiver = 0
            armTo(1.7, seconds: 0.45)
            if !event.loot.isEmpty { SFXManager.shared.play(.coinsJingle) }
        } else if let step = event.dare?.step, step > (old?.event?.dare?.step ?? 0) {
            SFXManager.shared.play(.coinsJingle)
            HapticManager.light()
            engine.sparks(at: [engine.size.x * 0.5, engine.size.y * 0.4], count: 14, color: [1, 0.8, 0.25])
            whisper = step == 1 ? tr("Cold coins. Easy.", "Холодные монеты. Легко.") : tr("Something soft moved out of the way.", "Что-то мягкое отодвинулось с дороги.")
        }
    }

    private func bite() {
        let size = engine.size
        armBase = 1.8
        engine.props = [LairEngine.Prop(id: "rat", art: "rat", spot: .glass(size * [0.5, 0.45], height: size.y * 0.5), anchor: [0.72, 0.3], ambient: 0.6)]
        engine.flash = 0.3
        engine.wound = 1
        engine.shake = 18
        engine.splat(at: size * [0.45, 0.4], size: 60)
        engine.spray(at: size * [0.5, 0.42], count: 40)
        Task { [engine] in
            await engine.tween(0.5, ease: LairEase.out) { k in
                engine.prop("rat") { $0.spot = .glass([size.x / 2 + sin(k * 40) * 9, size.y * (0.5 - 0.08 * k)], height: size.y * (0.45 + 0.45 * k)) }
            }
            await engine.tween(0.28, ease: LairEase.into) { k in
                engine.prop("rat") { $0.spot = .glass([size.x * (0.5 + k * 1.2), size.y * 0.42], height: size.y * 0.9); $0.turn = k }
            }
            engine.props.removeAll { $0.id == "rat" }
        }
    }

    // MARK: The sleeping troll

    private func stageTroll(_ s: DescentSnapshot, _ stage: inout LairEngine.Stage) {
        stage.width = 0.78
        stage.centre = 0.47
        stage.focus = [0.33, 0.33]
        stage.exposure = 1.05
        stage.slate = 0.3
        stage.mist = [0.3, 0.34, 0.2, 0.5]
        engine.fire = [engine.size.x * 0.72, engine.size.y * 0.42]
        engine.eyes = .init(at: [[0.3085, 0.3125], [0.3545, 0.3045]], size: 0.0075, open: 0)
        quiet = 0
        isWoken = false
    }

    private func tickTroll(_ dt: Float) {
        guard let event = snapshot?.event, !event.done, let dare = event.dare else {
            if snapshot?.event?.done == true, !isWoken {
                // Read, then write: `engine.eyes?.open = f(engine.eyes?.open)` reads the eyes while it
                // holds them for writing, and Swift stops the game on that (seen on a phone, 2026-12-26).
                let now = engine.eyes?.open ?? 0
                engine.eyes?.open = max(0, now - dt * 3)
            }
            return
        }
        func open(to target: Float, _ speed: Float) {
            let now = engine.eyes?.open ?? 0
            engine.eyes?.open = now + (target - now) * min(1, dt * speed)
        }
        if dare.stir {
            quiet += dt
            // The warning, then the eyes.
            open(to: quiet < 0.8 ? 0.18 + 0.08 * sin(engine.clock * 24) : 1, quiet < 0.8 ? 12 : 16)
            engine.walls = 0
            setHold(0)
            guard !isWaiting else { return }
            if quiet > 0.8, isHolding {
                send(.choose(0), 0)
            } else if quiet > quietEnds, !isHolding {
                send(.choose(2), 0)
            }
            return
        }
        open(to: 0, 9)
        engine.walls = 0.6 + 0.6 * sin(engine.clock * 2.2)
        guard isHolding, canDare, !isWaiting else { return setHold(isWaiting ? hold : max(0, hold - dt * 2)) }
        setHold(hold + dt / 0.6)
        engine.shake = max(engine.shake, 1.5)
        if Float.random(in: 0...1) < dt * 16 {
            engine.sparks(at: engine.onScreen(u: 0.42 + .random(in: -0.08...0.08), v: 0.74), count: 2, color: [1, 0.8, 0.25])
            SFXManager.shared.play(.coinDrop, level: 0.2)
        }
        if hold >= 1 { send(.choose(0), 0) }
    }

    @ObservationIgnored private var isWoken = false

    private func grabbed(from old: DescentSnapshot?, to s: DescentSnapshot) {
        setHold(0)
        if s.fx.contains(where: { $0.kind == "wake" }) {
            whisper = nil
            engine.eyes?.open = 1.15
            engine.flash = 0.2
            engine.wound = 1
            engine.shake = 26
            isWoken = true
            engine.splat(at: engine.size * [0.5, 0.35], size: 80)
            Task { [engine] in await engine.tween(0.26, ease: LairEase.into) { engine.zoom = 1 + $0 * 1.1 } }
            return
        }
        guard let dare = s.event?.dare else { whisper = nil; return }
        let was = old?.event?.dare?.stir ?? false
        if dare.stir, !was {
            quiet = 0
            quietEnds = .random(in: 1.9...2.9)
            whisper = tr("The snoring stops.", "Храп смолкает.")
            HapticManager.warning()
        } else if !dare.stir, was {
            whisper = dare.pile > 0 ? tr("He scratches. He sinks. More?", "Он чешется. Он тонет. Ещё?") : nil
        }
    }

    // MARK: The chest

    private func stageChest(_ s: DescentSnapshot, _ stage: inout LairEngine.Stage) {
        stage.width = 0.7
        stage.focus = [0.5, 0.5]
        stage.exposure = 0.95
        stage.slate = 0.5
        stage.mist = [0.3, 0.33, 0.42, 0.5]
        engine.hearthTarget = 200
        engine.fire = [engine.size.x * 0.5, engine.size.y * 0.26]
        engine.lamp = .init(at: [engine.size.x / 2, engine.size.y * 0.5], radius: 260, strength: 0, color: [1, 0.7, 0.2])
        let opened = s.chest?.opened == true
        if s.chest?.hit != nil { return }
        engine.props = [LairEngine.Prop(id: "chest", art: opened ? "open" : "chest", spot: chestSpot(1), breath: 0.25, ambient: 0.5)]
        if opened { engine.lamp.strength = 1.4 }
    }

    private func chestSpot(_ grow: Float) -> LairEngine.Prop.Spot {
        .glass([engine.size.x / 2, engine.size.y * 0.62], height: engine.size.y * 0.24 * grow)
    }

    private func tickChest(_ dt: Float) {
        guard let chest = snapshot?.chest, !chest.opened, chest.breathing == true else { return }
        engine.prop("chest") { $0.breath += (2.6 - $0.breath) * min(1, dt * 2) }
        engine.shake = max(engine.shake, 0.8 + 0.6 * sin(engine.clock * 2.1))
        if Float.random(in: 0...1) < dt * 7 {
            let p = LairPoint(engine.size.x / 2 + .random(in: -60...60), engine.size.y * 0.52)
            engine.spray(at: p, count: 1, speed: 40, radius: 3, color: LairEngine.goo)
        }
    }

    private func struck(from old: DescentSnapshot?, to s: DescentSnapshot) {
        guard let chest = s.chest else { return }
        if chest.inspected, old?.chest?.inspected == false {
            engine.fire = [engine.size.x * 0.5, engine.size.y * 0.5]
            SFXManager.shared.play(chest.breathing == true ? .acidHiss : .chainRattle, level: 0.6)
        }
        guard chest.opened, old?.chest?.opened == false else { return }
        let centre = LairPoint(engine.size.x / 2, engine.size.y * 0.54)
        guard let hit = chest.hit else {
            engine.prop("chest") { $0.art = "open" }
            engine.flash = 0.25
            engine.lamp.strength = 1.4
            engine.sparks(at: centre, count: 30, color: [1, 0.8, 0.25])
            return
        }
        engine.slash(at: centre)
        engine.shake = 16
        HapticManager.heavy()
        let breathed = hit == "mimic"
        SFXManager.shared.play(breathed ? .hitCritical : .woodSplinter)
        if breathed {
            engine.flash = 0.3
            engine.prop("chest") { $0.art = "mimic"; $0.spot = chestSpot(1.5) }
            engine.splat(at: centre, size: 60)
            engine.spray(at: centre, count: 60)
        } else {
            engine.spray(at: centre, count: 40, speed: 500, color: [0.36, 0.23, 0.13])
        }
        engine.sparks(at: centre, count: breathed ? 40 : 12, color: [1, 0.8, 0.25])
        Task { [engine] in
            await engine.wait(breathed ? 0.35 : 0.05)
            await engine.tween(0.8) { k in
                engine.prop("chest") { $0.alpha = 1 - k; $0.burn = [k * 0.6, k * 0.12, 0] }
            }
        }
    }

    // MARK: The belly

    private static let hooks: [LairPoint] = [[0.29, 0.33], [0.5, 0.42], [0.71, 0.33]]

    private func stageBelly(_ s: DescentSnapshot, _ stage: inout LairEngine.Stage) {
        stage.width = 0.74
        stage.focus = [0.5, 0.4]
        stage.exposure = 1.35
        stage.slate = 0.1
        stage.mist = [0.4, 0.16, 0.12, 0.35]
        engine.hearthTarget = 280
        engine.fire = [engine.size.x * 0.5, engine.size.y * 0.3]
        engine.strays = max(engine.strays, 6)
        engine.props = zip(s.relicChoice?.choices ?? [], Self.hooks).map { relic, hook in
            LairEngine.Prop(id: "relic-\(relic.key)", art: "relic-\(relic.key)", spot: .room(u: hook.x, v: hook.y, height: 0.115), anchor: [0.5, 0.5], ambient: 0.6)
        }
        hung = Dictionary(uniqueKeysWithValues: zip((s.relicChoice?.choices ?? []).map(\.key), Self.hooks))
        engine.props.append(.init(id: "arm", art: "arm", spot: .glass(engine.size * [0.5, 1.6], height: engine.size.y * 0.55), anchor: [0.62, 0.17], ambient: 0.65))
    }

    /// Where each relic hangs, by key.
    @ObservationIgnored private var hung: [String: LairPoint] = [:]

    private func tickBelly(_ dt: Float) {
        engine.walls = 2.2
        let t = engine.clock
        var pulled = LairPoint(engine.size.x * 0.5, engine.size.y * 1.6)
        for (i, item) in hung.sorted(by: { $0.key < $1.key }).enumerated() {
            let on = held == item.key, k = on ? hold : 0, phase = Float(i) * 2
            let u = item.value.x + sin(t * 1.1 + phase) * 0.006 + (on ? sin(t * 40) * 0.004 * k : 0)
            let v = item.value.y + sin(t * 1.5 + phase) * 0.006 + k * 0.08
            engine.prop("relic-\(item.key)") { p in
                p.spot = .room(u: u, v: v, height: 0.115 * (1 + k * 0.35))
                p.turn = sin(t * 1.3 + phase) * 0.09
            }
            if on { pulled = engine.onScreen(u: u, v: v) }
        }
        engine.prop("arm") { p in
            guard case .glass(let at, let h) = p.spot else { return }
            p.spot = .glass(at + (pulled - at) * min(1, dt * (held == nil ? 4 : 9)), height: h)
        }
        guard let key = held, !isWaiting else { return setHold(isWaiting ? hold : 0) }
        setHold(hold + dt / 1.35)
        engine.shake = max(engine.shake, hold * 7)
        if Float.random(in: 0...1) < dt * 16 {
            engine.spray(at: pulled, count: 3, speed: 200, radius: 5, color: Bool.random() ? nil : LairEngine.goo)
        }
        heart(dt, every: 0.4)
        if hold >= 1 {
            held = nil
            engine.flash = 0.3
            engine.shake = 18
            engine.spray(at: pulled, count: 70, speed: 620, radius: 8)
            engine.splat(at: pulled, size: 46)
            SFXManager.shared.play(.boneCrunch)
            HapticManager.heavy()
            hung[key] = nil
            engine.props.removeAll { $0.id == "relic-\(key)" }
            send(.takeRelic(key), 0.5)
        }
    }

    private func tore(to s: DescentSnapshot) {
        setHold(0)
        whisper = s.relicChoice?.choices.isEmpty == false ? tr("One more. Quickly.", "Ещё одну. Быстро.") : nil
    }

    // MARK: - Touch

    func touchBegan(_ p: CGPoint) {
        guard isLit, !isDiving else { return }
        touchMoved(p)
        switch kind {
        case .fork:
            guard !isWaiting, let door = doors.first(where: { frame($0.id).contains(p) }) else { return }
            if hold < 0.05 { engine.stage.focus = Self.middle(door) }
            pressed = door.id
            HapticManager.selection()
        case .belly:
            guard !isWaiting else { return }
            let at = LairPoint(Float(p.x), Float(p.y))
            held = hung.min { distance(to: $0.value, at) < distance(to: $1.value, at) }
                .flatMap { distance(to: $0.value, at) < 70 ? $0.key : nil }
            if held != nil { SFXManager.shared.play(.acidHiss, level: 0.4) }
        default: break
        }
    }

    func touchMoved(_ p: CGPoint) {
        guard isLit, !isDiving else { return }
        // The flame stands a little above the finger, where it can be seen.
        engine.fire = [Float(p.x), min(max(Float(p.y) - 34, 90), engine.size.y * 0.72)]
        if let id = pressed, !frame(id).contains(p) { pressed = nil }
    }

    func touchEnded() {
        pressed = nil
        held = nil
    }

    private func frame(_ id: String) -> CGRect { (doorFrame(id) ?? .null).insetBy(dx: -14, dy: -18) }

    private func distance(to spot: LairPoint, _ p: LairPoint) -> Float { simd_distance(engine.onScreen(u: spot.x, v: spot.y), p) }

    // MARK: - Every frame

    private func tick(_ dt: Float) {
        guard isLit else { return }
        if kind != .troll, kind != .belly { engine.walls += (hunger * 0.42 - engine.walls) * min(1, dt) }
        switch kind {
        case .fork: tickFork(dt)
        case .altar: tickAltar(dt)
        case .hole: tickHole(dt)
        case .troll: tickTroll(dt)
        case .chest: tickChest(dt)
        case .belly: tickBelly(dt)
        case nil: break
        }
    }

    /// The first choice of a living room is still open to the hero.
    private var canDare: Bool {
        guard let event = snapshot?.event, !event.done, event.dare != nil else { return false }
        return event.choices.first { $0.i == 0 }?.disabledReason == nil
    }

    private func send(_ action: DescentAction, _ seconds: TimeInterval) {
        isWaiting = true
        act?(action, seconds)
    }

    private func setHold(_ value: Float) {
        hold = min(1, value)
        // The view follows in fiftieths, not on every frame.
        let step = (Double(hold) * 50).rounded() / 50
        if step != grip { grip = step }
    }

    private func heart(_ dt: Float, every seconds: Float) {
        beat += dt
        guard beat > seconds else { return }
        beat = 0
        HapticManager.light()
    }
}

// MARK: - Metal

struct DescentSceneView: UIViewRepresentable {
    let scene: DescentScene
    let isActive: Bool

    func makeCoordinator() -> Painter { Painter(scene: scene) }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: scene.device)
        view.colorPixelFormat = DescentScene.pixelFormat
        view.framebufferOnly = true
        view.preferredFramesPerSecond = Int(GraphicsLoad.frameRate)
        // Two pixels a point: paintings don't gain from three, the GPU does.
        view.autoResizeDrawable = false
        view.isOpaque = true
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) { view.isPaused = !isActive }

    static func dismantleUIView(_ view: MTKView, coordinator: Painter) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Painter: NSObject, MTKViewDelegate {
        private let scene: DescentScene
        private var last: CFTimeInterval?

        init(scene: DescentScene) { self.scene = scene }

        func mtkView(_ view: MTKView, drawableSizeWillChange size: CGSize) {}

        func draw(in view: MTKView) {
            let now = CACurrentMediaTime()
            let dt = now - (last ?? now)
            last = now
            // The phone can grow hot in the middle of a fight.
            let rate = Int(GraphicsLoad.frameRate)
            if view.preferredFramesPerSecond != rate { view.preferredFramesPerSecond = rate }
            let scale = min(GraphicsLoad.pixelsPerPoint, view.traitCollection.displayScale)
            let wanted = CGSize(width: (view.bounds.width * scale).rounded(), height: (view.bounds.height * scale).rounded())
            guard wanted.width > 1, wanted.height > 1 else { return }
            if view.drawableSize != wanted { view.drawableSize = wanted }
            scene.engine.tick(dt)
            guard let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else { return }
            scene.engine.draw(pass: pass, scale: Float(scale)) { $0.present(drawable) }
        }
    }
}
