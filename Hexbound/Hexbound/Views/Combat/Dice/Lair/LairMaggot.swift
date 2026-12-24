//
//  LairMaggot.swift
//  Hexbound
//
//  One maggot: the head crawls in pushes, the body follows its path, a wave of
//  muscle runs along it. It flees fire and bursts if held in it. Drawn by
//  `LairEngine` as a ribbon that bends the painting (`lair-maggot-1`, `-2`).
//

import CoreGraphics
import Foundation
import simd

struct LairMaggot {
    static let joints = 11

    var spine: [SIMD2<Float>]
    let girth: Float
    let length: Float
    /// The lamprey-mouthed one.
    let mutant: Bool
    var heading: Float
    var wave: Float
    var velocity: SIMD2<Float>
    /// Seconds left in the air.
    var airborne: Float
    var life: Float
    /// 0…1: how cooked it is.
    var heat: Float = 0
    var trail: [SIMD2<Float>] = []
    private var trailClock: Float = 0
    private let tumble: Float
    private let pace: Float

    var head: SIMD2<Float> { spine[0] }
    var middle: SIMD2<Float> { spine[Self.joints / 2] }

    init(at p: SIMD2<Float>, girth: Float, mutant: Bool, heading: Float,
         velocity: SIMD2<Float> = .zero, airborne: Float = 0, life: Float = .infinity) {
        self.girth = girth
        self.mutant = mutant
        self.heading = heading
        self.velocity = velocity
        self.airborne = airborne
        self.life = life
        length = girth * Float.random(in: 5.6...7)
        wave = Float.random(in: 0...(2 * .pi))
        tumble = Float.random(in: -9...9)
        pace = Float.random(in: 0.8...1.1)
        let back = SIMD2<Float>(cos(heading), sin(heading)) * (length / Float(Self.joints))
        spine = (0..<Self.joints).map { p - back * Float($0) }
    }

    /// What it can sense this frame.
    struct World {
        var size: SIMD2<Float>
        /// The flame, when one is held over the scene.
        var fire: SIMD2<Float>?
        /// Resting dice (centre, half-width): it keeps off them, their faces are read.
        var dice: [SIMD3<Float>]
        /// It stays above the words and buttons.
        var floor: Float
        var clock: Float
    }

    enum Outcome { case alive, landed, burst, gone }

    mutating func step(_ dt: Float, in world: World) -> Outcome {
        life -= dt
        guard life > 0 else { return .gone }
        let gap = length / Float(Self.joints - 1)

        if airborne > 0 {
            airborne -= dt
            wave += dt * 24
            velocity.y += 620 * dt
            heading += tumble * dt
            curl(around: middle + velocity * dt, gap: gap)
            guard airborne <= 0 else { return .alive }
            let d = spine[0] - spine[2]
            heading = atan2(d.y, d.x)
            return .landed
        }

        var head = spine[0]
        var flees = false
        var want = heading + sin(world.clock * 0.7 + tumble) * 0.5
        if let fire = world.fire {
            let away = head - fire
            flees = simd_length(away) < 100 + girth * 2
            if flees { want = atan2(away.y, away.x) }
            let nearest = spine.map { simd_distance($0, fire) }.min() ?? .infinity
            heat = nearest < 40 + girth ? heat + dt * (mutant ? 0.8 : 1.5) : max(0, heat - dt * 0.5)
        } else {
            heat = max(0, heat - dt * 0.5)
        }
        if heat >= 1 { return .burst }

        wave += dt * (flees || heat > 0.1 ? 21 : 6.5) * pace
        let push = pow(max(0, sin(wave)), 1.5)
        var speed = (flees ? 120 : 17) * push + 1.5
        var turn: Float = flees ? 7 : 2.6
        if !flees {
            if let die = world.dice.first(where: { abs(head.x - $0.x) < $0.z * 1.6 && abs(head.y - $0.y) < $0.z * 1.7 }) {
                want = atan2(head.y - die.y, head.x - die.x)
                speed *= 2.6
                turn = 7
            } else if head.y > world.floor, head.x > 24, head.x < world.size.x - 24 {
                want = -.pi / 2
            }
        }
        let delta = remainder(want - heading, 2 * .pi)
        heading += max(-1, min(1, delta)) * dt * turn
        head += SIMD2(cos(heading), sin(heading)) * speed * dt
        if heat > 0.1 {
            head += SIMD2(Float.random(in: -1...1), Float.random(in: -1...1)) * heat * 2.4
        }
        spine[0] = head

        for i in 1..<Self.joints {
            let p = spine[i - 1]
            let d = spine[i] - p
            let l = max(simd_length(d), 0.001)
            let squeeze = 1 - 0.26 * max(0, sin(wave - Float(i) * 0.55))
            spine[i] = p + d / l * gap * squeeze
        }
        for i in 1..<(Self.joints - 1) {
            spine[i] = simd_mix(spine[i], (spine[i - 1] + spine[i + 1]) / 2, SIMD2(repeating: 0.12))
        }

        trailClock += dt
        if trailClock > 0.22 {
            trailClock = 0
            trail.insert(spine[Self.joints - 2], at: 0)
            if trail.count > 16 { trail.removeLast() }
        }
        let out: Float = 80
        if head.x < -out || head.y < -out || head.x > world.size.x + out || head.y > world.size.y + out { return .gone }
        return .alive
    }

