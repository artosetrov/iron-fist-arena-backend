//
//  DuelStage.swift
//  Hexbound
//
//  The duel's opening and its end, on stage (Art, 2026-12-20).
//
//  Opening: a heavy war curtain hides the table. Both fighters — as the arched,
//  framed portraits of the fight — slide onto it; the curtain parts on the dice
//  table and each flies into its place and becomes it.
//
//  End: the loser's portrait leaves its place as a hero card, flies to the
//  centre, cracks and is torn apart by fire. A win ends under the emblem
//  (`VictoryEmblem.swift`, 2026-12-26), a loss under the painted DEFEAT banner
//  that drops and sways; then the result screen opens. A dungeon boss falls the
//  same way over his own pit. Leaving an arena duel loses it — the same defeat plays.
//
//  Art: `DuelStage/duel-curtain`, `duel-curtain-right`, `duel-valance`,
//  `duel-banner-defeat` (docs/08_prompts/DUEL_STAGE_PROMPTS.md). The word is
//  typeset in code on the banner's blank band.
//

import SwiftUI

// MARK: - Card

/// A fighter as the hero card from the gate and the arena deck: the frame of
/// their level, the class mat and bust, name and class, the level in the socket.
struct DuelStageCard: View {
    let profile: FighterProfile
    /// The rival faces you.
    var mirrored = false

    /// `CardFrames/card-frame-N` is 300×402.
    static let aspect: CGFloat = 402.0 / 300.0

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width, h = geo.size.height
            let tier = HeroCardTier(level: profile.level)
            let g = tier.geometry
            let win = CGRect(x: g.windowL * w, y: g.windowT * h,
                             width: (g.windowR - g.windowL) * w, height: (g.windowB - g.windowT) * h)
            let bleed = w * LayoutConstants.heroFaceBleed
            ZStack(alignment: .topLeading) {
                HeroCardWell(tier: tier, width: w, height: h)
                HeroCardFace(
                    name: profile.name,
                    characterClass: profile.characterClass,
                    skinKey: profile.avatar,
                    seed: profile.id,
                    mirrored: mirrored,
                    window: win.size,
                    bleed: bleed,
                    hall: profile.hall
                )
                .inShadow(profile.isOutline)
                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
                .offset(x: win.minX - bleed, y: win.minY - bleed)

                Circle()
                    .fill(DarkFantasyTheme.bgAbyss)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)

                Image(tier.asset)
                    .resizable()
                    .frame(width: w, height: h)

                Text("\(profile.level)")
                    .font(DarkFantasyTheme.cardTitle.weight(.bold))
                    .foregroundStyle(tier.levelColor)
                    .monospacedDigit()
                    .minimumScaleFactor(0.6)
                    .frame(width: g.socketR * 2 * w, height: g.socketR * 2 * w)
                    .offset(x: (g.socketX - g.socketR) * w, y: g.socketY * h - g.socketR * w)

                RivalEyeIcon(eye: profile.eye, size: 34)
                    .position(x: w / 2, y: (g.windowB * h + h) / 2)
            }
            .frame(width: w, height: h, alignment: .topLeading)
        }
        .aspectRatio(1 / Self.aspect, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(profile.name)\(RivalEye.spoken(profile.eye)), level \(profile.level) \(profile.characterClass.displayName)")
    }
}

extension View {
    /// The hero's outline is the hero with the light gone out of him: violet and dark. Everybody else
    /// goes without the filters: a portrait would be drawn aside through three of them for nothing.
    @ViewBuilder
    func inShadow(_ isOutline: Bool) -> some View {
        if isOutline {
            saturation(0.2)
                .colorMultiply(DarkFantasyTheme.blastArcaneLight)
                .brightness(-0.12)
        } else {
            self
        }
    }
}

// MARK: - Shared timing helpers

private enum StageEase {
    static func clamp(_ x: Double) -> Double { min(1, max(0, x)) }
    /// 0…1 over [start, start + length].
    static func phase(_ t: Double, _ start: Double, _ length: Double) -> Double { clamp((t - start) / length) }
    /// Overshoots a little, then settles.
    static func outBack(_ x: Double) -> Double {
        let c1 = 1.4, c3 = c1 + 1
        return 1 + c3 * pow(x - 1, 3) + c1 * pow(x - 1, 2)
    }
    static func lerp(_ a: CGFloat, _ b: CGFloat, _ x: Double) -> CGFloat { a + (b - a) * CGFloat(x) }
}

/// Converts the duel's window-space portrait frames into this overlay's space.
private struct StageSpace {
    let origin: CGPoint
    func local(_ r: CGRect?) -> CGRect? { r.map { $0.offsetBy(dx: -origin.x, dy: -origin.y) } }
}

// MARK: - The curtain itself

/// The two drapes, the valance and the dark behind them, over the whole space given.
/// One view for the arena, where it falls shut, and for the duel, where it parts:
/// the cut between the two screens must not show. Change `isOpen` in `withAnimation`.
///
/// Whom you fight, that curtain hangs (Art, 2026-12-25): `race` is the rival's.
/// Every race's art shares one frame, so nothing here depends on it.
struct DuelDrapes: View {
    let race: CharacterOrigin
    let isOpen: Bool

    /// The left drape, the right one (painted as a left one) and the valance.
    private static func art(_ race: CharacterOrigin) -> (left: String, right: String, valance: String) {
        // The bloody velvet is the humans'.
        let tail = race == .human ? "" : "-\(race.rawValue)"
        return ("duel-curtain\(tail)", "duel-curtain-right\(tail)", "duel-valance\(tail)")
    }

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            let half = size.width / 2
            let art = Self.art(race)
            ZStack {
                // Solid: the drapes are burnt through, and the holes must not
                // show the duel being built behind them.
                DarkFantasyTheme.bgAbyss.opacity(isOpen ? 0 : 1)
                // Old, burnt and filthy (Art, 2026-12-25). Two paintings, so the holes and
                // the bloody hands don't mirror each other. The ragged edges overlap by
                // 40 pt, or the closed curtain gapes in the middle.
                HStack(spacing: -40) {
                    Image(art.left).resizable()
                        .frame(width: half + 38, height: size.height + 40)
                        .offset(x: isOpen ? -(half + 50) : 0)
                    Image(art.right).resizable()
                        .scaleEffect(x: -1, y: 1)
                        .frame(width: half + 38, height: size.height + 40)
                        .offset(x: isOpen ? half + 50 : 0)
                }
                .frame(width: size.width + 36)
                Image(art.valance).resizable()
                    .scaledToFit()
                    .frame(width: size.width + 24)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .offset(y: isOpen ? -size.width * 0.45 : 0)
            }
            .frame(width: size.width, height: size.height)
        }
    }
}

