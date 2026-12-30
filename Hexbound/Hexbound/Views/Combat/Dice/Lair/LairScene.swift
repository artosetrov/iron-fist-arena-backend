//
//  LairScene.swift
//  Hexbound
//
//  A dice duel played in a guardian's own room instead of on the table: she
//  throws her dice out of her belly, the strikes fly into her body and into the
//  player's face, maggots crawl over all of it. The same round, choices and
//  server numbers as every dice duel (`DiceBattleViewModel` runs it); this is
//  only the stage. Art, 2026-12-24.
//

import MetalKit
import SwiftUI
import UIKit

@MainActor
@Observable
final class LairScene: DiceStage {

    /// Where the four resting dice lie, in the scene's points. Set by the view.
    struct Layout: Equatable {
        var size: CGSize = .zero
        var mineY: CGFloat = 0
        var theirsY: CGFloat = 0
        var die: CGFloat = 80

        var strikeX: CGFloat { size.width * 0.285 }
        var guardX: CGFloat { size.width * 0.70 }
        var labelY: CGFloat { mineY + die * 0.5 + 26 }
        var verdictY: CGFloat { (mineY + theirsY) / 2 }

        func home(_ slot: DiceBattleViewModel.Slot) -> CGPoint {
            switch slot {
            case .pa: CGPoint(x: strikeX, y: mineY)
            case .pd: CGPoint(x: guardX, y: mineY)
            case .od: CGPoint(x: strikeX, y: theirsY)
            case .oa: CGPoint(x: guardX, y: theirsY)
            case .oa2: CGPoint(x: guardX + die * 0.86, y: theirsY + 4)
            }
        }
    }

    // MARK: What the view reads

    private(set) var isStaged = false
    private(set) var layout = Layout()
    private(set) var awaitingThrow = false
    private(set) var holding = false
    private(set) var labelsVisible = false
    /// Where the last blow on each side landed; its number rises from here.
    private(set) var hitPoints: [DuelSide: CGPoint] = [:]

    @ObservationIgnored let engine: LairEngine
    @ObservationIgnored let device: MTLDevice
    @ObservationIgnored var onTapDie: ((Slot) -> Void)?
    /// The scene's corner in the window.
    @ObservationIgnored var origin = CGPoint.zero

    let fliesSecondDie = true

    // MARK: Private

    @ObservationIgnored private var pendingRoll: DiceRollView?
    @ObservationIgnored private var roundWaiter: CheckedContinuation<Void, Never>?
    @ObservationIgnored private var autoThrowAt: Float?
    @ObservationIgnored private var flicked = false
    @ObservationIgnored private var split = false
    @ObservationIgnored private var over = false
    @ObservationIgnored private var closed = false
    @ObservationIgnored private var touchStart: (point: CGPoint, at: Float)?
    @ObservationIgnored private var hand = LairPoint.zero
    @ObservationIgnored private var artKeys: [LairEngine.DieKey: LairDieArt.Key] = [:]
    @ObservationIgnored private var lastKnock: Float = 0
    @ObservationIgnored private var loading = false

    static let pixelFormat: MTLPixelFormat = .bgra8Unorm

    /// nil where Metal can't run it; the duel then stays on the table.
    init?() {
        guard let device = MTLCreateSystemDefaultDevice(),
              let library = device.makeDefaultLibrary(),
              let engine = LairEngine(device: device, library: library, pixelFormat: Self.pixelFormat) else { return nil }
        self.device = device
        self.engine = engine
        engine.onCue = { cue in
            switch cue {
            case .maggotLands: SFXManager.shared.play(.acidHiss, level: 0.08)
            case .maggotBursts:
                SFXManager.shared.play(.combatPoison, level: 0.45)
                HapticManager.light()
            }
        }
        engine.onTick = { [weak self] dt in self?.tick(dt) }
    }

    // MARK: - Lifecycle

    /// Decodes the paintings off the main thread, then lifts the dark.
    func open() async {
        guard !loading else { return }
        loading = true
        let names = [("room", "rush2-bg-ossuary-arena"), ("figure", "rush2-boss-maggots"), ("torch", "rush2-icon-torch"),
                     ("maggot", "lair-maggot-1"), ("mutant", "lair-maggot-2"),
                     ("blood1", "lair-blood-1"), ("blood2", "lair-blood-2")]
        let pictures = await Task.detached(priority: .userInitiated) {
            names.map { name, asset -> (String, CGImage?) in
                let image = UIImage(named: asset)
                return (name, image?.preparingForDisplay()?.cgImage ?? image?.cgImage)
            }
        }.value
        for (name, picture) in pictures {
            engine.setTexture(name, picture)
            await Task.yield()
        }
        SFXManager.shared.preloadData([.creatureGrowl, .acidHiss, .finaleBurst, .combatPoison])
        engine.hearthRadius = 0
        isStaged = true
        SFXManager.shared.play(.creatureGrowl)
        for _ in 0..<4 { spit() }
    }

