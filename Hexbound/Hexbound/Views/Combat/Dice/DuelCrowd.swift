//
//  DuelCrowd.swift
//  Hexbound
//
//  The stands at the end of an arena duel (Art, 2026-12-23: monsters and
//  spectators pop up behind; you win, they rejoice; you lose, they go "ugh").
//  Three rows of the arena's regulars peek over the lower edge while the card
//  cracks, duck from the blast, then jump up: cheering,
//  or booing. When the fire dies down they press closer. Behind a felled boss
//  only, up to the horn of the victory emblem (2026-12-26): what they threw went
//  with it.
//
//  Art: `DuelCrowd/crowd-<who>-cheer` and `-boo` (the same eight, drawn twice),
//  cut by scripts/duel_crowd_assets.py; prompts in DUEL_STAGE_PROMPTS.md.
//

import SwiftUI
import UIKit

/// One spectator's place in the stands.
private struct CrowdSeat {
    let row: Int
    /// Share of the screen's width.
    let x: CGFloat
    let who: String
    let flipped: Bool
}

private enum Stands {
    /// Size, height of the feet over the screen's edge, how dark: back to front.
    static let rows: [(size: CGFloat, lift: CGFloat, dark: CGFloat)] = [(0.66, 118, 0.50), (0.82, 58, 0.27), (1, -10, 0)]
    static let seats: [CrowdSeat] = [
        .init(row: 0, x: 0.06, who: "dwarf", flipped: true),
        .init(row: 0, x: 0.27, who: "imp", flipped: false),
        .init(row: 0, x: 0.48, who: "skeleton", flipped: true),
        .init(row: 0, x: 0.70, who: "ratman", flipped: true),
        .init(row: 0, x: 0.93, who: "goblin", flipped: false),
        .init(row: 1, x: 0.15, who: "orc", flipped: false),
        .init(row: 1, x: 0.385, who: "hag", flipped: true),
        .init(row: 1, x: 0.625, who: "dwarf", flipped: false),
        .init(row: 1, x: 0.87, who: "imp", flipped: true),
        .init(row: 2, x: 0.02, who: "ratman", flipped: false),
        .init(row: 2, x: 0.27, who: "cyclops", flipped: false),
        .init(row: 2, x: 0.54, who: "goblin", flipped: true),
        .init(row: 2, x: 0.78, who: "skeleton", flipped: false),
        .init(row: 2, x: 1.0, who: "orc", flipped: true),
    ]
    /// Everyone jumps to his own beat.
    static let moods: [(phase: Double, tempo: Double, delay: Double)] = {
        var r = ShatterRNG(seed: "crowd")
        return seats.map { _ in (r.next() * 6.283, 0.85 + 0.35 * r.next(), r.next() * 0.22) }
    }()

    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    static func spring(_ x: Double) -> Double { 1 + 2.4 * pow(x - 1, 3) + 1.4 * pow(x - 1, 2) }
}

/// The crowd, under the fire.
struct DuelCrowd: View {
    let won: Bool
    /// Seconds since the finale began, and since the burst (negative before it).
    let t: Double
    let r: Double

    /// Drawn once per row, darkened for its distance: "goblin-boo-0".
    @State private var art: [String: UIImage] = [:]

    /// They change their faces behind the parapet, while they duck.
    private static let turn = 0.12

    var body: some View {
        Canvas { ctx, size in
            guard !art.isEmpty else { return }
            let shade = Path(CGRect(x: 0, y: size.height - 330, width: size.width, height: 330))
            ctx.fill(shade, with: .linearGradient(
                Gradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.9 * Stands.clamp((t - 0.2) / 0.4))]),
                startPoint: CGPoint(x: 0, y: size.height - 330), endPoint: CGPoint(x: 0, y: size.height - 60)))
            for index in Stands.seats.indices { draw(index, ctx, size) }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task {
            let win = won
            art = await Task.detached(priority: .userInitiated) { Self.prepare(won: win) }.value
        }
    }

    private func draw(_ index: Int, _ ctx: GraphicsContext, _ size: CGSize) {
        let seat = Stands.seats[index], mood = Stands.moods[index], row = Stands.rows[seat.row]
        let reacting = r > Self.turn
        let booing = reacting && !won
        guard let image = art["\(seat.who)-\(booing ? "boo" : "cheer")-\(seat.row)"] else { return }

        // After the fire they press closer to the stage.
        let near = 1 - pow(1 - Stands.clamp((r - 0.75) / 0.8), 3)
        let scale = row.size * CGFloat(1 + 0.38 * near)
        let x = size.width * (0.5 + (seat.x - 0.5) * CGFloat(1 + 0.1 * near))

        // Up over the edge, down from the blast, up again.
        let peek = Stands.spring(Stands.clamp((t - 0.22 - mood.delay - 0.05 * Double(seat.row)) / 0.4))
        let shown = peek * (reacting ? 1 : 0.62)
        let duck = r < 0 ? 0 : Stands.clamp(r / 0.07) * (1 - Stands.spring(Stands.clamp((r - 0.30 - mood.delay) / 0.38)))
        var y = size.height - row.lift * CGFloat(1 + 0.38 * near) + CGFloat((1 - shown) * 170 + duck * 120) * scale

        var dx: CGFloat = 0
        var lean = 0.0
        let life = reacting ? Stands.clamp((r - 0.5 - mood.delay) / 0.3) : 0.25
        if booing {
            let a = t * mood.tempo * 4.6 + mood.phase
            dx = CGFloat(sin(a) * 5 * life)
            lean = sin(a + 0.6) * 0.045 * life
            y -= CGFloat(max(0, sin(a * 0.5)) * 5 * life)
        } else {
            let a = t * mood.tempo * 7.4 + mood.phase
            y -= CGFloat(abs(sin(a)) * 20 * life) * scale
            lean = sin(a * 0.5) * 0.075 * life
        }
        if r >= 0 { dx += CGFloat(sin(r * 91 + Double(index)) * 6.5 * exp(-r * 5)) }

        var c = ctx
        c.translateBy(x: x + dx, y: y)
        c.rotate(by: .radians(lean))
        if seat.flipped { c.scaleBy(x: -1, y: 1) }
        let w = image.size.width * scale, h = image.size.height * scale
        c.draw(Image(uiImage: image), in: CGRect(x: -w / 2, y: -h, width: w, height: h))
    }

    /// Dark is painted into the pictures: a filter per head per frame is dear.
    private nonisolated static func prepare(won: Bool) -> [String: UIImage] {
        var out: [String: UIImage] = [:]
        let night = UIColor(DarkFantasyTheme.bgAbyss)
        for seat in Stands.seats {
            for state in won ? ["cheer"] : ["cheer", "boo"] {
                let key = "\(seat.who)-\(state)-\(seat.row)"
                guard out[key] == nil, let image = UIImage(named: "crowd-\(seat.who)-\(state)") else { continue }
                let dark = Stands.rows[seat.row].dark
                out[key] = UIGraphicsImageRenderer(size: image.size).image { ctx in
                    image.draw(at: .zero)
                    guard dark > 0 else { return }
                    ctx.cgContext.setBlendMode(.sourceAtop)
                    ctx.cgContext.setFillColor(night.withAlphaComponent(dark).cgColor)
                    ctx.cgContext.fill(CGRect(origin: .zero, size: image.size))
                }
            }
        }
        return out
    }
}
