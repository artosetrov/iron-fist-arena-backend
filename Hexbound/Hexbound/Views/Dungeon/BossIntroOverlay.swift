import SwiftUI

/// Before a boss fight (canvas board Б3, 2026-12-20): the letterbox closes in,
/// the boss rises out of the dark of its pit as a silhouette with a rim of
/// light and takes its colour, its name slams onto a gold plate with dust,
/// SPARRING / BOSS and its numbers come up under it, then FIGHT! hits with a
/// shock ring and the screen goes dark into the fight.
///
/// ~2.9 s on one clock; a tap skips it. The run start is already in flight
/// underneath (`prewarmRunIfNeeded`), so the intro costs no network time of
/// its own. Calls `onFinish` once and stays dark until it is taken down.
struct BossIntroOverlay: View {
    let boss: BossInfo
    let stageLabel: String
    var dungeonId: String?
    /// The dungeon's colour: the aura behind the boss.
    var accent: Color
    let onFinish: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var finishedAt: Date?
    @State private var cues: Task<Void, Never>?
    /// Dark for a while and no fight yet: the server is slow, say so.
    @State private var showsWait = false

    // Explicit init — the `@State private` vars would make the memberwise one private.
    init(boss: BossInfo, stageLabel: String, dungeonId: String? = nil,
         accent: Color = DarkFantasyTheme.bossBorderPurple, onFinish: @escaping () -> Void) {
        self.boss = boss
        self.stageLabel = stageLabel
        self.dungeonId = dungeonId
        self.accent = accent
        self.onFinish = onFinish
    }

    private static let length: Double = 2.9
    private static let slamAt: Double = 1.3
    private static let fightAt: Double = 2.15

    var body: some View {
        // Insets from a reader that keeps the safe area (see BossAwakeningOverlay, B49).
        GeometryReader { safe in
            let insets = safe.safeAreaInsets
            GeometryReader { geo in
                let size = geo.size
                TimelineView(.animation) { timeline in
                    let t = reduceMotion ? Self.length - 0.4 : timeline.date.timeIntervalSince(start)
                    let dark = darkness(at: timeline.date, t: t)
                    scene(t: t, size: size, insets: insets, dark: dark)
                }
            }
            .ignoresSafeArea()
        }
        .overlay(alignment: .bottom) {
            if showsWait {
                HexPulseLoader(.compact)
                    .padding(.bottom, LayoutConstants.space2XL)
                    .transition(.opacity)
            }
        }
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(boss.name), level \(boss.level), \(boss.hp) HP"))
        .accessibilityAction(named: Text("Skip intro")) { finish() }
        .onAppear { run() }
        .onDisappear {
            cues?.cancel()
            AudioManager.shared.restoreBGM(for: .ceremony)
        }
    }

    // MARK: - Scene

    private func scene(t: Double, size: CGSize, insets: EdgeInsets, dark: Double) -> some View {
        let shake = Cine.sum(Cine.shake(t, at: Self.slamAt, length: 0.25, amplitude: 4),
                             Cine.shake(t, at: Self.fightAt, length: 0.32, amplitude: 7))
        return ZStack {
            DarkFantasyTheme.bgAbyss
            ZStack {
                stage(t: t, size: size)
                lettering(t: t, size: size)
                fightCall(t: t, size: size)
            }
            .offset(shake)
            CineLetterbox(amount: Cine.ramp(t, 0, 0.35), insets: insets,
                          top: stageLabel, bottom: finishedAt == nil ? tr("Tap to skip", "Нажми, чтобы пропустить") : tr("Entering the ring…", "Выходит в круг…"))
            DarkFantasyTheme.bossCrackCore
                .opacity(Cine.pulse(t, Self.fightAt - 0.05, Self.fightAt + 0.02, Self.fightAt + 0.3) * 0.45)
                .allowsHitTesting(false)
            DarkFantasyTheme.bgAbyss
                .opacity(dark)
                .allowsHitTesting(false)
        }
        .frame(width: size.width, height: size.height)
    }