    /// In the air it bends round its middle.
    private mutating func curl(around centre: SIMD2<Float>, gap: Float) {
        let mid = Self.joints / 2
        let bend = sin(wave) * 0.34
        spine[mid] = centre
        for side in [-1, 1] {
            var p = centre
            var a = heading + (side > 0 ? .pi : 0)
            for i in 1...mid {
                a += bend * Float(side)
                p += SIMD2(cos(a), sin(a)) * gap
                spine[mid + i * side] = p
            }
        }
    }

    // MARK: - Shape

    private static let slices = 18

    /// The body as a ribbon, head to tail; the painting runs tail to head.
    func body(offset: SIMD2<Float> = .zero) -> LairRibbon {
        var points: [SIMD2<Float>] = []
        var joints: [Float] = []
        let last = Float(Self.joints - 1)
        for i in 0..<Self.slices {
            let f = Float(i) / Float(Self.slices - 1) * last
            let j = min(Self.joints - 2, Int(f))
            let k = f - Float(j)
            let a = spine[max(0, j - 1)], b = spine[j], c = spine[j + 1], d = spine[min(Self.joints - 1, j + 2)]
            let k2 = k * k, k3 = k2 * k
            // Catmull-Rom, one term at a time: the whole formula is too much for the type checker.
            var p = b * 2
            p += (c - a) * k
            p += (a * 2 - b * 5 + c * 4 - d) * k2
            p += (b * 3 - a - c * 3 + d) * k3
            points.append(p * 0.5 + offset)
            joints.append(f)
        }
        points[0] += (points[0] - points[1]) * 0.6
        let n = points.count
        points[n - 1] += (points[n - 1] - points[n - 2]) * 0.6
        let shrink = 1 - heat * 0.18
        let widths = joints.map { girth * 1.12 * (1 + 0.17 * sin(wave - $0 * 0.55 + 1.6)) * shrink }
        let us = (0..<n).map { 1 - Float($0) / Float(n - 1) }
        let char = 1 - heat * 0.62
        return LairRibbon(points: points, widths: widths, us: us, shade: char)
    }

    /// The slime it leaves.
    var slime: LairRibbon? {
        guard trail.count > 2, airborne <= 0 else { return nil }
        let points = [spine[Self.joints - 2]] + trail
        let widths = points.indices.map { girth * 0.75 * max(0, 1 - Float($0) / 19) }
        return LairRibbon(points: points, widths: widths, us: points.map { _ in 0.5 }, shade: 1)
    }
}

/// A strip of picture laid along a curve.
struct LairRibbon {
    var points: [SIMD2<Float>]
    var widths: [Float]
    var us: [Float]
    var shade: Float
}