    func close() {
        closed = true
        engine.close()
        roundWaiter?.resume()
        roundWaiter = nil
    }

    func setLayout(_ new: Layout) {
        guard new != layout, new.size.width > 1 else { return }
        layout = new
        engine.resize(new.size)
        engine.floorOfTheScene = Float(new.labelY + 20)
        for key in LairEngine.DieKey.allCases {
            let slot = Self.slot(key)
            let home = Self.point(new.home(slot))
            engine.dice[key]?.home = home
            engine.dice[key]?.size = Float(new.die) * (key == .oa2 ? 0.74 : 1)
            engine.dice[key]?.lean = Self.isMine(slot) ? 0.1 : -0.1
            if labelsVisible { engine.dice[key]?.at = home }
        }
    }

    /// The player's health runs out: the edges of the scene stay red.
    func setPain(_ on: Bool) { if !over { engine.woundRest = on ? 0.2 : 0 } }

    // MARK: - Every frame

    private func tick(_ dt: Float) {
        guard isStaged else { return }
        let belly = engine.onFigure(0.42)
        engine.lamp.at = belly
        if !over {
            engine.lamp.strength = 0.5 + 0.25 * sin(engine.clock * 3)
            if Float.random(in: 0...1) < dt * 1.1 { spit() }
        }
        if awaitingThrow {
            if holding { rattle() } else { waitInHand(dt) }
            if let at = autoThrowAt, engine.clock >= at, !holding { release() }
        }
    }

    private func spit() {
        engine.addMaggot(at: engine.onFigure(0.42), thrown: LairPoint(Float.random(in: -160...160), Float.random(in: -60...160)),
                         airborne: .random(in: 0.2...0.5), life: .random(in: 5...11))
    }

    private func burstOfMaggots(_ count: Int, at p: LairPoint, speed: Float, life: ClosedRange<Float>) {
        for _ in 0..<count {
            engine.addMaggot(at: p, thrown: LairPoint(Float.random(in: -speed...speed), Float.random(in: -speed * 1.1...speed * 0.2)),
                             airborne: .random(in: 0.35...0.8), life: .random(in: life))
        }
    }

    // MARK: - The hand

    /// The player's two dice before a throw, at the bottom of the scene.
    private func trayPoint(_ key: LairEngine.DieKey) -> LairPoint {
        LairPoint(Float(layout.size.width) * (key == .pa ? 0.36 : 0.64), Float(layout.mineY))
    }

    private func waitInHand(_ dt: Float) {
        for key in [LairEngine.DieKey.pa, .pd] {
            guard var die = engine.dice[key] else { continue }
            let target = trayPoint(key)
            die.at += (target - die.at) * min(1, dt * 9)
            die.height = 7 + 5 * sin(engine.clock * 2.4 + (key == .pa ? 0 : 1.7))
            die.spin = SIMD3<Float>(sin(engine.clock * 1.3) * 0.12, sin(engine.clock * 1.1 + 1) * 0.22, 0)
            die.alpha = min(1, die.alpha + dt * 5)
            engine.dice[key] = die
        }
    }

    private func rattle() {
        let t = engine.clock
        for (i, key) in [LairEngine.DieKey.pa, .pd].enumerated() {
            guard var die = engine.dice[key] else { continue }
            let side: Float = i == 0 ? -1 : 1
            let jitter = LairPoint(sin(t * 31 + Float(i) * 2) * 5, cos(t * 27 + Float(i) * 3) * 5)
            let target = hand + LairPoint(side * die.size * 0.48, -30) + jitter
            die.at += (target - die.at) * 0.35
            die.height = 34 + 9 * sin(t * 23 + Float(i) * 2)
            die.spin += SIMD3<Float>(0.13, 0.17 * side, 0.05)
            die.alpha = 1
            engine.dice[key] = die
        }
        if t - lastKnock > 0.16 {
            lastKnock = t
            SFXManager.shared.play(.diceHit, level: 0.25)
            HapticManager.light()
        }
    }

    func touchBegan(_ point: CGPoint) {
        touchStart = (point, engine.clock)
        hand = Self.point(point)
        guard awaitingThrow, !flicked, point.y > layout.theirsY else { return }
        autoThrowAt = nil
        holding = true
        HapticManager.light()
    }

