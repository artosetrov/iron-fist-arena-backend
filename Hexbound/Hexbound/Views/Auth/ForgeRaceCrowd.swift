import SwiftUI
import UIKit

// MARK: - Race crowd

/// The chosen race around the hero card on the Origin step (2026-12-24, Art:
/// "other heroes of this race, of both sexes, should stick out from under the
/// card, around it on every side … with parallax on different layers when you
/// switch races"). Prototype: artifact "Hexbound: раса вокруг карточки".
///
/// Six bundled looks per race, three men and three women, on three layers: two
/// far ones over the card's top corners, two at its sides, two large ones at the
/// bottom. All portraits share the avatar grid (`scripts/avatar_grid.py`), so a
/// spot is given by where the eyes land. The ones on the right are mirrored to
/// face the card.
///
/// Changing the race sweeps the old crowd out and the new one in from the side of
/// the chosen tile: each layer has its own distance and its own spring, the near
/// one travels furthest and settles last (`ForgeRaceMove`). A swipe on the card
/// drags the same move under the finger.
struct ForgeRaceCrowdView: View {
    let origin: CharacterOrigin
    let gender: CharacterGender
    /// The hero card in this view's own coordinates.
    let card: CGRect
    /// The race change under way, `nil` at rest.
    let move: ForgeRaceMove?
    /// Horizontal drag of the card, 0 when no finger is on it.
    let drag: CGFloat
    /// Reduce Motion, off screen or the app inactive.
    let still: Bool
    let paused: Bool

    /// Decoded, sized and shaded portraits by skin key. Lives with the view: the
    /// ceremony starts without them.
    @State private var portraits: [String: UIImage] = [:]
    @State private var arrivedAt: Date?

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let begun = arrivedAt
            let moving = move != nil || drag != 0
            TimelineView(.animation(minimumInterval: moving ? nil : 1.0 / 30.0, paused: paused || still)) { timeline in
                ZStack(alignment: .topLeading) {
                    if begun != nil, !card.isEmpty {
                        crowd(size: size, now: timeline.date, begun: begun ?? timeline.date)
                    }
                }
                .frame(width: size.width, height: size.height, alignment: .topLeading)
            }
            .mask(alignment: .top) { fade(size: size) }
        }
        // Positions are functions of the clock: the backdrop's cross-fade must
        // not animate them a second time.
        .transaction { $0.animation = nil }
        .task { await load() }
    }

    // MARK: Heroes

    @ViewBuilder
    private func crowd(size: CGSize, now: Date, begun: Date) -> some View {
        let t: Double = still ? 0 : now.timeIntervalSinceReferenceDate
        let entrance: Double = still ? 1 : ForgeRaceMove.spring(now.timeIntervalSince(begun), stiffness: 60)
        ForEach(shownRaces, id: \.self) { race in
            ForEach(ForgeCrowdSpot.all) { spot in
                let key = ForgeCrowdCast.keys(for: race)[spot.id]
                if let portrait = portraits[key] {
                    hero(portrait, key: key, spot: spot, race: race, size: size, t: t, now: now, entrance: entrance)
                }
            }
        }
    }

    private func hero(_ portrait: UIImage, key: String, spot: ForgeCrowdSpot, race: CharacterOrigin,
                      size: CGSize, t: Double, now: Date, entrance: Double) -> some View {
        let place = placement(of: race, layer: spot.layer, now: now)
        // The card shrinks on short phones; the crowd keeps closer to the screen's scale.
        let unit: CGFloat = max(card.width / 256, size.width / 440 * 0.92)
        let side: CGFloat = spot.side * unit
        let depth = CGFloat(spot.layer.rawValue)
        let eyeX: CGFloat = card.midX + spot.dx * unit
        let eyeY: CGFloat = card.minY + spot.fy * card.height
        let phase = Double(spot.id) * 1.7
        let sway: CGFloat = still ? 0 : CGFloat(sin(t / 2.6)) * spot.layer.sway
        let bob: CGFloat = still ? 0 : CGFloat(sin(t / 1.1 + phase)) * (1 + depth * 0.7)
        // On arrival they step out from behind the card.
        let tuck: CGFloat = CGFloat(1 - entrance) * -spot.dx * 0.55 * unit
        let x: CGFloat = eyeX + place.x * spot.layer.travel * unit + tuck - sway
        let y: CGFloat = eyeY + side * (0.5 - ForgeCrowdSpot.eyeLine) + bob + abs(place.x) * 14 * depth
        let isChosenGender = key.contains(gender == .female ? "_f_" : "_m_")

        return Image(uiImage: portrait)
            .resizable()
            .interpolation(.medium)
            .frame(width: side, height: side)
            .scaleEffect(x: spot.facesLeft ? -1 : 1, y: 1)
            .brightness(isChosenGender ? 0 : -0.1)
            .animation(MotionConstants.smooth, value: isChosenGender)
            .scaleEffect(1 + 0.1 * depth * abs(place.x))
            .opacity(place.opacity * min(1, max(0, entrance * 2)))
            .position(x: x, y: y)
            .zIndex(Double(spot.layer.rawValue))
    }

    // MARK: Where a race stands

    private var shownRaces: [CharacterOrigin] {
        if drag != 0, move == nil { return [origin, ForgeRaceMove.neighbour(of: origin, drag: drag)] }
        if let move { return [move.from, move.to] }
        return [origin]
    }

    /// `x` in layer travels (−1 … 1), 0 at rest.
    private func placement(of race: CharacterOrigin, layer: ForgeCrowdLayer, now: Date) -> (x: CGFloat, opacity: Double) {
        let from: CharacterOrigin
        let direction: CGFloat
        let q: Double
        if let move {
            guard !still else { return race == origin ? (0, 1) : (0, 0) }
            from = move.from
            direction = move.direction
            q = move.progress(at: now, stiffness: layer.stiffness)
        } else if drag != 0 {
            from = origin
            direction = drag < 0 ? 1 : -1
            q = ForgeRaceMove.progress(drag: drag)
        } else {
            return (0, race == origin ? 1 : 0)
        }
        if race == from {
            return (-direction * CGFloat(q), min(1, max(0, (1 - q) / 0.45)))
        }
        return (direction * CGFloat(1 - q), min(1, max(0, q / 0.28)))
    }

    // MARK: Edges

    /// Clear under the top bar and before the medals that hang on the card's
    /// lower rail (`ForgeMedalRow`): they and the tiles stand on the open scene.
    private func fade(size: CGSize) -> some View {
        let h = max(1, size.height)
        let top = min(1, max(0, card.minY - 107) / h)
        let bottom = max(top, min(1, (card.maxY + 18) / h))
        let lit = min(bottom, top + 70 / h)
        return LinearGradient(stops: [
            .init(color: .clear, location: top),
            .init(color: .black, location: lit),
            .init(color: .black, location: max(lit, min(bottom, (card.maxY - 96) / h))),
            .init(color: .clear, location: bottom),
        ], startPoint: .top, endPoint: .bottom)
    }

    // MARK: Portraits

    /// The chosen race first, then the rest one by one, off the main thread: a
    /// 768 px portrait decoded at the moment of the switch would drop frames.
    @MainActor
    private func load() async {
        let first = origin
        let races = [first] + CharacterOrigin.allCases.filter { $0 != first }
        for race in races {
            let keys = ForgeCrowdCast.keys(for: race)
            let ready: [String: UIImage] = await Task.detached(priority: race == first ? .userInitiated : .utility) {
                var result: [String: UIImage] = [:]
                for spot in ForgeCrowdSpot.all {
                    let key = keys[spot.id]
                    result[key] = ForgeCrowdCast.shaded(key, layer: spot.layer)
                }
                return result
            }.value
            guard !Task.isCancelled else { return }
            portraits.merge(ready) { _, new in new }
            if arrivedAt == nil { arrivedAt = Date() }
        }
    }
}

