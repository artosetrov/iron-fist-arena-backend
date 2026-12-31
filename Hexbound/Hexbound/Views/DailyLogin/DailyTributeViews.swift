import SwiftUI

// MARK: - The week's seven chests

/// One chest a day, from the poorest to the richest (Art, 2026-12-26: "все
/// сундуки одинаковые, скучно и шаблонно" — the week used to be three wooden
/// chests, two iron ones, a gold one and the reliquary). Days 3, 5 and 6 are
/// the Descent's chests (`rush2-chest-*`), day 7 the amethyst reliquary of
/// 2026-11-04; the pauper's box, the apothecary's case and the bone casket are
/// new (`docs/08_prompts/DAILY_TRIBUTE_PIGEON_POST_ART_2026-12-26.md`).
/// Purely presentational — what is inside comes from the server's 7-day table.
enum TributeChest: Int, CaseIterable {
    case pauper = 1, apothecary, oak, bone, chained, king, amethyst

    init(day: Int) {
        self = TributeChest(rawValue: min(max(day, 1), 7)) ?? .pauper
    }

    private var stem: String {
        switch self {
        case .pauper: "tribute-chest-pauper"
        case .apothecary: "tribute-chest-apothecary"
        case .oak: "rush2-chest-wood"
        case .bone: "tribute-chest-bone"
        case .chained: "rush2-chest-iron"
        case .king: "rush2-chest-gold"
        case .amethyst: "tribute-chest-gem"
        }
    }

    var closedAsset: String { stem + "-closed" }
    var openAsset: String { stem + "-open" }

    /// "Bone Casket" over today's chest while it is closed.
    var name: String {
        switch self {
        case .pauper: tr("Pauper's Box", "Ящик нищего")
        case .apothecary: tr("Apothecary's Case", "Ларец аптекаря")
        case .oak: tr("Oak Chest", "Дубовый сундук")
        case .bone: tr("Bone Casket", "Костяная шкатулка")
        case .chained: tr("Chained Strongbox", "Сундук в цепях")
        case .king: tr("King's Coffer", "Королевский ларь")
        case .amethyst: tr("Amethyst Reliquary", "Аметистовый реликварий")
        }
    }

    /// "bone casket" in "Tomorrow: 500 Gold · bone casket".
    var phrase: String { name.lowercased() }

