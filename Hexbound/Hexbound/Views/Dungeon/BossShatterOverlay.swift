import SwiftUI

/// The killing blow on a dungeon boss (canvas board Б4, 2026-12-20; Art: "a
/// short destruction animation before the victory modal — now it's just a
/// crossed-out boss"). Full screen while the match settles, over the boss's
/// pit:
///
///   0.05 s  the last blow cuts across it (`fx-slash`), the screen jolts
///   0.45 s  fire runs through cracks in its body (`fx-crack-great`, cut to
///           the boss's own shape)
///   1.2 s   it breaks: seven pieces fly apart, chips, sparks, a shock ring,
///           ash rising, embers on the floor where it stood
///   2.05 s  SLAIN stamps down (`rush2-stamp-slain`)
///   2.6 s   the stamp settles, the fight in three tags, "Counting the spoils…"
///
/// The fight's view model holds the KO beat long enough for the stamp
/// (`DiceBattleViewModel.finish`); the victory screen follows in the dungeon.
/// Reduce Motion: the last frame.
struct BossShatterOverlay: View {
    let boss: BossInfo
    var dungeonId: String?
    let rounds: Int
    let dealt: Int
    let taken: Int
    let counting: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var cues: Task<Void, Never>?

    // Explicit init — the `@State private` vars would make the memberwise one private.
    init(boss: BossInfo, dungeonId: String? = nil, rounds: Int, dealt: Int, taken: Int, counting: Bool) {
        self.boss = boss
        self.dungeonId = dungeonId
        self.rounds = rounds
        self.dealt = dealt
        self.taken = taken
        self.counting = counting
    }

    private static let blowAt: Double = 0.05
    private static let breakAt: Double = 1.2
    private static let stampAt: Double = 2.05
    private static let settleAt: Double = 2.6

    /// The pieces: a polygon over the figure (unit coordinates), where it flies
    /// (a share of the figure's width) and how far it turns.
    private struct Shard {
        let points: [CGPoint]
        let dx: CGFloat
        let dy: CGFloat
        let turn: Double
    }

    private static let shards: [Shard] = [
        Shard(points: [CGPoint(x: 0, y: 0), CGPoint(x: 0.48, y: 0), CGPoint(x: 0.42, y: 0.3), CGPoint(x: 0, y: 0.38)],
              dx: -0.47, dy: -0.59, turn: -38),
        Shard(points: [CGPoint(x: 0.48, y: 0), CGPoint(x: 1, y: 0), CGPoint(x: 1, y: 0.34), CGPoint(x: 0.58, y: 0.28), CGPoint(x: 0.42, y: 0.3)],
              dx: 0.44, dy: -0.66, turn: 32),
        Shard(points: [CGPoint(x: 0, y: 0.38), CGPoint(x: 0.42, y: 0.3), CGPoint(x: 0.4, y: 0.58), CGPoint(x: 0, y: 0.66)],
              dx: -0.59, dy: -0.12, turn: -60),
        Shard(points: [CGPoint(x: 0.42, y: 0.3), CGPoint(x: 0.58, y: 0.28), CGPoint(x: 1, y: 0.34), CGPoint(x: 1, y: 0.6),
                       CGPoint(x: 0.62, y: 0.62), CGPoint(x: 0.4, y: 0.58)],
              dx: 0.53, dy: -0.09, turn: 48),
        Shard(points: [CGPoint(x: 0, y: 0.66), CGPoint(x: 0.4, y: 0.58), CGPoint(x: 0.46, y: 0.82), CGPoint(x: 0, y: 1)],
              dx: -0.5, dy: 0.47, turn: -24),
        Shard(points: [CGPoint(x: 0.4, y: 0.58), CGPoint(x: 0.62, y: 0.62), CGPoint(x: 0.66, y: 1), CGPoint(x: 0, y: 1),
                       CGPoint(x: 0.46, y: 0.82)],
              dx: 0.06, dy: 0.66, turn: 18),
        Shard(points: [CGPoint(x: 0.62, y: 0.62), CGPoint(x: 1, y: 0.6), CGPoint(x: 1, y: 1), CGPoint(x: 0.66, y: 1)],
              dx: 0.56, dy: 0.5, turn: 40)
    ]