// MARK: - Opening: the curtain

struct DuelCurtainIntro: View {
    let player: FighterProfile?
    let enemy: FighterProfile?
    /// Whose curtain it is.
    let race: CharacterOrigin
    /// The arena shut this curtain on the two cards a moment ago: no cards and no VS
    /// again, it just parts.
    var isShut = false
    /// The 3D table is on the stage behind the curtain.
    var stageReady: () -> Bool = { true }
    /// A live duel waits for the rival: the curtain stays shut on the player's own
    /// card, and the rival's card comes in when he sits down (`LiveDuelWait.swift`).
    var holds: () -> Bool = { false }
    /// Whoever sat down, as the table now knows him (this view's own `enemy` is
    /// the one it was opened with).
    var arrived: () -> FighterProfile? = { nil }
    /// Where each portrait sits, in window coordinates (read once the curtain parts).
    let portraitFrame: (DuelSide) -> CGRect?
    /// The cards have landed on the portraits: show the real ones under them.
    var onLand: () -> Void = {}
    let onDone: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The card's portrait reads the cache; `ImageRenderer` has no environment of its own.
    @Environment(GameDataCache.self) private var cache

    // Performance pass (2026-12-20, Art: "the curtain stutters"): no per-frame
    // body. Each beat flips a state inside `withAnimation`, so only offsets,
    // scales, rotations and opacities animate — the render server interpolates
    // them. The cards and the VS are drawn once into images (their shadows
    // baked in), and the drapes carry no live shadow.
    @State private var cardsIn = false
    @State private var enemyIn = false
    @State private var open = false
    @State private var fly = false
    @State private var landed = false
    @State private var targets: [DuelSide: CGRect] = [:]
    @State private var cardImages: [DuelSide: UIImage] = [:]
    @State private var vsImage: UIImage?
    @State private var origin: CGPoint = .zero
    /// The width the cards were drawn at, for one drawn again.
    @State private var lastCardWidth: CGFloat = 0

    /// The beats, in seconds.
    private static let parts = 1.15, flyAt = 1.55, done = 2.35
    /// Room around a pre-rendered card for its baked shadow.
    private static let shadowPad: CGFloat = 52

    var body: some View {
        GeometryReader { geo in
            let size = geo.size
            ZStack {
                DuelDrapes(race: race, isOpen: open)
                cards(size)
                if let vsImage {
                    Image(uiImage: vsImage)
                        .opacity(cardsIn && !fly ? 1 : 0)
                        .position(x: size.width / 2, y: size.height * 0.49)
                }
            }
            .frame(width: size.width, height: size.height)
            .onAppear { prepare(cardWidth: Self.cardWidth(size)) }
        }
        // Kept live, not read once on appear: the duel screen is often still
        // sliding in then, and an origin from mid-push sent the cards wide of
        // the portraits (Art, 2026-12-20).
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { await play() }
    }

    private static func cardWidth(_ size: CGSize) -> CGFloat { min(size.width * 0.44, 190) }

    @ViewBuilder
    private func cards(_ size: CGSize) -> some View {
        let cw = Self.cardWidth(size)
        ForEach([DuelSide.enemy, .player], id: \.self) { side in
            if let image = cardImages[side] {
                let shown = side == .enemy ? enemyIn : cardsIn
                let rest = side == .enemy
                    ? CGPoint(x: size.width * 0.66, y: size.height * 0.36)
                    : CGPoint(x: size.width * 0.34, y: size.height * 0.62)
                let from = side == .enemy
                    ? CGPoint(x: size.width + cw, y: size.height * 0.18)
                    : CGPoint(x: -cw, y: size.height * 0.82)
                let target = targets[side].map { $0.offsetBy(dx: -origin.x, dy: -origin.y) }
                let end = target.map { CGPoint(x: $0.midX, y: $0.midY) } ?? rest
                // The same arched portrait as in the fight: it lands at its size, 1:1.
                let endScale = target.map { $0.width / cw } ?? 0.6
                let at = fly ? end : (shown ? rest : from)
                let tilt: Double = side == .enemy ? 6 : -6
                Image(uiImage: image)
                    .rotationEffect(.degrees(fly ? 0 : tilt))
                    .scaleEffect(fly ? endScale : 1)
                    .position(at)
                    .opacity(landed ? 0 : 1)
            }
        }
    }