// MARK: - Move

/// One change of race: who leaves, who comes and from which side.
struct ForgeRaceMove: Equatable {
    let from: CharacterOrigin
    let to: CharacterOrigin
    /// +1: the new race comes from the right.
    let direction: CGFloat
    /// Where the finger left the move, 0 for a tap.
    let start: Double
    /// 1 completes the change, 0 puts the old race back.
    let goal: Double
    let at: Date

    /// Drag, in points, that covers a whole move.
    static let dragSpan: CGFloat = 300
    /// After this every layer has settled.
    static let duration: Double = 1.5

    func progress(at now: Date, stiffness: Double) -> Double {
        let s = Self.spring(now.timeIntervalSince(at), stiffness: stiffness)
        return start + (goal - start) * s
    }

    static func progress(drag: CGFloat) -> Double {
        min(1, Double(abs(drag) / dragSpan))
    }

    /// Unit step of a slightly underdamped spring: 0 → 1 with a small overshoot.
    static func spring(_ t: Double, stiffness: Double) -> Double {
        guard t > 0 else { return 0 }
        let zeta = 0.75
        let w = stiffness.squareRoot()
        let wd = w * (1 - zeta * zeta).squareRoot()
        let decay = exp(-zeta * w * t)
        let ring = cos(wd * t) + zeta * w / wd * sin(wd * t)
        return 1 - decay * ring
    }

    /// The race a swipe leads to: left for the next one, right for the previous, in a ring.
    static func neighbour(of origin: CharacterOrigin, drag: CGFloat) -> CharacterOrigin {
        let all = CharacterOrigin.allCases
        let index = all.firstIndex(of: origin) ?? 0
        let step = drag < 0 ? 1 : -1
        return all[(index + step + all.count) % all.count]
    }

