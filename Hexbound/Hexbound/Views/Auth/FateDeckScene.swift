import SwiftUI

/// The Deck of Fate: how a new hero is born (Art's prototype "Колода судьбы",
/// 2026-12-19; in the game since 2026-12-22, in place of the anvil ring and the
/// gold hexagon).
///
/// The Fate Dragon drops out of the dark and throws a fan of hero cards, face
/// down, each tier with its own back. It turns two of them over: the race and
/// the class the player chose. They fly together into the middle card (Art,
/// 2026-12-25: two strangers there read as somebody else's heroes). Then it
/// breathes on that card; the back burns away and the new hero is under it. The dragon leaves, the card comes to the player.
///
/// He rises behind Hexbound itself: far spires, near roofs, mist rolling between
/// them, crows he scares off when he lands (Art, 2026-12-22: "под драконом
/// пустота").
///
/// He himself is a film (`FateDragonFilm`), standing on a tower among them in a
/// storm (`FateStorm`). Everything else is a pure function of `t`, like
/// `GateArrivalOverlay`. World units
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
    /// What the player chose: the two cards the dragon joins into him.
    let origin: CharacterOrigin
    let heroClass: CharacterClass
    let accent: Color
    /// Where the card rests at the end (global = this view's space).
    let slot: CGRect
    /// −1…1 on both axes, from the player's finger.
    let tilt: CGSize
    /// nil with reduced motion: only the card is shown.
    let film: FateDragonFilm?

    var body: some View {
        let cam = Camera(t: t, size: size)
        let dragon = Dragon(t: t)
        let storm = FateStorm(t: t, idle: idle, size: size)
        let ground = FateDragon.ground(in: size)
        let flash = storm.flash

        ZStack {
            heavens(cam: cam, dragon: dragon, storm: storm, flash: flash)
            stage(cam: cam, storm: storm, ground: ground, flash: flash)

            ForEach(FateDeck.order, id: \.self) { i in
                cardLayer(i, cam: cam, dragon: dragon)
            }

            joinFlash(cam: cam)
            breath(cam: cam)
            air(cam: cam, storm: storm)
        }
        .frame(width: size.width, height: size.height)
        .offset(cam.shake)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Behind everything: his light, the lit clouds, the bolts, far crows.
    @ViewBuilder
    private func heavens(cam: Camera, dragon: Dragon, storm: FateStorm, flash: Double) -> some View {
        backLight(cam: cam, dragon: dragon)
        sky(flash: flash)
        Canvas { ctx, _ in storm.drawBolts(&ctx) }
            .blendMode(.plusLighter)
        crows(cam: cam, near: false)
    }

    /// The city, the tower and him between them.
    @ViewBuilder
    private func stage(cam: Camera, storm: FateStorm, ground: CGPoint, flash: Double) -> some View {
        farCity(cam: cam, flash: flash)
        tower(ground: ground, flash: flash)
        Canvas { ctx, _ in storm.drawImpact(&ctx, ground: ground) }
            .blendMode(.plusLighter)
        if let film, t < FateDragonFilm.closes {
            dragonLayer(film: film)
        }
        nearCity(cam: cam, flash: flash)
        Canvas { ctx, _ in storm.drawChips(&ctx, ground: ground) }
        crows(cam: cam, near: true)
    }

    /// In front of the cards: embers, wind, and the flash the face comes through in.
    @ViewBuilder
    private func air(cam: Camera, storm: FateStorm) -> some View {
        Canvas { ctx, _ in
            drawEmbers(&ctx, cam: cam)
            storm.drawWind(&ctx)
            storm.drawSparks(&ctx)
        }
        .blendMode(.plusLighter)
        DarkFantasyTheme.gateSealLight
            .opacity(birthFlash)
            .blendMode(.screen)
    }

    private func ramp(_ a: Double, _ b: Double) -> Double { FateDeck.ramp(t, a, b) }

    private var birthFlash: Double {
        let rise: Double = ramp(9.5, 9.58)
        return 0.35 * rise * (1 - ramp(9.58, 10.0))
    }

    // MARK: Light

    private func backLight(cam: Camera, dragon: Dragon) -> some View {
        let c = cam.point(0, dragon.y + 0.5, dragon.z)
        let pulse: Double = 0.85 + 0.15 * sin(idle * 1.9)
        let violet: Double = ramp(1.0, 2.6) * dragon.presence * pulse
        let floor = cam.point(0, -2.6, 0)
        let fire: Double = firelight
        return ZStack {
            RadialGradient(
                colors: [DarkFantasyTheme.fateViolet.opacity(0.42 * violet), DarkFantasyTheme.fateViolet.opacity(0.12 * violet), .clear],
                center: .center, startRadius: 0, endRadius: size.width * 0.8
            )
            .frame(width: size.width * 1.6, height: size.width * 1.6)
            .position(c)
            EllipticalGradient(
                colors: [DarkFantasyTheme.gateEmber.opacity(0.45 * fire), .clear],
                center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
            )
            .frame(width: size.width * 1.7, height: size.height * 0.34)
            .position(floor)
        }
        .blendMode(.plusLighter)
    }

    // MARK: City

    /// Lamp-lit windows of the near roofs (fractions of the painting) and how
    /// big their light is.
    private static let windows: [(x: CGFloat, y: CGFloat, r: CGFloat)] = [
        (0.753, 0.849, 34), (0.428, 0.874, 34), (0.579, 0.887, 24), (0.556, 0.720, 22),
        (0.458, 0.693, 18), (0.626, 0.565, 15), (0.518, 0.695, 15),
    ]

    private var firelight: Double {
        let flicker: Double = 0.88 + 0.12 * sin(idle * 21)
        return FateDeck.firelight(t) * flicker
    }

    /// The camera's push: near things grow more than far ones.
    private var push: CGFloat { CGFloat(FateDeck.easeOut(ramp(0, 8))) }

    /// How hard he blows the mist apart, landing and leaping off.
    private var gust: Double {
        let landing: Double = ramp(2.25, 2.45) * (1 - ramp(2.6, 5.0))
        let leap: Double = ramp(10.5, 10.8) * (1 - ramp(11.4, 13.0))
        return max(landing, leap)
    }

    /// The finale's words lie over the roofs: the city sinks into the night.
    private var dusk: Double { ramp(11.2, 12.6) }

    /// Lightning on the clouds.
    private func sky(flash: Double) -> some View {
        LinearGradient(
            colors: [DarkFantasyTheme.fateViolet.opacity(0.42 * flash), DarkFantasyTheme.fateViolet.opacity(0.16 * flash), .clear],
            startPoint: .top, endPoint: UnitPoint(x: 0.5, y: 0.75)
        )
        .blendMode(.plusLighter)
    }

    /// Far spires between two bands of mist.
    private func farCity(cam: Camera, flash: Double) -> some View {
        let grow: CGFloat = 1.5 + 0.03 * push
        let midW: CGFloat = size.width * grow
        let midH: CGFloat = midW * 980 / 1860
        let base: CGFloat = size.height - 62 - midH / 2
        let middle: CGFloat = base + 8 * push
        let light: Double = -0.08 + 0.12 * firelight + 0.16 * flash
        return ZStack {
            mist(height: size.height * 0.52, bottom: size.height, centre: 0.25, gust: gust, fire: firelight * 0.8,
                 density: 0.85, clock: idle * 0.8 + 20)
            Image(decorative: "fate-city-mid")
                .resizable()
                .interpolation(.high)
                .frame(width: midW, height: midH)
                .brightness(light)
                .position(x: size.width / 2 - cam.shake.width * 0.3, y: middle)
            mist(height: size.height * 0.40, bottom: size.height, centre: 0.1, gust: gust, fire: firelight,
                 density: 0.8, clock: idle)
        }
        .frame(width: size.width, height: size.height)
    }

    private static let towerFade: [Gradient.Stop] = [
        Gradient.Stop(color: .black, location: 0.58), Gradient.Stop(color: .clear, location: 0.97),
    ]

    /// The ruined tower he lands on; it stands before he comes.
    private func tower(ground: CGPoint, flash: Double) -> some View {
        let w = size.width * 1.15
        let h = w * 1000 / 1380
        // It gives under him, once.
        let give: Double = ramp(2.27, 2.33) * (1 - ramp(2.33, 2.8))
        let middle: CGFloat = ground.y + h * 0.255 + CGFloat(give) * 7
        let light: Double = -0.20 + 0.14 * firelight + 0.16 * flash
        return Image(decorative: "fate-tower")
            .resizable()
            .interpolation(.high)
            .frame(width: w, height: h)
            .brightness(light)
            // Its foot is lost in the mist between the roofs.
            .mask {
                LinearGradient(stops: Self.towerFade, startPoint: .top, endPoint: .bottom)
            }
            .position(x: size.width / 2, y: middle)
            .opacity(1 - 0.75 * dusk)
    }

    /// Near roofs in the last band of mist.
    private func nearCity(cam: Camera, flash: Double) -> some View {
        let grow: CGFloat = 1.25 + 0.06 * push
        let nearW: CGFloat = size.width * grow
        let nearH: CGFloat = nearW * 1176 / 1400
        let light: Double = -0.03 + 0.10 * firelight + 0.14 * flash
        // Lower than the painting's top: the tower and his tail show over the roofs.
        let jolt: CGFloat = abs(cam.shake.height) * 0.5
        let sunk: CGFloat = size.height + 96 - nearH / 2
        let middle: CGFloat = sunk + 10 * push + jolt
        let fire = firelight
        return ZStack {
            nearRoofs(box: CGSize(width: nearW, height: nearH), light: light, fire: fire)
                .position(x: size.width / 2 + cam.shake.width * 0.5, y: middle)
            mist(height: size.height * 0.30, bottom: size.height + 6, centre: -0.2, gust: gust * 0.7, fire: fire * 0.7,
                 density: 0.5, clock: idle * 1.35 + 60)
            nightfall
        }
        .frame(width: size.width, height: size.height)
    }

    private func nearRoofs(box: CGSize, light: Double, fire: Double) -> some View {
        let painting = Image(decorative: "fate-city-near").resizable().interpolation(.high)
        // His fire on the tiles, brightest under the cards.
        let glow = RadialGradient(
            colors: [DarkFantasyTheme.gateEmber.opacity(0.85 * fire), .clear],
            center: UnitPoint(x: 0.5, y: 0.35), startRadius: 0, endRadius: box.width * 0.55
        )
        return painting
            .brightness(light)
            .overlay { glow.blendMode(.plusLighter).mask { painting } }
            .overlay { Canvas { ctx, area in drawWindows(&ctx, size: area) }.blendMode(.plusLighter) }
            .frame(width: box.width, height: box.height)
    }

    private var nightfall: some View {
        let half: Double = 0.82 * dusk
        let full: Double = 0.35 + 0.6 * dusk
        let stops: [Gradient.Stop] = [
            Gradient.Stop(color: .clear, location: 0.42),
            Gradient.Stop(color: DarkFantasyTheme.bgAbyss.opacity(half), location: 0.72),
            Gradient.Stop(color: DarkFantasyTheme.bgAbyss.opacity(full), location: 1),
        ]
        return LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
    }

    /// `centre` is where the gust starts, as a fraction of the band's height.
    private func mist(height: CGFloat, bottom: CGFloat, centre: CGFloat, gust: Double, fire: Double,
                      density: Double, clock: Double) -> some View {
        let band = CGSize(width: size.width, height: height)
        return Rectangle()
            .fill(DarkFantasyTheme.bgAbyss)
            .frame(width: band.width, height: band.height)
            .colorEffect(ShaderLibrary.fateMist(
                .float2(band), .float(height * centre), .float(gust), .float(fire), .float(density), .float(0), .float(clock)
            ))
            .position(x: size.width / 2, y: bottom - height / 2)
    }

    private func drawWindows(_ ctx: inout GraphicsContext, size box: CGSize) {
        for (i, w) in Self.windows.enumerated() {
            let seed = Double(i) * 2.7
            let slow: Double = 0.08 * sin(idle * 6.1 + seed)
            let quick: Double = 0.05 * sin(idle * 11.3 + seed * 1.9)
            let light: Double = 0.72 + slow + quick
            let c = CGPoint(x: w.x * box.width, y: w.y * box.height)
            ctx.fill(Path(ellipseIn: CGRect(x: c.x - w.r, y: c.y - w.r, width: w.r * 2, height: w.r * 2)),
                     with: .radialGradient(
                        Gradient(colors: [DarkFantasyTheme.gateEmber.opacity(light), DarkFantasyTheme.gateEmber.opacity(0)]),
                        center: c, startRadius: 0, endRadius: w.r))
        }
    }

    /// Crows circling the spires; his landing throws them out to the sides.
    private func crows(cam: Camera, near: Bool) -> some View {
        ForEach(0..<9, id: \.self) { i in
            if i.isMultiple(of: 3) == near {
                crow(i, near: near)
            }
        }
    }

    private func crow(_ i: Int, near: Bool) -> some View {
        let h1: Double = GateRift.hash(i, 41)
        let h2: Double = GateRift.hash(i, 42)
        let h3: Double = GateRift.hash(i, 43)
        let side: Double = i.isMultiple(of: 2) ? 1 : -1
        let scare: Double = FateDeck.easeOut(ramp(2.0 + h1 * 0.4, 4.4 + h1))
        let speed: Double = side * (0.5 + 0.25 * h2)
        let angle: Double = idle * speed + h3 * 6.28
        let reach: Double = 1.3 + h1 * 0.9 + scare * 1.2
        let across: Double = 0.5 + 0.34 * reach * cos(angle)
        let lifted: Double = scare * (0.22 + 0.16 * h3)
        let up: Double = 0.60 - 0.10 * h2 - lifted + 0.05 * sin(angle)
        let rate: Double = 7 + 3 * h2
        let beat: Int = Int(idle * rate + h1 * 4) % 4 + 1
        let box: CGFloat = near ? 46 : 28 + 10 * CGFloat(h2)
        // The painting flies right; turned round on the way back.
        let goingRight: Bool = -sin(angle) * side > 0
        return Image(decorative: "arrival-crow-\(beat)")
            .resizable()
            .interpolation(.high)
            .frame(width: box, height: box)
            .scaleEffect(x: goingRight ? 1 : -1, y: 1)
            // Moonlit: black on the night they were lost.
            .brightness(0.16)
            .position(x: size.width * CGFloat(across), y: size.height * CGFloat(up))
            .opacity(1 - ramp(11.2, 12.2))
    }

    // MARK: Dragon

    /// Before the film opens he is a speck in the clouds, falling at us.
    private func dragonLayer(film: FateDragonFilm) -> some View {
        let frame = FateDragon.frame(in: size)
        let near: Double = FateDeck.easeIn(ramp(0.1, FateDragonFilm.opens))
        let zoom = CGFloat(0.12 + 0.88 * near)
        let fire = firelight
        return FateDragonFilm.FilmView(film: film)
            .frame(width: frame.width, height: frame.height)
            .overlay {
                // His own fire on his chest.
                RadialGradient(colors: [DarkFantasyTheme.gateEmber.opacity(0.35 * fire), .clear],
                               center: UnitPoint(x: 0.5, y: 0.56), startRadius: 0, endRadius: frame.width * 0.42)
                    .blendMode(.plusLighter)
            }
            .scaleEffect(zoom, anchor: UnitPoint(x: 0.5, y: 0.35))
            .opacity(ramp(0.1, 0.45))
            .position(x: frame.midX, y: frame.midY)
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
                } else if pose.faceUp, i == FateDeck.originCard {
                    FateTraitCard(title: origin.displayName, scene: "forge-scene-\(origin.rawValue)",
                                  icon: origin.iconAsset, ink: DarkFantasyTheme.goldBright)
                } else if pose.faceUp, i == FateDeck.classCard {
                    FateTraitCard(title: heroClass.displayName, scene: HeroClassScene.asset(for: heroClass),
                                  icon: heroClass.iconAsset, ink: DarkFantasyTheme.classColor(for: heroClass))
                } else {
                    // The rest never show a face, not even spinning in the air.
                    FateCardBack(tier: FateDeck.tiers[i] ?? .iron)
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
        // It glows from the moment the two are in it, also while the server is slow.
        let taken: Double = 0.4 * ramp(FateDeck.joined - 0.1, FateDeck.joined + 0.1)
        let heat: Double = max(taken, ramp(7.4, 8.2)) * (1 - ramp(9.0, 9.8))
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

    /// The two meet in the middle card. Dark again by `hold`, where the story may stand.
    @ViewBuilder
    private func joinFlash(cam: Camera) -> some View {
        let rise: Double = ramp(FateDeck.joined - 0.15, FateDeck.joined)
        let light: Double = rise * (1 - ramp(FateDeck.joined, FateDeck.hold))
        if light > 0 {
            let fan = FateDeck.fan(FateDeck.chosen)
            let side: CGFloat = size.width * CGFloat(0.7 + 0.5 * rise)
            RadialGradient(
                colors: [DarkFantasyTheme.gateSealLight.opacity(0.9 * light), accent.opacity(0.55 * light), .clear],
                center: .center, startRadius: 0, endRadius: side / 2
            )
            .frame(width: side, height: side)
            .position(cam.point(fan.x, fan.y, fan.z))
            .blendMode(.plusLighter)
        }
    }

    // MARK: Fire

    @ViewBuilder
    private func breath(cam: Camera) -> some View {
        let power = ramp(7.2, 7.75) * (1 - ramp(9.0, 9.45))
        if power > 0 {
            let mouth = FateDragon.mouth(in: size)
            let fan = FateDeck.fan(FateDeck.chosen)
            let card = cam.point(fan.x, fan.y + 0.1, fan.z)
            let cardW = FateDeck.cardUnits * cam.scale(fan.z)
            Rectangle()
                .fill(DarkFantasyTheme.bgAbyss)
                .frame(width: size.width, height: size.height)
                .colorEffect(ShaderLibrary.fateBreath(
                    .float2(mouth), .float2(card),
                    .float2(CGSize(width: cardW * 0.95, height: cardW * 1.1)),
                    .float(power), .float(idle)
                ))
        }
    }

    // MARK: Embers

    private func drawEmbers(_ ctx: inout GraphicsContext, cam: Camera) {
        let gust = FateDeck.easeOut(ramp(10.5, 11.6)) * (1 - ramp(12.2, 13.2))
        let brightness: Double = 0.45 + 0.4 * ramp(1, 3)
        // Drifting up all the time; the wing beat throws them at the player.
        for i in 0..<70 {
            let h1 = GateRift.hash(i, 1), h2 = GateRift.hash(i, 2), h3 = GateRift.hash(i, 3), h4 = GateRift.hash(i, 4)
            let life: Double = 5 + h1 * 4
            let k = (idle / life + h2).truncatingRemainder(dividingBy: 1)
            let sway: Double = sin(idle * 0.7 + Double(i)) * 0.3
            let x: Double = (h3 - 0.5) * 9 + sway
            let y: Double = -3.2 + k * 8
            let z: Double = -3 + h4 * 5 + gust * k * 5
            spark(&ctx, cam: cam, x: x, y: y, z: z, radius: 0.018 + 0.02 * h1, heat: 0.35,
                  alpha: sin(k * Double.pi) * brightness)
        }
        // Ash and coals off the burnt cards, and off the two as they join.
        for i in 0..<150 {
            let card = FateDeck.burnt[i % FateDeck.burnt.count]
            let h1 = GateRift.hash(i, 5), h2 = GateRift.hash(i, 6), h3 = GateRift.hash(i, 7), h4 = GateRift.hash(i, 8)
            let joins = card == FateDeck.originCard || card == FateDeck.classCard
            let start: Double = joins ? FateDeck.joined - 0.3 + h1 * 0.5 : 8.4 + h1 * 1.2
            let k = (t - start) / 3.2
            guard k > 0, k < 1 else { continue }
            let f = FateDeck.fan(joins ? FateDeck.chosen : card)
            let sway: Double = sin(t * 2 + Double(i)) * 0.2 * k
            let x: Double = f.x + (h2 - 0.5) * FateDeck.cardUnitsD + sway
            let from: Double = (h3 - 0.5) * FateDeck.cardUnitsD * 1.34
            let y: Double = f.y + from + k * 1.4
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

    /// Turned over left and right of the middle one, then joined into it.
    static let originCard = 2
    static let classCard = 4
    static let originTurns: Double = 4.0
    static let classTurns: Double = 4.6
    static let joinStarts: Double = 6.0
    /// Before `hold`: if the server is slow, the dragon waits over the joined card.
    static let joined: Double = 6.75

    /// The card is laid out at this width and scaled to its place, so it stays sharp.
    static let cardWidth: CGFloat = 250
    static let cardUnits: CGFloat = 1.25
    static let cardUnitsD: Double = 1.25

    /// The backs in the fan; the two that open are iron, like the hero.
    static let tiers: [Int: HeroCardTier] = [0: .silver, 1: .gold, 5: .bronze, 6: .silver]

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
        let framed = Double(min(size.height, size.width * 2))
        lens = framed / (2 * tan(21 * Double.pi / 180))
        func swell(_ a: Double, _ b: Double, _ c: Double, _ d: Double) -> Double {
            FateDeck.ramp(t, a, b) * (1 - FateDeck.ramp(t, c, d))
        }
        let landing: Double = swell(2.25, 2.3, 2.3, 2.9) * 17
        let roar: Double = swell(7.2, 7.4, 8.6, 9.2) * 5
        let wings: Double = swell(10.5, 10.6, 11.0, 11.5) * 8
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

/// Where his hands are in the cards' world, and how much of him is here.
private struct Dragon {
    let y: Double = 1.55, z: Double = -4.2
    let presence: Double

    init(t: Double) {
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
        let toss: Double = sin(k * Double.pi) * 1.4
        let bob: Double = sin(idle * 1.3 + Double(i)) * 0.03 * k
        y = handY + (f.y - handY) * k + toss + bob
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
        // Race and class are turned over, and fly together into the middle card.
        if i == FateDeck.originCard || i == FateDeck.classCard {
            let right = i == FateDeck.classCard
            let turns: Double = right ? FateDeck.classTurns : FateDeck.originTurns
            let flip = FateDeck.easeOut(ramp(turns, turns + 0.55))
            spin += flip
            z += sin(flip * .pi) * 0.9 + flip * 0.25
            // Up and out of the fan, in front of yours, so the face can be read.
            let hop: Double = sin(flip * Double.pi)
            y += hop * 0.3 + flip * 0.55
            x += flip * (right ? 0.26 : -0.26)
            let join: Double = FateDeck.easeIn(ramp(FateDeck.joinStarts, FateDeck.joined))
            let middle = FateDeck.fan(FateDeck.chosen)
            x += (middle.x - x) * join
            y += (middle.y - y) * join
            z += (middle.z + 0.1 - z) * join
            roll *= 1 - join
            scale *= CGFloat(1 - 0.15 * join)
            heat = ramp(FateDeck.joinStarts, FateDeck.joined)
            // Gone in the flash.
            burn = ramp(FateDeck.joined - 0.1, FateDeck.joined + 0.15)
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
            HeroCardWell(tier: card.tier, width: w, height: h)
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

/// One thing the player chose, race or class: its painted place, its emblem, its
/// name. An iron card like the hero's own, with no level.
struct FateTraitCard: View {
    let title: String
    let scene: String
    let icon: String
    let ink: Color

    var body: some View {
        let tier = HeroCardTier.iron
        let w = FateDeck.cardWidth
        let h = w * FateCardView.aspect
        let g = tier.geometry
        let bleed = w * LayoutConstants.heroFaceBleed
        let width = (g.windowR - g.windowL) * w + bleed * 2
        let height = (g.windowB - g.windowT) * h + bleed * 2
        let socket = g.socketR * 2 * w

        ZStack(alignment: .topLeading) {
            HeroCardWell(tier: tier, width: w, height: h)
            face(width: width, height: height)
                .offset(x: g.windowL * w - bleed, y: g.windowT * h - bleed)
            Circle()
                .fill(DarkFantasyTheme.bgAbyss)
                .frame(width: socket * 0.95, height: socket * 0.95)
                .offset(x: g.socketX * w - socket * 0.475, y: g.socketY * h - socket * 0.475)
            Image(decorative: tier.asset)
                .resizable()
                .interpolation(.high)
                .frame(width: w, height: h)
        }
        .frame(width: w, height: h, alignment: .topLeading)
    }

    private func face(width: CGFloat, height: CGFloat) -> some View {
        ZStack {
            Image(decorative: scene)
                .resizable()
                .scaledToFill()
                .frame(width: width, height: height, alignment: .top)
                .clipped()
            LinearGradient(
                colors: [DarkFantasyTheme.bgAbyss.opacity(0.35), DarkFantasyTheme.bgAbyss.opacity(0.9)],
                startPoint: .top, endPoint: .bottom
            )
            VStack(spacing: LayoutConstants.spaceSM) {
                Image(decorative: icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: width * 0.68, height: width * 0.68)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 8, y: 4)
                Text(title)
                    .font(DarkFantasyTheme.gateTitle)
                    .foregroundStyle(ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                    .padding(.horizontal, LayoutConstants.spaceMD)
            }
        }
        .frame(width: width, height: height)
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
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
            HeroCardWell(tier: tier, width: w, height: h, mirrored: true)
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
