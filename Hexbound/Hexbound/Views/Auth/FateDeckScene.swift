import SwiftUI

/// The Deck of Fate: how a new hero is born (Art's prototype "Колода судьбы",
/// 2026-12-19; in the game since 2026-12-22, in place of the anvil ring and the
/// gold hexagon).
///
/// The Fate Dragon drops out of the dark and throws a fan of hero cards, face
/// down, each tier with its own back. It turns two strangers over and burns
/// them: not you. Then it breathes on the middle card; the back burns away and
/// the new hero is under it. The dragon leaves, the card comes to the player.
///
/// Every frame is a pure function of `t`, like `GateArrivalOverlay`. World units
/// and the camera are the prototype's; `Camera` turns them into points.
struct FateDeckScene: View {
    /// The story's clock, 0…`FateDeck.end`. Stands at `FateDeck.hold` while the
    /// server is still creating the hero.
    let t: Double
    /// Never stops: breathing, hovering, wings.
    let idle: Double
    let size: CGSize
    /// The new hero; nil until the server answers.
    let hero: FateCard?
    let accent: Color
    /// Where the card rests at the end (global = this view's space).
    let slot: CGRect
    /// −1…1 on both axes, from the player's finger.
    let tilt: CGSize

    var body: some View {
        let cam = Camera(t: t, size: size)
        let dragon = Dragon(t: t, idle: idle)

        ZStack {
            backLight(cam: cam, dragon: dragon)
            if t < 12.2 { dragonLayer(cam: cam, dragon: dragon) }

            ForEach(FateDeck.order, id: \.self) { i in
                cardLayer(i, cam: cam, dragon: dragon)
            }

            breath(cam: cam, dragon: dragon)
            Canvas { ctx, _ in drawEmbers(&ctx, cam: cam) }
                .blendMode(.plusLighter)

            // The hero's face comes through in a flash.
            DarkFantasyTheme.gateSealLight
                .opacity(0.35 * ramp(9.5, 9.58) * (1 - ramp(9.58, 10.0)))
                .blendMode(.screen)
        }
        .frame(width: size.width, height: size.height)
        .offset(cam.shake)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func ramp(_ a: Double, _ b: Double) -> Double { FateDeck.ramp(t, a, b) }

    // MARK: Light

    private func backLight(cam: Camera, dragon: Dragon) -> some View {
        let c = cam.point(0, dragon.y + 0.5, dragon.z)
        let violet = ramp(1.0, 2.6) * dragon.presence * (0.85 + 0.15 * sin(idle * 1.9))
        let floor = cam.point(0, -2.6, 0)
        let fire = FateDeck.firelight(t) * (0.9 + 0.1 * sin(idle * 23))
        return ZStack {
            RadialGradient(
                colors: [DarkFantasyTheme.fateViolet.opacity(0.42 * violet), DarkFantasyTheme.fateViolet.opacity(0.12 * violet), .clear],
                center: .center, startRadius: 0, endRadius: size.width * 0.8
            )
            .frame(width: size.width * 1.6, height: size.width * 1.6)
            .position(c)
            EllipticalGradient(
                colors: [DarkFantasyTheme.gateEmber.opacity(0.2 + 0.45 * fire), .clear],
                center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
            )
            .frame(width: size.width * 1.7, height: size.height * 0.34)
            .position(floor)
        }
        .blendMode(.plusLighter)
    }

    // MARK: Dragon

    /// Aspect of the painted layers, and where the open mouth sits on the body.
    private static let bodyAspect: CGFloat = 1720.0 / 1290.0
    private static let wingAspect: CGFloat = 1019.0 / 1600.0
    private static let jawBox = CGRect(x: 0.3302, y: 0.2698, width: 0.3396, height: 0.2855)

    private func dragonLayer(cam: Camera, dragon: Dragon) -> some View {
        let ppu = cam.scale(dragon.z)
        let w = 5.2 * ppu
        let h = w * Self.bodyAspect
        let c = cam.point(0, dragon.y, dragon.z)
        let fire = FateDeck.firelight(t)
        return ZStack {
            wing(left: true, width: 6.6 * ppu, dragon: dragon)
                .offset(x: -w * 0.13, y: -h * 0.18)
            wing(left: false, width: 6.6 * ppu, dragon: dragon)
                .offset(x: w * 0.13, y: -h * 0.18)

            Image(decorative: "fate-dragon-body")
                .resizable()
                .interpolation(.high)
                .frame(width: w, height: h)
            Image(decorative: "fate-dragon-jaw")
                .resizable()
                .interpolation(.high)
                .frame(width: w * Self.jawBox.width, height: h * Self.jawBox.height)
                .offset(x: (Self.jawBox.midX - 0.5) * w, y: (Self.jawBox.midY - 0.5) * h)
                .opacity(dragon.jaw)

            // Two burning eyes and the fire in the throat.
            ForEach([-1.0, 1.0], id: \.self) { side in
                glint(DarkFantasyTheme.fateViolet, radius: w * 0.075)
                    .opacity(ramp(1.4, 2.0) * (0.75 + 0.25 * sin(idle * 7)))
                    .offset(x: CGFloat(side) * w * 0.0705, y: -h * 0.203)
            }
            glint(DarkFantasyTheme.gateEmber, radius: w * 0.17)
                .opacity(dragon.jaw * 0.9)
                .offset(y: -h * 0.075)
        }
        // His own fire lights him from below.
        .brightness(-0.05 + 0.1 * fire)
        .compositingGroup()
        .opacity(dragon.presence)
        .position(x: c.x, y: c.y)
    }

    /// A wing on its hinge. The painting is the left one, its root on the right.
    private func wing(left: Bool, width: CGFloat, dragon: Dragon) -> some View {
        let height = width * Self.wingAspect
        let turn: Double = (0.35 + dragon.flap * 0.55) * (left ? 1 : -1)
        let lift: Double = dragon.flap * 7 * (left ? 1 : -1)
        return Image(decorative: "fate-dragon-wing")
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: height)
            .scaleEffect(x: left ? 1 : -1, y: 1)
            .rotation3DEffect(.radians(turn), axis: (x: 0, y: 1, z: 0),
                              anchor: left ? .trailing : .leading, perspective: 0.35)
            .rotationEffect(.degrees(lift), anchor: left ? .trailing : .leading)
            .offset(x: (left ? -1 : 1) * width * 0.44)
    }