    /// Day 7 closes the week: the amethyst reliquary, lit violet instead of gold.
    var isBonus: Bool { self == .amethyst }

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

// MARK: - The second day's gift

/// A thing under tomorrow's lid: its outline, not its name. Day two paid one
/// potion, and nobody comes back for a potion (2026-12-28).
struct TributeGiftLine: View {
    let gift: TributeGift
    let isToday: Bool
    let chest: TributeChest

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            outline
                .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
            VStack(alignment: .leading, spacing: 0) {
                Text(isToday ? tr("Today: something to wear", "Сегодня: вещь на себя") : tr("Tomorrow: something to wear", "Завтра: вещь на себя"))
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Text(tr("\(gift.itemRarity.rawValue.capitalized) · in the \(chest.phrase)", "\(gift.itemRarity.rawValue.capitalized.tr) · лежит здесь: \(chest.phrase)"))
                    .foregroundStyle(DarkFantasyTheme.rarityColor(for: gift.itemRarity))
            }
            .font(DarkFantasyTheme.body)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
        }
        .accessibilityElement(children: .combine)
    }

    /// Black against a glow of its rarity.
    @ViewBuilder
    private var outline: some View {
        if let key = gift.imageKey, UIImage(named: key) != nil {
            Image(decorative: key)
                .renderingMode(.template)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .foregroundStyle(DarkFantasyTheme.bgAbyss)
                .shadow(color: DarkFantasyTheme.rarityColor(for: gift.itemRarity), radius: 1)
                .shadow(color: DarkFantasyTheme.rarityColor(for: gift.itemRarity).opacity(0.9), radius: 5)
        } else {
            Image(decorative: "hud-gift")
                .resizable()
                .scaledToFit()
        }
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

/// Today's chest on the tribute stone in the middle of the vault. Closed, its
/// name and what it holds stand over it, it rocks on its feet now and then and
/// is a button; opened, the lid is up, rays turn behind it and the reward
/// floats above it. The reward card follows from the view model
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

    /// The tribute stone (`tribute-plinth`, 1200×685 at @3x, no margin), in
    /// shares of the chest's side. The chest's feet stand at 45 % of the
    /// stone's height, the front edge of its top face.
    private enum Stone {
        static let width: CGFloat = 1.667
        static let aspect: CGFloat = 685.0 / 1200.0
        /// How far the stone's foot reaches below the chest's frame.
        static let drop: CGFloat = 0.5
        /// How much of that foot may run behind the week's chests under the
        /// stage: the ledge stands nearer than the stone.
        static let tuck: CGFloat = 16
    }

    private var kind: TributeChest { TributeChest(day: day) }
    private var glowColor: Color {
        kind.isBonus ? DarkFantasyTheme.purple : DarkFantasyTheme.gold
    }
    private var chestHint: String {
        guard !isOpen, let reward else { return "" }
        return tr("\(kind.name). Holds \(reward.label)", "\(kind.name.tr). Внутри: \(reward.label)")
    }

    var body: some View {
        GeometryReader { geo in
            // The chest and its stone take what the header and the week leave:
            // a side of ~200 pt on a Pro Max, ~180 on a 6.3", ~110 on an SE.
            let gap = LayoutConstants.spaceSM
            let riseHeight = min(92, max(78, geo.size.height * 0.26))
            let room = geo.size.height + Stone.tuck - riseHeight - 2 * gap
            let side = max(96, min(geo.size.width * 0.5, room / (1 + Stone.drop), 240))
            VStack(spacing: gap) {
                ZStack(alignment: .bottom) {
                    nameplate
                    risingReward
                }
                .frame(height: riseHeight, alignment: .bottom)
                chest(side: side)
                    .frame(width: side, height: side)
                // The stone's foot under the chest's frame.
                Color.clear
                    .frame(height: max(0, side * Stone.drop - Stone.tuck))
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
                stone(side: side)
                Ellipse()
                    .fill(RadialGradient(
                        colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), DarkFantasyTheme.bgAbyss.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: side * 0.48
                    ))
                    .frame(width: side * 0.95, height: side * 0.16)
                    .offset(y: side * 0.44)
                Button(action: onOpen) {
                    // Standing on its feet: a low chest (the apothecary's case)
                    // must not hang in the middle of a square frame.
                    Image(isOpen ? kind.openAsset : kind.closedAsset)
                        .resizable()
                        .interpolation(.high)
                        .scaledToFit()
                        .frame(width: side, height: side, alignment: .bottom)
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
                    TributeOpenFX(side: side, isBonus: kind.isBonus, start: openStart)
                        .frame(width: side * 2.6, height: side * 3)
                }
            }
            .overlay {
                // Particles fly from the frame's origin: a zero-size frame
                // puts that origin on the chest's centre.
                RewardBurstView(style: kind.isBonus ? .epic : .gold, isActive: $burst)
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

    /// The tribute stone the chest stands on. Painted in daylight like every
    /// sprite, then taken into the vault's night with the chest's pool of
    /// light on its top, so it belongs to the room and not to the interface.
    private func stone(side: CGFloat) -> some View {
        let width = side * Stone.width
        let height = width * Stone.aspect
        return Image(decorative: "tribute-plinth")
            .resizable()
            .interpolation(.high)
            .frame(width: width, height: height)
            .descentNightGrade(
                "tribute-plinth",
                lights: [DescentLight(center: CGPoint(x: 0.5, y: 0.22), radius: 0.78, strength: 0.7)],
                size: CGSize(width: width, height: height)
            )
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 12, y: 10)
            // Its foot ends `Stone.drop` of a side under the chest's frame.
            .offset(y: side * (0.5 + Stone.drop) - height / 2)
            // Wider than the chest: it must not move the chest's own frame.
            .frame(width: 0, height: 0)
            .allowsHitTesting(false)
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

    // MARK: Name and reward over the closed chest

    /// "Bone Casket" and what it holds, until the chest is opened; the rising
    /// reward then takes the same place.
    private var nameplate: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Text(kind.name)
                .font(DarkFantasyTheme.cardTitle)
                .tracking(0.5)
                .foregroundStyle(kind.isBonus ? DarkFantasyTheme.btnPurpleBright : DarkFantasyTheme.gold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 4, y: 2)
            HStack(spacing: LayoutConstants.spaceSM) {
                TributeRewardIcon(reward: reward, size: 28)
                Text(reward?.label ?? tr("Today's reward", "Награда дня"))
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.leading, LayoutConstants.spaceMD)
            .padding(.trailing, LayoutConstants.spaceLG)
            .frame(height: 48)
            .forgedWell(tint: glowColor)
            .shadow(color: glowColor.opacity(0.2), radius: 8)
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

/// The week on a stone ledge at the front of the vault: seven blocks, a chest
/// standing on each, its day and what it holds on the block's face. An opened
/// chest stands with its lid up under the kit's wax seal (`slot-seal-claimed`,
/// not a drawn check mark); today's waits in a pool of gold light, day 7's
/// reliquary in violet. Art, 2026-12-26: the bordered squares on a dashed
/// trail read as a template.
struct TributeWeekLedge: View {
    let rewards: [DailyReward]
    let displayDay: Int
    let hasClaimed: Bool

    /// Measured on `tribute-ledge` (1320×312 at @3x, no margin).
    enum Metrics {
        static let aspect: CGFloat = 312.0 / 1320.0
        /// The seven blocks' centres, as shares of the ledge's width.
        static let blocks: [CGFloat] = [0.127, 0.260, 0.397, 0.530, 0.659, 0.792, 0.927]
        /// Clear height over the slab for the chests, ÷ the ledge's width.
        static let rise: CGFloat = 0.125
        /// A chest's width and the height of its box, ÷ the ledge's width.
        static let chestWidth: CGFloat = 0.126
        static let chestBox: CGFloat = 0.15
        /// Where the chests' feet stand on the slab, and the two rows on a
        /// block's face, ÷ the ledge's height.
        static let feet: CGFloat = 0.17
        static let dayRow: CGFloat = 0.457
        static let rewardRow: CGFloat = 0.68
    }

    private var openedCount: Int {
        rewards.filter { state(for: $0.day) == .opened }.count
    }

    var body: some View {
        GeometryReader { geo in
            let width = geo.size.width
            let ledgeHeight = width * Metrics.aspect
            let ledgeTop = width * Metrics.rise
            ZStack(alignment: .topLeading) {
                // In the vault's night like the stone, with the light of the
                // room on the middle blocks.
                Image(decorative: "tribute-ledge")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: width, height: ledgeHeight)
                    .descentNightGrade(
                        "tribute-ledge",
                        lights: [DescentLight(center: CGPoint(x: 0.5, y: 0.25), radius: 0.8, strength: 0.6)],
                        size: CGSize(width: width, height: ledgeHeight)
                    )
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 6, y: 5)
                    .offset(y: ledgeTop)
                    .accessibilityHidden(true)

                ForEach(Array(rewards.prefix(Metrics.blocks.count).enumerated()), id: \.element.day) { index, reward in
                    TributeLedgeDay(
                        reward: reward,
                        state: state(for: reward.day),
                        ledgeWidth: width,
                        ledgeTop: ledgeTop,
                        ledgeHeight: ledgeHeight
                    )
                    .position(x: width * Metrics.blocks[index], y: (ledgeTop + ledgeHeight) / 2)
                }
            }
        }
        .aspectRatio(1 / (Metrics.rise + Metrics.aspect), contentMode: .fit)
        .accessibilityElement(children: .contain)
        .accessibilityLabel("This week's chests, \(openedCount) of 7 opened")
    }

    private func state(for day: Int) -> TributeDayState {
        if day < displayDay || (day == displayDay && hasClaimed) { return .opened }
        if day == displayDay { return .today }
        return .locked
    }
}

/// One day of the week: the chest on its block, the seal once it is opened,
/// the day and the reward on the block's face.
private struct TributeLedgeDay: View {
    let reward: DailyReward
    let state: TributeDayState
    let ledgeWidth: CGFloat
    let ledgeTop: CGFloat
    let ledgeHeight: CGFloat

    private typealias Metrics = TributeWeekLedge.Metrics

    private var chest: TributeChest { TributeChest(day: reward.day) }

    /// Today's chest stands in gold light, the unopened reliquary in violet.
    private var light: Color? {
        if state == .opened { return nil }
        if chest.isBonus { return DarkFantasyTheme.purple }
        return state == .today ? DarkFantasyTheme.gold : nil
    }

    private var dayColor: Color {
        switch state {
        case .today: DarkFantasyTheme.goldBright
        case .opened: DarkFantasyTheme.textSecondary
        case .locked: chest.isBonus ? DarkFantasyTheme.btnPurpleBright : DarkFantasyTheme.textPrimary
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
        let column = ledgeWidth / CGFloat(Metrics.blocks.count)
        let centre = column / 2
        let chestWidth = ledgeWidth * Metrics.chestWidth
        let boxHeight = ledgeWidth * Metrics.chestBox
        let feet = ledgeTop + ledgeHeight * Metrics.feet
        let sealSize = max(18, ledgeWidth * 0.057)
        ZStack {
            if let light {
                Circle()
                    .fill(RadialGradient(
                        colors: [light.opacity(0.7), light.opacity(0)],
                        center: .center,
                        startRadius: 0,
                        endRadius: ledgeWidth * 0.085
                    ))
                    .frame(width: ledgeWidth * 0.17, height: ledgeWidth * 0.17)
                    .position(x: centre, y: feet - boxHeight / 2)
            }
            Ellipse()
                .fill(RadialGradient(
                    colors: [DarkFantasyTheme.bgAbyss.opacity(0.8), DarkFantasyTheme.bgAbyss.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: ledgeWidth * 0.06
                ))
                .frame(width: ledgeWidth * 0.12, height: ledgeWidth * 0.035)
                .position(x: centre, y: feet - ledgeWidth * 0.012)
            Image(state == .opened ? chest.openAsset : chest.closedAsset)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: chestWidth, height: boxHeight, alignment: .bottom)
                // Spent, not gone: a little darker, the lid up.
                .saturation(state == .opened ? 0.8 : 1)
                .brightness(state == .opened ? -0.1 : 0)
                .position(x: centre, y: feet - boxHeight / 2)
            if state == .opened {
                Image(decorative: "slot-seal-claimed")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: sealSize, height: sealSize)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 1)
                    .position(x: centre + ledgeWidth * 0.045, y: ledgeTop - ledgeWidth * 0.063)
                    // Stamped on, when the chest is opened in front of the player.
                    .transition(.scale(scale: 2.4).combined(with: .opacity))
            }
            Text("\(reward.day)")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(dayColor)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.95), radius: 2, y: 1)
                .position(x: centre, y: ledgeTop + ledgeHeight * Metrics.dayRow)
            HStack(spacing: LayoutConstants.space2XS) {
                TributeRewardIcon(reward: reward, size: LayoutConstants.iconSM)
                Text(reward.compactAmount)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .foregroundStyle(state == .opened ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.95), radius: 2, y: 1)
            }
            .frame(width: column)
            .position(x: centre, y: ledgeTop + ledgeHeight * Metrics.rewardRow)
        }
        .frame(width: column, height: ledgeTop + ledgeHeight)
        // The seal lands after the big chest has burst open above.
        .animation(.spring(response: 0.34, dampingFraction: 0.5).delay(0.6), value: state)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Day \(reward.day), \(chest.phrase): \(reward.label), \(stateText)")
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