    /// Cards and VS drawn once, with their shadows baked in.
    @MainActor
    private func prepare(cardWidth cw: CGFloat, only: DuelSide? = nil, enemyNow: FighterProfile? = nil) {
        guard !reduceMotion, !isShut, cw > 0 else { return }
        lastCardWidth = cw
        // The fighters come on as the arched, framed portraits they'll be in
        // the fight, not as gate cards: what lands is what stays (Art, 2026-12-21).
        for side in [DuelSide.player, .enemy] where only == nil || only == side {
            guard let profile = side == .player ? player : (enemyNow ?? enemy) else { continue }
            let renderer = ImageRenderer(content:
                DuelFighterCard(
                    side: side,
                    profile: profile,
                    currentHp: 1,
                    maxHp: 1,
                    tileSizeOverride: cw,
                    nameInside: true,
                    nameAside: true,
                    arched: true,
                    tileAspect: DiceBattleView.portraitAspect,
                    showsHPBar: false
                )
                    .frame(width: cw)
                    // Dark shade only, no coloured glow: a wide glow outran the
                    // render's bounds and showed as a light square round the
                    // frame (Art, 2026-12-21 screenshot).
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 12, y: 8)
                    .padding(Self.shadowPad)
                    .environment(cache)
            )
            renderer.scale = UIScreen.main.scale
            cardImages[side] = renderer.uiImage
        }
        guard only == nil else { return }
        let vs = ImageRenderer(content: DescentInkedTitle(text: "VS", font: DarkFantasyTheme.depthTitle).padding(16))
        vs.scale = UIScreen.main.scale
        vsImage = vs.uiImage
    }

    private func play() async {
        if reduceMotion {
            try? await Task.sleep(for: .seconds(0.4))
            await waitWhileHeld()
            onLand()
            onDone()
            return
        }
        // Hold the closed curtain while the duel underneath is still being built
        // (3D table, first answer): a busy main thread froze the drapes mid-way
        // and the opening looked hung (Art, 2026-12-20). Wait until frames come
        // on time again, at most 1.5s, then play every beat on a free thread.
        // The table is mounted after the curtain's first frame: until it is
        // there, a calm main thread means nothing.
        var held = 0
        while !stageReady(), held < 50 {
            try? await Task.sleep(for: .milliseconds(30))
            held += 1
        }
        await PerfTrace.waitForCalmMainThread(maxWait: 1.5)
        SFXManager.shared.play(.battleStart)
        if isShut {
            await waitWhileHeld()
            withAnimation(.easeInOut(duration: 0.85)) { open = true }
            try? await Task.sleep(for: .seconds(0.85))
            onDone()
            return
        }
        try? await Task.sleep(for: .seconds(0.1))
        withAnimation(.spring(response: 0.5, dampingFraction: 0.74)) { cardsIn = true }
        try? await Task.sleep(for: .seconds(0.12))
        // A live duel: my card stands alone until the rival has sat down.
        if await waitWhileHeld() {
            // He is known better now than when the curtain fell (his frame, his
            // hall): his card is drawn again before it flies in.
            prepare(cardWidth: lastCardWidth, only: .enemy, enemyNow: arrived())
        }
        withAnimation(.spring(response: 0.5, dampingFraction: 0.74)) { enemyIn = true }
        try? await Task.sleep(for: .seconds(Self.parts - 0.27))
        withAnimation(.easeInOut(duration: 0.85)) { open = true }
        try? await Task.sleep(for: .seconds(Self.flyAt - Self.parts))
        // The portraits must be laid out to fly to: wait for both, at most 0.8s
        // (the cards used to fly to a guess and fade, and the field looked
        // empty under the open curtain — Art, 2026-12-21).
        var waited = 0.0
        while (portraitFrame(.player) == nil || portraitFrame(.enemy) == nil), waited < 0.8 {
            try? await Task.sleep(for: .milliseconds(50))
            waited += 0.05
        }
        targets[.player] = portraitFrame(.player)
        targets[.enemy] = portraitFrame(.enemy)
        // One portrait at a time (Art, 2026-12-25: "you can see an avatar was already
        // under them"). The real ones used to come on by a timer of their own: when a
        // busy frame held the flight back, they stood in the corners before the cards
        // got there, and the cards then faded over them. Now the end of the flight
        // itself swaps the two, in one frame, with no fade.
        withAnimation(.easeOut(duration: 0.55), completionCriteria: .logicallyComplete) {
            fly = true
        } completion: {
            land()
        }
        try? await Task.sleep(for: .seconds(Self.done - Self.flyAt))
        // A flight held back by a busy frame ends late: wait for it, but never
        // leave the corners empty.
        var late = 0
        while !landed, late < 40 {
            try? await Task.sleep(for: .milliseconds(25))
            late += 1
        }
        land()
        onDone()
    }

    /// Holds the shut curtain while a live duel waits. True if it waited at all.
    @discardableResult
    private func waitWhileHeld() async -> Bool {
        guard holds() else { return false }
        while holds(), !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(100))
        }
        return true
    }

    /// The flown card goes and the real portrait comes, in the same frame.
    private func land() {
        guard !landed else { return }
        var swap = Transaction(animation: nil)
        swap.disablesAnimations = true
        withTransaction(swap) {
            onLand()
            landed = true
        }
    }
}

// MARK: - End: the shattering card and the banner

struct DuelFinaleOverlay: View {
    let finale: DiceBattleViewModel.Finale
    let loser: FighterProfile?
    /// Whoever won: his class is what tears the card apart.
    let winner: FighterProfile?
    /// The loser's portrait in window coordinates; nil = the card rises from the centre.
    let startFrame: CGRect?
    /// The fight's numbers and the player's own dice, for the victory emblem.
    let tally: DuelTally
    let dice: DiceLook
    /// A dungeon boss fell (`BossShatterOverlay.swift`): his own card over his pit.
    var boss: BossFinale? = nil
    /// The townsfolk at the sides of an arena table: they see it out over the dark.
    var stands: DuelStands? = nil
    /// The card after this win shows the rival's coffin (`RivalCoffin`): the
    /// townsfolk carry him in it under the emblem.
    var carriesRival = false
    /// The loser has his say first (`HeroShouter`): his card comes to the middle, he says it, and
    /// only then the card breaks. The view model holds the screen so much longer (`wait`).
    var lastWords: DiceBattleViewModel.LastWords? = nil

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var start = Date()
    @State private var shards: [StageShard] = []
    /// The card breaking in 3D (`DuelShatter3D.swift`); nil = the flat shards.
    @State private var shatter: CardShatterScene?
    /// The card's portrait reads the cache; `ImageRenderer` has no environment of its own.
    @Environment(GameDataCache.self) private var cache
    /// The loser's card drawn once — the flight animates an image, not the live card.
    @State private var cardImage: UIImage?
    @State private var emblem: VictoryEmblemArt?
    /// He is being heard out: the clock stands at `pause`. And his words are on the screen.
    @State private var isHeard = false
    @State private var cry: HeroCry?

    /// Where the loser's card stands, as a share of the screen's height.
    private static let cardAt: CGFloat = 0.6
    /// The beats, in seconds (the view model holds the screen for
    /// `DiceBattleViewModel.finaleDuration`, a win for `victoryDuration`). The banner
    /// waits for the fire.
    private static let fly = 0.55, crack = 0.62, burst = 1.15, banner = 1.75
    /// The horn, once the first flash is over; the emblem's word lands a second later.
    private static let horn = 1.55
    /// Last words: he opens his mouth while the card is still coming, and where the clock waits for
    /// him (the card in the middle, not a crack in it). Then nothing, for as long as his bubble needs to
    /// go: the first pieces of a card hold the screen up, and it would stand in the flash.
    private static let speaksAt = 0.3, pause = 0.58, hush = 0.2

    /// How much longer the end takes with the loser's last words.
    static func wait(for words: DiceBattleViewModel.LastWords?) -> Double {
        words.map { max(0, speaksAt + $0.seconds + hush - pause) } ?? 0
    }

