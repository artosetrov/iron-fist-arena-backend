import SwiftUI

// MARK: - The gate is not empty (hero select)

/// What goes on around the shut gate while the player chooses (Art, 2026-12-27:
/// "someone should be knocking at the gate in the background, maybe a rat runs past
/// too, or an NPC"): somebody pounds on it from the city side, grit falls, rats run
/// along the shelf and along a bar of the portcullis, one of the townsfolk leans out
/// from behind the wall to see who it is.
///
/// `CharacterSelectionView.liveAtGate` directs it, one thing at a time with rests
/// between. Everything here is behind the cards, takes no touches, and costs nothing
/// at rest: a clock runs only while something is on the screen.
struct GateLife: Equatable {
    /// One or two rats on their way.
    struct Run: Equatable {
        let start: Date
        let toRight: Bool
        let pair: Bool
    }

    /// Somebody at the edge of the screen.
    struct Peek: Equatable {
        let who: String
        let onLeft: Bool
    }

    var shelfRun: Run?
    var barRun: Run?
    /// The last blow on the doors: grit falls from it.
    var blow: Date?
    var peek: Peek?
    /// Leaning out, or behind the wall.
    var isOut = false

    /// The townsfolk of the duel's stands (`DuelCrowd`), those with a face to show.
    static let folk: [Peek] = [
        Peek(who: "crowd-goblin-boo", onLeft: true),
        Peek(who: "crowd-ratman-cheer", onLeft: false),
        Peek(who: "crowd-hag-boo", onLeft: true),
        Peek(who: "crowd-skeleton-boo", onLeft: false),
        Peek(who: "crowd-imp-boo", onLeft: true),
        Peek(who: "crowd-goblin-cheer", onLeft: false)
    ]
}

// MARK: - Rats

/// Rats running the width of the lane, feet on its bottom edge. A pure function of the
/// time since `run.start`; halfway the first one stops to sniff.
struct GateRatLane: View {
    let run: GateLife.Run?

    /// `gate-rat-1…6` (`scripts/gate_rat_frames.py`).
    static let rat = CGSize(width: 56, height: 29)
    private static let speed: Double = 165
    /// Points covered by one run cycle of six frames.
    private static let stride: Double = 62
    private static let sniff: Double = 0.55
    private static let gap: Double = 0.5

    var body: some View {
        GeometryReader { geo in
            if let run {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
                    let t = timeline.date.timeIntervalSince(run.start)
                    ZStack(alignment: .bottomLeading) {
                        rat(run, t: t, width: geo.size.width, stops: true, scale: 1)
                        if run.pair {
                            rat(run, t: t - Self.gap, width: geo.size.width, stops: false, scale: 0.78)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .bottomLeading)
                }
            }
        }
        .frame(height: Self.rat.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func rat(_ run: GateLife.Run, t: Double, width: CGFloat, stops: Bool, scale: CGFloat) -> some View {
        let whole = Double(width + Self.rat.width)
        let halfway = whole * 0.46 / Self.speed
        let sniffing = stops && t > halfway && t < halfway + Self.sniff
        let ran = stops && t > halfway ? max(halfway, t - Self.sniff) : t
        let way = ran * Self.speed
        if way > 0, way < whole {
            let frame = sniffing ? 0 : Int(way / Self.stride * 6) % 6
            let x = run.toRight ? CGFloat(way) - Self.rat.width : width - CGFloat(way)
            Image(decorative: "gate-rat-\(frame + 1)")
                .resizable()
                .interpolation(.high)
                .frame(width: Self.rat.width * scale, height: Self.rat.height * scale)
                // Mirrored, not scaled: painted running to the right.
                .scaleEffect(x: run.toRight ? 1 : -1)
                .offset(x: x)
        }
    }
}

// MARK: - Behind the cards

/// The part of `GateLife` that belongs to the gate itself, laid over `GateScene`.
struct GateLifeScene: View {
    let size: CGSize
    let life: GateLife

    /// Where the grit has fallen out of sight.
    static let gritSeconds: Double = 1.6

    var body: some View {
        let layout = CityGateLayout(size: size)
        ZStack {
            // On a bar of the portcullis, out of one jamb and into the other.
            let bar = layout.ratBar
            GateRatLane(run: life.barRun)
                .frame(width: bar.width)
                .clipped()
                .colorMultiply(Color(white: 0.8))
                .position(x: bar.midX, y: bar.minY - GateRatLane.rat.height / 2)

            if let blow = life.blow { grit(layout, since: blow) }
            if let peek = life.peek { townsman(peek) }
        }
        .frame(width: size.width, height: size.height)
        .clipped()
    }

    /// Crumbs of mortar shaken out of the arch.
    private func grit(_ layout: CityGateLayout, since blow: Date) -> some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30)) { timeline in
            Canvas { ctx, _ in
                let t = timeline.date.timeIntervalSince(blow)
                guard t > 0, t < Self.gritSeconds else { return }
                let arch = layout.soffit
                for i in 0..<34 {
                    let h1 = GateRift.hash(i, 61), h2 = GateRift.hash(i, 62), h3 = GateRift.hash(i, 63)
                    let age = t - 0.25 * h3
                    guard age > 0 else { continue }
                    let across = h1 * 2 - 1
                    // The arch is lower at its sides.
                    let from = arch.minY + arch.height * CGFloat(0.1 + 0.75 * across * across)
                    let x = arch.midX + arch.width * 0.44 * CGFloat(across) + CGFloat(age * (h2 - 0.5) * 24)
                    let y = from + CGFloat(20 * age + 0.5 * 420 * age * age)
                    let r = CGFloat(0.8 + 1.8 * h2)
                    ctx.opacity = 0.7 * max(0, 1 - age / 1.3)
                    ctx.fill(Path(CGRect(x: x - r, y: y - r, width: r * 2, height: r * 1.6)),
                             with: .color(DarkFantasyTheme.textSecondary))
                }
            }
        }
    }

    /// He leans in from the edge, over the wall and behind the hero's card.
    private func townsman(_ peek: GateLife.Peek) -> some View {
        let width: CGFloat = 132
        let side: CGFloat = peek.onLeft ? -1 : 1
        let edge = peek.onLeft ? 0 : size.width
        return Image(decorative: peek.who)
            .resizable()
            .scaledToFit()
            .frame(width: width)
            // Everyone is painted looking to the right: from there, mirrored.
            .scaleEffect(x: peek.onLeft ? 1 : -1)
            // Cut at the belt in the art: the dark takes him from the chest down.
            .mask(
                LinearGradient(
                    stops: [.init(color: .black, location: 0),
                            .init(color: .black, location: 0.62),
                            .init(color: .clear, location: 0.96)],
                    startPoint: .top, endPoint: .bottom
                )
            )
            .colorMultiply(Color(white: 0.68))
            .rotationEffect(.degrees(life.isOut ? Double(-side) * 12 : 0), anchor: .bottom)
            .position(x: edge + side * (life.isOut ? -6 : width * 0.75), y: size.height * 0.53)
    }
}

extension CityGateLayout {
    /// The bar the rats use, its top edge: on a tall phone it shows between the
    /// caption's ribbon and the card. Fractions of `citygate-portcullis`; it ends
    /// where the jambs begin.
    var ratBar: CGRect {
        let y = portcullis.minY + portcullis.height * 664 / 2550
        let left = arch.minX + arch.width * 365 / 1530
        let right = arch.minX + arch.width * 1164 / 1530
        return CGRect(x: left, y: y, width: right - left, height: 0)
    }
}
