import SwiftUI

// MARK: - The merchant's corner

/// The goblin behind his counter, his word in a bubble, and the Starter Bundle
/// on the counter in front of him while it is still for sale.
struct HoardStage<Goods: View>: View {
    let layout: HoardLayout
    let line: String
    let onPoke: () -> Void
    @ViewBuilder let goods: () -> Goods

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var pokes = 0
    @State private var breathes = false

    var body: some View {
        let u = layout.u
        ZStack(alignment: .bottomLeading) {
            Image(decorative: "bg-shop")
                .resizable()
                .scaledToFill()
                .frame(width: layout.size.width, height: layout.stageHeight + 80 * u, alignment: .top)
                .clipped()
                .brightness(-0.12)
                // The wall lags behind the counter as the shop scrolls.
                .visualEffect { content, proxy in
                    content.offset(y: max(0, -proxy.frame(in: .scrollView).minY) * 0.3)
                }
                .offset(y: 80 * u)

            Button {
                pokes += 1
                SFXManager.shared.play(.uiTapHeavy)
                onPoke()
            } label: {
                Image("hoard-goblin")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 262 * u)
                    .shadow(color: DarkFantasyTheme.hoardLampWarm.opacity(0.22), radius: 22)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: pokes) { [reduceMotion] view, lift in
                view.offset(y: reduceMotion ? 0 : lift)
            } keyframes: { _ in
                CubicKeyframe(10, duration: 0.1)
                CubicKeyframe(-9, duration: 0.16)
                SpringKeyframe(0, duration: 0.3, spring: .bouncy)
            }
            .offset(x: -2 * u, y: 56 * u + (breathes ? 2 : 0))
            .accessibilityLabel("Goblin merchant")
            .accessibilityHint("Tap to hear him talk")

            LinearGradient(colors: [DarkFantasyTheme.hoardDark.opacity(0), DarkFantasyTheme.hoardDark.opacity(0.75)],
                           startPoint: .top, endPoint: .bottom)
                .frame(height: 80 * u)
                .allowsHitTesting(false)

            HoardSpeech(text: line)
                .frame(width: 172 * u, alignment: .leading)
                .frame(width: max(0, layout.size.width - LayoutConstants.spaceMS), height: layout.stageHeight, alignment: .topTrailing)
                .padding(.top, layout.headerBottom + LayoutConstants.spaceSM)
                .frame(height: layout.stageHeight, alignment: .top)
                .allowsHitTesting(false)

            goods()
        }
        .frame(width: layout.size.width, height: layout.stageHeight, alignment: .bottomLeading)
        .clipped()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.7).repeatForever(autoreverses: true)) { breathes = true }
        }
        .onDisappear { withAnimation(nil) { breathes = false } }
    }
}

/// His line, typed out. The bubble has its full size from the first letter.
struct HoardSpeech: View {
    let text: String

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var typed = 0

    var body: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: LayoutConstants.radiusLG,
            bottomLeadingRadius: LayoutConstants.space2XS,
            bottomTrailingRadius: LayoutConstants.radiusLG,
            topTrailingRadius: LayoutConstants.radiusLG
        )
        let shown = String(text.prefix(typed))
        let rest = String(text.dropFirst(typed))
        (Text(shown).foregroundColor(DarkFantasyTheme.npcSpeechText) + Text(rest).foregroundColor(.clear))
            .font(DarkFantasyTheme.body)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, LayoutConstants.spaceMS)
            .padding(.vertical, LayoutConstants.spaceMS)
            .npcForgedPlate(shape)
            .subtleShadow()
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(text)
            .task(id: text) {
                guard !reduceMotion else {
                    typed = text.count
                    return
                }
                typed = 0
                while typed < text.count {
                    try? await Task.sleep(for: .milliseconds(24))
                    guard !Task.isCancelled else { return }
                    typed += 1
                }
            }
    }
}

// MARK: - The cabinet

/// The painted cabinet (`hoard-cabinet`) and the lamps over it.
struct HoardCabinet: View {
    let layout: HoardLayout

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flickers = false

