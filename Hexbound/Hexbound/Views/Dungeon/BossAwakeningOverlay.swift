import SwiftUI

/// The next boss awakens. The scene is the short cut of Art's pick from the
/// prototype "Rusty Golem: пробуждение" (2026-12-24; "scarier and nastier",
/// "all of this after the chains burst", no stock cracks, stars and rings):
///
///   0.25 s  something behind the wax seal rams it: every blow snaps a chain
///           (0.25 / 0.45 / 0.65) and the seal hangs askew on those still holding
///   0.95 s  the seal bursts into oil, molten wax and fire; its hollow core
///           rushes over the camera and the light is gone
///   1.45 s  eyes open in the dark, too high and too close, and blink
///   2.45 s  the boss drops into the pit and the ground breaks under it
///   3.05 s  the name slams onto its gold plate, then the numbers
///   3.65 s  the letterbox opens: FIGHT NOW / LATER
///
/// One clock; a tap jumps to the end. Reduce Motion: the end. It plays
/// when the victory card closes. A real boss the player reached without one
/// (`hasPlayed(for:)` is false) awakens on the first tap for his dossier.
/// The dark comes once and nothing strobes, on purpose (photosensitivity).
struct BossAwakeningOverlay: View {
    let boss: BossInfo
    var dungeonId: String?
    var dungeonName: String
    /// What FIGHT NOW costs; nil inside an open run (the fight is paid for).
    var energyCost: Int?
    let onFight: () -> Void
    let onLater: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var skipped = false
    @State private var cues: Task<Void, Never>?

    /// The key's name is older than this scene: players' phones keep it.
    private static func playedKey(for boss: BossInfo) -> String { "bossRevealSeen_\(boss.name)_\(boss.id)" }

    /// This phone has seen the boss awaken.
    static func hasPlayed(for boss: BossInfo) -> Bool { UserDefaults.standard.bool(forKey: playedKey(for: boss)) }

    // Explicit init — the `@State private` vars would make the memberwise one private.
    init(boss: BossInfo, dungeonId: String? = nil, dungeonName: String, energyCost: Int?,
         onFight: @escaping () -> Void, onLater: @escaping () -> Void) {
        self.boss = boss
        self.dungeonId = dungeonId
        self.dungeonName = dungeonName
        self.energyCost = energyCost
        self.onFight = onFight
        self.onLater = onLater
    }

    /// Blows from behind the seal; each snaps the chain of the same index.
    private static let hits: [Double] = [0.25, 0.45, 0.65]
    private static let burstAt: Double = 0.95
    private static let eyesAt: Double = 1.45
    private static let blinkAt: Double = 1.95
    private static let eyesShutAt: Double = 2.2
    private static let landAt: Double = 2.45
    private static let slamAt: Double = 3.05
    private static let buttonsAt: Double = 3.65
    private static let end: Double = 4.3

    /// Where the chains hang from, in units of the screen, in the order they
    /// snap. The last one goes with the seal.
    private static let anchors: [CGPoint] = [
        CGPoint(x: -0.08, y: 0.06), CGPoint(x: 1.08, y: 0.89), CGPoint(x: 1.08, y: 0.06), CGPoint(x: -0.08, y: 0.89)
    ]
    /// The seal's tilt after 0, 1, 2 and 3 snapped chains, and where it is dragged (pt).
    private static let tilts: [Double] = [0, 0.14, -0.05, 0.2]
    private static let drags: [CGSize] = [.zero, CGSize(width: 11, height: 13), .zero, CGSize(width: -11, height: 13)]

    /// The broken seal's four pieces, cut along its painted cracks (unit square),
    /// and the way each flies.
    private static let pieces: [(points: [CGPoint], dir: CGPoint)] = [
        (unit([(62, 0), (250, 0), (250, 58), (192, 102), (160, 150), (134, 150), (78, 62)]), CGPoint(x: -0.35, y: -1)),
        (unit([(0, 30), (62, 30), (78, 62), (134, 150), (98, 158), (0, 205)]), CGPoint(x: -1, y: -0.15)),
        (unit([(288, 60), (250, 58), (192, 102), (160, 150), (172, 170), (196, 208), (218, 250), (288, 250)]), CGPoint(x: 1, y: 0.1)),
        (unit([(0, 205), (98, 158), (134, 150), (160, 150), (172, 170), (196, 208), (218, 250), (218, 288), (0, 288)]), CGPoint(x: 0.15, y: 1))
    ]