    private func glint(_ color: Color, radius: CGFloat) -> some View {
        RadialGradient(colors: [DarkFantasyTheme.gateSealLight.opacity(0.9), color.opacity(0.65), .clear],
                       center: .center, startRadius: 0, endRadius: radius)
            .frame(width: radius * 2, height: radius * 2)
            .blendMode(.plusLighter)
    }

    // MARK: Cards

    @ViewBuilder
    private func cardLayer(_ i: Int, cam: Camera, dragon: Dragon) -> some View {
        let pose = CardPose(i, t: t, idle: idle, dragon: dragon, tilt: tilt)
        if pose.shown {
            let own = i == FateDeck.chosen
            let base = FateDeck.cardWidth
            let p = own ? pose.present : 0
            let at = cam.point(pose.x, pose.y, pose.z)
            let flying = FateDeck.cardUnits * cam.scale(pose.z) * pose.scale / base
            let resting = slot.width > 0 ? slot.width / base : flying
            let end = slot.width > 0 ? CGPoint(x: slot.midX, y: slot.midY) : at
            let scale = flying + (resting - flying) * CGFloat(p)
            let burnSize = CGSize(width: base, height: base * FateCardView.aspect)

            Group {
                if own {
                    ownCard(burnSize: burnSize)
                } else if pose.faceUp {
                    FateCardView(card: FateDeck.strangers[i] ?? FateDeck.fallback)
                } else {
                    FateCardBack(tier: (FateDeck.strangers[i] ?? FateDeck.fallback).tier)
                }
            }
            .frame(width: burnSize.width, height: burnSize.height)
            .compositingGroup()
            .colorEffect(
                ShaderLibrary.fateBurn(.float2(burnSize), .float(pose.burn), .float(own ? 0 : pose.heat), .float(idle), .float(0)),
                isEnabled: !own && (pose.burn > 0 || pose.heat > 0)
            )
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8 * (1 - pose.burn)), radius: 14, y: 10)
            .shadow(color: accent.opacity(own ? 0.7 * p : 0), radius: 34)
            .rotation3DEffect(.radians(pose.turn), axis: (x: 0, y: 1, z: 0), perspective: 0.45)
            .rotation3DEffect(.radians(pose.pitch), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
            .rotationEffect(.radians(pose.roll))
            .scaleEffect(scale)
            .position(x: at.x + (end.x - at.x) * CGFloat(p), y: at.y + (end.y - at.y) * CGFloat(p))
            .zIndex(pose.z + 10 * p)
        }
    }

    /// Yours: the face lies under the back until the fire opens it.
    private func ownCard(burnSize: CGSize) -> some View {
        let open = FateDeck.easeOut(ramp(8.2, 9.8))
        let heat = ramp(7.4, 8.2) * (1 - ramp(9.0, 9.8))
        let shine = CGFloat((idle * 0.32).truncatingRemainder(dividingBy: 1)) * 2.4 - 0.7
        return ZStack {
            if let hero, open > 0 {
                FateCardView(card: hero)
                    .overlay {
                        // Light running over the card once it is in the hand.
                        LinearGradient(
                            colors: [.clear, DarkFantasyTheme.gateSealLight.opacity(0.22), .clear],
                            startPoint: UnitPoint(x: shine, y: 0.1), endPoint: UnitPoint(x: shine + 0.45, y: 0.9)
                        )
                        .mask { FateCardView.shape }
                        .opacity(ramp(11.6, 12.6))
                    }
            }
            if open < 1 {
                FateCardBack(tier: .iron)
                    .compositingGroup()
                    .colorEffect(
                        ShaderLibrary.fateBurn(.float2(burnSize), .float(open), .float(heat), .float(idle), .float(1)),
                        isEnabled: open > 0 || heat > 0
                    )
            }
        }
    }

    // MARK: Fire

    @ViewBuilder
    private func breath(cam: Camera, dragon: Dragon) -> some View {
        let power = ramp(7.2, 7.75) * (1 - ramp(9.0, 9.45))
        if power > 0 {
            let ppu = cam.scale(dragon.z)
            let mouth = cam.point(0, dragon.y + 0.42, dragon.z)
            let fan = FateDeck.fan(FateDeck.chosen)
            let card = cam.point(fan.x, fan.y + 0.1, fan.z)
            let cardW = FateDeck.cardUnits * cam.scale(fan.z)
            Rectangle()
                .fill(DarkFantasyTheme.bgAbyss)
                .frame(width: size.width, height: size.height)
                .colorEffect(ShaderLibrary.fateBreath(
                    .float2(CGPoint(x: mouth.x, y: mouth.y + ppu * 0.05)), .float2(card),
                    .float2(CGSize(width: cardW * 0.95, height: cardW * 1.1)),
                    .float(power), .float(idle)
                ))
        }
    }

    // MARK: Embers

    private func drawEmbers(_ ctx: inout GraphicsContext, cam: Camera) {
        let gust = FateDeck.easeOut(ramp(9.8, 11.2)) * (1 - ramp(12, 13))
        // Drifting up all the time; the wing beat throws them at the player.
        for i in 0..<70 {
            let h1 = GateRift.hash(i, 1), h2 = GateRift.hash(i, 2), h3 = GateRift.hash(i, 3), h4 = GateRift.hash(i, 4)
            let life: Double = 5 + h1 * 4
            let k = (idle / life + h2).truncatingRemainder(dividingBy: 1)
            let x: Double = (h3 - 0.5) * 9 + sin(idle * 0.7 + Double(i)) * 0.3
            let y: Double = -3.2 + k * 8
            let z: Double = -3 + h4 * 5 + gust * k * 5
            spark(&ctx, cam: cam, x: x, y: y, z: z, radius: 0.018 + 0.02 * h1, heat: 0.35,
                  alpha: sin(k * .pi) * (0.45 + 0.4 * ramp(1, 3)))
        }
        // Ash and coals off the burnt cards.
        for i in 0..<150 {
            let card = FateDeck.burnt[i % FateDeck.burnt.count]
            let h1 = GateRift.hash(i, 5), h2 = GateRift.hash(i, 6), h3 = GateRift.hash(i, 7), h4 = GateRift.hash(i, 8)
            let start: Double = (card == 2 || card == 4 ? 5.9 : 8.4) + h1 * 1.2
            let k = (t - start) / 3.2
            guard k > 0, k < 1 else { continue }
            let f = FateDeck.fan(card)
            let x: Double = f.x + (h2 - 0.5) * FateDeck.cardUnitsD + sin(t * 2 + Double(i)) * 0.2 * k
            let y: Double = f.y + (h3 - 0.5) * FateDeck.cardUnitsD * 1.34 + k * 1.4
            let z: Double = f.z + gust * k * 5 * (0.5 + h4)
            spark(&ctx, cam: cam, x: x, y: y, z: z, radius: 0.016 + 0.02 * h4, heat: 1 - k * 2.4, alpha: 1 - k)
        }
        // Sparks bursting off yours while the face burns through.
        for i in 0..<110 {
            let h1 = GateRift.hash(i, 9), h2 = GateRift.hash(i, 10), h3 = GateRift.hash(i, 11), h4 = GateRift.hash(i, 12)
            let k = (t - 8.3 - h1 * 1.4) / 0.9
            guard k > 0, k < 1 else { continue }
            let f = FateDeck.fan(FateDeck.chosen)
            let angle: Double = h2 * 2 * .pi
            let speed: Double = 1.2 + h3 * 2.2
            let x: Double = f.x + cos(angle) * speed * k
            let y: Double = f.y + sin(angle) * speed * k - k * k * 1.5
            spark(&ctx, cam: cam, x: x, y: y, z: f.z + 0.3 + h4 * k, radius: 0.014 + 0.014 * h4, heat: 1 - k * 0.6, alpha: 1 - k)
        }
    }

    private func spark(_ ctx: inout GraphicsContext, cam: Camera, x: Double, y: Double, z: Double,
                       radius: Double, heat: Double, alpha: Double) {
        guard alpha > 0.02, z < cam.z - 0.8 else { return }
        let p = cam.point(x, y, z)
        let r = max(0.6, min(5, CGFloat(radius) * cam.scale(z)))
        let core = heat > 0.6 ? DarkFantasyTheme.gateSealLight : DarkFantasyTheme.gateEmber
        let halo = CGRect(x: p.x - r * 3, y: p.y - r * 3, width: r * 6, height: r * 6)
        ctx.fill(Path(ellipseIn: halo), with: .radialGradient(
            Gradient(colors: [DarkFantasyTheme.gateEmber.opacity(0.3 * alpha), DarkFantasyTheme.gateEmber.opacity(0)]),
            center: p, startRadius: 0, endRadius: r * 3))
        ctx.fill(Path(ellipseIn: CGRect(x: p.x - r, y: p.y - r, width: r * 2, height: r * 2)),
                 with: .color(core.opacity(alpha)))
    }
}

