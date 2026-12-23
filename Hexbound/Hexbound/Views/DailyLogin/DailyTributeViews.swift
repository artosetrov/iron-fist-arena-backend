import SwiftUI

// MARK: - Chest tiers

/// The tribute week climbs the Descent's chests (`rush2-chest-*`): days 1–3
/// wood, 4–5 iron, day 6 gold — and day 7 its own amethyst reliquary
/// (`tribute-chest-gem-*`, 2026-11-04). Purely presentational — what is inside
/// comes from the server's 7-day table.
enum TributeChestTier {
    case wood, iron, gold, amethyst

    init(day: Int) {
        switch day {
        case ..<4: self = .wood
        case 4..<6: self = .iron
        case 6: self = .gold
        default: self = .amethyst
        }
    }

    var closedAsset: String {
        switch self {
        case .wood: "rush2-chest-wood-closed"
        case .iron: "rush2-chest-iron-closed"
        case .gold: "rush2-chest-gold-closed"
        case .amethyst: "tribute-chest-gem-closed"
        }
    }

    var openAsset: String {
        switch self {
        case .wood: "rush2-chest-wood-open"
        case .iron: "rush2-chest-iron-open"
        case .gold: "rush2-chest-gold-open"
        case .amethyst: "tribute-chest-gem-open"
        }
    }

    /// "wooden" in "Tomorrow: 300 Gold · wooden chest".
    var adjective: String {
        switch self {
        case .wood: "wooden"
        case .iron: "iron"
        case .gold: "golden"
        case .amethyst: "amethyst"
        }
    }

    /// Day 7 closes the week: the amethyst chest, lit violet instead of gold.
    static func isBonusDay(_ day: Int) -> Bool { TributeChestTier(day: day) == .amethyst }
}

// MARK: - Reward icon

/// The reward's own art (coin, gem, potion), with the gift as a fallback.
struct TributeRewardIcon: View {
    let reward: DailyReward?
    let size: CGFloat