    var body: some View {
        Image(decorative: "hoard-cabinet")
            .resizable()
            .interpolation(.high)
            .frame(width: layout.size.width, height: layout.cabinetHeight)
            .overlay {
                ZStack {
                    lamp(DarkFantasyTheme.hoardLampWarm, at: UnitPoint(x: 0.24, y: 0.16))
                    lamp(DarkFantasyTheme.hoardLampViolet, at: UnitPoint(x: 0.76, y: 0.4))
                    lamp(DarkFantasyTheme.hoardLampViolet, at: UnitPoint(x: 0.5, y: 0.64))
                    lamp(DarkFantasyTheme.hoardLampWarm, at: UnitPoint(x: 0.64, y: 0.88))
                }
                .opacity(flickers ? 0.72 : 1)
                .blendMode(.plusLighter)
            }
            .compositingGroup()
            .accessibilityHidden(true)
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { flickers = true }
            }
            .onDisappear { withAnimation(nil) { flickers = false } }
    }

    private func lamp(_ color: Color, at point: UnitPoint) -> some View {
        RadialGradient(colors: [color.opacity(0.26), color.opacity(0)],
                       center: point, startRadius: 0, endRadius: 175 * layout.u)
    }
}

// MARK: - A thing on a shelf

struct HoardShelfItem: View {
    let offer: HoardOffer
    let layout: HoardLayout
    /// Its place in the row, so a shelf fills one thing after another.
    let index: Int
    /// What VoiceOver reads: contents and price.
    let spoken: String
    /// It is in the player's hands: the shelf is empty.
    let isAway: Bool
    /// Ticks when it is this one's turn to hop.
    let hops: Int
    let onTap: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var hasLanded = false
    @State private var isInSight = false

    var body: some View {
        let u = layout.u
        Button(action: onTap) {
            Image(offer.art)
                .resizable()
                .interpolation(.high)
                .frame(width: offer.height * offer.aspect * u, height: offer.height * u)
                .background(alignment: .bottom) {
                    Ellipse()
                        .fill(RadialGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), DarkFantasyTheme.bgAbyss.opacity(0)],
                                             center: .center, startRadius: 0, endRadius: offer.height * offer.aspect * u * 0.5))
                        .frame(height: 12 * u)
                        .offset(y: 4 * u)
                }
                .overlay(alignment: .bottom) { amounts.offset(y: 4 * u) }
                .contentShape(Rectangle())
        }
        .buttonStyle(HoardItemPressStyle())
        .keyframeAnimator(initialValue: HoardHop(), trigger: hops) { view, hop in
            view
                .rotationEffect(.degrees(hop.tilt), anchor: .bottom)
                .offset(y: hop.lift)
        } keyframes: { _ in
            KeyframeTrack(\.lift) {
                CubicKeyframe(-13, duration: 0.2)
                CubicKeyframe(0, duration: 0.18)
                CubicKeyframe(-4, duration: 0.1)
                CubicKeyframe(0, duration: 0.1)
            }
            KeyframeTrack(\.tilt) {
                CubicKeyframe(-4, duration: 0.2)
                CubicKeyframe(2, duration: 0.18)
                CubicKeyframe(0, duration: 0.2)
            }
        }
        .offset(y: hasLanded ? 0 : -110 * u)
        .opacity(isAway || !hasLanded ? 0 : 1)
        .allowsHitTesting(!isAway && hasLanded)
        // On the laid-out frame, not on the hop: the flight reads it.
        .flightAnchor(offer.anchor)
        .onGeometryChange(for: Bool.self) { [screen = layout.size.height] proxy in
            proxy.frame(in: .global).minY < screen - 40
        } action: { inSight in
            if inSight { isInSight = true }
        }
        .task(id: isInSight) { await land() }
        .accessibilityLabel(spoken)
        .accessibilityHidden(isAway)
    }

    /// It drops onto the shelf the first time the shelf comes into view.
    private func land() async {
        guard isInSight, !hasLanded else { return }
        guard !reduceMotion else {
            hasLanded = true
            return
        }
        try? await Task.sleep(for: .seconds(0.2 + Double(index) * 0.1))
        guard !Task.isCancelled else { return }
        withAnimation(.spring(response: 0.42, dampingFraction: 0.58)) { hasLanded = true }
    }

    /// "550", or "600 · 3K" for a box of two currencies.
    @ViewBuilder
    private var amounts: some View {
        if let package = offer.package {
            let sums = package.rewards
                .filter { $0.kind == .gems || $0.kind == .gold }
                .sorted { $0.kind == .gems && $1.kind != .gems }
            let isPair = sums.count > 1
            HStack(spacing: isPair ? 5 : 3) {
                ForEach(sums) { sum in
                    HStack(spacing: 1) {
                        Image(decorative: sum.assetIcon)
                            .resizable()
                            .scaledToFit()
                            .frame(width: isPair ? 15 : 19, height: isPair ? 15 : 19)
                        Text(isPair ? Self.short(sum.quantity) : sum.quantity.formatted())
                            .font(isPair ? DarkFantasyTheme.hoardAmountSmall : DarkFantasyTheme.hoardAmount)
                            .foregroundStyle(DarkFantasyTheme.hoardInk)
                    }
                }
            }
            .hoardOutline()
            .fixedSize()
        }
    }

    /// 1,400 → "1.4K". Written out by hand: the game is in English everywhere.
    static func short(_ value: Int) -> String {
        guard value >= 1000 else { return "\(value)" }
        let tenths = value / 100
        return tenths % 10 == 0 ? "\(tenths / 10)K" : "\(tenths / 10).\(tenths % 10)K"
    }
}