// MARK: - Timeline and world

/// Times, places and people of the scene.
enum FateDeck {
    static let hold: Double = 7.0
    /// Tap to skip lands here: the hero is out, the card is on its way.
    static let skipTo: Double = 11.0
    static let end: Double = 13.6

    static let chosen = 3
    /// Outer cards first, the chosen one on top.
    static let order = [0, 6, 1, 5, 2, 4, 3]
    static let burnt = [0, 1, 5, 6, 2, 4]

    /// The card is laid out at this width and scaled to its place, so it stays sharp.
    static let cardWidth: CGFloat = 250
    static let cardUnits: CGFloat = 1.25
    static let cardUnitsD: Double = 1.25

    static let fallback = FateCard(tier: .iron, characterClass: .warrior, name: "", level: 1, skinKey: nil, seed: nil)
    /// Other heroes' fates around yours.
    static let strangers: [Int: FateCard] = [
        0: FateCard(tier: .silver, characterClass: .rogue, name: "Sera Vane", level: 24, skinKey: "human_f_duelist", seed: nil),
        1: FateCard(tier: .gold, characterClass: .warrior, name: "Malzara", level: 33, skinKey: "demon_f_hellblade_queen", seed: nil),
        2: FateCard(tier: .bronze, characterClass: .tank, name: "Ossigar", level: 15, skinKey: "skeleton_m_dread_bulwark", seed: nil),
        4: FateCard(tier: .mythic, characterClass: .warrior, name: "Grimfang", level: 47, skinKey: "dogfolk_m_wolf_lord", seed: nil),
        5: FateCard(tier: .bronze, characterClass: .mage, name: "Vespera", level: 12, skinKey: "skeleton_f_crypt_warden", seed: nil),
        6: FateCard(tier: .silver, characterClass: .mage, name: "Illiane", level: 26, skinKey: "human_f_star_oracle", seed: nil),
    ]