    var body: some View {
        Group {
            if let asset = reward?.assetIcon, UIImage(named: asset) != nil {
                Image(asset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            } else {
                Image("hud-gift")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

// MARK: - Streak pill

/// "3-day streak · keep it lit" under the day title.
struct TributeStreakPill: View {
    let text: String
    var isLost: Bool = false

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image("fx-fire-flame")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                .saturation(isLost ? 0 : 1)
                .opacity(isLost ? 0.6 : 1)
                .accessibilityHidden(true)
            Text(text)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(isLost ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.leading, LayoutConstants.spaceSM)
        .padding(.trailing, LayoutConstants.spaceMS)
        .padding(.horizontal, LayoutConstants.spaceXS)
        .frame(height: 36)
        .background {
            Image(decorative: "slot-tab-count")
                .resizable(capInsets: EdgeInsets(top: 0, leading: 10, bottom: 0, trailing: 10), resizingMode: .stretch)
                .interpolation(.high)
        }
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 6, y: 2)
        .accessibilityElement(children: .combine)
    }
}

// MARK: - Chest stage

/// Today's chest on the vault floor. Closed, it rocks on its feet now and
/// then and is a button; opened, the lid is up, rays turn behind it and the
/// reward floats above it. The reward card follows from the view model
/// (`DailyLoginPopupViewModel.chestOpenBeat`).
struct TributeChestStage: View {
    let day: Int
    let reward: DailyReward?
    let isOpen: Bool
    let isBusy: Bool
    let onOpen: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isOnScreen = false
    @State private var burst = false
    @State private var risen: Bool
    @State private var openStart: Date?
    @State private var kick = 0

    init(day: Int, reward: DailyReward?, isOpen: Bool, isBusy: Bool, onOpen: @escaping () -> Void) {
        self.day = day
        self.reward = reward
        self.isOpen = isOpen
        self.isBusy = isBusy
        self.onOpen = onOpen
        // Reopened after today's claim: the reward is already up, no replay.
        _risen = State(initialValue: isOpen)
    }

    private var tier: TributeChestTier { TributeChestTier(day: day) }
    private var glowColor: Color {
        TributeChestTier.isBonusDay(day) ? DarkFantasyTheme.purple : DarkFantasyTheme.gold
    }
    private var chestHint: String {
        guard !isOpen, let reward else { return "" }
        return "Holds \(reward.label)"
    }

    var body: some View {
        GeometryReader { geo in
            // The chest takes what the header and the week panel leave:
            // ~240 pt on a Pro Max, ~190 on a 6.1", ~100 on an SE.
            // The well (52) + the "Tap the Chest" line under it: at 66 the
            // line ran under the week panel (audit 2026-12-22).
            let tagHeight: CGFloat = 84
            let riseHeight = min(92, max(48, geo.size.height * 0.28))
            let room = geo.size.height - riseHeight - tagHeight - 2 * LayoutConstants.spaceSM
            let side = max(96, min(geo.size.width * 0.6, room, 240))
            VStack(spacing: LayoutConstants.spaceSM) {
                risingReward
                    .frame(height: riseHeight, alignment: .bottom)
                chest(side: side)
                    .frame(width: side, height: side)
                tag
                    .frame(height: tagHeight, alignment: .top)
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .onAppear { isOnScreen = true }
        .onDisappear { isOnScreen = false }
        .onChange(of: isOpen) { _, opened in
            // Celebrate the player's own tap only (the claim is in flight) —
            // not a status refresh that finds today already claimed elsewhere.
            guard opened, isBusy else {
                risen = opened
                return
            }
            SFXManager.shared.play(.chestOpen)
            HapticManager.heavy()
            kick += 1
            if !reduceMotion { openStart = Date() }
            burst = true
            // The reward climbs out once the flash has burned down.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.32) {
                risen = true
                HapticManager.coinCascade(count: 6)
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + TributeOpenFX.duration) {
                openStart = nil
            }
        }
    }

    // MARK: Chest

    private func chest(side: CGFloat) -> some View {
        // One clock for the idle motion; it stops off screen and with
        // Reduce Motion (GPU rule: no endless animation on a hidden view).
        TimelineView(.animation(minimumInterval: nil, paused: !isOnScreen || reduceMotion)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                if isOpen {
                    rays(side: side, t: t)
                }
                Ellipse()
                    .fill(RadialGradient(
                        colors: [glowColor.opacity(0.45), glowColor.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: side * 0.66
                    ))
                    .frame(width: side * 1.35, height: side)
                    .opacity(Self.breath(t))
                Ellipse()
                    .fill(RadialGradient(
                        colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), DarkFantasyTheme.bgAbyss.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: side * 0.48
                    ))
                    .frame(width: side * 0.95, height: side * 0.14)
                    .offset(y: side * 0.43)
                Button(action: onOpen) {
                    Image(isOpen ? tier.openAsset : tier.closedAsset)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: side, height: side)
                        .rotationEffect(
                            .degrees(isOpen || isBusy ? 0 : Self.wiggle(t)),
                            anchor: UnitPoint(x: 0.5, y: 0.86)
                        )
                        .keyframeAnimator(initialValue: TributeChestKick(), trigger: kick) { view, k in
                            view
                                .rotationEffect(.degrees(k.angle), anchor: UnitPoint(x: 0.5, y: 0.9))
                                .offset(y: -k.lift)
                        } keyframes: { _ in
                            KeyframeTrack(\.angle) {
                                LinearKeyframe(-7, duration: 0.05)
                                LinearKeyframe(7, duration: 0.07)
                                LinearKeyframe(-5, duration: 0.07)
                                LinearKeyframe(3, duration: 0.06)
                                SpringKeyframe(0, duration: 0.35, spring: .bouncy)
                            }
                            KeyframeTrack(\.lift) {
                                LinearKeyframe(0, duration: 0.12)
                                CubicKeyframe(side * 0.12, duration: 0.14)
                                SpringKeyframe(0, duration: 0.45, spring: .bouncy(extraBounce: 0.25))
                            }
                        }
                        .shadow(color: glowColor.opacity(isOpen ? 0.35 : 0), radius: 18)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 12, y: 10)
                }
                .buttonStyle(TributeChestPressStyle())
                .disabled(isOpen || isBusy)
                .accessibilityLabel(isOpen ? "Today's chest, opened" : "Open today's chest")
                .accessibilityHint(Text(chestHint))
            }
            .overlay {
                if let openStart {
                    TributeOpenFX(side: side, isBonus: TributeChestTier.isBonusDay(day), start: openStart)
                        .frame(width: side * 2.6, height: side * 3)
                }
            }
            .overlay {
                // Particles fly from the frame's origin: a zero-size frame
                // puts that origin on the chest's centre.
                RewardBurstView(style: TributeChestTier.isBonusDay(day) ? .epic : .gold, isActive: $burst)
                    .frame(width: 0, height: 0)
                    .allowsHitTesting(false)
            }
        }
    }

    private func rays(side: CGFloat, t: Double) -> some View {
        TributeRays(count: 16)
            .fill(glowColor.opacity(0.22))
            .frame(width: side * 2.3, height: side * 2.3)
            .rotationEffect(.degrees(t.truncatingRemainder(dividingBy: 24) / 24 * 360))
            .mask {
                RadialGradient(
                    colors: [DarkFantasyTheme.bgAbyss, DarkFantasyTheme.bgAbyss.opacity(0)],
                    center: .center,
                    startRadius: side * 0.2,
                    endRadius: side * 1.1
                )
            }
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: Reward above the chest

    private var risingReward: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            TributeRewardIcon(reward: reward, size: 64)
                .background {
                    TributeRays(count: 12)
                        .fill(glowColor.opacity(0.35))
                        .frame(width: 150, height: 150)
                        .mask(RadialGradient(colors: [.black, .clear], center: .center, startRadius: 10, endRadius: 75))
                        .rotationEffect(.degrees(risen ? 90 : 0))
                        .animation(.linear(duration: 8), value: risen)
                        .opacity(risen ? 1 : 0)
                        .allowsHitTesting(false)
                }
                .shadow(color: glowColor.opacity(0.9), radius: 18)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 2)
            Text("+\(reward?.label ?? "Reward")")
                .font(DarkFantasyTheme.section)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                .shadow(color: DarkFantasyTheme.stamina.opacity(0.55), radius: 10)
        }
        .opacity(risen ? 1 : 0)
        .offset(y: risen ? 0 : 110)
        .blur(radius: risen ? 0 : 6)
        .animation(.spring(response: 0.55, dampingFraction: 0.62), value: risen)
        .accessibilityElement(children: .combine)
        .accessibilityHidden(!risen)
    }

    // MARK: Reward tag under the chest

    private var tag: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                TributeRewardIcon(reward: reward, size: 28)
                Text(reward?.label ?? "Today's reward")
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.leading, LayoutConstants.spaceMD)
            .padding(.trailing, LayoutConstants.spaceLG)
            .frame(height: 52)
            .forgedWell(tint: glowColor)
            .shadow(color: glowColor.opacity(0.2), radius: 8)

            Text("Tap the Chest")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
        }
        .opacity(isOpen ? 0 : 1)
        .animation(MotionConstants.smooth, value: isOpen)
        .accessibilityHidden(true)
    }

    // MARK: Motion

    /// Rest, then a short rocking on the chest's feet — every 2.8 s.
    static func wiggle(_ t: Double) -> Double {
        let period = 2.8, rock = 0.6
        let p = t.truncatingRemainder(dividingBy: period)
        guard p > period - rock else { return 0 }
        let u = (p - (period - rock)) / rock
        return sin(u * .pi * 5) * 3.2 * (1 - u)
    }

    /// The glow under the chest breathes between 55 % and 100 %.
    static func breath(_ t: Double) -> Double {
        0.55 + 0.45 * (0.5 + 0.5 * sin(t * 2 * .pi / 2.6))
    }
}