    static func direction(from: CharacterOrigin, to: CharacterOrigin) -> CGFloat {
        let all = CharacterOrigin.allCases
        return (all.firstIndex(of: to) ?? 0) >= (all.firstIndex(of: from) ?? 0) ? 1 : -1
    }
}

// MARK: - Spots

enum ForgeCrowdLayer: Int {
    case far, mid, near

    /// Points a layer crosses in one change, on a 440 pt phone.
    var travel: CGFloat {
        switch self {
        case .far: 230
        case .mid: 350
        case .near: 520
        }
    }

    var stiffness: Double {
        switch self {
        case .far: 120
        case .mid: 92
        case .near: 70
        }
    }

    var sway: CGFloat {
        switch self {
        case .far: 1.5
        case .mid: 3
        case .near: 5.5
        }
    }

    /// How much of the abyss lies over the portrait.
    var shade: CGFloat {
        switch self {
        case .far: 0.5
        case .mid: 0.26
        case .near: 0.04
        }
    }

    /// Pixels kept of the master: what the layer covers on a 3x phone, less for the
    /// far one, which stands in the shade.
    var pixels: CGFloat {
        switch self {
        case .far: 512
        case .mid: 768
        case .near: 1024
        }
    }
}

struct ForgeCrowdSpot: Identifiable {
    /// Also the hero's place in `ForgeCrowdCast.keys(for:)`.
    let id: Int
    /// Eyes, from the card's centre line, in points of a 256 pt card.
    let dx: CGFloat
    /// Eyes, as a fraction of the card's height from its top.
    let fy: CGFloat
    /// The portrait's side, same points.
    let side: CGFloat
    let layer: ForgeCrowdLayer

    var facesLeft: Bool { dx > 0 }

    /// The avatar grid's eye line.
    static let eyeLine: CGFloat = 0.375

    static let all: [ForgeCrowdSpot] = [
        ForgeCrowdSpot(id: 0, dx: -116, fy: 0.026, side: 235, layer: .far),
        ForgeCrowdSpot(id: 1, dx: 116, fy: 0.015, side: 235, layer: .far),
        ForgeCrowdSpot(id: 2, dx: -172, fy: 0.344, side: 290, layer: .mid),
        ForgeCrowdSpot(id: 3, dx: 174, fy: 0.324, side: 290, layer: .mid),
        ForgeCrowdSpot(id: 4, dx: -170, fy: 0.773, side: 345, layer: .near),
        ForgeCrowdSpot(id: 5, dx: 172, fy: 0.755, side: 345, layer: .near),
    ]
}

// MARK: - Cast

/// Who stands around the card: bundled looks only (`PremiumAvatars`), so the
/// screen works before any download. Order: far left, far right, left, right,
/// near left, near right.
enum ForgeCrowdCast {
    static func keys(for origin: CharacterOrigin) -> [String] {
        switch origin {
        case .human:
            ["human_m_storm_magus", "human_f_shadow_queen", "human_f_herbalist",
             "human_m_shieldbearer", "human_m_highwayman", "human_f_shieldmaiden"]
        case .orc:
            ["orc_m_storm_seer", "orc_f_war_queen", "orc_f_tusk_reaver",
             "orc_m_ironjaw", "orc_m_trapper", "orc_f_scout"]
        case .skeleton:
            ["skeleton_m_dread_champion", "skeleton_f_candle_witch", "skeleton_f_masquerade",
             "skeleton_m_gravedigger", "skeleton_m_bone_alchemist", "skeleton_f_bone_reaver"]
        case .demon:
            ["demon_m_furnace_guard", "demon_f_ashen_valkyrie", "demon_f_trickster",
             "demon_m_chain_reaver", "demon_m_ember_acolyte", "demon_f_cutthroat"]
        case .dogfolk:
            ["dogfolk_m_bear_berserker", "dogfolk_f_owl_seer", "dogfolk_f_tigress_blade",
             "dogfolk_m_raccoon_bandit", "dogfolk_m_boar_bulwark", "dogfolk_f_hare_witch"]
        }
    }

    /// The portrait at its layer's size, sunk into the abyss by its layer's
    /// shade. Baked once instead of a filter on every frame.
    static func shaded(_ key: String, layer: ForgeCrowdLayer) -> UIImage? {
        // The small copy has 768 px; only the near heroes need more.
        let large = layer == .near ? LargeHeroPortrait.decode(key) : nil
        guard let source = large ?? UIImage(named: key) else { return nil }
        let size = CGSize(width: layer.pixels, height: layer.pixels)
        let format = UIGraphicsImageRendererFormat()
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard
        return UIGraphicsImageRenderer(size: size, format: format).image { ctx in
            let rect = CGRect(origin: .zero, size: size)
            source.draw(in: rect)
            ctx.cgContext.setBlendMode(.sourceAtop)
            ctx.cgContext.setFillColor(UIColor(DarkFantasyTheme.bgAbyss).withAlphaComponent(layer.shade).cgColor)
            ctx.cgContext.fill(rect)
        }
    }
}