    static func fan(_ i: Int) -> (x: Double, y: Double, z: Double, roll: Double) {
        let a = Double(i - 3) * 0.13
        return (sin(a) * 3.3, -1.0 - (1 - cos(a)) * 3.3, 0.6 - abs(Double(i - 3)) * 0.06, a * 1.1)
    }

    static func ramp(_ t: Double, _ a: Double, _ b: Double) -> Double { min(max((t - a) / (b - a), 0), 1) }
    static func easeOut(_ x: Double) -> Double { 1 - pow(1 - x, 3) }
    static func easeIn(_ x: Double) -> Double { x * x * x }
    static func firelight(_ t: Double) -> Double { ramp(t, 7.2, 7.5) * (1 - ramp(t, 9.2, 9.8)) }
}

/// The prototype's camera: 42° lens at z 9, pushing in, shaken by the landing,
/// the breath and the wing beat.
private struct Camera {
    let z: Double
    private let y: Double
    private let look: Double
    private let size: CGSize
    private let lens: Double
    let shake: CGSize

    init(t: Double, size: CGSize) {
        self.size = size
        z = 9 - FateDeck.ramp(t, 0, 7) * 0.6
        y = 0.2 - 0.2 * FateDeck.ramp(t, 0, 4)
        look = 0.4 - FateDeck.ramp(t, 10, 12) * 0.3
        // The prototype was framed 1 : 2; taller phones get more dark above.
        lens = min(size.height, size.width * 2) / (2 * tan(21 * .pi / 180))
        let landing: Double = (1 - FateDeck.ramp(t, 2.3, 2.9)) * FateDeck.ramp(t, 2.25, 2.3) * 13
        let roar: Double = FateDeck.ramp(t, 7.2, 7.4) * (1 - FateDeck.ramp(t, 8.6, 9.2)) * 5
        let wings: Double = FateDeck.ramp(t, 9.7, 9.8) * (1 - FateDeck.ramp(t, 10.4, 10.8)) * 8
        let a = landing + roar + wings
        shake = CGSize(width: sin(t * 47) * a, height: cos(t * 39) * a)
    }