    /// The pit, the aura, the boss rising out of the dark.
    private func stage(t: Double, size: CGSize) -> some View {
        let w = size.width
        let bossW = min(w * 0.84, 360)
        let bossH = bossW * 1.08
        let floorY = size.height * 0.64
        let rise = Cine.ramp(t, 0.15, 1.1, .easeOut)
        let colour = Cine.ramp(t, 0.85, 1.3, .easeInOut)
        return ZStack {
            BossPitBackdrop(dungeonId: dungeonId, bossIndex: boss.id, embers: colour > 0.5 ? accent : nil)
                .offset(y: Cine.mix(-14, 0, Cine.ramp(t, 0, Self.length, .easeOut)))
                .opacity(Cine.ramp(t, 0, 0.6))
            LinearGradient(
                stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.7), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.15), location: 0.3),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.2), location: 0.6),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.88), location: 1)
                ],
                startPoint: .top, endPoint: .bottom
            )
            RadialGradient(colors: [accent.opacity(0.55), accent.opacity(0)],
                           center: .center, startRadius: 0, endRadius: bossW * 0.62)
                .frame(width: bossW * 1.3, height: bossW * 1.3)
                .position(x: w / 2, y: floorY - bossH * 0.5)
                .opacity(colour * 0.9)
            CineFloorShadow()
                .frame(width: bossW * 0.72, height: 36)
                .position(x: w / 2, y: floorY)
                .opacity(rise)
            ZStack {
                CineBoss(boss: boss)
                    .colorMultiply(DarkFantasyTheme.bgAbyss)
                    .shadow(color: accent.opacity(0.95), radius: 2)
                    .shadow(color: accent.opacity(0.6), radius: 10)
                CineBoss(boss: boss)
                    .opacity(colour)
            }
            .frame(width: bossW, height: bossH, alignment: .bottom)
            .position(x: w / 2, y: floorY - bossH / 2 + Cine.mix(44, 0, rise))
            .opacity(Cine.ramp(t, 0.1, 0.5))
        }
    }

    /// The name on its plate, the tags, the boss's line.
    private func lettering(t: Double, size: CGSize) -> some View {
        let w = size.width
        let floorY = size.height * 0.64
        let plateW = min(w - 32, 380)
        let slam = Cine.ramp(t, Self.slamAt - 0.18, Self.slamAt, .easeIn)
        let puff = Cine.ramp(t, Self.slamAt, Self.slamAt + 0.6)
        let puffOpacity = Cine.pulse(t, Self.slamAt - 0.02, Self.slamAt + 0.08, Self.slamAt + 0.6) * 0.9
        let tags = Cine.ramp(t, 1.45, 1.75)
        return ZStack {
            CineSprite(asset: "fx-dust-1", size: 96, opacity: puffOpacity, scale: Cine.mix(0.4, 1.5, puff))
                .position(x: w / 2 - plateW / 2 + 14, y: floorY + 44)
            CineSprite(asset: "fx-dust-2", size: 96, opacity: puffOpacity, scale: Cine.mix(0.4, 1.5, puff))
                .position(x: w / 2 + plateW / 2 - 14, y: floorY + 44)
            CineNamePlate(name: boss.name)
                .frame(width: plateW)
                .position(x: w / 2, y: floorY + 40 + Cine.mix(-70, 0, slam))
                .opacity(slam > 0 ? 1 : 0)
            CineBossTags(boss: boss)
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
                    .opacity(Cine.ramp(t, 1.65, 2.0))
            }
        }
    }

    /// FIGHT! on the ember plate, slammed down with a shock ring and sparks.
    private func fightCall(t: Double, size: CGSize) -> some View {
        let at = CGPoint(x: size.width / 2, y: size.height * 0.4)
        let slam = Cine.ramp(t, Self.fightAt - 0.15, Self.fightAt, .easeIn)
        let ring = Cine.ramp(t, Self.fightAt, Self.fightAt + 0.5)
        return ZStack {
            CineSprite(asset: "fx-ring", size: 200, opacity: t >= Self.fightAt ? 1 - ring : 0,
                       scale: Cine.mix(0.4, 2.6, ring))
                .position(at)
            CineSprite(asset: "fx-sparks", size: 240,
                       opacity: Cine.pulse(t, Self.fightAt - 0.02, Self.fightAt + 0.06, Self.fightAt + 0.4),
                       scale: Cine.mix(0.3, 1.4, Cine.ramp(t, Self.fightAt, Self.fightAt + 0.4)))
                .position(at)
            Text(tr("Fight!", "В бой!"))
                .font(DarkFantasyTheme.combatCallout)
                .tracking(0.5)
                .foregroundStyle(ForgedPlateFamily.ember.ink)
                .shadow(color: ForgedPlateFamily.ember.inkShadow, radius: 0, y: 1)
                .padding(.horizontal, 40)
                .frame(height: 80)
                .background(ForgedPlate(family: .ember))
                .shadow(color: DarkFantasyTheme.bossEmberRim.opacity(0.6), radius: 18)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 6, y: 4)
                .fixedSize()
                // Slam overlay pattern (CLAUDE.md, Motion): scale from big to rest.
                .scaleEffect(Cine.mix(2.2, 1, slam))
                .rotationEffect(.degrees(-3))
                .opacity(slam > 0 ? 1 : 0)
                .position(at)
        }
    }

    /// Dark at the end, into the fight — or at once after a tap.
    private func darkness(at now: Date, t: Double) -> Double {
        let scripted = Cine.ramp(t, Self.length - 0.35, Self.length, .easeIn)
        guard let finishedAt else { return scripted }
        return max(scripted, min(1, now.timeIntervalSince(finishedAt) / 0.25))
    }

    // MARK: - Clock

    private func run() {
        // Shown again after its end: it only stays dark, and must not hush the fight.
        guard finishedAt == nil else { return }
        start = Date()
        AudioManager.shared.duckBGM(for: .ceremony)
        if reduceMotion {
            HapticManager.heavy()
            SFXManager.shared.play(.gongHit)
            cues = Task { @MainActor in
                try? await Task.sleep(for: .seconds(1.2))
                guard !Task.isCancelled else { return }
                finish()
            }
            return
        }
        SFXManager.shared.play(.creatureGrowl)
        cues = Task { @MainActor in
            await cue(at: Self.slamAt) {
                HapticManager.heavy()
                SFXManager.shared.play(.gongHit)
            }
            await cue(at: Self.fightAt) {
                HapticManager.heavy()
                SFXManager.shared.play(.warDrums)
            }
            await cue(at: Self.length) { finish() }
        }
    }

    private func cue(at time: Double, _ action: () -> Void) async {
        let wait = time - Date().timeIntervalSince(start)
        if wait > 0 { try? await Task.sleep(for: .seconds(wait)) }
        guard !Task.isCancelled, finishedAt == nil else { return }
        action()
    }

    private func finish() {
        guard finishedAt == nil else { return }
        finishedAt = Date()
        cues?.cancel()
        AudioManager.shared.restoreBGM(for: .ceremony)
        onFinish()
        cues = Task { @MainActor in
            try? await Task.sleep(for: .seconds(1.2))
            guard !Task.isCancelled else { return }
            withAnimation(.easeOut(duration: MotionConstants.normal)) { showsWait = true }
        }
    }
}
