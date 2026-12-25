import QuartzCore
import SwiftUI

// The way into a fight (2026-12-24, prototype "Живая арена"): the interface
// leaves, the rival's card slams onto the sand, yours after it, VS on a splash
// of blood, they collide, and the duel's curtain falls shut on them. Behind it the
// duel is pushed, and the same curtain parts there. The first fight of the day plays in full; after it only the collision
// is left. A tap goes straight to the curtain. Reduce Motion: none of it.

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

// MARK: - The curtain

/// Over everything: the collision throws painted blood at the glass, then the duel's
/// own curtain, the rival's race's, falls shut over it, and the duel opens on it
/// (Art, 2026-12-25: there were two curtains in a row, blood drawn in code and then
/// the painted one: "leave one, so that it all makes sense"; the blood "more real").
struct ArenaCurtain: View {
    let clock: ArenaFightClock
    /// The rival's: his race's curtain.
    let race: CharacterOrigin
    /// The duel did not open: the curtain gives the arena back.
    let isGivenBack: Bool

    @State private var isShut = false
    @State private var splash = Splash.none
    /// Unpacked while the cards are still in the air: the hit must not stutter.
    @State private var blood: UIImage?

    private enum Splash { case none, hit, running }

    var body: some View {
        ZStack {
            GeometryReader { geo in
                if splash != .none, let blood {
                    // Thrown at the glass by the collision, then it sags.
                    Image(uiImage: blood)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .scaleEffect(splash == .running ? 1.04 : 0.55)
                        .offset(y: splash == .running ? 10 : 0)
                        .opacity(isGivenBack ? 0 : 1)
                        .clipped()
                }
            }
            DuelDrapes(race: race, isOpen: !isShut)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .task { blood = await UIImage(named: "arena-blood-splash")?.byPreparingForDisplay() }
        // A tap moves the clock: start waiting anew.
        .task(id: clock) {
            while !isShut, clock.beat(at: CACurrentMediaTime()) < ArenaFightClock.curtain {
                if splash == .none, clock.beat(at: CACurrentMediaTime()) >= ArenaFightClock.clash {
                    splash = .hit
                    // The small size reaches the screen first, then it grows.
                    try? await Task.sleep(for: .milliseconds(8))
                    withAnimation(.easeOut(duration: 0.16)) { splash = .running }
                }
                try? await Task.sleep(for: .milliseconds(8))
                if Task.isCancelled { return }
            }
            guard !isShut, !isGivenBack else { return }
            SFXManager.shared.play(.swingWhoosh)
            withAnimation(.timingCurve(0.5, 0, 0.85, 0.6, duration: 0.5)) { isShut = true }
            try? await Task.sleep(for: .seconds(0.46))
            guard !Task.isCancelled else { return }
            SFXManager.shared.play(.bodyThud)
            HapticManager.heavy()
        }
        .onChange(of: isGivenBack) { _, back in
            guard back else { return }
            withAnimation(.easeInOut(duration: 0.6)) { isShut = false }
        }
    }
}