private struct HoardHop {
    var lift: CGFloat = 0
    var tilt: Double = 0
}

private struct HoardItemPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.12 : 0)
            .offset(y: configuration.isPressed ? 2 : 0)
    }
}

extension View {
    /// Ink round letters that lie straight on a painting.
    func hoardOutline() -> some View {
        self
            .shadow(color: DarkFantasyTheme.hoardOutline, radius: 0, x: 1.3, y: 1.3)
            .shadow(color: DarkFantasyTheme.hoardOutline, radius: 0, x: -1.3, y: -1.3)
            .shadow(color: DarkFantasyTheme.hoardOutline, radius: 0, x: 1.3, y: -1.3)
            .shadow(color: DarkFantasyTheme.hoardOutline, radius: 1, x: -1.3, y: 1.3)
    }
}

// MARK: - Price tags

/// What hangs under a thing.
struct HoardTagText: Equatable {
    enum Main: Equatable {
        case price(String)
        /// StoreKit is still loading.
        case loading
        /// StoreKit has no price for it: nothing to sell right now.
        case unknown
        case word(String)
        case sold
    }

    var main: Main
    var note: String? = nil
}

/// A parchment tag hung from the shelf's edge.
struct HoardPriceTag: View {
    let tag: HoardTagText
    let u: CGFloat

    /// Width of a tag with one line, and with two.
    static let width: CGFloat = 78
    static let wideWidth: CGFloat = 108
    static let aspect: CGFloat = 1.9736

    var body: some View {
        let width = (tag.note == nil ? Self.width : Self.wideWidth) * u
        VStack(spacing: 0) {
            Group {
                switch tag.main {
                case .price(let price): Text(price)
                case .loading: Text("$0.00").redacted(reason: .placeholder)
                case .unknown: Text("No price")
                case .word(let word): Text(word)
                case .sold: Text("Sold").foregroundStyle(DarkFantasyTheme.hoardSoldInk)
                }
            }
            .font(DarkFantasyTheme.hoardPrice)
            if let note = tag.note {
                Text(note)
                    .font(DarkFantasyTheme.hoardTagNote)
            }
        }
        .foregroundStyle(DarkFantasyTheme.hoardTagInk)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.horizontal, 8 * u)
        .frame(width: width, height: width / Self.aspect)
        .background {
            Image(decorative: "hoard-tag")
                .resizable()
                .interpolation(.high)
        }
        .compositingGroup()
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 2, y: 3)
    }
}