    var body: some View {
        GeometryReader { geo in
            let space = StageSpace(origin: geo.frame(in: .global).origin)
            let cw = min(geo.size.width * 0.58, 260)
            TimelineView(.animation) { tl in
                let now = tl.date.timeIntervalSince(start)
                // His card shakes with his last words.
                let throat = CryShake.offset(of: cry, at: tl.date, reach: LayoutConstants.cryShakeFace)
                stage(t: isHeard ? min(now, Self.pause) : now, size: geo.size, space: space, cw: cw, throat: throat)
            }
            .overlay(alignment: .top) { saying(size: geo.size, cw: cw) }
            .onAppear {
                start = Date()
                isHeard = lastWords != nil && !reduceMotion
                let card = CGSize(width: cw, height: cw * DuelStageCard.aspect)
                shards = StageShard.make(card: card, seed: loser?.id ?? "duel")
                if finale.won { HapticManager.victory() } else { HapticManager.defeat() }
                if !reduceMotion {
                    var sounds: [SFX] = [.finaleCrack, .finaleBurst, finale.won ? .crowdCheer : .crowdBoo]
                    if let own = element.sound { sounds.append(own) }
                    if finale.won { sounds.append(.victoryHorn) }
                    if beaten != nil { sounds += [.swingWhoosh, .bodyThud] }
                    SFXManager.shared.preload(sounds)
                    AudioManager.shared.duckBGM(for: .finale)
                    shatter = makeShatter(card: card, size: geo.size)
                }
            }
            .task {
                // The seams open at the crack beat, the card bursts at the burst beat,
                // each with its sound: until 2026-12-23 it broke in silence (Art).
                if let lastWords, !reduceMotion {
                    guard await hear(lastWords) else { return }
                }
                guard await reach(Self.crack) else { return }
                shatter?.begin(burst: start.addingTimeInterval(Self.burst))
                if !reduceMotion { SFXManager.shared.play(.finaleCrack) }
                try? await Task.sleep(for: .seconds(Self.burst - Self.crack))
                guard !Task.isCancelled else { return }
                HapticManager.heavy()
                if !reduceMotion {
                    SFXManager.shared.play(.finaleBurst)
                    if let sound = element.sound { SFXManager.shared.play(sound) }
                    // The crowd finds its voice once it is back on its feet.
                    try? await Task.sleep(for: .seconds(0.35))
                    guard !Task.isCancelled else { return }
                    // A roar, held under the horn; the second one meets the banner.
                    SFXManager.shared.play(finale.won ? .crowdCheer : .crowdBoo, level: finale.won ? 0.5 : 1)
                }
                guard finale.won else { return }
                guard await reach(Self.horn) else { return }
                // The one fanfare of this win: the cards after it stay quiet.
                AudioManager.shared.victoryHornSounded()
                SFXManager.shared.play(.victoryHorn)
                guard !reduceMotion else { return }
                for landing in VictoryEmblem.swords {
                    guard await reach(Self.horn + landing) else { return }
                    HapticManager.medium()
                }
                guard await reach(Self.horn + VictoryEmblem.hit) else { return }
                HapticManager.stamp()
                // The townsfolk below it go wild (Art, 2026-12-27).
                SFXManager.shared.play(.crowdCheer, level: 0.6)
                for landing in VictoryEmblem.diceLand {
                    guard await reach(Self.horn + landing) else { return }
                    HapticManager.light()
                }
                guard beaten != nil else { return }
                for toss in VictoryToss.tosses {
                    guard await reach(Self.horn + toss.up) else { return }
                    SFXManager.shared.play(.swingWhoosh, level: 0.5)
                    guard await reach(Self.horn + toss.down) else { return }
                    SFXManager.shared.play(.bodyThud, level: 0.8)
                    HapticManager.light()
                }
                guard await reach(Self.horn + VictoryToss.throwAt) else { return }
                SFXManager.shared.play(.swingWhoosh)
                HapticManager.medium()
            }
            .task {
                guard finale.won else { return }
                emblem = await VictoryEmblemArt.load(dice: dice, beaten: beaten)
            }
            .onDisappear {
                shatter?.stop()
                if !reduceMotion { AudioManager.shared.restoreBGM(for: .finale) }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityElement()
        .accessibilityLabel(spoken)
    }

    /// Whom the townsfolk carry: a rival, never the hero's own shadow (`isOutline`).
    private var beaten: UIImage? {
        guard finale.won, carriesRival, !reduceMotion, let loser, !loser.isOutline else { return nil }
        return AvatarImageView.bundled(loser.avatar, seed: loser.id, cache: cache)
    }

    private var spoken: String {
        if finale.forfeited { return "Defeat. You left the fight." }
        guard finale.won else { return "Defeat" }
        if let boss { return "Victory. \(boss.boss.name) slain in \(tally.spoken)" }
        return "Victory in \(tally.spoken)"
    }

    /// He says it on his card; the clock goes on from where it stood. False = the screen is gone.
    private func hear(_ words: DiceBattleViewModel.LastWords) async -> Bool {
        guard await reach(Self.speaksAt) else { return false }
        NPCVoice.shared.speak(words.line.spoken, in: words.line.language)
        withAnimation(.easeOut(duration: MotionConstants.cryFade)) {
            cry = HeroCry(side: finale.loser, line: words.line, stain: .crit, track: words.track, silence: words.seconds)
        }
        try? await Task.sleep(for: .seconds(words.seconds))
        guard !Task.isCancelled else { return false }
        withAnimation(.easeOut(duration: MotionConstants.cryFade)) { cry = nil }
        try? await Task.sleep(for: .seconds(Self.hush))
        guard !Task.isCancelled else { return false }
        start = Date().addingTimeInterval(-Self.pause)
        isHeard = false
        return true
    }

    /// The bubble over the loser's card, its tail down at him.
    @ViewBuilder
    private func saying(size: CGSize, cw: CGFloat) -> some View {
        if let cry {
            HeroCryBubble(cry: cry, tail: .bottomMiddle, width: min(size.width - 2 * LayoutConstants.screenPadding, 300))
                .padding(.bottom, LayoutConstants.npcBubbleTailOut)
                .frame(height: size.height * Self.cardAt - cw * DuelStageCard.aspect / 2, alignment: .bottom)
                .transition(.opacity.combined(with: .offset(y: 8)))
        }
    }

    /// Waits for a beat of the finale; false = the screen is gone.
    private func reach(_ beat: Double) async -> Bool {
        try? await Task.sleep(for: .seconds(max(0, beat - Date().timeIntervalSince(start))))
        return !Task.isCancelled
    }

    private var element: DuelElement { DuelElement(winner: winner?.characterClass) }

    /// The card that breaks: the loser's hero card, or the boss in his pit.
    @ViewBuilder
    private func card(_ loser: FighterProfile) -> some View {
        if let boss {
            BossFinaleCard(boss: boss.boss, dungeonId: boss.dungeonId)
        } else {
            DuelStageCard(profile: loser, mirrored: finale.loser == .enemy)
        }
    }

    @ViewBuilder
    private func stage(t: Double, size: CGSize, space: StageSpace, cw: CGFloat, throat: CGSize) -> some View {
        let ch = cw * DuelStageCard.aspect
        let center = CGPoint(x: size.width / 2, y: size.height * Self.cardAt)
        ZStack {
            let cracked = StageEase.phase(t, Self.crack, Self.burst - Self.crack)
            // The screen takes the blow: the fire jolts with the pieces' camera.
            let jolt = t < Self.burst ? 0 : 13 * exp(-(t - Self.burst) * 5)
            let push = reduceMotion ? 0 : jolt
            if let boss {
                // The boss falls in his own arena, not on the dice table.
                BossFinalePit(boss: boss, dimmed: StageEase.phase(t, Self.horn, 0.6))
                    .scaleEffect(1.05)       // room for the jolt
                    .offset(x: sin(t * 91) * push, y: cos(t * 79) * push)
                    .opacity(StageEase.phase(t, 0, 0.3))
            } else {
                // The winner's hall darkens under the verdict.
                DarkFantasyTheme.bgAbyss.opacity((reduceMotion ? 0.72 : 0.5) * StageEase.phase(t, 0, 0.45))
            }
            // The stands, behind everything. The monsters at the lower edge come only for a
            // boss since the arena has its own people at the sides (Art, 2026-12-25).
            if !reduceMotion {
                if let stands {
                    DuelStandsView(stands: stands)
                } else if boss != nil {
                    // The horn: they give their place to the emblem's townsfolk.
                    DuelCrowd(won: finale.won, t: t, r: t - Self.burst)
                        .opacity(1 - StageEase.phase(t, Self.horn, 0.4))
                }
            }
            // Under the card: light from its seams, then the fire that tears it apart.
            if !reduceMotion, t >= Self.crack, t < Self.burst + 2.2 {
                DuelBlastFire(center: center, cardWidth: cw, element: element, t: t - Self.burst, crack: cracked)
                    .offset(x: sin(t * 91) * jolt, y: cos(t * 79) * jolt)
            }

            if let loser {
                if reduceMotion {
                    card(loser)
                        .frame(width: cw, height: ch)
                        .opacity(1 - StageEase.phase(t, 0.6, 0.5))
                        .position(center)
                } else if let shatter {
                    // Flies in as a view; from the crack on the 3D pieces take over.
                    if t < Self.crack {
                        whole(t: t, loser: loser, size: size, space: space, cw: cw, ch: ch, center: center, throat: throat)
                    }
                    CardShatterView(scene: shatter)
                        .frame(width: size.width, height: size.height)
                        .opacity(t >= Self.crack ? 1 : 0)
                } else if t < Self.burst {
                    whole(t: t, loser: loser, size: size, space: space, cw: cw, ch: ch, center: center, throat: throat)
                } else {
                    shattered(t: t - Self.burst, loser: loser, cw: cw, ch: ch, center: center)
                }
            }

            if !reduceMotion, t >= Self.crack {
                DuelBlastSparks(center: center, cardWidth: cw, element: element, remains: DuelRemains(avatar: loser?.avatar),
                                t: t - Self.burst, crack: cracked)
            }

            if finale.won {
                VictoryEmblem(art: emblem, tally: tally, t: t - Self.horn, still: reduceMotion,
                              counting: boss?.counting ?? false)
            } else {
                DuelBannerDrop(forfeited: finale.forfeited, t: t - Self.banner,
                               width: min(size.width * 0.64, 250), still: reduceMotion)
                    .position(x: size.width / 2, y: 0)
                    .frame(width: size.width, height: size.height, alignment: .top)
            }
        }
        .frame(width: size.width, height: size.height)
    }

    /// Renders the loser's card and builds its 3D pieces (before it lands, so
    /// the swap at the crack is seamless).
    @MainActor
    private func makeShatter(card: CGSize, size: CGSize) -> CardShatterScene? {
        guard let loser else { return nil }
        let renderer = ImageRenderer(content:
            self.card(loser)
                .frame(width: card.width, height: card.height)
                .environment(cache)
        )
        renderer.scale = 3
        guard let image = renderer.cgImage else { return nil }
        cardImage = UIImage(cgImage: image, scale: 3, orientation: .up)
        return CardShatterScene(.init(
            image: image, cardSize: card,
            center: CGPoint(x: size.width / 2, y: size.height * Self.cardAt),
            viewSize: size, seed: loser.id, element: element
        ))
    }

    /// Before the burst: the portrait becomes the card, flies to the centre, cracks.
    @ViewBuilder
    private func whole(t: Double, loser: FighterProfile, size: CGSize, space: StageSpace,
                       cw: CGFloat, ch: CGFloat, center: CGPoint, throat: CGSize) -> some View {
        let from = space.local(startFrame)
        let fly = StageEase.outBack(StageEase.phase(t, 0, Self.fly))
        let startPoint = from.map { CGPoint(x: $0.midX, y: $0.midY) } ?? center
        let startScale = from.map { $0.width / cw } ?? 0.4
        let crack = StageEase.phase(t, Self.crack, Self.burst - Self.crack - 0.05)
        // The card trembles as it cracks.
        let shake = crack > 0 ? CGFloat(sin(t * 70) * 3.5 * crack) : 0
        ZStack {
            if let cardImage {
                Image(uiImage: cardImage).resizable()
            } else {
                card(loser)
            }
            Canvas { ctx, _ in
                StageShard.drawCracks(ctx, shards: shards, progress: crack)
            }
        }
        .frame(width: cw, height: ch)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 10, y: 8)
        .rotationEffect(.degrees(-8 * (1 - fly)))
        .scaleEffect(StageEase.lerp(startScale, 1, fly))
        .position(x: StageEase.lerp(startPoint.x, center.x, fly) + shake + throat.width,
                  y: StageEase.lerp(startPoint.y, center.y, fly) + throat.height)
    }

    /// After the burst: the shards fly out, spin and fall.
    private func shattered(t: Double, loser: FighterProfile, cw: CGFloat, ch: CGFloat, center: CGPoint) -> some View {
        let origin = CGPoint(x: center.x - cw / 2, y: center.y - ch / 2)
        return Canvas { ctx, _ in
            guard let card = ctx.resolveSymbol(id: 0) else { return }
            let gold = DarkFantasyTheme.goldBright
            for shard in shards {
                let fade = 1 - StageEase.phase(t, 0.45 + shard.delay, 0.8)
                guard fade > 0 else { continue }
                var c = ctx
                let dx = shard.velocity.dx * t
                let dy = shard.velocity.dy * t + 1100 * t * t / 2
                c.translateBy(x: origin.x + shard.centroid.x + dx, y: origin.y + shard.centroid.y + dy)
                c.rotate(by: .radians(shard.spin * t))
                let s = 1 - 0.25 * StageEase.phase(t, 0, 1.2)
                c.scaleBy(x: s, y: s)
                c.translateBy(x: -shard.centroid.x, y: -shard.centroid.y)
                c.opacity = fade
                c.clip(to: shard.path)
                c.draw(card, in: CGRect(x: 0, y: 0, width: cw, height: ch))
                c.stroke(shard.path, with: .color(gold.opacity(0.55)), lineWidth: 1.2)
            }
        } symbols: {
            card(loser)
                .frame(width: cw, height: ch)
                .tag(0)
        }
    }
}

/// One piece of the shattered card, in card coordinates.
struct StageShard {
    let path: Path
    let centroid: CGPoint
    let velocity: CGVector
    let spin: Double
    let delay: Double
    /// The crack lines that free this shard (drawn while the card cracks).
    let edges: [(CGPoint, CGPoint)]
    /// How far from the impact the edges are, 0…1 (cracks grow outward).
    let reach: Double

