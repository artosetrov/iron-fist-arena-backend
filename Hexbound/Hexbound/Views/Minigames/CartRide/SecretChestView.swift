import SwiftUI

/// The chest from behind the secret wall. Each tap shakes it and lights it up;
/// a better prize takes more taps and burns in its own colour, so the light
/// never promises what is not inside.
struct SecretChestView: View {
    let prize: SecretChestPrize
    /// Chests left to the guaranteed gear, after this one.
    let chestsToGear: Int?
    let onTake: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var taps = 0
    @State private var frame = 0
    @State private var isOpened = false

    /// 0 for gold and potions, then rare, epic, legendary.
    private var heat: Int {
        switch prize.tier {
        case "rare": return 1
        case "epic": return 2
        case "legendary": return 3
        default: return 0
        }
    }
    private var tapsNeeded: Int { 3 + heat }

    private static let glows = [
        DarkFantasyTheme.goldBright, DarkFantasyTheme.rarityRare,
        DarkFantasyTheme.rarityEpic, DarkFantasyTheme.rarityLegendary,
    ]
    private var glow: Color { Self.glows[isOpened ? heat : min(heat, max(0, taps - 2))] }

    var body: some View {
        ZStack {
            light
            VStack(spacing: LayoutConstants.spaceLG) {
                Spacer(minLength: 0)
                if isOpened { loot } else { chest }
                Spacer(minLength: 0)
                Text(line)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .multilineTextAlignment(.center)
                    .frame(minHeight: 44)
                Button {
                    SFXManager.shared.play(.uiRewardClaim)
                    onTake()
                } label: {
                    Text(tr("Take It", "Забрать")).frame(maxWidth: .infinity)
                }
                .buttonStyle(.primary)
                .opacity(isOpened ? 1 : 0)
                .disabled(!isOpened)
                .accessibilityHidden(!isOpened)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.bottom, LayoutConstants.spaceMD)
        }
        .onAppear { SFXManager.shared.play(.chainRattle) }
    }

    private var line: String {
        if isOpened {
            guard heat == 0, let chestsToGear else { return "" }
            return chestsToGear == 1
                ? tr("The next chest holds rare gear or better", "В следующем сундуке редкая вещь или лучше")
                : tr("Rare gear or better within \(chestsToGear) chests", "Редкая вещь или лучше через сундуков: \(chestsToGear)")
        }
        if taps == 0 { return tr("Tap to break the lock", "Жми, чтобы сбить замок") }
        return taps >= 3 && heat > 0 ? tr("It burns brighter…", "Горит всё ярче…") : tr("Again!", "Ещё!")
    }

    // MARK: Light

