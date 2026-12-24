import SwiftUI

/// The Scavenger's cellar: he stands behind the counter with his lantern, the
/// next crate comes down its chain as the timer runs. Knock on it and he lets
/// slip what is inside; the hints are the server's, about the crate that will
/// really open.
struct BlackMarketStage: View {
    let state: ContrabandUIState

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOnScreen = false
    @State private var line = ShopkeeperLines.scavenger.randomElement() ?? ""
    @State private var nod = 0
    @State private var knocks = 0

    private var isMoving: Bool { isOnScreen && !reduceMotion }

    private var hints: [String] {
        if case .cooldown(_, _, _, _, let hints) = state { return hints }
        return []
    }

    /// 0 under the ceiling, 1 on the counter; nil when there is no crate to show.
    private func descent(at now: Date) -> Double? {
        switch state {
        case .cooldown(let nextAt, _, let total, _, _):
            guard total > 0 else { return 1 }
            return min(1, max(0, 1 - nextAt.timeIntervalSince(now) / Double(total)))
        case .available: return 1
        case .loading, .error: return nil
        }
    }

    var body: some View {
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 30, paused: !isMoving)) { timeline in
                let time = isMoving ? timeline.date.timeIntervalSinceReferenceDate : 0
                // The camera drifts; near things move against far ones.
                let drift = CGSize(width: sin(time * 0.4) * 0.6, height: sin(time * 0.31) * 0.5)
                ZStack(alignment: .topLeading) {
                    room(geo.size, drift)
                    lantern(geo.size, time, drift)
                    crate(geo.size, time, drift, now: timeline.date)
                    keeper(geo.size, time, drift)
                    KeeperSignboard(style: .blackMarket, title: "Black Market", tagline: "No questions · No refunds",
                                    width: min(206, geo.size.width * 0.54), isSwinging: isMoving)
                        .padding(.leading, LayoutConstants.screenPadding)
                        .allowsHitTesting(false)
                    bubble
                        .frame(maxWidth: min(196, geo.size.width * 0.5), alignment: .leading)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                        .padding(LayoutConstants.spaceMS)
                }
            }
        }
        .onAppear {
            isOnScreen = true
            NPCVoice.shared.speakOnce(line)
        }
        .onDisappear {
            isOnScreen = false
            NPCVoice.shared.stop(line)
        }
    }

    // MARK: Room

    /// The cellar and the chain go on up under the navigation and status bars.
    private static let overhead: CGFloat = 130

    private func room(_ size: CGSize, _ drift: CGSize) -> some View {
        ZStack {
            Image(decorative: "bg-black-market")
                .resizable()
                .scaledToFill()
                .frame(width: size.width + 40, height: size.height + Self.overhead + 30)
                .offset(x: -drift.width * 12, y: -drift.height * 8)
                .frame(width: size.width, height: size.height + Self.overhead)
                .clipped()
            LinearGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.55), .clear, DarkFantasyTheme.bgAbyss.opacity(0.6)],
                           startPoint: .top, endPoint: .bottom)
        }
        .frame(width: size.width, height: size.height + Self.overhead)
        .offset(y: -Self.overhead)
        .allowsHitTesting(false)
    }

    /// His lantern's light, swaying with his arm and never quite steady.
    private func lantern(_ size: CGSize, _ time: Double, _ drift: CGSize) -> some View {
        let flicker: Double = 0.86 + sin(time * 9) * 0.05 + sin(time * 23) * 0.04
        return RadialGradient(
            colors: [DarkFantasyTheme.contrabandAccent.opacity(0.5), DarkFantasyTheme.contrabandAccent.opacity(0.12), .clear],
            center: .center, startRadius: 0, endRadius: 260
        )
        .frame(width: 520, height: 520)
        .position(x: size.width - 70 + sin(time * 1.5) * 14 + drift.width * 14, y: size.height * 0.52)
        .opacity(flicker)
        .blendMode(.plusLighter)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Keeper

    private func keeper(_ size: CGSize, _ time: Double, _ drift: CGSize) -> some View {
        let height = min(320, size.height * 0.74)
        return Button {
            let lines = ShopkeeperLines.scavenger
            let next = ((lines.firstIndex(of: line) ?? -1) + 1) % lines.count
            SFXManager.shared.play(.uiTap)
            say(lines[next])
            NPCVoice.shared.speak(lines[next])
        } label: {
            Image("npc-scavenger")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(height: height)
                .offset(y: -2.2 * (0.5 + 0.5 * sin(time * 1.75)))
                .rotationEffect(.degrees(0.9 * sin(time * 1.2)), anchor: UnitPoint(x: 0.5, y: 1))
                .keyframeAnimator(initialValue: 0.0, trigger: nod) { view, lean in
                    view.rotationEffect(.degrees(lean), anchor: UnitPoint(x: 0.5, y: 1))
                } keyframes: { _ in
                    CubicKeyframe(-3.5, duration: 0.16)
                    CubicKeyframe(1.2, duration: 0.22)
                    SpringKeyframe(0, duration: 0.5, spring: .bouncy)
                }
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 10, y: 6)
        }
        .buttonStyle(.plain)
        .offset(x: drift.width * 12, y: 6)
        .frame(width: size.width, height: size.height, alignment: .bottomTrailing)
        .accessibilityLabel("The Scavenger")
        .accessibilityHint("Says something else")
    }

    private func say(_ text: String) {
        withAnimation(MotionConstants.snappy) { line = text }
        nod += 1
    }

    // MARK: Crate

    private static let crateWidth: CGFloat = 150
    /// `rush2-chest-iron-closed`, height over width.
    private static let crateAspect: CGFloat = 823.0 / 900.0

    @ViewBuilder
    private func crate(_ size: CGSize, _ time: Double, _ drift: CGSize, now: Date) -> some View {
        if let share = descent(at: now) {
            let height = Self.crateWidth * Self.crateAspect
            // From just under the signboard to the counter.
            let top = min(118, size.height * 0.3)
            let bottom = max(top, size.height - height - 78)
            let y = top + (bottom - top) * share
            Button(action: knock) {
                VStack(spacing: -14) {
                    BlackMarketChain()
                        .frame(width: 20, height: y + Self.overhead + 14)
                    Image("rush2-chest-iron-closed")
                        .resizable()
                        .interpolation(.high)
                        .frame(width: Self.crateWidth, height: height)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 12, y: 10)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .keyframeAnimator(initialValue: 0.0, trigger: knocks) { view, swing in
                view.rotationEffect(.degrees(swing), anchor: .top)
            } keyframes: { _ in
                CubicKeyframe(reduceMotion ? 0 : 5, duration: 0.16)
                CubicKeyframe(reduceMotion ? 0 : -3.5, duration: 0.4)
                CubicKeyframe(reduceMotion ? 0 : 2, duration: 0.45)
                CubicKeyframe(0, duration: 0.5)
            }
            .rotationEffect(.degrees(sin(time * 0.9) * 1.1), anchor: .top)
            .offset(x: LayoutConstants.screenPadding + 14 + drift.width * 7, y: -Self.overhead)
            .accessibilityLabel("The next crate")
            .accessibilityHint("Knock to hear what is inside")
        }
    }

    private func knock() {
        SFXManager.shared.play(.pickaxeHit, level: 0.6)
        SFXManager.shared.play(.chainRattle)
        HapticManager.medium()
        defer { knocks += 1 }
        if case .available = state { return say("It's down. Open it, or move along.") }
        guard !hints.isEmpty else { return say("Easy! It bites.") }
        guard knocks < hints.count else { return say("That's all you'll hear through the planks.") }
        say(Self.hintLine(hints[knocks]))
    }

    private static func hintLine(_ hint: String) -> String {
        switch hint {
        case "metal": return "Hear that? Metal. Coins, I'd say."
        case "crystal": return "That ring… crystal. Don't shake it."
        case "glass": return "Glass. Bottles, full ones."
        case "paper": return "Paper. Somebody's war notes."
        default: return "Quiet, that one. I like quiet ones."
        }
    }

    // MARK: Bubble

    private var bubble: some View {
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: LayoutConstants.radiusLG, bottomLeadingRadius: LayoutConstants.space2XS,
            bottomTrailingRadius: LayoutConstants.radiusLG, topTrailingRadius: LayoutConstants.radiusLG
        )
        return Text("“\(line)”")
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.contrabandInk)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, LayoutConstants.spaceMS)
            .padding(.vertical, LayoutConstants.spaceSM)
            .background(shape.fill(DarkFantasyTheme.bmBubble.opacity(0.94)))
            .overlay(shape.stroke(DarkFantasyTheme.contrabandAccent.opacity(0.55), lineWidth: 1))
            .id(line)
            .transition(.opacity)
            .allowsHitTesting(false)
            .accessibilityLabel("The Scavenger says: \(line)")
    }
}

/// Painted links (`lair-chain`) down the view's height, whole at the bottom.
private struct BlackMarketChain: View {
    var body: some View {
        Canvas { context, size in
            let link = context.resolve(Image("lair-chain"))
            let height = size.width * 42 / 28
            var y = size.height - height
            while y > -height {
                context.draw(link, in: CGRect(x: 0, y: y, width: size.width, height: height + 0.5))
                y -= height
            }
        }
        .accessibilityHidden(true)
    }
}
