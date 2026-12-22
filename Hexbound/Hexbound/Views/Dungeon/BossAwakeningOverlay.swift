import SwiftUI

/// The next boss awakens (canvas board Б5, 2026-12-20; Art: "the reveal of a
/// new boss should be a really cool animation, like creating a hero — not
/// just circles"). Replaces the generic unlock ring for bosses:
///
///   0.4 s  in the dark of the pit, a wax seal with the stage's number hangs
///          on four chains
///   0.9 s  it shakes harder and harder, light leaks round it, the wax cracks
///   1.3 s  the chains snap one by one; at 2.5 s the seal bursts apart
///   2.8 s  the boss rises out of the dark as a silhouette with a rim of fire
///   4.0 s  its colour runs up it from the feet
///   4.8 s  NEW BOSS AWAKENS, the name slams onto its gold plate, its numbers
///   5.7 s  the letterbox opens: FIGHT NOW / LATER
///
/// One clock; a tap jumps to the end. Reduce Motion: the end. Playing it
/// counts as the boss's first reveal, so the dossier's own reveal
/// (`BossRevealOverlayView`) does not play again for it.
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

    private static let burstAt: Double = 2.5
    private static let riseAt: Double = 2.8
    private static let colourAt: Double = 4.0
    private static let slamAt: Double = 5.0
    private static let buttonsAt: Double = 5.7
    private static let end: Double = 6.2

    /// The chains, from the seal to the screen's corners: angle, the moment it snaps.
    private static let chains: [(angle: Double, snap: Double)] = [(45, 1.3), (-45, 1.7), (135, 2.1), (-135, burstAt)]

    /// The seal's four quarters when it bursts: polygon, where it flies (× the seal), turn.
    private static let quarters: [(points: [CGPoint], dx: CGFloat, dy: CGFloat, turn: Double)] = [
        ([CGPoint(x: 0, y: 0), CGPoint(x: 0.5, y: 0), CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0, y: 0.5)], -1.0, -1.1, -40),
        ([CGPoint(x: 0.5, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 0.5), CGPoint(x: 0.5, y: 0.5)], 1.0, -1.1, 40),
        ([CGPoint(x: 0, y: 0.5), CGPoint(x: 0.5, y: 0.5), CGPoint(x: 0.5, y: 1), CGPoint(x: 0, y: 1)], -1.05, 1.1, 30),
        ([CGPoint(x: 0.5, y: 0.5), CGPoint(x: 1, y: 0.5), CGPoint(x: 1, y: 1), CGPoint(x: 0.5, y: 1)], 1.05, 1.1, -30)
    ]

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
        let shake = Cine.sum(Cine.shake(t, at: Self.burstAt, length: 0.4, amplitude: 9),
                             Cine.shake(t, at: Self.slamAt, length: 0.22, amplitude: 3))
        let flash = max(Cine.pulse(t, Self.burstAt - 0.02, Self.burstAt + 0.04, Self.burstAt + 0.35) * 0.8,
                        Cine.pulse(t, Self.slamAt - 0.02, Self.slamAt + 0.05, Self.slamAt + 0.3) * 0.3)
        let bars = Cine.ramp(t, 0, 0.4) * (1 - Cine.ramp(t, Self.buttonsAt - 0.1, Self.buttonsAt + 0.3))
        return ZStack {
            DarkFantasyTheme.bgAbyss
            ZStack {
                pit(t: t, size: size)
                rising(t: t, size: size)
                seal(t: t, size: size)
                title(t: t, size: size, insets: insets)
            }
            .offset(shake)
            CineLetterbox(amount: bars, insets: insets, top: "\(dungeonName.uppercased()) · STAGE \(boss.id)",
                          bottom: t < Self.buttonsAt ? "Tap to skip" : nil)
            DarkFantasyTheme.bossCrackCore
                .opacity(flash)
                .allowsHitTesting(false)
            buttons(t: t, insets: insets)
            DarkFantasyTheme.bgAbyss
                .opacity(1 - Cine.ramp(t, 0, 0.3))
                .allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
    }

    /// The pit in the dark, red light round the seal; brighter once the boss stands.
    private func pit(t: Double, size: CGSize) -> some View {
        let lit = Cine.ramp(t, Self.slamAt - 0.3, Self.slamAt + 0.3)
        let burstLight = Cine.pulse(t, Self.burstAt - 0.05, Self.burstAt + 0.1, Self.burstAt + 0.7)
        return ZStack {
            BossPitBackdrop(dungeonId: dungeonId, bossIndex: boss.id, embers: lit > 0.5 ? DarkFantasyTheme.bossEmberRim : nil)
            DarkFantasyTheme.bgAbyss
                .opacity(Double(Cine.mix(0.72, 0.3, lit)) - burstLight * 0.4)
            RadialGradient(colors: [DarkFantasyTheme.bossSealGlow.opacity(0.55), DarkFantasyTheme.bossSealGlow.opacity(0)],
                           center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: size.width * 0.75)
                .opacity(1 - lit * 0.6)
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.6), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0.3),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.1), location: 0.62),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
        }
    }

    // MARK: The seal on its chains

    private func seal(t: Double, size: CGSize) -> some View {
        let centre = CGPoint(x: size.width / 2, y: size.height * 0.45)
        let sealSize: CGFloat = 150
        let appear = Cine.ramp(t, 0.4, 0.8, .easeOut)
        let strain = Cine.ramp(t, 0.9, Self.burstAt, .easeIn)
        let jitter = t > 0.9 && t < Self.burstAt
            ? CGSize(width: CGFloat(sin(t * 47)) * Cine.mix(0.8, 4.5, strain),
                     height: CGFloat(cos(t * 39)) * Cine.mix(0.5, 3, strain))
            : .zero
        let whole = t < Self.burstAt
        let cracked = Cine.ramp(t, 2.0, 2.1)
        let burst = Cine.ramp(t, Self.burstAt, Self.burstAt + 0.8, .easeOut)
        let ring = Cine.ramp(t, Self.burstAt, Self.burstAt + 0.6)
        let reach = hypot(size.width, size.height)
        return ZStack {
            ForEach(Self.chains.indices, id: \.self) { i in
                chain(Self.chains[i].angle, snap: Self.chains[i].snap, t: t, length: reach, centre: centre)
            }
            // Light leaking round the wax as it strains.
            RadialGradient(colors: [DarkFantasyTheme.bossCrackFire.opacity(0.85),
                                    DarkFantasyTheme.bossCrackEdge.opacity(0.35),
                                    DarkFantasyTheme.bossCrackEdge.opacity(0)],
                           center: .center, startRadius: 0, endRadius: 130)
                .frame(width: 260, height: 260)
                .position(centre)
                .opacity(whole ? strain : 0)
            ZStack {
                Image("rush2-map-seal")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                Text("\(boss.id)")
                    .font(DarkFantasyTheme.combatCalloutLarge)
                    .foregroundStyle(DarkFantasyTheme.bossSealInk)
                    .shadow(color: DarkFantasyTheme.bossSealEdge.opacity(0.4), radius: 0, y: 1)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 0, y: -1)
                    .opacity(1 - cracked)
                Image("gate-seal-broken")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .opacity(cracked)
            }
            .frame(width: sealSize, height: sealSize)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 6, y: 4)
            // VFX: the seal swells as it appears.
            .scaleEffect(Cine.mix(0.7, 1, appear))
            .position(x: centre.x + jitter.width, y: centre.y + jitter.height)
            .opacity(whole ? appear : 0)
            ForEach(Self.quarters.indices, id: \.self) { i in
                let q = Self.quarters[i]
                Image("gate-seal-broken")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: sealSize, height: sealSize)
                    .clipShape(ShardShape(points: q.points))
                    .rotationEffect(.degrees(q.turn * burst))
                    .offset(x: q.dx * sealSize * CGFloat(burst), y: q.dy * sealSize * CGFloat(burst))
                    .position(centre)
                    .opacity(whole ? 0 : 1 - Cine.ramp(t, Self.burstAt + 0.4, Self.burstAt + 0.8))
            }
            CineSprite(asset: "fx-ring", size: 260, opacity: whole ? 0 : 1 - ring, scale: Cine.mix(0.3, 3.2, ring))
                .position(centre)
            CineSprite(asset: "fx-sparks", size: 320,
                       opacity: Cine.pulse(t, Self.burstAt - 0.02, Self.burstAt + 0.06, Self.burstAt + 0.45),
                       scale: Cine.mix(0.3, 1.6, Cine.ramp(t, Self.burstAt, Self.burstAt + 0.45)))
                .position(centre)
        }
    }

    /// One chain from the seal to a corner. It tightens, snaps and flies off
    /// along itself; sparks where it broke.
    private func chain(_ angle: Double, snap: Double, t: Double, length: CGFloat, centre: CGPoint) -> some View {
        let fly = Cine.ramp(t, snap, snap + 0.45, .easeOut)
        let tense = Cine.pulse(t, snap - 0.25, snap - 0.02, snap)
        let shown = Cine.ramp(t, 0.5, 0.9) * (1 - fly)
        let radians = angle * .pi / 180
        let broke = CGPoint(x: centre.x - CGFloat(sin(radians)) * 92, y: centre.y + CGFloat(cos(radians)) * 92)
        return ZStack {
            CineChain()
                .frame(width: 26, height: length)
                .offset(y: 40 - CGFloat(tense) * 6 + CGFloat(fly) * 170)
                .rotationEffect(.degrees(angle), anchor: .top)
                .position(x: centre.x, y: centre.y + length / 2)
                .opacity(shown)
            CineSprite(asset: "fx-sparks", size: 84,
                       opacity: Cine.pulse(t, snap - 0.02, snap + 0.04, snap + 0.3),
                       scale: Cine.mix(0.3, 1.2, Cine.ramp(t, snap, snap + 0.3)))
                .position(broke)
        }
    }

    // MARK: The boss rising

    private func rising(t: Double, size: CGSize) -> some View {
        let w = size.width
        let bossW = min(w * 0.84, 360)
        let bossH = bossW * 1.08
        let floorY = size.height * 0.62
        let rise = Cine.ramp(t, Self.riseAt, Self.riseAt + 1.0, .easeOut)
        let wipe = Cine.ramp(t, Self.colourAt, Self.colourAt + 0.6, .easeInOut)
        let aura = Cine.ramp(t, Self.colourAt + 0.5, Self.slamAt + 0.2)
        return ZStack {
            RadialGradient(colors: [DarkFantasyTheme.bossEmberRim.opacity(0.45), DarkFantasyTheme.bossEmberRim.opacity(0)],
                           center: .center, startRadius: 0, endRadius: bossW * 0.6)
                .frame(width: bossW * 1.25, height: bossW * 1.25)
                .position(x: w / 2, y: floorY - bossH * 0.5)
                .opacity(aura)
            CineFloorShadow()
                .frame(width: bossW * 0.72, height: 36)
                .position(x: w / 2, y: floorY)
                .opacity(rise)
            ZStack {
                CineBoss(boss: boss)
                    .colorMultiply(DarkFantasyTheme.bgAbyss)
                    .shadow(color: DarkFantasyTheme.bossEmberRim.opacity(0.95), radius: 2)
                    .shadow(color: DarkFantasyTheme.bossEmberRim.opacity(0.5), radius: 12)
                // Colour runs up from the feet, a hot line at its edge.
                CineBoss(boss: boss)
                    .mask(alignment: .bottom) {
                        Rectangle().frame(height: bossH * CGFloat(wipe))
                    }
                Capsule()
                    .fill(LinearGradient(colors: [DarkFantasyTheme.bossCrackCore.opacity(0), DarkFantasyTheme.bossCrackCore,
                                                  DarkFantasyTheme.bossCrackCore.opacity(0)],
                                         startPoint: .leading, endPoint: .trailing))
                    .frame(width: bossW * 1.05, height: 5)
                    .shadow(color: DarkFantasyTheme.bossCrackFire, radius: 8)
                    .offset(y: bossH / 2 - bossH * CGFloat(wipe))
                    .opacity(wipe > 0 && wipe < 1 ? 1 : 0)
            }
            .frame(width: bossW, height: bossH)
            .position(x: w / 2, y: floorY - bossH / 2 + Cine.mix(46, 0, rise))
            .opacity(rise)
        }
    }

    // MARK: Name and numbers

    private func title(t: Double, size: CGSize, insets: EdgeInsets) -> some View {
        let w = size.width
        let floorY = size.height * 0.62
        let plateW = min(w - 32, 380)
        let badge = Cine.ramp(t, Self.slamAt - 0.2, Self.slamAt + 0.1)
        let slam = Cine.ramp(t, Self.slamAt - 0.16, Self.slamAt, .easeIn)
        let puff = Cine.ramp(t, Self.slamAt, Self.slamAt + 0.6)
        let puffOpacity = Cine.pulse(t, Self.slamAt - 0.02, Self.slamAt + 0.08, Self.slamAt + 0.6) * 0.9
        let tags = Cine.ramp(t, Self.slamAt + 0.3, Self.slamAt + 0.6)
        return ZStack {
            Text("New Boss Awakens")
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
            CineSprite(asset: "fx-dust-1", size: 96, opacity: puffOpacity, scale: Cine.mix(0.4, 1.5, puff))
                .position(x: w / 2 - plateW / 2 + 14, y: floorY + 44)
            CineSprite(asset: "fx-dust-2", size: 96, opacity: puffOpacity, scale: Cine.mix(0.4, 1.5, puff))
                .position(x: w / 2 + plateW / 2 - 14, y: floorY + 44)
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
                        Text(boss.isRealBoss ? "FIGHT BOSS" : "FIGHT NOW")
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
                .accessibilityLabel(Text(energyCost.map { "Fight \(boss.name) now, costs \($0) energy" } ?? "Fight \(boss.name) now"))

                Button { onLater() } label: {
                    Text("Later")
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
        // The awakening is this boss's reveal: the dossier won't stage its own.
        UserDefaults.standard.set(true, forKey: "bossRevealSeen_\(boss.name)_\(boss.id)")
        AudioManager.shared.duckBGM(for: .ceremony)
        if reduceMotion {
            HapticManager.legendaryReveal()
            SFXManager.shared.play(.dungeonBossAppear)
            return
        }
        SFXManager.shared.play(.chainRattle)
        cues = Task { @MainActor in
            for (index, chain) in Self.chains.enumerated() where index < Self.chains.count - 1 {
                await cue(at: chain.snap) {
                    HapticManager.medium()
                    SFXManager.shared.play(.chainBreak)
                }
            }
            await cue(at: Self.burstAt) {
                HapticManager.heavy()
                SFXManager.shared.play(.rockCrumble)
            }
            await cue(at: Self.riseAt) { SFXManager.shared.play(.creatureGrowl) }
            await cue(at: Self.slamAt) {
                HapticManager.legendaryReveal()
                SFXManager.shared.play(.dungeonBossAppear)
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
        SFXManager.shared.play(.dungeonBossAppear)
    }
}

/// The crest's chain (`crest-chain`), repeated down its length.
struct CineChain: View {
    var body: some View {
        Canvas { context, size in
            let link = context.resolve(Image("crest-chain"))
            let natural = link.size
            guard natural.width > 0, natural.height > 0 else { return }
            let height = natural.height * size.width / natural.width
            var y: CGFloat = 0
            while y < size.height {
                context.draw(link, in: CGRect(x: 0, y: y, width: size.width, height: height))
                y += height * 0.94
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
