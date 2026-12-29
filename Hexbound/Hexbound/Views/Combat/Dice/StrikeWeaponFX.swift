//
//  StrikeWeaponFX.swift
//  Hexbound
//
//  What a fighter strikes with (Art, 2026-12-29: "a plate that says what he hits with,
//  and the real weapon he wears; a staff if it is a staff, and the mage may shoot magic
//  out of his portrait"). The weapon comes out over the striker's portrait with its name
//  on a ribbon, swings with the strike die and goes. Code only: the art is the item's own.
//

import SwiftUI

/// The weapon over the striker's portrait, for one blow.
struct StrikeWeapon: Equatable, Identifiable {
    let id = UUID()
    let side: DuelSide
    let piece: FighterWorn.Piece
    /// A mage holds it up and casts; everyone else swings.
    let isMagic: Bool
    let element: DiceStrikeElement
    var swings = false
    var leaves = false
}

/// A mage's blow in the air, window coordinates.
struct StrikeBolt: Equatable, Identifiable {
    let id = UUID()
    let from: CGPoint
    let to: CGPoint
    let element: DiceStrikeElement
}

extension DiceStrikeElement {
    /// The light of a mage's bolt; a plain blow is raw magic.
    var boltColor: Color {
        switch self {
        case .blood: return DarkFantasyTheme.purple
        case .fire: return DarkFantasyTheme.diceSplatHot
        case .ice: return DarkFantasyTheme.cyan
        case .poison: return DarkFantasyTheme.success
        case .bolt: return DarkFantasyTheme.goldBright
        }
    }
}

/// Which way a weapon points in its own picture, degrees clockwise from straight up.
/// Nearly all lie on the diagonal, the grip at the lower left. The rest are here: without
/// it they would strike with the handle. A new weapon drawn another way joins the list.
enum WeaponTip {
    static func angle(_ imageKey: String?) -> Double { imageKey.flatMap { odd[$0] } ?? 45 }

    private static let odd: [String: Double] = [
        // Crossed pairs: blades up, blades down.
        "wpn_eclipse_fangs": 0, "wpn_gutter_kisses": 0, "wpn_quiet_pair": 0,
        "wpn_nightreapers": 180, "wpn_widowmakers": 180,
        "brood-nobody-weapon": 180, "brood-rotshade-weapon": 180, "brood-silent-snow-weapon": 180,
        // One blade, hanging from its grip.
        "wpn_venom_fang": 225, "brood-black-sun-weapon": 225, "wpn_shadow_knife": 135,
    ]
}

struct StrikeWeaponView: View {
    let weapon: StrikeWeapon
    /// Portrait width.
    let width: CGFloat

    @State private var isOut = false

    private var isMine: Bool { weapon.side == .player }

    /// Drawn back, the weapon lies across the portrait, its point still on the screen; the
    /// swing ends with the point at the enemy: up from your corner, down from theirs. A
    /// mage's staff stands upright and leans to the enemy as it casts.
    private var angle: Double {
        if weapon.isMagic { return weapon.swings ? (isMine ? -32 : -58) : -45 }
        let back: Double = isMine ? -65 : 115
        return (weapon.swings ? back + 80 : back) - WeaponTip.angle(weapon.piece.imageKey)
    }

    var body: some View {
        ItemImageView(imageKey: weapon.piece.imageKey, imageUrl: weapon.piece.imageUrl)
            .frame(width: width * 1.15, height: width * 1.15)
            .shadow(color: glow, radius: weapon.swings ? 12 : 6)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 5, y: 4)
            .rotationEffect(.degrees(angle), anchor: .center)
            .animation(weapon.swings ? .easeIn(duration: MotionConstants.strikeWindup + MotionConstants.strikeFlight * 0.6) : nil,
                       value: weapon.swings)
            .overlay(alignment: .leading) { plate }
            .offset(y: isOut ? 0 : (isMine ? 22 : -22))
            .opacity(isOut && !weapon.leaves ? 1 : 0)
            .animation(.easeOut(duration: MotionConstants.instant), value: isOut)
            .animation(.easeOut(duration: MotionConstants.fast), value: weapon.leaves)
            .onAppear { isOut = true }
    }

    private var glow: Color {
        weapon.isMagic ? weapon.element.boltColor : (weapon.piece.rarity ?? .common).color.opacity(0.8)
    }

    /// Its name, on the side of the table: off your HP bar and off theirs. In the ribbon's
    /// own bone: rarity blue and violet drown in the iron. The weapon's light says the rarity.
    private var plate: some View {
        DiceForgedRibbon(text: weapon.piece.name)
            .offset(y: width * (isMine ? -0.92 : 0.92))
    }
}