    private static func unit(_ points: [(CGFloat, CGFloat)]) -> [CGPoint] {
        points.map { CGPoint(x: $0.0 / 288, y: $0.1 / 288) }
    }

    var body: some View {
        // The insets come from a reader that keeps the safe area: one that
        // ignores it reports zero, and the letterbox title landed under the
        // Dynamic Island (QA 2026-12-20, B49).
        GeometryReader { safe in
            let insets = safe.safeAreaInsets
            GeometryReader { geo in
                let size = geo.size
                TimelineView(.animation) { timeline in
                    let t = reduceMotion ? Self.end : timeline.date.timeIntervalSince(start)
                    scene(t: t, size: size, insets: insets)
                }
            }
            .ignoresSafeArea()
        }
        .contentShape(Rectangle())
        .onTapGesture { skip() }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("New boss awakens: \(boss.name), level \(boss.level), \(boss.hp) HP"))
        .onAppear { run() }
        .onDisappear {
            cues?.cancel()
            AudioManager.shared.restoreBGM(for: .ceremony)
        }
    }

    // MARK: - Scene

    private func scene(t: Double, size: CGSize, insets: EdgeInsets) -> some View {
        let bars = Cine.ramp(t, 0, 0.3) * (1 - Cine.ramp(t, Self.buttonsAt - 0.1, Self.buttonsAt + 0.3))
        return ZStack {
            DarkFantasyTheme.bgAbyss
            ZStack {
                pit(t: t, size: size)
                landing(t: t, size: size)
                AwakeningSealCanvas(t: t, number: boss.id, hits: Self.hits, burstAt: Self.burstAt,
                                    anchors: Self.anchors, tilts: Self.tilts, drags: Self.drags, pieces: Self.pieces)
                    .opacity(t < Self.eyesShutAt ? 1 : 0)
                eyes(t: t, size: size)
                title(t: t, size: size, insets: insets)
                debris(t: t, size: size)
            }
            .offset(shake(t))
            CineLetterbox(amount: bars, insets: insets, top: tr("\(dungeonName.uppercased()) · STAGE \(boss.id)", "\(dungeonName.uppercased()) · ЭТАП \(boss.id)"),
                          bottom: t < Self.buttonsAt ? tr("Tap to skip", "Нажми, чтобы пропустить") : nil)
            buttons(t: t, insets: insets)
            DarkFantasyTheme.bgAbyss
                .opacity(1 - Cine.ramp(t, 0, 0.2))
                .allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
    }

    private func shake(_ t: Double) -> CGSize {
        let blows = Cine.sum(Cine.shake(t, at: Self.hits[0], length: 0.3, amplitude: 5),
                             Cine.shake(t, at: Self.hits[1], length: 0.3, amplitude: 8),
                             Cine.shake(t, at: Self.hits[2], length: 0.3, amplitude: 10))
        return Cine.sum(blows,
                        Cine.shake(t, at: Self.burstAt, length: 0.5, amplitude: 14),
                        Cine.shake(t, at: Self.landAt, length: 0.55, amplitude: 15),
                        Cine.shake(t, at: Self.slamAt, length: 0.28, amplitude: 7))
    }

    /// The pit, and how dark it is: dusk while the seal holds, nothing at all
    /// from the burst until the boss lands, then its own fire.
    private func pit(t: Double, size: CGSize) -> some View {
        let landed = t >= Self.landAt - 0.18
        let out = Cine.ramp(t, Self.burstAt + 0.05, Self.burstAt + 0.2)
        let gone = Cine.ramp(t, Self.burstAt + 0.4, Self.burstAt + 0.55)
        let light = Cine.ramp(t, Self.landAt - 0.18, Self.landAt - 0.05)
        let dip = Cine.pulse(t, Self.landAt + 0.16, Self.landAt + 0.24, Self.landAt + 0.55)
        let before = 0.36 + 0.5 * out + 0.14 * gone
        let after = 1 - 0.64 * light + 0.28 * dip
        let burst = Cine.pulse(t, Self.landAt - 0.02, Self.landAt + 0.03, Self.landAt + 0.5)
        return ZStack {
            BossPitBackdrop(dungeonId: dungeonId, bossIndex: boss.id, embers: landed ? DarkFantasyTheme.bossEmberRim : nil)
            DarkFantasyTheme.bgAbyss
                .opacity(landed ? after : before)
            RadialGradient(colors: [DarkFantasyTheme.bossCrackEdge.opacity(0.55), DarkFantasyTheme.bossCrackEdge.opacity(0)],
                           center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: size.width * 0.7)
                .opacity(landed ? 0.55 * light + 0.45 * burst : 0)
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.4), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0.3),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0.6),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.92), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    // MARK: The eyes

    /// Painted eyes in the dark: they open, look, blink once.
    private func eyes(t: Double, size: CGSize) -> some View {
        let blink = Cine.pulse(t, Self.blinkAt, Self.blinkAt + 0.06, Self.blinkAt + 0.14)
        let open = Cine.ramp(t, Self.eyesAt, Self.eyesAt + 0.16) * (1 - blink)
        // Coming closer all the while.
        let width = size.height * 0.32 * Cine.mix(0.96, 1.04, Cine.ramp(t, Self.eyesAt, Self.eyesShutAt, .linear))
        let height = width * 0.36
        return Image("fx-boss-eyes")
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: height)
            .mask {
                HStack(spacing: 0) {
                    Ellipse().frame(width: width * 0.42, height: max(0.5, height * CGFloat(open)))
                    Spacer(minLength: 0)
                    Ellipse().frame(width: width * 0.42, height: max(0.5, height * CGFloat(open)))
                }
                .frame(width: width, height: height)
            }
            .position(x: size.width / 2, y: size.height * 0.32)
            .opacity(t >= Self.eyesAt && t < Self.eyesShutAt && open > 0.02 ? 1 : 0)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: The boss lands

    private func landing(t: Double, size: CGSize) -> some View {
        let w = size.width
        let bossW = min(w * 0.84, 360)
        let bossH = bossW * 1.08
        let floorY = size.height * 0.62
        let since = t - Self.landAt
        let fall = Cine.ramp(t, Self.landAt - 0.18, Self.landAt, .easeIn)
        let squash = since > 0 && since < 0.3 ? CGFloat(sin(since / 0.3 * .pi)) * 0.035 : 0
        // It breathes, bottom-anchored: an exception to the no-scale rule, on purpose.
        let breath = reduceMotion ? 0 : CGFloat(sin(t * 2.1) * Cine.ramp(t, Self.landAt + 0.3, Self.landAt + 0.8))
        let ground = Cine.ramp(t, Self.landAt, Self.landAt + 0.12)
        let heave = since > 0.08 && since < 0.4 ? CGFloat(sin((since - 0.08) / 0.32 * .pi)) * 0.1 : 0
        let craterW = w * 1.12
        let craterH = craterW * 0.275 * (Cine.mix(0.15, 1, ground) + heave)
        let heat = 0.35 + 0.05 * sin(t * 3) + 0.6 * (since > 0 ? 1 - Cine.ramp(t, Self.landAt, Self.landAt + 0.8) : 0)
        return ZStack {
            Image("fx-boss-crater")
                .resizable()
                .interpolation(.high)
                .frame(width: craterW, height: craterH)
                .position(x: w / 2, y: floorY + 6)
                .opacity(since > 0 ? 1 : 0)
            RadialGradient(colors: [DarkFantasyTheme.bossCrackEdge.opacity(0.6), DarkFantasyTheme.bossCrackEdge.opacity(0)],
                           center: .center, startRadius: 0, endRadius: bossW * 0.5)
                .frame(width: bossW, height: bossW)
                .position(x: w / 2, y: floorY)
                .blendMode(.plusLighter)
                .opacity(since > 0 ? heat : 0)
            CineBoss(boss: boss)
                .frame(width: bossW, height: bossH)
                .scaleEffect(x: Cine.mix(1.7, 1, fall) + breath * 0.004,
                             y: Cine.mix(1.7, 1, fall) - squash + breath * 0.01,
                             anchor: .bottom)
                .position(x: w / 2, y: floorY - bossH / 2 + Cine.mix(-172, 0, fall))
                .opacity(since > -0.18 ? 1 : 0)
        }
        .allowsHitTesting(false)
    }

    /// Stones: off the wall at every blow, out of the ground at the landing,
    /// from under the name plate.
    private func debris(t: Double, size: CGSize) -> some View {
        let seal = CGPoint(x: size.width / 2, y: size.height * 0.39)
        let floor = CGPoint(x: size.width / 2, y: size.height * 0.62)
        let plate = CGPoint(x: size.width / 2, y: size.height * 0.62 + 66)
        return Canvas { context, _ in
            for (index, hit) in Self.hits.enumerated() {
                CineChips.draw(in: context, since: t - hit, count: 7, from: seal, spread: 160, power: 240, seed: 40 + index * 40)
            }
            CineChips.draw(in: context, since: t - Self.burstAt, count: 14, from: seal, spread: 160, power: 500, seed: 300)
            CineChips.draw(in: context, since: t - Self.landAt, count: 26, from: floor, spread: 260, power: 500, seed: 500)
            CineChips.draw(in: context, since: t - Self.slamAt, count: 12, from: plate, spread: 340, power: 260, seed: 700)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Name and numbers

    private func title(t: Double, size: CGSize, insets: EdgeInsets) -> some View {
        let w = size.width
        let floorY = size.height * 0.62
        let plateW = min(w - 32, 380)
        let badge = Cine.ramp(t, Self.slamAt + 0.15, Self.slamAt + 0.4)
        let slam = Cine.ramp(t, Self.slamAt - 0.16, Self.slamAt, .easeIn)
        let tags = Cine.ramp(t, Self.slamAt + 0.25, Self.slamAt + 0.5)
        return ZStack {
            Text(tr("New Boss Awakens", "Проснулся новый босс"))
                .font(DarkFantasyTheme.cardTitle)
                .tracking(0.5)
                .foregroundStyle(ForgedPlateFamily.crimson.ink)
                .shadow(color: ForgedPlateFamily.crimson.inkShadow, radius: 0, y: 1)
                .padding(.horizontal, LayoutConstants.spaceLG)
                .frame(height: 36)
                .background(ForgedPlate(family: .crimson))
                .shadow(color: DarkFantasyTheme.danger.opacity(0.45), radius: 12)
                .fixedSize()
                .position(x: w / 2, y: insets.top + 66 + Cine.mix(-24, 0, badge))
                .opacity(badge)
            CineNamePlate(name: boss.name)
                .frame(width: plateW)
                .position(x: w / 2, y: floorY + 40 + Cine.mix(-70, 0, slam))
                .opacity(slam > 0 ? 1 : 0)
            CineBossTags(boss: boss, stage: boss.id)
                .position(x: w / 2, y: floorY + 100 + Cine.mix(10, 0, tags))
                .opacity(tags)
            if !boss.hookLine.isEmpty {
                Text("\u{201C}\(boss.hookLine)\u{201D}")
                    .font(DarkFantasyTheme.body.italic())
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .frame(width: w - 48)
                    .position(x: w / 2, y: floorY + 146)
                    .opacity(Cine.ramp(t, Self.slamAt + 0.5, Self.slamAt + 0.85))
            }
        }
    }

    // MARK: FIGHT NOW / LATER

    private func buttons(t: Double, insets: EdgeInsets) -> some View {
        let shown = Cine.ramp(t, Self.buttonsAt, Self.buttonsAt + 0.4)
        return VStack {
            Spacer(minLength: 0)
            HStack(spacing: LayoutConstants.spaceSM) {
                Button {
                    HapticManager.heavy()
                    onFight()
                } label: {
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Text(boss.isRealBoss ? tr("FIGHT BOSS", "БИТЬ БОССА") : tr("FIGHT NOW", "В БОЙ"))
                        if let energyCost {
                            HStack(spacing: LayoutConstants.space2XS) {
                                Image("icon-stamina")
                                    .resizable()
                                    .scaledToFit()
                                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                                Text("\(energyCost)")
                            }
                        }
                    }
                }
                .buttonStyle(.primary)
                .accessibilityLabel(Text(energyCost.map { "Fight \(boss.name) now, costs \($0) stamina" } ?? tr("Fight \(boss.name) now", "В бой: \(boss.name.tr)")))

                Button { onLater() } label: {
                    Text(tr("Later", "Позже"))
                }
                .buttonStyle(.ghost)
                .frame(width: 118)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, insets.bottom + LayoutConstants.spaceMD)
        }
        .offset(y: Cine.mix(30, 0, shown))
        .opacity(shown)
        .allowsHitTesting(t >= Self.buttonsAt)
    }

    // MARK: - Clock

    private func run() {
        start = Date()
        UserDefaults.standard.set(true, forKey: Self.playedKey(for: boss))
        AudioManager.shared.duckBGM(for: .ceremony)
        if reduceMotion {
            HapticManager.legendaryReveal()
            SFXManager.shared.play(.dungeonBossAppear)
            return
        }
        // Decoded before the first blow, so it lands with the picture.
        SFXManager.shared.preloadData([.bossSealHit, .bossSealBurst, .bossLand, .creatureGrowl, .stampSlam])
        cues = Task { @MainActor in
            for (index, hit) in Self.hits.enumerated() {
                await cue(at: hit) {
                    HapticManager.medium()
                    SFXManager.shared.play(.bossSealHit, level: 0.7 + 0.15 * Float(index))
                }
            }
            await cue(at: Self.burstAt) {
                HapticManager.heavy()
                SFXManager.shared.play(.bossSealBurst)
            }
            await cue(at: Self.eyesAt) { SFXManager.shared.play(.creatureGrowl) }
            await cue(at: Self.landAt) {
                HapticManager.legendaryReveal()
                SFXManager.shared.play(.bossLand)
            }
            await cue(at: Self.slamAt) {
                HapticManager.heavy()
                SFXManager.shared.play(.stampSlam)
            }
        }
    }

    private func cue(at time: Double, _ action: () -> Void) async {
        let wait = time - Date().timeIntervalSince(start)
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        guard !Task.isCancelled else { return }
        action()
    }

    /// A tap before the buttons: straight to the boss standing, name and all.
    private func skip() {
        guard !reduceMotion, !skipped, Date().timeIntervalSince(start) < Self.buttonsAt else { return }
        skipped = true
        cues?.cancel()
        start = Date().addingTimeInterval(-(Self.buttonsAt - 0.15))
        HapticManager.medium()
        SFXManager.shared.play(.stampSlam)
    }
}