    /// Rays out of an impact point, cut by rings: ~33 pieces, the same for the
    /// same seed.
    static func make(card: CGSize, seed: String) -> [StageShard] {
        var rng = StageRNG(seed: seed)
        let impact = CGPoint(x: card.width * (0.45 + 0.1 * rng.next()), y: card.height * (0.4 + 0.1 * rng.next()))
        let rays = 11
        let big = max(card.width, card.height)
        let rings: [CGFloat] = [0.16, 0.38, 0.7, 1.6].map { $0 * big }
        var angles: [Double] = []
        for r in 0..<rays {
            let jitter: Double = 0.5 * rng.next()
            angles.append((Double(r) + jitter) / Double(rays) * 2 * Double.pi)
        }
        angles.append(angles[0] + 2 * .pi)
        var radius: [[CGFloat]] = []
        for _ in 0..<rays { radius.append(rings.map { $0 * CGFloat(0.85 + 0.3 * rng.next()) }) }
        radius.append(radius[0])
        func point(_ ray: Int, _ ring: Int) -> CGPoint {
            let a: Double = angles[ray]
            let r: CGFloat = radius[ray][ring]
            return CGPoint(x: impact.x + CGFloat(Foundation.cos(a)) * r,
                           y: impact.y + CGFloat(Foundation.sin(a)) * r)
        }
        var out: [StageShard] = []
        for i in 0..<rays {
            for k in 0..<rings.count {
                let corners: [CGPoint] = k == 0
                    ? [impact, point(i, 0), point(i + 1, 0)]
                    : [point(i, k - 1), point(i, k), point(i + 1, k), point(i + 1, k - 1)]
                var path = Path()
                path.addLines(corners)
                path.closeSubpath()
                // Pieces wholly off the card carry nothing.
                let visible = corners.map { CGPoint(x: min(max($0.x, 0), card.width), y: min(max($0.y, 0), card.height)) }
                let cx = visible.map(\.x).reduce(0, +) / CGFloat(visible.count)
                let cy = visible.map(\.y).reduce(0, +) / CGFloat(visible.count)
                let c = CGPoint(x: cx, y: cy)
                let dir = CGVector(dx: c.x - impact.x, dy: c.y - impact.y)
                let len = max(1, sqrt(dir.dx * dir.dx + dir.dy * dir.dy))
                let speed = CGFloat(180 + 140 * Double(k) + 140 * rng.next())
                let edges: [(CGPoint, CGPoint)] = k == 0
                    ? [(impact, point(i, 0))]
                    : [(point(i, k - 1), point(i, k)), (point(i, k - 1), point(i + 1, k - 1))]
                out.append(StageShard(
                    path: path, centroid: c,
                    velocity: CGVector(dx: dir.dx / len * speed, dy: dir.dy / len * speed - 260),
                    spin: (rng.next() - 0.5) * 9,
                    delay: rng.next() * 0.25,
                    edges: edges,
                    reach: Double(k) / Double(rings.count)
                ))
            }
        }
        return out
    }