/// The bolt: a hot core in a halo, a tail that thins out, sparks that fall behind. It
/// arrives with the strike die.
struct StrikeBoltLayer: View {
    let bolt: StrikeBolt

    @State private var origin: CGPoint = .zero
    @State private var start = Date()

    var body: some View {
        TimelineView(.animation) { timeline in
            Canvas { context, _ in
                draw(timeline.date.timeIntervalSince(start), in: context)
            }
        }
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(_ t: Double, in context: GraphicsContext) {
        var light = context
        light.translateBy(x: -origin.x, y: -origin.y)
        light.blendMode = .plusLighter
        let color = bolt.element.boltColor, core = DarkFantasyTheme.forgedGlowCore

        // It gathers in the portrait while the staff leans…
        let charge = min(1, t / MotionConstants.strikeWindup)
        if t < MotionConstants.strikeWindup {
            orb(at: bolt.from, radius: 34 * CGFloat(charge), color: color, core: core, in: light)
            return
        }
        // …and flies.
        let k = min(1, (t - MotionConstants.strikeWindup) / MotionConstants.strikeFlight)
        for i in stride(from: 16, through: 1, by: -1) {
            let back = k - Double(i) * 0.028
            guard back > 0 else { continue }
            let fade = 1 - Double(i) / 17
            var tail = light
            tail.opacity = fade * 0.55
            orb(at: point(back), radius: 26 * CGFloat(fade) + 4, color: color, core: color, in: tail)
        }
        for i in 0..<14 {
            let born = Double(i) / 14
            guard born < k else { continue }
            let age = (k - born) * MotionConstants.strikeFlight
            let from = point(born)
            let angle = Double(i) * 2.4
            let reach = CGFloat(age * 120)
            let spark = CGPoint(x: from.x + CGFloat(Foundation.cos(angle)) * reach,
                                y: from.y + CGFloat(Foundation.sin(angle)) * reach + CGFloat(age * age * 260))
            var glint = light
            glint.opacity = max(0, 1 - age / 0.4)
            glint.fill(Path(ellipseIn: CGRect(x: spark.x - 2, y: spark.y - 2, width: 4, height: 4)),
                       with: .color(i.isMultiple(of: 2) ? core : color))
        }
        orb(at: point(k), radius: 36, color: color, core: core, in: light)
    }

    private func orb(at p: CGPoint, radius r: CGFloat, color: Color, core: Color, in context: GraphicsContext) {
        guard r > 0.5 else { return }
        context.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                     with: .radialGradient(Gradient(colors: [core, color.opacity(0.8), color.opacity(0)]),
                                           center: p, startRadius: 0, endRadius: r))
    }

    /// Bowed over the middle of the table, off the column the portraits stand in.
    private func point(_ way: Double) -> CGPoint {
        let k = CGFloat(way * way * (3 - 2 * way))
        let rest = 1 - k
        let bend = CGPoint(x: (bolt.from.x + bolt.to.x) / 2 + abs(bolt.to.y - bolt.from.y) * 0.35,
                           y: (bolt.from.y + bolt.to.y) / 2)
        return CGPoint(x: rest * rest * bolt.from.x + 2 * rest * k * bend.x + k * k * bolt.to.x,
                       y: rest * rest * bolt.from.y + 2 * rest * k * bend.y + k * k * bolt.to.y)
    }
}
