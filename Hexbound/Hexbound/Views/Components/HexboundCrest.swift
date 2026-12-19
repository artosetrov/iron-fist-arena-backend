import SwiftUI

// MARK: - Hexbound crest
//
// The game logo, assembled from painted layers (Assets.xcassets/Crest; prompts
// and job ids in docs/08_prompts/CREST_LAYERS_PROMPTS.md) so it can be animated:
// two chains, the frame plate, a pair of bony hands, the gem, the wordmark and
// the motto ribbon. Since 2026-12-19 it stays alive after it lands:
// - the motto rides a blood-red leather ribbon that ripples in a hot wind
//   (`CrestRibbon`, Metal wave in HexboundCrest.metal);
// - the bony hands drum their fingers on the plate's edge (`CrestHands`);
// - every few seconds a hero presses against the slate behind the wordmark,
//   as if trying to break out of the stone, then sinks back (`CrestSoul`);
// - embers rise, the chains sway, the gem breathes, storm light crosses the
//   letters now and then.
// Every glow and light pass is drawn here and the motto is typeset — the PNGs
// carry none (ART_STYLE_GUIDE: "AI paints, code rules").
//
// All motion runs on one clock (a TimelineView), so a frame is a function of
// time. Reduce Motion stops the clock: the crest assembles with fades and then
// holds still, with no heroes in the stone.
//
// The layout is in fractions of `width`, so the crest scales as one piece.
// Designed for widths of about 280–320 pt (the motto is set at 27 pt).

struct HexboundCrest: View {
    enum Mode {
        /// Assembles itself on appear — the cold-launch intro.
        case intro
        /// Already assembled.
        case still
    }

    let width: CGFloat
    let mode: Mode

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// Zero of the crest's clock.
    @State private var clockStart = Date.now
    /// Whether the clock started with the intro. Kept from the first
    /// appearance: the title screen flips `mode` to `.still` once the launch
    /// is done, and the idle must not jump when it does.
    @State private var introClock: Bool

    // Intro state. `.still` starts with every layer in place.
    @State private var plateIn: Bool
    @State private var chainsIn: Bool
    @State private var clawsIn: Bool
    @State private var gemIn: Bool
    @State private var gemLight: Double
    @State private var wordReveal: CGFloat
    @State private var wordGlow: Double
    @State private var ribbonOpen: CGFloat
    @State private var mottoInk: Double

    /// Height of the crest box, in units of its width (the bony hands fade
    /// out below the plate).
    static let aspect: CGFloat = 1.16

    /// Light the gem and the wordmark keep once the crest has settled.
    private static let restingGemLight: Double = 0.35
    private static let restingWordGlow: Double = 0.3

    init(width: CGFloat = 300, mode: Mode = .still) {
        self.width = width
        self.mode = mode
        let assembled = mode == .still
        _introClock = State(initialValue: !assembled)
        _plateIn = State(initialValue: assembled)
        _chainsIn = State(initialValue: assembled)
        _clawsIn = State(initialValue: assembled)
        _gemIn = State(initialValue: assembled)
        _gemLight = State(initialValue: assembled ? Self.restingGemLight : 0)
        _wordReveal = State(initialValue: assembled ? 1 : 0)
        _wordGlow = State(initialValue: assembled ? Self.restingWordGlow : 0)
        _ribbonOpen = State(initialValue: assembled ? 1 : 0)
        _mottoInk = State(initialValue: assembled ? 1 : 0)
    }

    // MARK: Layout

    /// Centre and width of a layer, in units of the crest width.
    private struct Spot {
        let x: CGFloat
        let y: CGFloat
        let w: CGFloat
    }

    private enum Spots {
        static let plate = Spot(x: 0.50, y: 0.48, w: 0.80)
        static let gem = Spot(x: 0.50, y: 0.186, w: 0.16)        // in the plate's top socket
        static let wordmark = Spot(x: 0.50, y: 0.45, w: 1.00)
        static let ribbon = Spot(x: 0.50, y: 0.665, w: 0.86)     // centre of the band
        static let chainLeft = Spot(x: 0.165, y: 0.80, w: 0.075) // from the plate's lower corners
        static let chainRight = Spot(x: 0.835, y: 0.80, w: 0.075)
        static let claws = Spot(x: 0.50, y: 0.90, w: 0.52)       // fingertips over the bottom edges
    }