/// Press = a touch darker (the project's press rule), no scale.
private struct TributeChestPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.06 : 0)
    }
}

/// Light rays from the centre, for the opened chest.
struct TributeRays: Shape {
    var count: Int = 16

    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let r = max(rect.width, rect.height) / 2
        let step = 2 * Double.pi / Double(max(count, 1))
        let half = step * 0.22
        var path = Path()
        for i in 0..<max(count, 1) {
            let a = Double(i) * step
            path.move(to: c)
            path.addLine(to: CGPoint(x: c.x + r * cos(a - half), y: c.y + r * sin(a - half)))
            path.addLine(to: CGPoint(x: c.x + r * cos(a + half), y: c.y + r * sin(a + half)))
            path.closeSubpath()
        }
        return path
    }
}

// MARK: - The week of chests

enum TributeDayState {
    case opened, today, locked
}

/// Seven chests on a dashed trail: opened ones dim with a check, today's
/// one ringed in gold, day 7's amethyst chest lit violet.
struct TributeWeekStrip: View {
    let rewards: [DailyReward]
    let displayDay: Int
    let hasClaimed: Bool

    var body: some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceXS) {
            ForEach(rewards, id: \.day) { reward in
                TributeDayCell(reward: reward, state: state(for: reward.day))
                    .frame(maxWidth: .infinity)
            }
        }
        .background(alignment: .top) {
            TributeTrail()
                .stroke(DarkFantasyTheme.gold.opacity(0.35), style: StrokeStyle(lineWidth: 2, dash: [5, 4]))
                .frame(height: 2)
                .padding(.horizontal, LayoutConstants.spaceLG)
                .padding(.top, 22)
                .accessibilityHidden(true)
        }
    }

    private func state(for day: Int) -> TributeDayState {
        if day < displayDay || (day == displayDay && hasClaimed) { return .opened }
        if day == displayDay { return .today }
        return .locked
    }
}