/// All the tags on one clock: they swing with the scroll and never quite stop.
/// Decoration only, the things above them speak for VoiceOver.
struct HoardTags: View {
    let layout: HoardLayout
    let tags: [(offer: HoardOffer, text: HoardTagText)]
    let pendulum: HoardPendulum
    let isPaused: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        let u = layout.u
        TimelineView(.animation(minimumInterval: 1.0 / 60.0, paused: reduceMotion || isPaused)) { timeline in
            let swing = reduceMotion ? 0 : pendulum.swing(at: timeline.date)
            ZStack(alignment: .topLeading) {
                ForEach(Array(tags.enumerated()), id: \.element.offer.id) { index, tag in
                    let width = (tag.text.note == nil ? HoardPriceTag.width : HoardPriceTag.wideWidth) * u
                    HoardPriceTag(tag: tag.text, u: u)
                        .rotationEffect(.degrees(swing * (0.75 + Double(index * 7 % 5) * 0.14)), anchor: .top)
                        .offset(x: tag.offer.x * u - width / 2,
                                y: (tag.offer.shelf.base + 6) * u)
                }
            }
            .frame(width: layout.size.width, height: layout.cabinetHeight, alignment: .topLeading)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Glints

/// A sparkle here and there on whatever stands on the shelves. A pure function
/// of the clock: nothing is stored.
struct HoardGlints: View {
    let spots: [CGRect]
    var rate: Double = 1

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { timeline in
            Canvas { context, _ in
                guard !spots.isEmpty else { return }
                let t = timeline.date.timeIntervalSinceReferenceDate * rate
                for slot in 0..<7 {
                    let clock = t / 1.15 + Double(slot) * 0.371
                    let round = floor(clock)
                    let life = (clock - round) / 0.6
                    guard life < 1 else { continue }
                    let seed = round * 12.9898 + Double(slot) * 78.233
                    let spot = spots[min(spots.count - 1, Int(Self.noise(seed) * Double(spots.count)))]
                    let center = CGPoint(x: spot.minX + spot.width * (0.18 + 0.64 * Self.noise(seed + 1.7)),
                                         y: spot.minY + spot.height * (0.15 + 0.6 * Self.noise(seed + 3.1)))
                    let radius = (6 + 6 * Self.noise(seed + 5.3)) * sin(life * .pi)
                    context.fill(Self.star(at: center, radius: radius, turn: life * 0.7),
                                 with: .color(DarkFantasyTheme.hoardInk))
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private static func noise(_ seed: Double) -> Double {
        let value = sin(seed) * 43758.5453
        return value - floor(value)
    }

    private static func star(at center: CGPoint, radius: Double, turn: Double) -> Path {
        var path = Path()
        for point in 0..<8 {
            let reach = point.isMultiple(of: 2) ? radius : radius * 0.17
            let angle = Double(point) * .pi / 4 + turn
            let spot = CGPoint(x: center.x + cos(angle) * reach, y: center.y + sin(angle) * reach)
            if point == 0 { path.move(to: spot) } else { path.addLine(to: spot) }
        }
        path.closeSubpath()
        return path
    }
}

// MARK: - The pendulum

/// The pull of the scroll on the price tags: a damped pendulum. A plain class on
/// purpose — the scroll feeds it every frame and must not redraw the screen;
/// only the tags read it, on their own clock.
@MainActor
final class HoardPendulum {
    private var angle: Double = 0
    private var velocity: Double = 0
    private var push: Double = 0
    private var lastOffset: CGFloat?
    private var lastTick: Date?

    func scrolled(to offset: CGFloat) {
        if let lastOffset {
            push += Double(max(-30, min(30, lastOffset - offset)))
        }
        lastOffset = offset
    }

    /// Degrees off the vertical at this moment.
    func swing(at date: Date) -> Double {
        let elapsed = min(0.05, max(0, date.timeIntervalSince(lastTick ?? date)))
        lastTick = date
        // Tuned at 60 steps a second; `frames` keeps it the same at 120.
        let frames = elapsed * 60
        velocity += -angle * 0.035 * frames + push * 0.012
        velocity *= pow(0.955, frames)
        angle += velocity * frames
        push = 0
        let idle = sin(date.timeIntervalSinceReferenceDate / 1.3) * 0.7
        return max(-9, min(9, angle + idle))
    }
}
