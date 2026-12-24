import QuartzCore
import SwiftUI

// The way into a fight (2026-12-24, prototype "Живая арена"): the interface
// leaves, the rival's card slams onto the sand, yours after it, VS on a splash
// of blood, they collide, and blood runs down the glass. Under it the duel is
// pushed. The first fight of the day plays in full; after it only the collision
// is left. A tap goes straight to the blood. Reduce Motion: none of it.

/// Remembers the day of the hero's last full opening.
enum ArenaOpeningLog {
    private static func key(_ hero: String) -> String { "arena.opening.day.\(hero)" }
    private static var today: String {
        let day = Calendar.current.dateComponents([.year, .month, .day], from: Date())
        return "\(day.year ?? 0)-\(day.month ?? 0)-\(day.day ?? 0)"
    }

    /// True once a day for each hero.
    static func takeFull(for hero: String) -> Bool {
        guard UserDefaults.standard.string(forKey: key(hero)) != today else { return false }
        UserDefaults.standard.set(today, forKey: key(hero))
        return true
    }
}

// MARK: - The two cards

/// Between the pit and the heap. The cards are drawn once into pictures: only
/// their places change.
struct ArenaFightCards: View {
    let clock: ArenaFightClock
    let hero: FighterProfile
    let rival: FighterProfile
    /// The rival's card in the deck, in the window.
    let card: CGRect

    @Environment(GameDataCache.self) private var cache
    @Environment(\.displayScale) private var displayScale
    @State private var heroImage: UIImage?
    @State private var rivalImage: UIImage?
    @State private var versusImage: UIImage?

    /// Room for the baked shadow.
    private static let pad: CGFloat = 40

    var body: some View {
        TimelineView(.animation) { _ in
            let beat = clock.beat(at: CACurrentMediaTime())
            ZStack {
                if beat < ArenaFightClock.covered {
                    picture(rivalImage, ArenaDuelPose.at(beat, side: 1))
                    picture(heroImage, ArenaDuelPose.at(beat, side: -1))
                        .opacity(beat > 0.72 ? 1 : 0)
                    versus(beat)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onAppear(perform: prepare)
    }

    @ViewBuilder
    private func picture(_ image: UIImage?, _ pose: ArenaDuelPose) -> some View {
        if let image {
            let unit = card.width / 256
            Image(uiImage: image)
                .scaleEffect(pose.scale)
                .rotationEffect(.degrees(pose.tilt))
                .position(x: card.midX + pose.x * unit, y: card.midY + pose.y * unit)
        }
    }

    @ViewBuilder
    private func versus(_ beat: Double) -> some View {
        let from = ArenaFightClock.versus - 0.02
        if let versusImage, beat > from, beat < 2.19 {
            let k = min(1, (beat - from) / 0.13)
            let leaves = max(0, beat - 2.05)
            Image(uiImage: versusImage)
                .scaleEffect((3 - 2 * k) * (1 - leaves * 3))
                .rotationEffect(.degrees(-4))
                .opacity(k * max(0, 1 - leaves / 0.14))
                .position(x: card.midX, y: card.midY - 75 * card.width / 256)
        }
    }

    private func prepare() {
        heroImage = draw(hero, mirrored: false)
        rivalImage = draw(rival, mirrored: true)
        let word = ImageRenderer(content: DescentInkedTitle(text: "VS", font: DarkFantasyTheme.arenaVersus).padding(20))
        word.scale = displayScale
        versusImage = word.uiImage
    }

    private func draw(_ who: FighterProfile, mirrored: Bool) -> UIImage? {
        let renderer = ImageRenderer(content:
            DuelStageCard(profile: who, mirrored: mirrored)
                .frame(width: card.width, height: ArenaDeckCard.height(forWidth: card.width))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 14, y: 8)
                .padding(Self.pad)
                .environment(cache)
        )
        renderer.scale = displayScale
        return renderer.uiImage
    }
}

// MARK: - Blood on the glass

/// Over everything: runs down from 3.05, covers by 3.72, then drains.
struct ArenaBloodCurtain: View {
    let clock: ArenaFightClock

    private struct Drip {
        let x, width, reach, pace: Double
    }
    private static let drips: [Drip] = {
        var random = ShatterRNG(seed: "arena-blood")
        return (0..<24).map { i in
            Drip(x: (Double(i) + 0.2 + 0.4 * random.next()) / 24, width: 22 + 16 * random.next(),
                 reach: 60 + 143 * random.next(), pace: 0.75 + 0.5 * random.next())
        }
    }()

    var body: some View {
        TimelineView(.animation) { _ in
            let beat = clock.beat(at: CACurrentMediaTime())
            Canvas { context, size in
                if beat > ArenaFightClock.blood { pour(beat, context, size) }
            }
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func pour(_ beat: Double, _ context: GraphicsContext, _ size: CGSize) {
        let height = Double(size.height), width = Double(size.width)
        let k = (beat - ArenaFightClock.blood) / 0.56
        let sheet = -150 + (height + 340) * k * k
        let gone = beat - ArenaFightClock.covered - 0.04
        let top = gone > 0 ? pow(gone / 0.66, 2) * height * 1.57 - 120 : -300

        func tail(_ x: Double) -> Double { top + sin(x * 0.03) * 40 + sin(x * 0.083 + 2) * 22 }
        func edge(_ x: Double) -> Double {
            let wave = sin(x * 0.021 + 1) * 26 + sin(x * 0.057) * 12
            var y = sheet + wave
            for drip in Self.drips {
                let away = abs(x - drip.x * width) / (drip.width * 0.62)
                guard away < 1 else { continue }
                let round = (1 - away * away * away).squareRoot()
                y = max(y, sheet + drip.reach * drip.pace * min(1, k * 2.2) * round)
            }
            return y
        }

        var path = Path()
        path.move(to: CGPoint(x: -6, y: tail(-6)))
        for x in stride(from: 0.0, through: width + 6, by: 5) { path.addLine(to: CGPoint(x: x, y: tail(x))) }
        for x in stride(from: width + 6, through: -6, by: -2) { path.addLine(to: CGPoint(x: x, y: max(tail(x), edge(x)))) }
        path.closeSubpath()
        context.stroke(path, with: .color(DarkFantasyTheme.pitBloodInk), style: StrokeStyle(lineWidth: 9, lineJoin: .round))
        context.fill(path, with: .linearGradient(
            Gradient(colors: [DarkFantasyTheme.pitBloodDeep, DarkFantasyTheme.pitBlood, DarkFantasyTheme.pitBloodWet]),
            startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height)))

        var shine = Path()
        for drip in Self.drips {
            let x = drip.x * width - drip.width * 0.18
            let y = edge(drip.x * width) - 22
            guard y - 80 > tail(x), y > 0 else { continue }
            shine.move(to: CGPoint(x: x, y: y - 16 - 60 * drip.pace))
            shine.addLine(to: CGPoint(x: x, y: y - 14))
            shine.move(to: CGPoint(x: x + 1, y: y))
            shine.addLine(to: CGPoint(x: x + 2, y: y + 3))
        }
        context.stroke(shine, with: .color(DarkFantasyTheme.pitBloodShine), style: StrokeStyle(lineWidth: 3.2, lineCap: .round))
    }
}