    /// Ink cracks with a hot edge, growing from the impact.
    static func drawCracks(_ ctx: GraphicsContext, shards: [StageShard], progress: Double) {
        guard progress > 0 else { return }
        var ink = Path(), glow = Path()
        for shard in shards where shard.reach <= progress {
            let local = StageEase.clamp((progress - shard.reach) * 4)
            for (a, b) in shard.edges {
                let end = CGPoint(x: a.x + (b.x - a.x) * local, y: a.y + (b.y - a.y) * local)
                ink.move(to: a); ink.addLine(to: end)
                glow.move(to: a); glow.addLine(to: end)
            }
        }
        ctx.stroke(ink, with: .color(DarkFantasyTheme.bgAbyss.opacity(0.9)), lineWidth: 3.2)
        ctx.stroke(glow, with: .color(DarkFantasyTheme.goldBright.opacity(0.85)), lineWidth: 1)
    }
}

/// SplitMix64 seeded from a string: the same fighter breaks the same way, and in a live duel
/// both phones shout the same (`HeroShouter`).
struct StageRNG {
    private var state: UInt64
    init(seed: String) {
        var h: UInt64 = 0xcbf2_9ce4_8422_2325
        for byte in seed.utf8 { h = (h ^ UInt64(byte)) &* 0x100_0000_01b3 }
        state = h
    }
    mutating func next() -> Double {
        state &+= 0x9e37_79b9_7f4a_7c15
        var z = state
        z = (z ^ (z >> 30)) &* 0xbf58_476d_1ce4_e5b9
        z = (z ^ (z >> 27)) &* 0x94d0_49bb_1331_11eb
        z ^= z >> 31
        return Double(z >> 11) / Double(1 << 53)
    }
}

// MARK: - The banner

/// A lost fight: the painted banner drops from the top, bounces on its rod, sways
/// and sheds ash; the word sits on its blank band. (A win has `VictoryEmblem`.)
struct DuelBannerDrop: View {
    let forfeited: Bool
    /// Seconds since the drop began (negative: not yet).
    let t: Double
    let width: CGFloat
    let still: Bool

