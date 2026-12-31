import SwiftUI

// MARK: - Crest ribbon ("Forge your Fate")
//
// The motto under the wordmark (2026-12-19, Art's pick B of the tagline
// concepts): a blood-red leather ribbon — three painted layers in
// Assets.xcassets/Crest, the front band and two folded tails (job ids in
// docs/08_prompts/CREST_LAYERS_PROMPTS.md) — with the motto typeset on it in
// bone paint with an ink rim.
//
// One Metal shader pair (HexboundCrest.metal) moves the whole ribbon — band,
// tails and letters together — so the letters ride the leather:
// `ribbonShade` lights the faces turning to the key light and darkens the
// ones turning away, `ribbonWave` lifts and drops the cloth along a travelling
// wave that swings hardest at the tails. The tails also flutter on their own.

struct CrestRibbon: View {
    /// Width of the front band; every size here follows from it.
    let width: CGFloat
    /// Seconds on the crest's clock.
    let time: Double
    /// 0 rolled up in the middle, 1 open (the intro springs past 1 a little).
    let open: CGFloat
    /// How much of the motto's paint is on (0…1).
    let ink: Double
    /// 0 still, 1 the full wind.
    let swell: Double

    // The band is 810 × 150 px art, a tail 357 × 224 px; both at one scale.
    private var px: CGFloat { width / 810 }
    private var bandHeight: CGFloat { 150 * px }
    private var tailSize: CGSize { CGSize(width: 357 * px, height: 224 * px) }
    /// How far each tail tucks in under the band, and how far below the
    /// band's top edge it starts.
    private var tuck: CGFloat { 200 * px }
    private var drop: CGFloat { 25 * px }
    /// Room above and below for the wave.
    private var amplitude: CGFloat { width * 0.026 }

    private var boxSize: CGSize {
        CGSize(
            width: width + 2 * (tailSize.width - tuck),
            height: drop + tailSize.height + 2 * amplitude
        )
    }

    var body: some View {
        let box = boxSize
        let amp = Float(amplitude) * Float(swell)

        cloth(box: box)
            .frame(width: box.width, height: box.height, alignment: .topLeading)
            .colorEffect(
                ShaderLibrary.ribbonShade(
                    .float2(box),
                    .float(Float(time)),
                    .float(amp),
                    .float(0.9)
                )
            )
            .distortionEffect(
                ShaderLibrary.ribbonWave(
                    .float2(box),
                    .float(Float(time)),
                    .float(amp)
                ),
                maxSampleOffset: CGSize(width: 0, height: amplitude * 1.2)
            )
            // Opens from the middle outward.
            .mask {
                Rectangle()
                    .frame(width: box.width * max(open, 0), height: box.height)
            }
            .opacity(open > 0.01 ? 1 : 0)
            // The band's centre sits where the crest places the ribbon.
            .offset(y: box.height / 2 - amplitude - bandHeight / 2)
            .accessibilityHidden(true)
    }

    private func cloth(box: CGSize) -> some View {
        // Tails snap open with the band and keep fluttering at their tips.
        let flutter = swell * 3.2
        let unfold = Double(1 - min(max(open, 0), 1)) * 38

        return ZStack(alignment: .topLeading) {
            Image("crest-ribbon-tail-left")
                .resizable()
                .frame(width: tailSize.width, height: tailSize.height)
                .rotationEffect(
                    .degrees(-unfold + flutter * sin(time * 3.1 + 0.4)),
                    anchor: UnitPoint(x: 0.9, y: 0.25)
                )
                .offset(x: 0, y: amplitude + drop)

            Image("crest-ribbon-tail-right")
                .resizable()
                .frame(width: tailSize.width, height: tailSize.height)
                .rotationEffect(
                    .degrees(unfold - flutter * sin(time * 2.9 + 1.6)),
                    anchor: UnitPoint(x: 0.1, y: 0.25)
                )
                .offset(x: box.width - tailSize.width, y: amplitude + drop)

            Image("crest-ribbon-band")
                .resizable()
                .frame(width: width, height: bandHeight)
                .offset(x: tailSize.width - tuck, y: amplitude)

            motto
                .frame(width: width, height: bandHeight)
                .offset(x: tailSize.width - tuck, y: amplitude)
        }
    }

    /// "Forge your Fate" in bone paint with an ink rim, inked on after the
    /// ribbon opens.
    private var motto: some View {
        let text = Text(tr("Forge your Fate", "Выкуй свою судьбу")).font(DarkFantasyTheme.crestMotto)
        let rim = width * 0.0045

        return ZStack {
            ForEach(0..<8, id: \.self) { i in
                let a = Double(i) * .pi / 4
                text
                    .foregroundStyle(DarkFantasyTheme.crestMottoInk)
                    .offset(x: CGFloat(cos(a)) * rim, y: CGFloat(sin(a)) * rim)
            }
            text
                .foregroundStyle(
                    LinearGradient(
                        colors: [DarkFantasyTheme.crestMottoBone, DarkFantasyTheme.crestMottoBoneShade],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
        }
        .fixedSize()
        // Painted a touch above the band's middle, between the seams.
        .offset(y: -bandHeight * 0.03)
        .opacity(ink)
    }
}