    /// Chips of the boss thrown out of the break: sprite, where it lands, turn.
    private static let chips: [(asset: String, dx: CGFloat, dy: CGFloat, turn: Double)] = [
        ("fx-chip-1", -0.53, -0.38, 220), ("fx-chip-2", 0.47, -0.47, -260), ("fx-chip-3", -0.41, 0.34, 180),
        ("fx-chip-4", 0.53, 0.28, -200), ("fx-chip-2", -0.12, -0.66, 300), ("fx-chip-1", 0.19, 0.59, -160)
    ]

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            TimelineView(.animation) { timeline in
                let t = reduceMotion ? 6 : timeline.date.timeIntervalSince(start)
                scene(t: t, size: size)
            }
        }
        .ignoresSafeArea()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(boss.name) slain in \(rounds) rounds. Dealt \(dealt), took \(taken)."))
        .onAppear { run() }
        .onDisappear { cues?.cancel() }
    }

    // MARK: - Scene

    private func scene(t: Double, size: CGSize) -> some View {
        let shake = Cine.sum(Cine.shake(t, at: Self.blowAt + 0.03, length: 0.3, amplitude: 5),
                             Cine.shake(t, at: Self.breakAt, length: 0.35, amplitude: 9),
                             Cine.shake(t, at: Self.stampAt + 0.12, length: 0.22, amplitude: 4))
        let flash = max(Cine.pulse(t, Self.blowAt, Self.blowAt + 0.05, Self.blowAt + 0.3) * 0.4,
                        Cine.pulse(t, Self.breakAt - 0.02, Self.breakAt + 0.04, Self.breakAt + 0.3) * 0.75)
        return ZStack {
            DarkFantasyTheme.bgAbyss
            ZStack {
                pit(t: t)
                figureLayer(t: t, size: size)
                pieces(t: t, size: size)
                slain(t: t, size: size)
            }
            .offset(shake)
            DarkFantasyTheme.bossCrackCore
                .opacity(flash)
                .allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
    }

    private func pit(t: Double) -> some View {
        ZStack {
            BossPitBackdrop(dungeonId: dungeonId, bossIndex: boss.id)
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.75), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.2), location: 0.3),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.25), location: 0.6),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
            // The room darkens once the boss is gone, so SLAIN reads.
            DarkFantasyTheme.bgAbyss.opacity(Cine.ramp(t, Self.breakAt + 0.4, Self.settleAt + 0.4) * 0.45)
        }
    }

    // MARK: The boss, struck and cracking

    private func figureLayer(t: Double, size: CGSize) -> some View {
        let geo = Self.figure(in: size)
        let hit = Cine.pulse(t, Self.blowAt, Self.blowAt + 0.06, Self.blowAt + 0.4)
        let crack = Cine.ramp(t, 0.45, Self.breakAt, .easeOut)
        let tremble = t > 0.6 && t < Self.breakAt ? CGFloat(sin(t * 70)) * 2.2 : 0
        let whole = t < Self.breakAt
        let slash = Cine.ramp(t, Self.blowAt, Self.blowAt + 0.16, .easeOut)
        let slashFade = 1 - Cine.ramp(t, Self.blowAt + 0.16, Self.blowAt + 0.45)
        return ZStack {
            CineFloorShadow()
                .frame(width: geo.width * 0.72, height: 36)
                .position(x: size.width / 2, y: geo.floor)
                .opacity(whole ? 1 : 0)
            // Embers on the floor where it stood.
            RadialGradient(colors: [DarkFantasyTheme.bossCrackFire.opacity(0.75),
                                    DarkFantasyTheme.bossCrackEdge.opacity(0.25),
                                    DarkFantasyTheme.bossCrackEdge.opacity(0)],
                           center: .center, startRadius: 0, endRadius: geo.width * 0.42)
                .frame(width: geo.width * 0.9, height: 120)
                .position(x: size.width / 2, y: geo.floor)
                .opacity(Cine.pulse(t, Self.breakAt - 0.05, Self.breakAt + 0.1, Self.breakAt + 1.4))
            ZStack {
                CineBoss(boss: boss)
                    .brightness(-0.18 * crack)
                CineBoss(boss: boss, style: .hit)
                    .opacity(hit * 0.65)
                cracks(scale: Cine.mix(0.35, 1.3, crack))
                    .opacity(crack)
            }
            .frame(width: geo.width, height: geo.height, alignment: .bottom)
            .position(x: size.width / 2 + tremble, y: geo.floor - geo.height / 2)
            .opacity(whole ? 1 : 0)
            // The last blow: the painted slash across the body.
            CineSprite(asset: "fx-slash", size: geo.width * 1.05, opacity: t >= Self.blowAt ? slashFade : 0)
                .scaleEffect(x: Cine.mix(0.2, 1.15, slash), y: 1)
                .rotationEffect(.degrees(-24))
                .position(x: size.width / 2, y: geo.floor - geo.height * 0.48)
        }
    }

    /// Fire through the cracks, kept to the boss's own outline.
    private func cracks(scale: CGFloat) -> some View {
        LinearGradient(colors: [DarkFantasyTheme.bossCrackCore, DarkFantasyTheme.bossCrackFire, DarkFantasyTheme.bossCrackEdge],
                       startPoint: .top, endPoint: .bottom)
            .mask {
                Image("fx-crack-great")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .scaleEffect(scale)          // VFX: the cracks spread
            }
            .mask { CineBoss(boss: boss) }
            .shadow(color: DarkFantasyTheme.bossCrackFire.opacity(0.9), radius: 4)
            .shadow(color: DarkFantasyTheme.bossCrackEdge.opacity(0.6), radius: 10)
            .allowsHitTesting(false)
    }

    // MARK: The break

    private func pieces(t: Double, size: CGSize) -> some View {
        let geo = Self.figure(in: size)
        let centre = CGPoint(x: size.width / 2, y: geo.floor - geo.height * 0.5)
        let fly = Cine.ramp(t, Self.breakAt, Self.breakAt + 1.25, .easeOut)
        let fade = 1 - Cine.ramp(t, Self.breakAt + 0.75, Self.breakAt + 1.25)
        let broken = t >= Self.breakAt
        let ring = Cine.ramp(t, Self.breakAt, Self.breakAt + 0.6)
        let chip = Cine.ramp(t, Self.breakAt, Self.breakAt + 0.8, .easeOut)
        return ZStack {
            ForEach(Self.shards.indices, id: \.self) { i in
                let s = Self.shards[i]
                CineBoss(boss: boss)
                    .brightness(-0.1)
                    .frame(width: geo.width, height: geo.height, alignment: .bottom)
                    .clipShape(ShardShape(points: s.points))
                    .shadow(color: DarkFantasyTheme.bossCrackFire.opacity(0.9), radius: 3)
                    .rotationEffect(.degrees(s.turn * fly))
                    .offset(x: s.dx * geo.width * CGFloat(fly),
                            y: s.dy * geo.width * CGFloat(fly) + geo.width * 0.3 * CGFloat(fly * fly))
                    .position(x: size.width / 2, y: geo.floor - geo.height / 2)
                    .opacity(broken ? fade : 0)
            }
            ForEach(Self.chips.indices, id: \.self) { i in
                let c = Self.chips[i]
                CineSprite(asset: c.asset, size: 30, opacity: broken ? 1 - Cine.ramp(t, Self.breakAt + 0.4, Self.breakAt + 0.8) : 0,
                           rotation: c.turn * chip)
                    .position(x: centre.x + c.dx * geo.width * CGFloat(chip),
                              y: centre.y + c.dy * geo.width * CGFloat(chip))
            }
            ForEach(0..<3, id: \.self) { k in
                ashPuff(k, t: t, centre: centre)
            }
            CineSprite(asset: "fx-ring", size: 240, opacity: broken ? 1 - ring : 0, scale: Cine.mix(0.3, 2.8, ring))
                .position(centre)
            CineSprite(asset: "fx-sparks", size: 280,
                       opacity: Cine.pulse(t, Self.breakAt - 0.02, Self.breakAt + 0.06, Self.breakAt + 0.45),
                       scale: Cine.mix(0.3, 1.45, Cine.ramp(t, Self.breakAt, Self.breakAt + 0.45)))
                .position(centre)
        }
    }

    /// Ash the broken boss leaves in the air: three puffs, rising and spreading.
    private func ashPuff(_ k: Int, t: Double, centre: CGPoint) -> some View {
        let delay = Double(k) * 0.12
        let rise = Cine.ramp(t, Self.breakAt + 0.05 + delay, Self.breakAt + 1.5 + delay)
        let opacity = Cine.pulse(t, Self.breakAt + delay, Self.breakAt + 0.25 + delay, Self.breakAt + 1.5 + delay) * 0.55
        let side: CGFloat = k == 0 ? -1 : (k == 2 ? 1 : 0)
        let x = centre.x + side * 46 + side * 30 * CGFloat(rise)
        let y = centre.y + 40 - CGFloat(k) * 26 - 130 * CGFloat(rise)
        return CineSprite(asset: k == 1 ? "fx-dust-2" : "fx-dust-1", size: 130, opacity: opacity,
                          scale: Cine.mix(0.6, 1.6, rise), tint: DarkFantasyTheme.bossAsh)
            .position(x: x, y: y)
    }

    // MARK: SLAIN and the fight in numbers

    private func slain(t: Double, size: CGSize) -> some View {
        let w = size.width
        let stampW = min(w * 0.82, 340)
        let stampH = stampW * 0.427
        let slam = Cine.ramp(t, Self.stampAt - 0.15, Self.stampAt, .easeIn)
        let settle = Cine.ramp(t, Self.settleAt, Self.settleAt + 0.5, .easeInOut)
        let y = Cine.mix(size.height * 0.42, size.height * 0.33, settle)
        let puff = Cine.ramp(t, Self.stampAt, Self.stampAt + 0.6)
        let puffOpacity = Cine.pulse(t, Self.stampAt - 0.02, Self.stampAt + 0.08, Self.stampAt + 0.6) * 0.85
        let stats = Cine.ramp(t, Self.settleAt + 0.2, Self.settleAt + 0.55)
        return ZStack {
            CineSprite(asset: "fx-dust-3", size: 140, opacity: puffOpacity, scale: Cine.mix(0.4, 1.7, puff))
                .position(x: w / 2 - stampW * 0.32, y: size.height * 0.42 + 10)
            CineSprite(asset: "fx-dust-3", size: 140, opacity: puffOpacity, scale: Cine.mix(0.4, 1.7, puff))
                .position(x: w / 2 + stampW * 0.32, y: size.height * 0.42 + 10)
            Image("rush2-stamp-slain")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: stampW, height: stampH)
                .shadow(color: DarkFantasyTheme.danger.opacity(0.35), radius: 16)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 6, y: 5)
                // Slam overlay pattern (CLAUDE.md, Motion): from big to rest, then it settles smaller.
                .scaleEffect(Cine.mix(2.3, 1, slam) * Cine.mix(1, 0.82, settle))
                .rotationEffect(.degrees(Cine.mix(-16, -6, slam)))
                .opacity(slam > 0 ? 1 : 0)
                .position(x: w / 2, y: y)
            VStack(spacing: LayoutConstants.spaceMS) {
                HStack(spacing: LayoutConstants.spaceSM) {
                    ForgedTag(text: "\(rounds) \(rounds == 1 ? "ROUND" : "ROUNDS")", ink: DarkFantasyTheme.textPrimary, height: 30)
                    ForgedTag(text: "\(dealt) DEALT", ink: DarkFantasyTheme.goldBright, height: 30)
                    ForgedTag(text: "\(taken) TAKEN",
                              ink: taken == 0 ? DarkFantasyTheme.textStatusGood : DarkFantasyTheme.diceSheetHitText,
                              height: 30)
                }
                Text("Counting the spoils…")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                    .opacity(counting ? 1 : 0)
            }
            .position(x: w / 2, y: size.height * 0.33 + stampH * 0.5 + 50 + Cine.mix(10, 0, stats))
            .opacity(stats)
        }
    }

    // MARK: - Layout and clock

    /// Where the boss stands: its box and the floor line, as in the intro.
    private static func figure(in size: CGSize) -> (width: CGFloat, height: CGFloat, floor: CGFloat) {
        let width = min(size.width * 0.84, 360)
        return (width, width * 1.08, size.height * 0.64)
    }

    private func run() {
        start = Date()
        if reduceMotion {
            HapticManager.stamp()
            SFXManager.shared.play(.sealStamp)
            return
        }
        cues = Task { @MainActor in
            await cue(at: Self.blowAt) {
                HapticManager.heavy()
                SFXManager.shared.play(.hitCritical)
            }
            await cue(at: Self.breakAt) {
                HapticManager.heavy()
                SFXManager.shared.play(.rockCrumble)
            }
            await cue(at: Self.stampAt) {
                HapticManager.stamp()
                SFXManager.shared.play(.sealStamp)
            }
        }
    }

    private func cue(at time: Double, _ action: () -> Void) async {
        let wait = time - Date().timeIntervalSince(start)
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        guard !Task.isCancelled else { return }
        action()
    }
}