    /// Painted art: height ÷ width, and the blank band's centre (share of the height).
    private var aspect: CGFloat { 1019.0 / 675.0 }
    private var bandY: CGFloat { 0.26 }
    private var top: CGFloat { 64 }

    var body: some View {
        let h = width * aspect
        let drop: Double = still ? 1 : StageEase.outBack(StageEase.phase(t, 0, 0.6))
        let shown = still ? StageEase.phase(t, 0, 0.3) : (t > 0 ? 1.0 : 0.0)
        // A damped swing after landing, then a slow idle sway.
        let landed = max(0, t - 0.5)
        let swing = still ? 0 : 7 * exp(-2.6 * landed) * sin(landed * 8.5) + 1.2 * sin(t * 1.9)
        ZStack(alignment: .top) {
            Image("duel-banner-defeat")
                .resizable()
                .frame(width: width, height: h)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 8, y: 6)
            DescentInkedTitle(text: "Defeat", font: DarkFantasyTheme.duelVerdict)
                .frame(width: width * 0.56)
                .position(x: width / 2, y: h * bandY)
                .frame(width: width, height: h, alignment: .topLeading)
            if forfeited {
                Text("You left the fight")
                    .font(DarkFantasyTheme.uiLabel.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                    .offset(y: h + LayoutConstants.spaceSM)
            }
            if !still && t > 0.4 {
                DuelBannerAsh(t: t - 0.4, width: width, height: h)
            }
        }
        .frame(width: width, height: h, alignment: .top)
        .rotationEffect(.degrees(swing), anchor: .top)
        .offset(y: top + StageEase.lerp(-(h + top + 40), 0, drop))
        .opacity(shown)
        .frame(width: width, height: h, alignment: .top)
    }
}

/// Grey ash drifting off the banner.
private struct DuelBannerAsh: View {
    let t: Double
    let width: CGFloat
    let height: CGFloat

    var body: some View {
        Canvas { ctx, size in
            var rng = StageRNG(seed: "ash")
            for _ in 0..<28 {
                let x0 = CGFloat(rng.next()) * size.width
                let y0 = CGFloat(0.2 + 0.7 * rng.next()) * size.height
                let speed = 30 + 50 * rng.next()
                let life = 1.6 + 1.2 * rng.next()
                let born = rng.next() * 1.8
                let age = (t - born).truncatingRemainder(dividingBy: life + 0.4)
                guard age > 0, age < life else { continue }
                let k = age / life
                let drift = CGFloat(sin(age * 2.3 + rng.next() * 6) * 10)
                let y = y0 + CGFloat(speed * 0.6 * age)
                let r = CGFloat(1.5 + 2.5 * rng.next())
                let rect = CGRect(x: x0 + drift - r, y: y - r, width: r * 2, height: r * 2)
                ctx.fill(Path(ellipseIn: rect), with: .color(DarkFantasyTheme.textTertiary.opacity((1 - k) * 0.6)))
            }
        }
        .frame(width: width + 60, height: height + 120)
        .offset(y: -60)
        .allowsHitTesting(false)
    }
}

// MARK: - Leaving

/// "Leave the fight?" — leaving an arena duel loses it.
struct DuelLeaveConfirm: View {
    /// The fight has no rating at stake (a place beyond the wall): only the fight is lost.
    var isUnrated = false
    /// A live duel left from the far seat: nothing is lost by leaving, the hero's
    /// shadow fights it out.
    var leavesShadow = false
    let onLeave: () -> Void
    let onStay: () -> Void

    private var message: String {
        if leavesShadow { return "Your shadow fights on in your place. The result will come by mail." }
        return isUnrated
            ? "Leaving counts as a defeat: the fight is lost and pays nothing."
            : "Leaving counts as a defeat: you lose rating and get no reward."
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.opacity(0.7)
                .ignoresSafeArea()
                .onTapGesture(perform: onStay)
            VStack(spacing: LayoutConstants.spaceMD) {
                Text(leavesShadow ? "Leave the Table?" : "Leave the Fight?")
                    .font(DarkFantasyTheme.section)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Text(message)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                HStack(spacing: LayoutConstants.spaceSM) {
                    Button("Stay", action: onStay)
                        .buttonStyle(.secondary)
                    Button("Leave", action: onLeave)
                        .buttonStyle(.danger)
                }
            }
            .padding(.horizontal, LayoutConstants.spaceLG)
            .padding(.vertical, LayoutConstants.spaceLG)
            .forgedPanel()
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
        .accessibilityAddTraits(.isModal)
    }
}

// MARK: - Impact: every blow that goes through

/// One blow that went through, in window coordinates.
struct DuelImpact: Equatable {
    let id = UUID()
    let point: CGPoint
    let crit: Bool
    /// A big chunk of the defender's HP: a harder kick.
    let heavy: Bool
    let side: DuelSide
}

/// The rim of fire round the screen on a crit: a frame 10 pt wide, blurred by 14. Worked out once and at
/// a quarter of the size, for it is nothing but blur. Blurred live, the whole screen went through
/// a filter in every frame of the crit.
@MainActor
private enum DuelFireRim {
    private static var made: (size: CGSize, image: UIImage)?

    static func image(_ size: CGSize) -> UIImage {
        if let made, made.size == size { return made.image }
        let image = paint(size) ?? UIImage()
        made = (size, image)
        return image
    }