struct TributeDayCell: View {
    let reward: DailyReward
    let state: TributeDayState

    private var tier: TributeChestTier { TributeChestTier(day: reward.day) }
    private var isBonus: Bool { TributeChestTier.isBonusDay(reward.day) }

    private var plateFill: Color {
        switch state {
        case .today: DarkFantasyTheme.gold.opacity(0.18)
        case .opened, .locked: isBonus ? DarkFantasyTheme.purple.opacity(0.16) : DarkFantasyTheme.bgSecondary.opacity(0.92)
        }
    }

    private var plateStroke: Color {
        switch state {
        case .today: DarkFantasyTheme.goldBright
        case .opened: DarkFantasyTheme.success.opacity(0.45)
        case .locked: isBonus ? DarkFantasyTheme.purple.opacity(0.6) : DarkFantasyTheme.borderMedium.opacity(0.6)
        }
    }

    private var dayColor: Color {
        switch state {
        case .today: DarkFantasyTheme.goldBright
        case .opened: DarkFantasyTheme.success
        case .locked: isBonus ? DarkFantasyTheme.purple : DarkFantasyTheme.textSecondary
        }
    }

    private var stateText: String {
        switch state {
        case .opened: "opened"
        case .today: "today"
        case .locked: "locked"
        }
    }

    var body: some View {
        VStack(spacing: LayoutConstants.space2XS) {
            ZStack(alignment: .topTrailing) {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(plateFill)
                    .overlay(
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                            .stroke(plateStroke, lineWidth: state == .today ? 2 : 1)
                    )
                    .shadow(color: state == .today ? DarkFantasyTheme.goldGlow : .clear, radius: 8)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 3, y: 2)

                Image(state == .opened ? tier.openAsset : tier.closedAsset)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .padding(LayoutConstants.space2XS)
                    .opacity(state == .opened ? 0.55 : 1)
                    .shadow(color: isBonus && state != .opened ? DarkFantasyTheme.purple.opacity(0.8) : .clear, radius: 6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                if state == .opened {
                    TributeCheckBadge()
                        .offset(x: 5, y: -5)
                }
            }
            .frame(width: 44, height: 46)

            HStack(spacing: 2) {
                TributeRewardIcon(reward: reward, size: LayoutConstants.iconSM)
                Text(reward.compactAmount)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .frame(height: 20)

            Text("\(reward.day)")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(dayColor)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Day \(reward.day), \(tier.adjective) chest: \(reward.label), \(stateText)")
    }
}

/// Green check on an opened chest — drawn, not a glyph, so it can be small.
struct TributeCheckBadge: View {
    var body: some View {
        ZStack {
            Circle()
                .fill(DarkFantasyTheme.success)
                .overlay(Circle().stroke(DarkFantasyTheme.bgPrimary, lineWidth: 1.5))
            TributeCheckShape()
                .stroke(DarkFantasyTheme.bgPrimary, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round))
                .padding(5)
        }
        .frame(width: 18, height: 18)
        .accessibilityHidden(true)
    }
}

struct TributeCheckShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY + rect.height * 0.05))
        path.addLine(to: CGPoint(x: rect.minX + rect.width * 0.38, y: rect.maxY - rect.height * 0.1))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + rect.height * 0.12))
        return path
    }
}

/// The dashed trail the week's chests sit on.
struct TributeTrail: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

// MARK: - Chest opening FX

/// The opening beat, drawn in one Canvas over the chest: a white-gold flash
/// out of the chest's mouth, a shock ring, a fountain of coins (gems on a
/// bonus day) that arc up and rain back past the chest, and sparks. About two
/// seconds, then the clock stops. Art, 2026-12-21: "прям вау эффект".
struct TributeOpenFX: View {
    let side: CGFloat
    let isBonus: Bool
    let start: Date

    static let duration: Double = 2.2

    private struct Piece {
        let vx: Double, vy: Double, spin: Double, size: Double, delay: Double, tint: Double
    }

    private let coins: [Piece]
    private let sparks: [Piece]

    init(side: CGFloat, isBonus: Bool, start: Date) {
        self.side = side
        self.isBonus = isBonus
        self.start = start
        var rng = SeededRandom(seed: UInt64(start.timeIntervalSince1970 * 1000))
        coins = (0..<38).map { i in
            let angle = (-90 + rng.next(in: -38...38)) * .pi / 180
            let speed = rng.next(in: 420...720)
            return Piece(vx: cos(angle) * speed, vy: sin(angle) * speed,
                         spin: rng.next(in: -9...9), size: rng.next(in: 18...30),
                         delay: Double(i) * 0.018 + rng.next(in: 0...0.05), tint: rng.next(in: 0...1))
        }
        sparks = (0..<60).map { _ in
            let angle = rng.next(in: 0...(2 * .pi))
            let speed = rng.next(in: 160...520)
            return Piece(vx: cos(angle) * speed, vy: sin(angle) * speed - 140,
                         spin: 0, size: rng.next(in: 2...4.5),
                         delay: rng.next(in: 0...0.12), tint: rng.next(in: 0...1))
        }
    }