    func touchMoved(_ point: CGPoint) {
        hand = Self.point(point)
        if holding { return }
        // A finger that stays or moves is a torch; a tap is not.
        guard let start = touchStart, !over else { return }
        let far = hypot(point.x - start.point.x, point.y - start.point.y) > 10
        if engine.fire != nil || far {
            if engine.fire == nil { SFXManager.shared.play(.torchIgnite, level: 0.5) }
            engine.fire = hand
        }
    }

    func touchEnded(_ point: CGPoint) {
        let start = touchStart
        touchStart = nil
        if holding {
            release()
            return
        }
        if engine.fire != nil {
            engine.fire = nil
            return
        }
        guard labelsVisible, let start, engine.clock - start.at < 0.5 else { return }
        let second = (engine.dice[.oa2]?.alpha ?? 0) > 0.5
        let slots: [Slot] = second ? [.oa2, .pa, .pd, .oa, .od] : [.pa, .pd, .oa, .od]
        let reach = layout.die * 0.62
        if let hit = slots.first(where: { slot in
            let home = layout.home(slot)
            return abs(home.x - point.x) < reach && abs(home.y - point.y) < reach
        }) { onTapDie?(hit) }
    }

    // MARK: - The throw

    func armEarly() {
        guard pendingRoll == nil, roundWaiter == nil, !awaitingThrow, !labelsVisible else { return }
        autoThrowAt = nil
        flicked = false
        awaitingThrow = true
    }

    func restartIdleCount(_ idle: Double) {
        guard awaitingThrow, !holding, autoThrowAt != nil else { return }
        autoThrowAt = engine.clock + Float(idle)
    }

    func throwNow() {
        guard awaitingThrow, !holding else { return }
        autoThrowAt = engine.clock
    }

    func throwRound(roll: DiceRollView, auto: Bool, idle: Double) async {
        guard !closed else { return }
        if labelsVisible || engine.dice[.oa]?.alpha ?? 0 > 0.1 { await clearDice() }
        labelsVisible = false
        if roll.o.a2 != nil, !split { await splitBelly() }
        guard !closed else { return }
        if !awaitingThrow {
            for key in [LairEngine.DieKey.pa, .pd] {
                engine.dice[key]?.at = trayPoint(key) + LairPoint(0, 120)
                engine.dice[key]?.face = Int.random(in: 0..<6)
            }
            awaitingThrow = true
        }
        pendingRoll = roll
        if flicked {
            performThrow(roll)
        } else {
            autoThrowAt = holding ? nil : engine.clock + Float(auto ? 0.45 : idle)
        }
        guard !closed else { return }
        await withCheckedContinuation { roundWaiter = $0 }
    }

    /// The hand opens. Before the server has rolled, the dice rattle on.
    private func release() {
        guard awaitingThrow else { return }
        guard let roll = pendingRoll else {
            flicked = holding
            return
        }
        performThrow(roll)
    }

    private func performThrow(_ roll: DiceRollView) {
        pendingRoll = nil
        flicked = false
        autoThrowAt = nil
        awaitingThrow = false
        holding = false
        SFXManager.shared.play(.diceShake)
        SFXManager.shared.play(.acidHiss, level: 0.3)
        Task { [weak self] in
            await self?.flyIn(roll)
            guard let self else { return }
            self.labelsVisible = !self.closed
            self.roundWaiter?.resume()
            self.roundWaiter = nil
        }
    }

    private func flyIn(_ roll: DiceRollView) async {
        let belly = engine.onFigure(0.42)
        engine.figure.breath = 3
        engine.spray(at: belly, count: 14, speed: 260, radius: 5)
        var jobs: [(LairEngine.DieKey, Int, Float)] = [(.pa, roll.p.a, 0), (.pd, roll.p.d, 0.07), (.oa, roll.o.a, 0.12), (.od, roll.o.d, 0.21)]
        if let second = roll.o.a2 { jobs.append((.oa2, second, 0.3)) }
        await withTaskGroup(of: Void.self) { group in
            for (key, face, delay) in jobs {
                let hers = !Self.isMine(Self.slot(key))
                group.addTask { @MainActor [weak self] in
                    await self?.toss(key, face: face, from: hers ? belly : nil, delay: delay)
                }
            }
        }
        engine.figure.breath = 1.2
    }