    private static func paint(_ size: CGSize) -> UIImage? {
        let line = 10.0, blur = 14.0
        let columns = Int(size.width / 4), rows = Int(size.height / 4)
        guard columns > 1, rows > 1 else { return nil }
        /// How much of a bar from `a` to `b` is seen at `x` once it is blurred.
        func bar(_ x: Double, _ a: Double, _ b: Double) -> Double {
            0.5 * (erf((b - x) / (blur * 2.0.squareRoot())) - erf((a - x) / (blur * 2.0.squareRoot())))
        }
        /// The frame is the outer rectangle without the inner one, and a blurred rectangle is a blurred bar
        /// across times a blurred bar down.
        func bars(_ count: Int, _ length: Double) -> [(outer: Double, inner: Double)] {
            (0..<count).map { i in
                let x = (Double(i) + 0.5) / Double(count) * length
                return (bar(x, 0, length), bar(x, line, length - line))
            }
        }
        let across = bars(columns, Double(size.width)), down = bars(rows, Double(size.height))
        var red: CGFloat = 0, green: CGFloat = 0, blue: CGFloat = 0, solid: CGFloat = 0
        UIColor(DarkFantasyTheme.danger).getRed(&red, green: &green, blue: &blue, alpha: &solid)
        let r = Double(red) * 255, g = Double(green) * 255, b = Double(blue) * 255
        var pixels = [UInt8]()
        pixels.reserveCapacity(columns * rows * 4)
        for y in down {
            for x in across {
                let alpha = max(0, min(1, x.outer * y.outer - x.inner * y.inner)) * Double(solid)
                pixels.append(UInt8((r * alpha).rounded()))
                pixels.append(UInt8((g * alpha).rounded()))
                pixels.append(UInt8((b * alpha).rounded()))
                pixels.append(UInt8((255 * alpha).rounded()))
            }
        }
        return pixels.withUnsafeMutableBytes { bytes in
            CGContext(data: bytes.baseAddress, width: columns, height: rows, bitsPerComponent: 8, bytesPerRow: columns * 4,
                      space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)?.makeImage()
        }.map { UIImage(cgImage: $0) }
    }
}

/// The screen-wide part of a hit (Art, 2026-12-20: "a kick from every little
/// animation"): a white-hot flash and a shock ring where the blow lands; on a
/// crit the world dims to a vignette rimmed in red for a beat, with a second,
/// gold ring. All of it is shapes and gradients in code — nothing painted.
struct DuelImpactLayer: View {
    let impact: DuelImpact

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var origin: CGPoint = .zero
    @State private var hit = false
    @State private var ring = false
    @State private var ring2 = false
    @State private var dim = false

    var body: some View {
        GeometryReader { geo in
            let p = CGPoint(x: impact.point.x - origin.x, y: impact.point.y - origin.y)
            let r = min(geo.size.width, 420) * (impact.crit ? 0.5 : 0.34)
            ZStack {
                if impact.crit {
                    // The world dims; the edges burn.
                    RadialGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.78)],
                                   center: UnitPoint(x: p.x / max(geo.size.width, 1), y: p.y / max(geo.size.height, 1)),
                                   startRadius: r * 0.5, endRadius: geo.size.height * 0.75)
                        .opacity(dim ? 1 : 0)
                    Image(uiImage: DuelFireRim.image(geo.size))
                        .resizable()
                        .interpolation(.high)
                        .opacity(dim ? 0.85 : 0)
                }
                // The flash at the point of the blow.
                Circle()
                    .fill(RadialGradient(colors: [.white, DarkFantasyTheme.goldBright.opacity(0.7), .clear],
                                         center: .center, startRadius: 0, endRadius: r * 0.5))
                    .frame(width: r, height: r)
                    .scaleEffect(hit ? 1.25 : 0.4)
                    .opacity(hit ? 0 : 1)
                    .blendMode(.plusLighter)
                    .position(p)
                // The shock ring.
                Circle()
                    .stroke(impact.crit ? DarkFantasyTheme.goldBright : .white, lineWidth: impact.crit ? 5 : 3)
                    .frame(width: r, height: r)
                    .scaleEffect(ring ? (impact.crit ? 2.6 : 1.9) : 0.3)
                    .opacity(ring ? 0 : 0.9)
                    .position(p)
                if impact.crit {
                    Circle()
                        .stroke(DarkFantasyTheme.danger, lineWidth: 3)
                        .frame(width: r, height: r)
                        .scaleEffect(ring2 ? 3.4 : 0.3)
                        .opacity(ring2 ? 0 : 0.8)
                        .position(p)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onGeometryChange(for: CGPoint.self) { $0.frame(in: .global).origin } action: { origin = $0 }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .opacity(reduceMotion ? 0 : 1)
        .task {
            withAnimation(.easeOut(duration: 0.22)) { hit = true }
            withAnimation(.easeOut(duration: impact.crit ? 0.55 : 0.4)) { ring = true }
            guard impact.crit else { return }
            withAnimation(.easeOut(duration: 0.08)) { dim = true }
            withAnimation(.easeOut(duration: 0.7).delay(0.1)) { ring2 = true }
            try? await Task.sleep(for: .seconds(0.42))
            withAnimation(.easeIn(duration: 0.35)) { dim = false }
        }
    }
}

/// The screen jolts with a blow: a short damped shake, harder on a heavy hit,
/// hardest on a crit. Offsets only, so it costs nothing to draw.
struct DuelScreenShake: ViewModifier {
    /// Asked here, not by whoever shakes: a blow must not have the screen worked out anew.
    let vm: DiceBattleViewModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func body(content: Content) -> some View {
        let impact = vm.impact
        let a: CGFloat = reduceMotion || impact == nil ? 0
            : impact!.crit ? 11 : impact!.heavy ? 7 : 4
        content.keyframeAnimator(initialValue: CGSize.zero, trigger: impact?.id) { view, off in
            view.offset(off)
        } keyframes: { _ in
            KeyframeTrack(\.width) {
                CubicKeyframe(a, duration: 0.035)
                CubicKeyframe(-a * 0.8, duration: 0.05)
                CubicKeyframe(a * 0.5, duration: 0.05)
                CubicKeyframe(-a * 0.25, duration: 0.05)
                CubicKeyframe(0, duration: 0.06)
            }
            KeyframeTrack(\.height) {
                CubicKeyframe(-a * 0.6, duration: 0.035)
                CubicKeyframe(a * 0.5, duration: 0.05)
                CubicKeyframe(-a * 0.3, duration: 0.05)
                CubicKeyframe(0, duration: 0.11)
            }
        }
    }
}