    /// Points per world unit at a depth.
    func scale(_ depth: Double) -> CGFloat { CGFloat(lens / max(0.4, z - depth)) }

    func point(_ x: Double, _ height: Double, _ depth: Double) -> CGPoint {
        let d = max(0.4, z - depth)
        let axis = y + (look - y) * d / z
        return CGPoint(x: size.width / 2 + CGFloat(x) * scale(depth),
                       y: size.height * 0.47 - CGFloat(height - axis) * scale(depth))
    }
}

/// Where the dragon is and what he does.
private struct Dragon {
    let y: Double, z: Double, flap: Double, jaw: Double, presence: Double

    init(t: Double, idle: Double) {
        let down = FateDeck.easeOut(FateDeck.ramp(t, 0.3, 2.6))
        let away = FateDeck.easeIn(FateDeck.ramp(t, 9.6, 11.6))
        y = 7.5 + (1.55 - 7.5) * down + sin(idle * 1.7) * 0.06 + away * 9
        z = -7 + (-4.2 + 7) * down - away * 4
        // Phase, not speed × time: the beat quickens without jumping.
        let beat: Double = idle * 1.6 + (1 - pow(1 - down, 2)) * 3 + away * 5
        flap = sin(beat * .pi)
        jaw = FateDeck.ramp(t, 7.0, 7.2) * (1 - FateDeck.ramp(t, 9.0, 9.3))
        presence = FateDeck.ramp(t, 0.3, 1.0) * (1 - FateDeck.ramp(t, 11.2, 12.1))
    }
}

/// One card's place this frame.
private struct CardPose {
    var x: Double, y: Double, z: Double
    var turn: Double, pitch: Double, roll: Double
    var scale: CGFloat
    var burn: Double, heat: Double
    /// 0 in the fan, 1 in the player's hand (the chosen card only).
    var present: Double
    var faceUp: Bool
    var shown: Bool