    /// One die through the air and three hops to its place.
    private func toss(_ key: LairEngine.DieKey, face: Int, from: LairPoint?, delay: Float) async {
        if delay > 0 { await engine.wait(delay) }
        guard let die = engine.dice[key] else { return }
        let start = from ?? die.at
        let home = die.home
        let hers = from != nil
        let spin = SIMD3<Float>(Float.random(in: 9...13) * (Bool.random() ? 1 : -1), Float.random(in: 8...12), Float.random(in: -6...6))
        let drift = Float.random(in: -10...10)
        engine.dice[key]?.face = Self.clamp(face)
        engine.dice[key]?.alpha = 1
        engine.dice[key]?.flying = false
        let hops: [(from: Float, to: Float, height: Float)] = [(0, 0.42, 170), (0.42, 0.7, 58), (0.7, 0.87, 18)]
        var landed = 0
        await engine.tween(0.86) { [weak self] k in
            guard let self else { return }
            let g = LairEase.out(k)
            var at = start + (home - start) * g
            at.x += drift * (1 - g) * min(1, k * 6)
            var height: Float = 0
            for (i, hop) in hops.enumerated() {
                if k >= hop.from, k < hop.to {
                    let t = (k - hop.from) / (hop.to - hop.from)
                    height = hop.height * 4 * t * (1 - t)
                }
                if k >= hop.to, landed <= i {
                    landed = i + 1
                    self.knock([1, 0.6, 0.3][i], shake: [5, 2, 0][i])
                    if hers, i < 2 { self.engine.spray(at: at + LairPoint(0, 20), count: 9 - i * 4, speed: 240, radius: 4) }
                }
            }
            self.engine.dice[key]?.at = at
            self.engine.dice[key]?.height = height
            self.engine.dice[key]?.spin = spin * pow(1 - k, 1.7)
        }
        settle(key)
    }

    private func settle(_ key: LairEngine.DieKey) {
        guard var die = engine.dice[key] else { return }
        die.at = die.home
        die.height = 0
        die.spin = .zero
        die.scale = 1
        die.flying = false
        die.hovering = false
        engine.dice[key] = die
    }

    private func knock(_ level: Float, shake: Float) {
        SFXManager.shared.play(.diceHit, level: level)
        engine.shake = max(engine.shake, shake)
        if shake > 3 { HapticManager.light() }
    }

    private func clearDice() async {
        let start = engine.dice.mapValues { $0.alpha }
        await engine.tween(0.26) { [weak self] k in
            for (key, alpha) in start { self?.engine.dice[key]?.alpha = alpha * (1 - k) }
        }
        for key in LairEngine.DieKey.allCases { engine.dice[key]?.glow = 0 }
    }

    /// Half her blood is gone: the belly splits and a second die crawls out.
    private func splitBelly() async {
        split = true
        let belly = engine.onFigure(0.42)
        SFXManager.shared.play(.boneCrunch)
        SFXManager.shared.play(.creatureGrowl)
        HapticManager.heavy()
        engine.shake = 14
        engine.spray(at: belly, count: 40, speed: 480)
        engine.splat(at: belly, size: 48)
        engine.strays = 8
        burstOfMaggots(12, at: belly, speed: 380, life: 9...16)
        await engine.tween(1.1) { [weak self] k in
            self?.engine.figure.burn = SIMD3<Float>(0.5, 0.05, 0) * (1 - k)
            self?.engine.figure.stretch = 1 + 0.1 * sin(k * .pi)
        }
    }

    // MARK: - Focus

    func beginHop(_ slot: Slot) {
        guard let key = Self.key(slot) else { return }
        SFXManager.shared.play(.diceShake)
        engine.dice[key]?.hovering = true
        let from = engine.dice[key]?.height ?? 0
        Task { [weak self] in
            await self?.engine.tween(0.24, ease: LairEase.out) { k in
                guard self?.engine.dice[key]?.hovering == true else { return }
                self?.engine.dice[key]?.height = from + (95 - from) * k
            }
        }
    }

    func landHop(_ slot: Slot, face: Int) async {
        guard let key = Self.key(slot) else { return }
        // Up first, however fast the server was.
        await engine.wait(0.26)
        engine.dice[key]?.hovering = false
        engine.dice[key]?.face = Self.clamp(face)
        let turns = SIMD3<Float>(8, 7, 0)
        await engine.tween(0.34, ease: LairEase.linear) { [weak self] k in
            self?.engine.dice[key]?.height = 95 * (1 - k * k)
            self?.engine.dice[key]?.spin = turns * pow(1 - k, 1.5)
        }
        settle(key)
        knock(0.7, shake: 4)
    }

    func reroll(_ slot: Slot, face: Int) async {
        beginHop(slot)
        await landHop(slot, face: face)
    }