    var body: some View {
        TimelineView(.animation) { timeline in
            let t = timeline.date.timeIntervalSince(start)
            Canvas { context, size in
                draw(t: t, in: &context, size: size)
            } symbols: {
                Image(isBonus ? "icon-gems" : "icon-gold")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 30, height: 30)
                    .tag(0)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var core: Color { isBonus ? DarkFantasyTheme.purple : DarkFantasyTheme.goldBright }

    private func draw(t: Double, in context: inout GraphicsContext, size: CGSize) {
        guard t >= 0, t < Self.duration else { return }
        let mouth = CGPoint(x: size.width / 2, y: size.height / 2 - side * 0.14)

        // Flash: a hot core that swells and burns out.
        if t < 0.45 {
            let k = t / 0.45
            let r = side * (0.25 + 0.95 * k)
            var flash = context
            flash.blendMode = .plusLighter
            flash.opacity = (1 - k) * (1 - k)
            flash.fill(
                Path(ellipseIn: CGRect(x: mouth.x - r * 1.3, y: mouth.y - r, width: r * 2.6, height: r * 2)),
                with: .radialGradient(
                    Gradient(colors: [DarkFantasyTheme.forgedGlowCore, core, core.opacity(0)]),
                    center: mouth, startRadius: 0, endRadius: r * 1.2
                )
            )
        }

        // Shock ring.
        if t < 0.6 {
            let k = t / 0.6
            let r = side * (0.2 + 1.1 * (1 - pow(1 - k, 3)))
            var ring = context
            ring.blendMode = .plusLighter
            ring.opacity = 1 - k
            ring.stroke(
                Path(ellipseIn: CGRect(x: mouth.x - r, y: mouth.y - r * 0.42, width: r * 2, height: r * 0.84)),
                with: .color(core),
                lineWidth: 6 * (1 - k) + 1
            )
        }

        let gravity = 1350.0

        // Sparks — additive, short-lived.
        var sparkLayer = context
        sparkLayer.blendMode = .plusLighter
        for s in sparks {
            let lt = t - s.delay
            guard lt > 0, lt < 0.9 else { continue }
            let x = mouth.x + s.vx * lt
            let y = mouth.y + s.vy * lt + 0.5 * 600 * lt * lt
            sparkLayer.opacity = 1 - lt / 0.9
            let r = s.size
            sparkLayer.fill(
                Path(ellipseIn: CGRect(x: x - r, y: y - r, width: r * 2, height: r * 2)),
                with: .color(s.tint > 0.5 ? DarkFantasyTheme.forgedGlowCore : core)
            )
        }

        // Coins — a fountain that arcs up and rains back down.
        guard let coin = context.resolveSymbol(id: 0) else { return }
        for c in coins {
            let lt = t - c.delay
            guard lt > 0 else { continue }
            let x = mouth.x + c.vx * lt
            let y = mouth.y + c.vy * lt + 0.5 * gravity * lt * lt
            guard y < size.height + 40 else { continue }
            var layer = context
            layer.opacity = min(1, lt / 0.08) * max(0, 1 - max(0, lt - 1.5) / 0.5)
            layer.translateBy(x: x, y: y)
            layer.rotate(by: .radians(c.spin * lt))
            // A coin turning on its edge: squash one axis by the spin.
            let flip = 0.35 + 0.65 * abs(cos(c.spin * lt * 1.7))
            layer.scaleBy(x: c.size / 30 * flip, y: c.size / 30)
            layer.draw(coin, at: .zero)
        }
    }
}

/// Small deterministic generator so a replayed burst looks the same.
private struct SeededRandom {
    var state: UInt64
    init(seed: UInt64) { state = seed &+ 0x9E3779B97F4A7C15 }
    mutating func next() -> Double {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return Double(state >> 11) / Double(1 << 53)
    }
    mutating func next(in range: ClosedRange<Double>) -> Double {
        range.lowerBound + (range.upperBound - range.lowerBound) * next()
    }
}

/// The chest's kick when it bursts open: a hard shake, a hop, a thud.
struct TributeChestKick {
    var angle: Double = 0
    var lift: CGFloat = 0
}