    // MARK: Clock

    /// Seconds after appear when the crest has settled and starts to idle.
    private var settledAt: Double { introClock ? 2.2 : 0 }

    /// When the first hero presses into the stone.
    private var soulsStartAt: Double { introClock ? 2.6 : 1.2 }

    /// 0 while the crest assembles, rising to 1 as it settles.
    private func liveliness(at t: Double) -> Double {
        guard introClock else { return 1 }
        return min(max((t - settledAt) / 1.2, 0), 1)
    }

    // MARK: Body

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion)) { context in
            let t = reduceMotion ? 0 : context.date.timeIntervalSince(clockStart)
            crest(at: t)
        }
        .frame(width: width, height: width * Self.aspect)
        .allowsHitTesting(false)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Hexbound. Forge your fate.")
        .accessibilityAddTraits(.isHeader)
        .task { await playIntroIfNeeded() }
    }

    private func crest(at t: Double) -> some View {
        let life = reduceMotion ? 0 : liveliness(at: t)
        let soulTime = t - soulsStartAt
        let soul = reduceMotion ? nil : CrestSoul.beat(at: soulTime)
        let soulGlow = soul?.glow ?? 0

        return ZStack {
            lightPool

            // Chains hang behind the plate, swing into place, then sway.
            chain(Spots.chainLeft, side: -1, t: t, life: life)
            chain(Spots.chainRight, side: 1, t: t, life: life)

            layer("crest-plate", Spots.plate)
                .blur(radius: plateIn || reduceMotion ? 0 : 8)
                .offset(y: plateIn || reduceMotion ? 0 : 10)
                .opacity(plateIn ? 1 : 0)

            if !reduceMotion {
                CrestSoul(width: width, time: soulTime)
            }

            CrestHands(time: t, life: life, strain: soul?.push ?? 0)
                .frame(width: width * Spots.claws.w, height: width * Spots.claws.w * CrestHands.aspect)
                // The wrists fade into the dark below the crest.
                .mask(
                    LinearGradient(
                        stops: [
                            .init(color: DarkFantasyTheme.bgPrimary, location: 0),
                            .init(color: DarkFantasyTheme.bgPrimary, location: 0.55),
                            .init(color: DarkFantasyTheme.bgPrimary.opacity(0), location: 1)
                        ],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .offset(y: clawsIn || reduceMotion ? 0 : 18)
                .position(x: width * Spots.claws.x, y: width * Spots.claws.y)
                .opacity(clawsIn ? 1 : 0)

            // Sparks drift up past the plate — behind the gem, the wordmark
            // and the motto, so nothing is read through them.
            if !reduceMotion {
                CrestEmbers(width: width, time: t)
                    .opacity(life)
            }

            gem(light: gemLight + life * 0.08 * sin(t * 1.3) + soulGlow * 0.45)
            wordmark(sheen: sheenPhase(at: t))

            CrestRibbon(
                width: width * Spots.ribbon.w,
                time: t,
                open: ribbonOpen,
                ink: mottoInk,
                swell: reduceMotion ? 0 : 0.45 + 0.55 * life
            )
            .position(x: width * Spots.ribbon.x, y: width * Spots.ribbon.y)
        }
        .frame(width: width, height: width * Self.aspect)
        // A hero straining hardest makes the whole crest tremble.
        .offset(reduceMotion ? .zero : CrestSoul.shake(at: soulTime))
    }

    private func layer(_ asset: String, _ spot: Spot) -> some View {
        Image(asset)
            .resizable()
            .scaledToFit()
            .frame(width: width * spot.w)
            .position(x: width * spot.x, y: width * spot.y)
    }

    /// Warm light pooled behind the crest.
    private var lightPool: some View {
        Circle()
            .fill(
                RadialGradient(
                    colors: [
                        DarkFantasyTheme.gold.opacity(0.18),
                        DarkFantasyTheme.goldDim.opacity(0.08),
                        Color.clear
                    ],
                    center: .center,
                    startRadius: 0,
                    endRadius: width * 0.64
                )
            )
            .frame(width: width * 1.28, height: width * 1.28)
            .position(x: width * Spots.plate.x, y: width * Spots.plate.y)
            .opacity(plateIn ? 1 : 0)
    }

    private func chain(_ spot: Spot, side: CGFloat, t: Double, life: Double) -> some View {
        // Each chain sways on its own slow period once the crest has settled.
        let sway = life * 2.2 * sin(t * (side < 0 ? 0.83 : 0.97) + (side < 0 ? 0 : 1.9))
        return Image("crest-chain")
            .resizable()
            .scaledToFit()
            .frame(width: width * spot.w)
            .rotationEffect(.degrees(chainsIn || reduceMotion ? sway : 14 * side), anchor: .top)
            .position(x: width * spot.x, y: width * spot.y)
            .opacity(chainsIn ? 1 : 0)
    }

    private func gem(light: Double) -> some View {
        ZStack {
            // Violet light from the stone: flares as it is set, breathes at
            // rest and flares again while a hero strains in the slate.
            Circle()
                .fill(
                    RadialGradient(
                        colors: [
                            DarkFantasyTheme.glowMystic.opacity(0.8),
                            DarkFantasyTheme.glowMystic.opacity(0.25),
                            Color.clear
                        ],
                        center: .center,
                        startRadius: 0,
                        endRadius: width * 0.2
                    )
                )
                .frame(width: width * 0.4, height: width * 0.4)
                .opacity(min(max(light, 0), 1))

            Image("crest-gem")
                .resizable()
                .scaledToFit()
                .frame(width: width * Spots.gem.w)
                .opacity(gemIn ? 1 : 0)
        }
        .position(x: width * Spots.gem.x, y: width * Spots.gem.y)
    }

    // MARK: Wordmark

    private var wordmarkImage: some View {
        Image("crest-wordmark")
            .resizable()
            .scaledToFit()
            .frame(width: width * Spots.wordmark.w)
    }

    /// Struck left to right: a wipe with a soft leading edge reveals the
    /// letters while their forge glow flares, then settles low.
    private func wordmark(sheen: CGFloat) -> some View {
        let glowRoom = width * 0.06
        let wipeWidth = width * Spots.wordmark.w + glowRoom * 2

        return ZStack {
            // The glow is the letters' own silhouette, tinted and blurred.
            Image("crest-wordmark")
                .resizable()
                .renderingMode(.template)
                .scaledToFit()
                .frame(width: width * Spots.wordmark.w)
                .foregroundStyle(DarkFantasyTheme.glowWarm)
                .blur(radius: width * 0.03)
                .opacity(wordGlow)

            wordmarkImage
                .overlay { sheenBand(phase: sheen) }
        }
        .padding(glowRoom)
        .mask(alignment: .leading) {
            HStack(spacing: 0) {
                Rectangle()
                    .fill(DarkFantasyTheme.bgPrimary)
                    .frame(width: wipeWidth)
                LinearGradient(
                    colors: [DarkFantasyTheme.bgPrimary, DarkFantasyTheme.bgPrimary.opacity(0)],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: wipeWidth * 0.15)
            }
            .offset(x: wipeWidth * 1.15 * (wordReveal - 1))
        }
        .position(x: width * Spots.wordmark.x, y: width * Spots.wordmark.y)
    }

    /// Where the storm-light pass across the letters is: 0 and 1 are off the
    /// art. The first pass follows the intro; then one every 8 s.
    private func sheenPhase(at t: Double) -> CGFloat {
        guard !reduceMotion else { return 1 }
        let first: Double = introClock ? 1.3 : 0.8
        guard t >= first else { return 0 }
        let local = (t - first).truncatingRemainder(dividingBy: 8)
        let k = min(local / 1.2, 1)
        return CGFloat(k * k * (3 - 2 * k))
    }

    /// One pass of storm light (the lightning's cold white) across the
    /// letters. The band sits off the art at phase 0 and 1; the letters'
    /// own alpha masks it.
    private func sheenBand(phase: CGFloat) -> some View {
        GeometryReader { geo in
            LinearGradient(
                colors: [.clear, DarkFantasyTheme.vfxLightningCore.opacity(0.35), .clear],
                startPoint: .leading,
                endPoint: .trailing
            )
            .frame(width: geo.size.width * 0.2, height: geo.size.height * 1.8)
            .rotationEffect(.degrees(18))
            .offset(
                x: geo.size.width * (-0.4 + 1.6 * phase),
                y: -geo.size.height * 0.4
            )
        }
        .mask(wordmarkImage)
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
    }

    // MARK: Intro

    /// The assembly, cue by cue (seconds from appear): plate 0.10 → chains
    /// 0.30 → hands 0.40 → gem 0.55 → wordmark 0.70 → ribbon unfurls 1.05 →
    /// motto inked 1.30 → storm-light sheen 1.30–2.50 → idle from 2.2
    /// (fingers, sway, embers) → first hero in the stone at 2.6.
    private func playIntroIfNeeded() async {
        guard mode == .intro, !plateIn else { return }

        if reduceMotion {
            withAnimation(.easeInOut(duration: MotionConstants.normal)) {
                plateIn = true
                chainsIn = true
                clawsIn = true
                gemIn = true
                gemLight = Self.restingGemLight
                wordReveal = 1
                wordGlow = Self.restingWordGlow
                ribbonOpen = 1
                mottoInk = 1
            }
            return
        }

        // Cues are anchored to the start, not chained: a slow first frame
        // (big images decoding) delays one step, never every step after it.
        let start = ContinuousClock.now
        func cue(_ seconds: Double) async -> Bool {
            try? await Task.sleep(until: start.advanced(by: .seconds(seconds)), clock: .continuous)
            return !Task.isCancelled
        }

        guard await cue(0.10) else { return }
        withAnimation(.easeOut(duration: MotionConstants.normal)) { plateIn = true }

        guard await cue(0.30) else { return }
        withAnimation(MotionConstants.springBouncy) { chainsIn = true }

        guard await cue(0.40) else { return }
        withAnimation(.easeOut(duration: MotionConstants.normal)) { clawsIn = true }

        guard await cue(0.55) else { return }
        withAnimation(.easeOut(duration: MotionConstants.fast)) {
            gemIn = true
            gemLight = 1
        }

        guard await cue(0.70) else { return }
        withAnimation(.easeInOut(duration: MotionConstants.reward)) { wordReveal = 1 }
        withAnimation(.easeOut(duration: MotionConstants.normal)) { wordGlow = 1 }

        guard await cue(0.85) else { return }
        withAnimation(.easeInOut(duration: MotionConstants.reward)) { gemLight = Self.restingGemLight }

        guard await cue(1.05) else { return }
        // The ribbon snaps open from the middle, overshooting a little.
        withAnimation(MotionConstants.springBouncy) { ribbonOpen = 1 }

        guard await cue(1.15) else { return }
        withAnimation(.easeInOut(duration: MotionConstants.reward)) { wordGlow = Self.restingWordGlow }

        guard await cue(1.30) else { return }
        withAnimation(.easeOut(duration: MotionConstants.reward)) { mottoInk = 1 }
    }
}

// MARK: - Embers

/// Sparks rising off the crest once it has settled: amber from the forge, now
/// and then a violet one from the slate.
private struct CrestEmbers: View {
    let width: CGFloat
    let time: Double

    var body: some View {
        Canvas { context, size in
            for i in 0..<14 {
                let seed = Double(i) * 0.613
                let period = 3.4 + (seed * 1.7).truncatingRemainder(dividingBy: 1.6)
                let phase = ((time / period) + seed).truncatingRemainder(dividingBy: 1)
                let x = size.width * (0.16 + 0.68 * (seed * 5.3).truncatingRemainder(dividingBy: 1))
                    + sin(time * 1.4 + seed * 9) * 6
                let y = size.height * (0.86 - 0.62 * phase)
                let alpha = phase < 0.12 ? phase / 0.12 : (1 - phase)
                let r = 0.8 + 1.4 * (1 - phase)
                context.opacity = alpha * 0.85
                let color = i % 4 == 0 ? DarkFantasyTheme.crestSoulGlow : DarkFantasyTheme.glowWarm
                context.fill(
                    Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                    with: .color(color)
                )
            }
        }
        .frame(width: width, height: width * HexboundCrest.aspect)
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
    }
}

#Preview("Still") {
    ZStack {
        DarkFantasyTheme.bgPrimary.ignoresSafeArea()
        HexboundCrest(width: 300, mode: .still)
    }
}

#Preview("Intro") {
    ZStack {
        DarkFantasyTheme.bgPrimary.ignoresSafeArea()
        HexboundCrest(width: 300, mode: .intro)
    }
}