    init(_ i: Int, t: Double, idle: Double, dragon: Dragon, tilt: CGSize) {
        func ramp(_ a: Double, _ b: Double) -> Double { FateDeck.ramp(t, a, b) }
        let f = FateDeck.fan(i)
        let off = abs(Double(i - 3))
        let k = FateDeck.easeOut(ramp(2.6 + off * 0.06, 3.6 + off * 0.06))
        let handY = dragon.y - 0.9, handZ = dragon.z + 0.6
        x = f.x * k
        y = handY + (f.y - handY) * k + sin(k * .pi) * 1.4 + sin(idle * 1.3 + Double(i)) * 0.03 * k
        z = handZ + (f.z - handZ) * k
        // Half turns: even is face down.
        var spin: Double = (1 - k) * 3 * (i.isMultiple(of: 2) ? -1 : 1)
        pitch = (1 - k) * 1.2
        roll = f.roll * k
        scale = CGFloat(0.4 + 0.6 * k)
        burn = 0
        heat = 0
        present = 0

        let own = i == FateDeck.chosen
        // Two strangers are turned over, and burnt.
        if i == 2 || i == 4 {
            let late = i == 4
            let flip = FateDeck.easeOut(ramp(late ? 5.0 : 4.0, late ? 5.55 : 4.55))
            spin += flip
            z += sin(flip * .pi) * 0.9 + flip * 0.25
            // Up and out of the fan, in front of yours, so the face can be read.
            y += sin(flip * .pi) * 0.3 + flip * 0.55
            x += flip * (late ? 0.16 : -0.16)
            let wait: Double = late ? 0.25 : 0
            burn = ramp(5.7 + wait, 6.9 + wait)
            heat = ramp(5.3, 5.9)
        } else if !own {
            burn = ramp(8.1 + off * 0.12, 9.3 + off * 0.12)
            heat = ramp(7.6, 8.4)
        } else {
            present = FateDeck.easeOut(ramp(11.2, 12.6))
            roll *= 1 - present
            pitch += present * (Double(-tilt.height) * 0.35 + sin(idle * 1.1) * 0.04)
        }

        // Which side looks at us, and the turn left over on that side.
        let half = (spin).rounded()
        let odd = Int(half) % 2 != 0
        faceUp = odd
        turn = (spin - half) * .pi
        if own { turn += present * (Double(tilt.width) * 0.5 + sin(idle * 0.9) * 0.08) }
        shown = k > 0.001 && burn < 0.999
    }
}

// MARK: - Cards

/// What a fate card shows.
struct FateCard: Equatable {
    let tier: HeroCardTier
    let characterClass: CharacterClass
    let name: String
    let level: Int
    let skinKey: String?
    let seed: String?
}

/// The front: the game's own hero card (frame, `HeroCardFace`, level socket).
struct FateCardView: View {
    let card: FateCard

    static let aspect: CGFloat = 402.0 / 300.0
    static var shape: some Shape { RoundedRectangle(cornerRadius: LayoutConstants.radiusLG) }

    var body: some View {
        let w = FateDeck.cardWidth
        let h = w * Self.aspect
        let g = card.tier.geometry
        let window = CGRect(x: g.windowL * w, y: g.windowT * h,
                            width: (g.windowR - g.windowL) * w, height: (g.windowB - g.windowT) * h)
        let bleed = w * LayoutConstants.heroFaceBleed
        let socket = g.socketR * 2 * w

        ZStack(alignment: .topLeading) {
            HeroCardFace(name: card.name, characterClass: card.characterClass, skinKey: card.skinKey,
                         seed: card.seed, window: window.size, bleed: bleed)
                .offset(x: window.minX - bleed, y: window.minY - bleed)
            Circle()
                .fill(DarkFantasyTheme.bgAbyss)
                .frame(width: socket * 0.95, height: socket * 0.95)
                .offset(x: g.socketX * w - socket * 0.475, y: g.socketY * h - socket * 0.475)
            Image(decorative: card.tier.asset)
                .resizable()
                .interpolation(.high)
                .frame(width: w, height: h)
            Text("\(card.level)")
                .font(DarkFantasyTheme.cardTitle.weight(.bold))
                .foregroundStyle(card.tier.levelColor)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: socket, height: socket)
                .offset(x: g.socketX * w - socket / 2, y: g.socketY * h - socket / 2)
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }
}

/// The back: the tier's plate with the dragon's eye, in the same frame turned
/// over (so mirrored), its level socket closed.
struct FateCardBack: View {
    let tier: HeroCardTier

    var body: some View {
        let w = FateDeck.cardWidth
        let h = w * FateCardView.aspect
        let g = tier.geometry
        let bleed = w * 0.03
        let left = (1 - g.windowR) * w - bleed
        let width = (g.windowR - g.windowL) * w + bleed * 2
        let height = (g.windowB - g.windowT) * h + bleed * 2
        let socket = g.socketR * 2 * w

        ZStack(alignment: .topLeading) {
            Image(decorative: "fate-back-\(tier.rawValue)")
                .resizable()
                .interpolation(.high)
                .scaledToFill()
                .frame(width: width, height: height)
                .clipped()
                .offset(x: left, y: g.windowT * h - bleed)
            Image(decorative: tier.asset)
                .resizable()
                .interpolation(.high)
                .frame(width: w, height: h)
                .scaleEffect(x: -1, y: 1)
            ForgedIconPlate(kind: tier == .iron || tier == .silver ? .round : .gold)
                .frame(width: socket * 0.95, height: socket * 0.95)
                .clipShape(Circle())
                .offset(x: (1 - g.socketX) * w - socket * 0.475, y: g.socketY * h - socket * 0.475)
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }
}