    func setFace(_ slot: Slot, face: Int) async {
        guard let key = Self.key(slot) else { return }
        // Already turned while the player was choosing: it only sets itself down.
        if engine.dice[key]?.face == Self.clamp(face) {
            await hop(key, height: 26, time: 0.22)
            knock(0.6, shake: 3)
            return
        }
        await turn(key, to: face)
    }

    /// Shows the face the player is about to pay for.
    func preview(_ slot: Slot, face: Int) {
        guard let key = Self.key(slot), labelsVisible, let die = engine.dice[key],
              die.face != Self.clamp(face), !die.hovering else { return }
        Task { [weak self] in await self?.turn(key, to: face) }
    }

    private func turn(_ key: LairEngine.DieKey, to face: Int) async {
        engine.dice[key]?.face = Self.clamp(face)
        await engine.tween(0.36) { [weak self] k in
            self?.engine.dice[key]?.spin = SIMD3<Float>(0, 2 * .pi * pow(1 - k, 2), 0)
            self?.engine.dice[key]?.height = 46 * 4 * k * (1 - k)
        }
        settle(key)
        knock(0.5, shake: 2)
    }

    private func hop(_ key: LairEngine.DieKey, height: Float, time: Float) async {
        await engine.tween(time) { [weak self] k in self?.engine.dice[key]?.height = height * 4 * k * (1 - k) }
        engine.dice[key]?.height = 0
    }

    func pulse(_ slot: Slot) {
        guard let key = Self.key(slot) else { return }
        Task { [weak self] in
            await self?.engine.tween(0.7) { k in
                self?.engine.dice[key]?.glow = k < 0.3 ? k / 0.3 * 0.8 : 0.8 * (1 - (k - 0.3) / 0.7)
            }
        }
    }

    // MARK: - The clash

    func hideLabels() { labelsVisible = false }

    /// Your strike goes for the zone on its face; hers comes at you.
    func aim(_ slot: Slot, fallback: CGPoint) -> CGPoint {
        let p: LairPoint
        if slot == .pa {
            switch DiceZone.of(face: engine.dice[.pa]?.face ?? 2) {
            case .head: p = engine.onFigure(0.83)
            case .chest: p = engine.onFigure(0.42)
            case .legs: p = engine.onFigure(0.12, side: 0.06)
            }
        } else {
            p = LairPoint(engine.size.x / 2 + Float.random(in: -30...30), engine.size.y * 0.5)
        }
        let at = CGPoint(x: CGFloat(p.x), y: CGFloat(p.y))
        hitPoints[slot == .pa ? .enemy : .player] = at
        return CGPoint(x: at.x + origin.x, y: at.y + origin.y)
    }

    private func local(_ window: CGPoint) -> LairPoint {
        LairPoint(Float(window.x - origin.x), Float(window.y - origin.y))
    }

    func raiseGuard(against attacker: Slot, to target: CGPoint) async {
        let mine = Self.isMine(attacker)
        let key: LairEngine.DieKey = mine ? .od : .pd
        guard let die = engine.dice[key] else { return }
        let start = die.at, end = local(target) + LairPoint(0, 32)
        let grown: Float = mine ? 1.3 : 1.9
        engine.dice[key]?.flying = true
        if !mine {
            SFXManager.shared.play(.creatureGrowl, level: 0.55)
            Task { [weak self] in await self?.lean(in: true) }
        }
        await engine.tween(0.28, ease: LairEase.out) { [weak self] k in
            self?.engine.dice[key]?.at = start + (end - start) * k
            self?.engine.dice[key]?.scale = 1 + (grown - 1) * k
        }
    }

    /// She comes at the player, or settles back.
    private func lean(in coming: Bool) async {
        let h0 = engine.figure.height, v0 = engine.figure.v
        let h1: Float = coming ? 0.6 : 0.5, v1: Float = coming ? 0.775 : 0.725
        await engine.tween(0.28, ease: LairEase.out) { [weak self] k in
            guard let self, !self.over else { return }
            self.engine.figure.height = h0 + (h1 - h0) * k
            self.engine.figure.v = v0 + (v1 - v0) * k
        }
    }