// MARK: - The seal, its chains and what comes out

/// Everything that hangs over the pit before the dark, in one `Canvas`: about
/// sixty chain links, the wax, the burst.
private struct AwakeningSealCanvas: View {
    let t: Double
    let number: Int
    let hits: [Double]
    let burstAt: Double
    let anchors: [CGPoint]
    let tilts: [Double]
    let drags: [CGSize]
    let pieces: [(points: [CGPoint], dir: CGPoint)]

    private let radius: CGFloat = 88

    var body: some View {
        Canvas { context, size in
            draw(in: context, size: size)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func draw(in context: GraphicsContext, size: CGSize) {
        let home = CGPoint(x: size.width / 2, y: size.height * 0.39)
        if t < burstAt {
            sealed(in: context, size: size, home: home)
        } else if t < burstAt + 1.2 {
            for i in anchors.indices { chain(i, in: context, size: size, seal: home) }
            burst(in: context, size: size, home: home)
        }
    }

    private func sealed(in context: GraphicsContext, size: CGSize, home: CGPoint) {
        let snapped = hits.filter { t > $0 }.count
        let last: Double = snapped > 0 ? hits[snapped - 1] : 0
        let hit: Double = snapped > 0 ? exp(-(t - last) * 8) : 0
        let pull = CGFloat(snapped > 0 ? Cine.ramp(t, last, last + 0.18) : 0)
        let strain = Cine.ramp(t, burstAt - 0.3, burstAt, .linear)
        let wobble = CGFloat(0.4 + strain * 3)
        let centre = CGPoint(x: home.x + drags[snapped].width * pull + CGFloat(sin(t * 63)) * wobble,
                             y: home.y + drags[snapped].height * pull + CGFloat(cos(t * 57)) * wobble)
        glow(in: context, at: centre, radius: 175 + 110 * CGFloat(hit),
             opacity: 0.16 + 0.16 * Double(snapped) + 0.4 * hit + 0.2 * strain)
        for i in anchors.indices { chain(i, in: context, size: size, seal: centre) }

        var wax = context
        wax.translateBy(x: centre.x, y: centre.y)
        wax.rotate(by: .radians(tilts[snapped] * Double(pull)))
        let swell = 1 + 0.13 * CGFloat(hit) + 0.05 * CGFloat(strain)
        wax.scaleBy(x: swell, y: swell)
        let box = CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2)
        if snapped < 2 {
            wax.draw(Image("fx-boss-seal"), in: box)
            wax.draw(Text("\(number)")
                .font(DarkFantasyTheme.combatCalloutLarge)
                .foregroundStyle(DarkFantasyTheme.bossSealInk), at: .zero)
        } else {
            // Cracked, and the fire behind it shows through.
            let core = CGRect(x: -radius * 0.72, y: -radius * 0.72, width: radius * 1.44, height: radius * 1.44)
            wax.fill(Path(ellipseIn: core), with: .color(DarkFantasyTheme.bgAbyss))
            glow(in: wax, at: .zero, radius: radius * 0.8, opacity: 0.5 + 0.3 * hit + 0.2 * strain)
            let gap = CGFloat(Double(snapped - 2) * 3 + strain * 5 + hit * 3)
            for piece in pieces {
                self.piece(piece.points, in: wax, box: box.offsetBy(dx: piece.dir.x * gap, dy: piece.dir.y * gap))
            }
        }
    }

    /// Oil, wax and fire out of the seal; then the hollow middle of it flies
    /// over the camera, and that is how the light goes.
    private func burst(in context: GraphicsContext, size: CGSize, home: CGPoint) {
        let b = t - burstAt
        if b < 0.66 {
            glow(in: context, at: home, radius: 366, opacity: 0.6 * (1 - Cine.ramp(b, 0.1, 0.4)))
            let grow: CGFloat = b < 0.16
                ? Cine.mix(0.12, 1, Cine.ramp(b, 0, 0.16))
                : Cine.mix(1, 1.12, Cine.ramp(b, 0.16, 0.3)) + 5.5 * CGFloat(Cine.ramp(b, 0.28, 0.62, .easeIn))
            let width = size.width * 1.05 * grow
            var gore = context
            gore.translateBy(x: home.x, y: home.y)
            gore.rotate(by: .radians(b * 0.25))
            // Its hollow core sits at 0.42 of the width.
            gore.draw(Image("fx-boss-gore"), in: CGRect(x: -width * 0.42, y: -width * 0.5, width: width, height: width))
        }
        let shade = Cine.ramp(b, 0.42, 0.52)
        if shade > 0 {
            context.fill(Path(CGRect(x: -40, y: -40, width: size.width + 80, height: size.height + 80)),
                         with: .color(DarkFantasyTheme.bgAbyss.opacity(shade)))
        }
        let fly = CGFloat(Cine.ramp(b, 0, 0.5))
        let fade = 1 - Cine.ramp(b, 0.34, 0.46)
        guard fade > 0 else { return }
        for (index, piece) in pieces.enumerated() {
            var shard = context
            shard.opacity = fade
            shard.translateBy(x: home.x + piece.dir.x * 415 * fly,
                              y: home.y + piece.dir.y * 580 * fly + CGFloat(b * b) * 165)
            shard.rotate(by: .radians(b * (index.isMultiple(of: 2) ? 6 : -7)))
            let scale = 1 + 0.7 * fly
            shard.scaleBy(x: scale, y: scale)
            self.piece(piece.points, in: shard, box: CGRect(x: -radius, y: -radius, width: radius * 2, height: radius * 2))
        }
    }

    private func piece(_ points: [CGPoint], in context: GraphicsContext, box: CGRect) {
        var cut = context
        cut.clip(to: ShardShape(points: points).path(in: box))
        cut.draw(Image("fx-boss-seal-broken"), in: box)
    }

    /// A chain from its anchor to the seal's edge. Taut it hums; snapped, its
    /// loose end whips back toward the anchor and falls.
    private func chain(_ index: Int, in context: GraphicsContext, size: CGSize, seal: CGPoint) {
        let snap = index < hits.count ? hits[index] : burstAt
        let since = t - snap
        guard since < 1.1 else { return }
        let from = CGPoint(x: anchors[index].x * size.width, y: anchors[index].y * size.height)
        let away = atan2(from.y - seal.y, from.x - seal.x)
        let to = CGPoint(x: seal.x + cos(away) * radius * 0.82, y: seal.y + sin(away) * radius * 0.82)
        let length = hypot(to.x - from.x, to.y - from.y)
        let direction = atan2(to.y - from.y, to.x - from.x)
        let count = max(2, Int((length / 24).rounded(.up)))

        var points: [CGPoint] = []
        points.reserveCapacity(count + 1)
        if since <= 0 {
            let blow = hits.filter { t > $0 }.map { exp(-(t - $0) * 7) }.max() ?? 0
            let hum = CGFloat(1.3 * sin(t * 60 + Double(index)) * (1 + 3 * blow))
            for k in 0...count {
                let f = CGFloat(k) / CGFloat(count)
                let sway = sin(f * .pi) * hum
                points.append(CGPoint(x: from.x + (to.x - from.x) * f - sin(direction) * sway,
                                      y: from.y + (to.y - from.y) * f + cos(direction) * sway))
            }
        } else {
            let back = CGFloat(Cine.ramp(since, 0, 0.55))
            let droop = CGFloat(Cine.ramp(since, 0.15, 0.9))
            let side: CGFloat = index.isMultiple(of: 2) ? 2.9 : -2.9
            let lash = CGFloat(sin(1.2 + since * 7))
            let step = length / CGFloat(count) * (1 - 0.45 * back)
            var point = from
            for k in 0...count {
                points.append(point)
                let f = CGFloat(k) / CGFloat(count)
                let whip = back * f * f * side * lash
                let sag = back * f * 1.1 * (.pi / 2 - direction) * droop
                let angle = direction + whip + sag
                point = CGPoint(x: point.x + cos(angle) * step, y: point.y + sin(angle) * step)
            }
        }

        let link = context.resolve(Image("fx-boss-link"))
        for k in 0..<count {
            let a = points[k], b = points[k + 1]
            let reach = hypot(b.x - a.x, b.y - a.y)
            var one = context
            one.opacity = 1 - Cine.ramp(since, 0.55, 1.1)
            one.translateBy(x: (a.x + b.x) / 2, y: (a.y + b.y) / 2)
            one.rotate(by: .radians(Double(atan2(b.y - a.y, b.x - a.x)) - .pi / 2))
            one.draw(link, in: CGRect(x: -10, y: -reach / 2 - 0.7, width: 20, height: reach + 1.4))
        }
    }

    private func glow(in context: GraphicsContext, at point: CGPoint, radius: CGFloat, opacity: Double) {
        guard opacity > 0 else { return }
        var light = context
        light.blendMode = .plusLighter
        light.opacity = min(1, opacity)
        let colors = [DarkFantasyTheme.bossCrackEdge, DarkFantasyTheme.bossCrackEdge.opacity(0)]
        light.fill(Path(ellipseIn: CGRect(x: point.x - radius, y: point.y - radius, width: radius * 2, height: radius * 2)),
                   with: .radialGradient(Gradient(colors: colors), center: point, startRadius: 0, endRadius: radius))
    }
}

/// Painted stones (`fx-chip-1…4`) thrown up from a point: a fixed scatter per
/// seed, so every piece reads its place off the clock.
private enum CineChips {
    static func draw(in context: GraphicsContext, since: Double, count: Int, from: CGPoint,
                     spread: CGFloat, power: Double, seed: Int) {
        guard since >= 0, since < 1.3 else { return }
        let fall = CGFloat(630 * since * since)
        for i in 0..<count {
            let angle = -Double.pi * noise(seed + i)
            let speed = power * (0.4 + noise(seed + i * 3))
            let x = from.x + CGFloat(noise(seed + i * 7) - 0.5) * spread + CGFloat(cos(angle) * speed * since)
            let y = from.y + CGFloat(sin(angle) * speed * since) + fall
            let side = 9 + 13 * CGFloat(noise(seed + i * 5))
            var one = context
            one.opacity = 1 - Cine.ramp(since, 0.9, 1.3, .linear)
            one.translateBy(x: x, y: y)
            one.rotate(by: .radians(since * 9 * (noise(seed + i) - 0.5)))
            one.draw(Image("fx-chip-\(1 + i % 4)"), in: CGRect(x: -side / 2, y: -side / 2, width: side, height: side))
        }
    }

    /// A steady number in 0..<1 for an index.
    private static func noise(_ n: Int) -> Double {
        let x = sin(Double(n) * 127.1 + 3.7) * 43758.5453
        return x - x.rounded(.down)
    }
}