    private var light: some View {
        ZStack {
            RadialGradient(colors: [glow.opacity(isOpened ? 0.5 : 0.12 + 0.12 * Double(taps)), .clear],
                           center: .center, startRadius: 10, endRadius: 260)
            if isOpened {
                TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion)) { timeline in
                    let turn = timeline.date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: 26) / 26
                    SecretChestRays(color: glow, turn: turn)
                }
                .transition(.opacity)
            }
        }
        .animation(MotionConstants.smooth, value: taps)
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    // MARK: Chest

    private var chest: some View {
        Button(action: strike) {
            ZStack {
                ForEach(Array(["mine-chest-closed", "mine-chest-ajar", "mine-chest-open"].enumerated()), id: \.offset) { index, name in
                    Image(name)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .opacity(frame == index ? 1 : 0)
                }
            }
            .frame(width: 280, height: 264)
            .contentShape(Rectangle())
            .keyframeAnimator(initialValue: 0.0, trigger: taps) { view, turn in
                view.rotationEffect(.degrees(turn), anchor: .bottom)
            } keyframes: { _ in
                CubicKeyframe(reduceMotion ? 0 : -6, duration: 0.07)
                CubicKeyframe(reduceMotion ? 0 : 6, duration: 0.09)
                CubicKeyframe(reduceMotion ? 0 : -4, duration: 0.08)
                CubicKeyframe(0, duration: 0.08)
            }
            .shadow(color: glow.opacity(0.5), radius: 12 + CGFloat(taps) * 6)
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Secret chest")
        .accessibilityHint("Tap \(max(0, tapsNeeded - taps)) more times to open")
    }

    private func strike() {
        guard taps < tapsNeeded else { return }
        taps += 1
        SFXManager.shared.play(.pickaxeHit)
        SFXManager.shared.play(.chainRattle)
        if taps >= 3, taps <= heat + 2 { SFXManager.shared.play(.magicShimmer) }
        if taps < tapsNeeded - 1 { HapticManager.medium() } else { HapticManager.heavy() }
        if taps == tapsNeeded - 1 { frame = 1 }
        guard taps == tapsNeeded else { return }
        SFXManager.shared.play(.chainBreak)
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(0.17))
            withAnimation(MotionConstants.snappy) { frame = 2 }
            SFXManager.shared.play(.chestOpen)
            try? await Task.sleep(for: .seconds(0.7))
            withAnimation(MotionConstants.springBouncy) { isOpened = true }
            if heat > 0 {
                SFXManager.shared.play(.epicHornFanfare)
                HapticManager.legendaryReveal()
            } else {
                SFXManager.shared.play(.coinsJingle)
                HapticManager.success()
            }
        }
    }

    // MARK: Loot

    private var loot: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            Group {
                if let item = prize.item?.asItem {
                    ItemCardView(item: item, context: .preview, onTap: {})
                        .allowsHitTesting(false)
                } else {
                    Image(prize.consumable ?? "reward-art-gold-heap")
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                }
            }
            .frame(width: 190, height: 190)
            Text(name)
                .font(DarkFantasyTheme.duelVerdict)
                .foregroundStyle(glow)
                .multilineTextAlignment(.center)
                .minimumScaleFactor(0.7)
                .accessibilityAddTraits(.isHeader)
            Text(detail)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .transition(.opacity)
    }

    private var name: String {
        if let item = prize.item { return item.displayName }
        return prize.consumable == nil ? tr("Gold Pouch", "Кошель с золотом") : tr("Stamina Potion", "Зелье выносливости")
    }

    private var detail: String {
        if let item = prize.item { return tr("\(prize.tier.capitalized) gear · Level \(item.itemLevel ?? 1). It is in your bag.", "\(prize.tier.capitalized.tr) вещь · Уровень \(item.itemLevel ?? 1). Уже в сумке.") }
        return prize.consumable == nil ? tr("+\(prize.gold) gold", "+\(prize.gold) золота") : tr("Small. It is in your bag.", "Малое. Уже в сумке.")
    }
}

/// Rays past every edge of the screen. The turn is drawn, not a
/// `rotationEffect`: a turned canvas shows its own cut corners.
private struct SecretChestRays: View {
    let color: Color
    /// 0…1 of a full circle.
    let turn: Double

    var body: some View {
        Canvas { context, size in
            let centre = CGPoint(x: size.width / 2, y: size.height / 2)
            // Past the corners, whatever way the rays point.
            let radius = hypot(size.width, size.height) * 0.75
            var rays = Path()
            for index in 0..<16 {
                let angle = (Double(index) / 16 + turn) * 2 * Double.pi
                rays.move(to: centre)
                for edge in [angle - 0.075, angle + 0.075] {
                    rays.addLine(to: CGPoint(x: centre.x + CGFloat(cos(edge)) * radius,
                                             y: centre.y + CGFloat(sin(edge)) * radius))
                }
                rays.closeSubpath()
            }
            context.fill(rays, with: .radialGradient(
                Gradient(colors: [color.opacity(0.45), color.opacity(0)]), center: centre, startRadius: 0, endRadius: radius
            ))
        }
    }
}