    /// No spirits here, so the die is never hidden.
    func throwStrike(from slot: Slot, to target: CGPoint, hidesDie: Bool) async {
        guard let key = Self.key(slot), let die = engine.dice[key] else { return }
        let mine = Self.isMine(slot)
        let start = die.at, end = local(target)
        await engine.tween(0.17, ease: LairEase.out) { [weak self] k in
            self?.engine.dice[key]?.height = 62 * k
            self?.engine.dice[key]?.scale = 1 + 0.27 * k
        }
        engine.dice[key]?.flying = true
        // Hers grows into the player's face.
        let last: Float = mine ? 0.95 : (key == .oa2 ? 2.8 : 2.4)
        let spin = mine ? SIMD3<Float>(-7, 9, 0) : SIMD3<Float>(8, -6, 0)
        await engine.tween(0.23, ease: LairEase.into) { [weak self] k in
            self?.engine.dice[key]?.at = start + (end - start) * k
            self?.engine.dice[key]?.height = 62 * (1 - k)
            self?.engine.dice[key]?.spin = spin * k
            self?.engine.dice[key]?.scale = 1.27 + (last - 1.27) * k
        }
    }

    func strikeStopped(at target: CGPoint) {
        let p = local(target)
        let mine = isOnFigure(p)
        engine.sparks(at: p, count: 18, color: mine ? SIMD3<Float>(1, 0.85, 0.63) : SIMD3<Float>(0.74, 0.85, 1))
        engine.shake = max(engine.shake, mine ? 9 : 13)
    }

    /// Whose blood: hers when the point is the one the player aimed at.
    private func isOnFigure(_ p: LairPoint) -> Bool {
        guard let aimed = hitPoints[.enemy] else { return false }
        return simd_distance(p, Self.point(aimed)) < 1
    }

    func bloodSpray(at target: CGPoint, crit: Bool) {
        let p = local(target)
        engine.spray(at: p, count: crit ? 46 : 26, speed: 520)
        engine.flash = crit ? 0.22 : 0.1
        if isOnFigure(p) {
            for _ in 0..<(crit ? 3 : 1) {
                engine.slash(at: p + LairPoint(Float.random(in: -20...20), Float.random(in: -20...20)))
            }
            engine.splat(at: p, size: crit ? 58 : 38)
            burstOfMaggots(crit ? 7 : 4, at: p, speed: 380, life: 5...10)
            Task { [weak self] in await self?.stagger() }
            knockAside(.od)
        } else {
            engine.wound = crit ? 1 : 0.8
            engine.splat(at: p + LairPoint(Float.random(in: -60...60), Float.random(in: -90...40)), size: crit ? 80 : 52)
            if crit {
                engine.splat(at: LairPoint(Float.random(in: 60...(engine.size.x - 60)), engine.size.y * Float.random(in: 0.2...0.7)), size: 70)
            }
            burstOfMaggots(4, at: p, speed: 300, life: 6...12)
            knockAside(.pd)
        }
    }

    /// The guard that didn't hold is thrown out of the way.
    private func knockAside(_ key: LairEngine.DieKey) {
        guard let die = engine.dice[key] else { return }
        let start = die.at, away = LairPoint(Bool.random() ? 90 : -90, 40)
        Task { [weak self] in
            await self?.engine.tween(0.08, ease: LairEase.out) { k in
                self?.engine.dice[key]?.at = start + away * k
                self?.engine.dice[key]?.spin = SIMD3<Float>(0, 0, away.x * 0.02 * k)
            }
        }
    }

    private func stagger() async {
        let side: Float = Bool.random() ? 0.05 : -0.05
        await engine.tween(0.26) { [weak self] k in
            guard let self, !self.over else { return }
            self.engine.figure.turn = side * (1 - k)
            self.engine.figure.burn = SIMD3<Float>(0.7, 0.06, 0) * (1 - k)
        }
    }

    func returnHome(attacker slot: Slot, from target: CGPoint) async {
        guard let striker = Self.key(slot) else { return }
        let mine = Self.isMine(slot)
        if !mine { Task { [weak self] in await self?.lean(in: false) } }
        let keys: [LairEngine.DieKey] = [striker, mine ? .od : .pd]
        let start = keys.compactMap { engine.dice[$0] }
        guard start.count == keys.count else { return }
        await engine.tween(0.3, ease: LairEase.out) { [weak self] k in
            for (key, was) in zip(keys, start) {
                guard var die = self?.engine.dice[key] else { continue }
                die.at = was.at + (was.home - was.at) * k
                die.height = 60 * 4 * k * (1 - k)
                die.scale = was.scale + (1 - was.scale) * k
                die.spin = was.spin * (1 - k)
                self?.engine.dice[key] = die
            }
        }
        for key in keys { settle(key) }
        knock(0.35, shake: 0)
    }

    /// Only without a target on screen; the lair always has one.
    func lunge(from slot: Slot, outcome: String) async {
        guard let key = Self.key(slot) else { return }
        await hop(key, height: 60, time: 0.4)
    }

    /// No board to scar here; a crit still knocks a tooth out of somebody.
    func boardHit(at target: CGPoint, element: DiceStrikeElement, crit: Bool) -> Int { crit ? 1 : 0 }

    func shake(_ amount: Float) { engine.shake = max(engine.shake, amount * 42) }

    // MARK: - The end

    /// She swells and bursts, or the dark closes over the player. The view holds
    /// this for `DiceBattleViewModel.finaleDuration` (4.4 s).
    func finish(won: Bool) async {
        guard !over else { return }
        over = true
        labelsVisible = false
        awaitingThrow = false
        engine.fire = nil
        Task { [weak self] in await self?.clearDice() }
        if won { await burst() } else { await swallow() }
    }

    private func burst() async {
        SFXManager.shared.play(.creatureGrowl)
        let h = engine.figure.height, v = engine.figure.v
        await engine.tween(1.7, ease: LairEase.into) { [weak self] k in
            guard let self else { return }
            var f = self.engine.figure
            f.height = h + (0.5 - h) * min(1, k * 4)
            f.v = v + (0.725 - v) * min(1, k * 4)
            f.breath = 3 + k * 7
            f.stretch = 1 + k * 0.22
            f.turn = sin(self.engine.clock * 40) * 0.02 * k
            f.burn = SIMD3<Float>(0.5, 0.1, 0) * k
            self.engine.figure = f
            self.engine.lamp.strength = 1 + k * 2
            self.engine.lamp.radius = 240 + k * 200
            self.engine.shake = max(self.engine.shake, k * 10)
            if Float.random(in: 0...1) < 0.2 { self.burstOfMaggots(1, at: self.engine.onFigure(0.42), speed: 320, life: 5...8) }
        }
        guard !closed else { return }
        let belly = engine.onFigure(0.42)
        SFXManager.shared.play(.finaleBurst)
        SFXManager.shared.play(.combatDeath)
        HapticManager.heavy()
        engine.figure.alpha = 0
        engine.lamp.strength = 0.4
        engine.flash = 0.4
        engine.shake = 30
        engine.spray(at: belly, count: 90, speed: 950, radius: 9)
        engine.spray(at: belly, count: 24, speed: 700, radius: 6, color: LairEngine.goo)
        engine.splat(at: belly, size: 150, life: 6)
        for _ in 0..<8 {
            engine.splat(at: LairPoint(Float.random(in: 20...(engine.size.x - 20)), engine.size.y * Float.random(in: 0.08...0.8)),
                         size: .random(in: 40...95), life: 6)
        }
        burstOfMaggots(26, at: belly, speed: 700, life: 4...9)
        await engine.wait(1.7)
        await engine.tween(0.7) { [weak self] k in self?.engine.dark = k }
    }

    private func swallow() async {
        SFXManager.shared.play(.creatureGrowl)
        engine.woundRest = 1
        let h = engine.figure.height, v = engine.figure.v
        await engine.tween(1.1, ease: LairEase.into) { [weak self] k in
            self?.engine.figure.height = h + (1.5 - h) * k
            self?.engine.figure.v = v + (1.35 - v) * k
            self?.engine.dark = max(0, k * 1.5 - 0.5)
            self?.shake(k / 3)
        }
        guard !closed else { return }
        SFXManager.shared.play(.boneCrunch)
        HapticManager.heavy()
        engine.dark = 1
    }

    // MARK: - Faces

    func prepareFaces(_ runeAssets: (Slot) -> [String?], look: (Slot) -> DiceLook) async {
        await paint(wanted(runeAssets, look))
    }

    func refreshFaces(_ runeAssets: (Slot) -> [String?], look: (Slot) -> DiceLook) {
        let keys = wanted(runeAssets, look)
        guard keys.contains(where: { artKeys[$0.key] != $0.value }) else { return }
        Task { [weak self] in await self?.paint(keys) }
    }

    private func wanted(_ runeAssets: (Slot) -> [String?], _ look: (Slot) -> DiceLook) -> [LairEngine.DieKey: LairDieArt.Key] {
        var out: [LairEngine.DieKey: LairDieArt.Key] = [:]
        for key in LairEngine.DieKey.allCases {
            let slot = Self.slot(key)
            let runes = runeAssets(slot)
            out[key] = LairDieArt.Key(kind: slot == .pd || slot == .od ? .guardDie : .attack,
                                      look: Self.isMine(slot) ? look(slot) : nil,
                                      runes: (0..<6).map { runes.indices.contains($0) ? runes[$0] : nil })
        }
        return out
    }

    private func paint(_ keys: [LairEngine.DieKey: LairDieArt.Key]) async {
        for (key, art) in keys where artKeys[key] != art {
            artKeys[key] = art
            let faces = await LairDieArt.faces(art)
            // A newer look may have been asked for meanwhile.
            guard artKeys[key] == art else { continue }
            engine.setDiceArt(key, faces)
        }
    }

    // MARK: - Small things

    private static func point(_ p: CGPoint) -> LairPoint { LairPoint(Float(p.x), Float(p.y)) }
    private static func clamp(_ face: Int) -> Int { max(0, min(5, face)) }
    private static func isMine(_ slot: Slot) -> Bool { slot == .pa || slot == .pd }

    private static func key(_ slot: Slot) -> LairEngine.DieKey? {
        switch slot {
        case .pa: .pa
        case .pd: .pd
        case .oa: .oa
        case .od: .od
        case .oa2: .oa2
        }
    }

    private static func slot(_ key: LairEngine.DieKey) -> Slot {
        switch key {
        case .pa: .pa
        case .pd: .pd
        case .oa: .oa
        case .od: .od
        case .oa2: .oa2
        }
    }
}

// MARK: - Faces of the lair's dice

/// The player's dice look as on the table; hers are flesh and rot (`lair-die-*`).
@MainActor
enum LairDieArt {
    struct Key: Hashable, Sendable {
        let kind: DiceKind
        /// The player's skin and emblems; nil = the guardian's own dice.
        let look: DiceLook?
        let runes: [String?]
    }

    static func faces(_ key: Key) async -> [CGImage] {
        if let look = key.look {
            return await DiceFaceArt.pictures((0..<6).map {
                DiceFaceArt.Face(kind: key.kind, serverFace: $0, runeAsset: key.runes[$0], look: look)
            })
        }
        return await Task.detached(priority: .userInitiated) {
            (0..<6).compactMap { hers(key.kind, face: $0, rune: key.runes[$0]) }
        }.value
    }

    private nonisolated static func hers(_ kind: DiceKind, face: Int, rune: String?) -> CGImage? {
        let side: CGFloat = 256
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = true
        let emblem: String
        switch DiceZone.of(face: face) {
        case .head: emblem = "lair-emblem-head"
        case .chest: emblem = "lair-emblem-chest"
        case .legs: emblem = "lair-emblem-legs"
        }
        return UIGraphicsImageRenderer(size: CGSize(width: side, height: side), format: format).image { ctx in
            let all = CGRect(x: 0, y: 0, width: side, height: side)
            UIColor(red: 0.2, green: 0.06, blue: 0.06, alpha: 1).setFill()
            ctx.fill(all)
            UIImage(named: kind == .attack ? "lair-die-attack" : "lair-die-guard")?.draw(in: all)
            ctx.cgContext.setShadow(offset: CGSize(width: 2, height: 5), blur: 6, color: UIColor.black.cgColor)
            let e = side * 0.64
            UIImage(named: emblem)?.draw(in: CGRect(x: (side - e) / 2, y: (side - e) / 2, width: e, height: e))
            if let rune {
                let w = side * 0.38, h = side * 0.42
                UIImage(named: rune)?.draw(in: CGRect(x: side - w - 3, y: side - h - 3, width: w, height: h))
            }
        }.cgImage
    }
}

// MARK: - The Metal view

struct LairMetalView: UIViewRepresentable {
    let scene: LairScene

    func makeCoordinator() -> Painter { Painter(scene: scene) }

    func makeUIView(context: Context) -> MTKView {
        let view = MTKView(frame: .zero, device: scene.device)
        view.colorPixelFormat = LairScene.pixelFormat
        view.framebufferOnly = true
        view.preferredFramesPerSecond = Int(GraphicsLoad.frameRate)
        // Two pixels a point: paintings don't gain from three, the GPU does.
        view.autoResizeDrawable = false
        view.isOpaque = true
        view.delegate = context.coordinator
        return view
    }

    func updateUIView(_ view: MTKView, context: Context) {}

    static func dismantleUIView(_ view: MTKView, coordinator: Painter) {
        view.isPaused = true
        view.delegate = nil
    }

    @MainActor
    final class Painter: NSObject, MTKViewDelegate {
        private let scene: LairScene
        private var last: CFTimeInterval?

        init(scene: LairScene) { self.scene = scene }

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
            guard scene.isStaged, let pass = view.currentRenderPassDescriptor, let drawable = view.currentDrawable else { return }
            scene.engine.draw(pass: pass, scale: Float(scale)) { $0.present(drawable) }
        }
    }
}
