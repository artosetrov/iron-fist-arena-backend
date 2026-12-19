import SwiftUI

// MARK: - Reward cells

/// Gold, gems and XP won — the rewards block of a reward card
/// (docs/07_ui_ux/REWARD_CARDS.md, "Reward cells").
///
/// One quiet panel (2026-12-17): the amounts count up big in their colours,
/// with a muted line under each for where the reward went (the balance after
/// it, "Total 12,480"; the Descent's bag) and a slim level bar under the XP
/// that spills into the next level — LEVEL UP — when it fills. It replaced a
/// boxed, bracketed cell per reward, which with a first-win pill and a rating
/// plate around it read as one mush (Art: "больше акцентов на главном").
///
/// `headline` is the most important line, above the amounts (the battle card's
/// arena rating); `tag` sits on the panel's top edge ("FIRST WIN ×2").
///
/// The count is the window's own tick-up when it has one (`Item.shown`). An
/// item without `shown` counts on its own once `isActive` is true: the amounts
/// start one after another, a beat apart, each fading in as it starts.
///
/// Two amounts share a row. With three, gold and gems share the first row and
/// XP takes the second, so its level bar has room. Rows keep their lines level.
struct RewardCells<Headline: View>: View {
    let items: [RewardCell.Item]
    var isActive: Bool = true
    /// A short tag on the panel's top edge.
    var tag: String? = nil
    let headline: Headline

    @State private var counted: [RewardCell.Item.Kind: Int] = [:]
    @State private var started: Set<RewardCell.Item.Kind> = []
    /// One per kind: a newer count (a corrected amount) silences an older one.
    @State private var countGeneration: [RewardCell.Item.Kind: Int] = [:]
    @State private var didStart = false

    init(
        items: [RewardCell.Item],
        isActive: Bool = true,
        tag: String? = nil,
        @ViewBuilder headline: () -> Headline
    ) {
        self.items = items
        self.isActive = isActive
        self.tag = tag
        self.headline = headline()
    }

    private var hasHeadline: Bool { Headline.self != EmptyView.self }

    var body: some View {
        if hasHeadline || !rows.isEmpty {
            panel
                .onAppear {
                    if isActive { startCounting() }
                }
                .onChange(of: isActive) { _, active in
                    if active { startCounting() }
                }
                .onChange(of: items.map(\.amount)) { _, _ in
                    recount()
                }
        }
    }

    private var panel: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            if hasHeadline {
                headline
                if !rows.isEmpty {
                    Rectangle()
                        .fill(DarkFantasyTheme.gold.opacity(0.18))
                        .frame(height: 1)
                }
            }
            ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                RewardCellRow(items: row)
            }
        }
        .padding(.top, tag == nil ? LayoutConstants.spaceMS : LayoutConstants.spaceLG)
        .padding(.bottom, LayoutConstants.spaceMS)
        .padding(.horizontal, LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .fill(DarkFantasyTheme.spoilsPanelFill)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
                .stroke(DarkFantasyTheme.gold.opacity(0.28), lineWidth: 1)
        )
        .overlay(alignment: .top) {
            if let tag {
                RewardCellsTag(text: tag)
                    .offset(y: -RewardCellsTag.height / 2)
            }
        }
        // The tag hangs half above the panel: keep it clear of what is above.
        .padding(.top, tag == nil ? 0 : RewardCellsTag.height / 2)
    }

    // MARK: Layout

    private var rows: [[RewardCell.Item]] {
        let cells = resolvedItems
        guard cells.count > 2 else { return cells.isEmpty ? [] : [cells] }
        let currencies = cells.filter { $0.kind != .xp }
        let xp = cells.filter { $0.kind == .xp }
        return [currencies, xp].filter { !$0.isEmpty }
    }

    /// The items as the cells draw them: a self-counting item gets its count and its beat.
    private var resolvedItems: [RewardCell.Item] {
        items.filter { $0.amount > 0 }.map { item in
            guard item.shown == nil else { return item }
            var drawn = item
            drawn.shown = counted[item.kind] ?? 0
            drawn.isVisible = item.isVisible && started.contains(item.kind)
            return drawn
        }
    }

    private var selfCounting: [RewardCell.Item] {
        items.filter { $0.shown == nil && $0.amount > 0 }
    }

    // MARK: Counting

    private func startCounting() {
        guard !didStart else { return }
        didStart = true
        for (index, item) in selfCounting.enumerated() {
            let delay = Double(index) * MotionConstants.rewardStaggerInterval
            DispatchQueue.main.asyncAfter(deadline: .now() + delay) {
                // The cell fades itself in (its own `.animation(value:)`).
                started.insert(item.kind)
                count(item.kind, to: item.amount)
            }
        }
    }

    /// A corrected amount (the server's answer) re-counts from where the cell is.
    private func recount() {
        for item in selfCounting where started.contains(item.kind) {
            count(item.kind, to: item.amount)
        }
    }

    /// From the current count to `target` in 25 steps, easing out (as the
    /// battle result counts).
    private func count(_ kind: RewardCell.Item.Kind, to target: Int) {
        let generation = (countGeneration[kind] ?? 0) + 1
        countGeneration[kind] = generation
        let from = counted[kind] ?? 0
        let steps = 25
        let interval = MotionConstants.tickUpDuration / Double(steps)
        for step in 1...steps {
            DispatchQueue.main.asyncAfter(deadline: .now() + interval * Double(step)) {
                guard countGeneration[kind] == generation else { return }
                let t = Double(step) / Double(steps)
                let eased = 1 - pow(1 - t, 3)
                counted[kind] = from + Int((Double(target - from) * eased).rounded())
            }
        }
    }
}

extension RewardCells where Headline == EmptyView {
    init(items: [RewardCell.Item], isActive: Bool = true, tag: String? = nil) {
        self.init(items: items, isActive: isActive, tag: tag) { EmptyView() }
    }
}

/// The tag on the panel's top edge: a gold capsule with the first-win mark.
struct RewardCellsTag: View {
    let text: String

    static let height: CGFloat = LayoutConstants.spaceLG + LayoutConstants.spaceXS

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image("reward-first-win")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
            Text(text)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(1)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .fixedSize()
        }
        .padding(.leading, LayoutConstants.spaceXS)
        .padding(.trailing, LayoutConstants.spaceMS)
        .frame(height: Self.height)
        .background {
            ZStack {
                Capsule().fill(DarkFantasyTheme.bgSecondary)
                Capsule().fill(DarkFantasyTheme.goldBright.opacity(0.10))
            }
        }
        .overlay(Capsule().stroke(DarkFantasyTheme.goldBright.opacity(0.5), lineWidth: 1))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(text))
    }
}

/// One row of amounts: each as tall as the tallest, and an amount beside one
/// with a balance or a level bar keeps the room for it, so the lines line up.
private struct RewardCellRow: View {
    let items: [RewardCell.Item]

    var body: some View {
        let reservesContext = items.contains { $0.hasContext }
        HStack(spacing: LayoutConstants.spaceSM) {
            ForEach(items) { item in
                RewardCell(item: item, reservesContext: reservesContext)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }
}

// MARK: - Cell

struct RewardCell: View {
    struct Item: Identifiable {
        enum Kind: Hashable { case gold, gems, xp }

        let kind: Kind
        /// The amount won.
        let amount: Int
        /// What the counter shows now: the window's tick-up, 0 → `amount`.
        /// nil: `RewardCells` counts it (a lone `RewardCell` shows the amount).
        var shown: Int? = nil
        /// The balance after this reward; nil hides the "Total" line.
        var total: Int? = nil
        /// Gold that goes into the Descent's bag, at risk until the run ends:
        /// the bag before it. The line reads "Bag 340 → 520" with the risk dot.
        var bagBefore: Int? = nil
        /// XP only: the level bar this XP fills; nil hides it.
        var level: RewardCellLevel? = nil
        /// The cell is laid out from the start and faded in on its beat.
        var isVisible: Bool = true

        var id: Kind { kind }
        var hasContext: Bool { total != nil || bagBefore != nil || level != nil }
    }

    let item: Item
    var reservesContext: Bool = false

    @State private var landedGlow = false
    @State private var levelFlash = false

    /// The bar row and the "Total" ornament row share this height.
    private let contextRowHeight = LayoutConstants.spaceLG

    var body: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceXS) {
                Image(icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconXL, height: LayoutConstants.iconXL)
                Text("+\(shown)")
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(color)
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    // Glows once when its count lands.
                    .shadow(color: color.opacity(landedGlow ? 0.6 : 0), radius: landedGlow ? 12 : 0)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 2, y: 1)
            }

            if reservesContext {
                context
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .background { levelUpFlash }
        .opacity(item.isVisible ? 1 : 0)
        // The cell carries its own animations: some windows sit under
        // `.transaction { $0.animation = nil }` (The Descent's run screen).
        .animation(Self.pulseAnimation(rising: landedGlow), value: landedGlow)
        .animation(Self.pulseAnimation(rising: levelFlash), value: levelFlash)
        .animation(.easeOut(duration: MotionConstants.rewardItemFadeIn), value: item.isVisible)
        .onChange(of: landed) { _, didLand in
            guard didLand else { return }
            pulse($landedGlow)
        }
        .onChange(of: spilled) { _, didSpill in
            guard didSpill else { return }
            pulse($levelFlash)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spokenLabel))
        .accessibilityHidden(!item.isVisible)
    }

    // MARK: Reading the item

    /// How much of the reward has counted up, 0…1.
    private var progress: Double {
        guard item.amount > 0 else { return 1 }
        return min(max(Double(shown) / Double(item.amount), 0), 1)
    }

    /// The count on screen (a lone cell without one shows the amount).
    private var shown: Int { item.shown ?? item.amount }

    private var landed: Bool { item.amount > 0 && shown >= item.amount }

    private var bar: RewardCellLevel.Bar? { item.level?.bar(at: progress) }

    /// The XP has finished the old level and runs on in the next one.
    private var spilled: Bool { bar?.spilled ?? false }

    private var icon: String {
        switch item.kind {
        case .gold: return "reward-gold"
        case .gems: return "icon-gems"
        case .xp:   return "reward-xp"
        }
    }

    private var color: Color {
        switch item.kind {
        case .gold: return DarkFantasyTheme.goldBright
        case .gems: return DarkFantasyTheme.purple
        case .xp:   return DarkFantasyTheme.xpRing
        }
    }

    private var spokenLabel: String {
        let total = item.total.map { ", total \($0.formatted())" } ?? ""
        if item.kind == .gold, let before = item.bagBefore {
            return "\(item.amount) gold, into your bag: \((before + item.amount).formatted()), at risk"
        }
        switch item.kind {
        case .gold: return "\(item.amount) gold\(total)"
        case .gems: return "\(item.amount) gems\(total)"
        case .xp:
            guard let level = item.level else { return "\(item.amount) XP" }
            if level.levelsUp { return "\(item.amount) XP, level up to \(level.after.level)" }
            return "\(item.amount) XP, level \(level.after.level), \(level.after.xp) of \(level.after.needed)"
        }
    }

    // MARK: Level-up flash

    /// A soft gold glow behind the XP when it spills into the next level.
    private var levelUpFlash: some View {
        RadialGradient(
            colors: [DarkFantasyTheme.goldBright.opacity(0.32), .clear],
            center: .center,
            startRadius: 0,
            endRadius: 90
        )
        .opacity(levelFlash ? 1 : 0)
        .allowsHitTesting(false)
    }

    // MARK: Context: where the reward went

    @ViewBuilder
    private var context: some View {
        if let bar {
            levelBar(bar)
        } else if let before = item.bagBefore {
            // The bag fills as the gold counts; the red dot: at risk until you climb out.
            ViewThatFits(in: .horizontal) {
                bagLine(before: before, after: before + shown, showsBefore: true)
                bagLine(before: before, after: before + shown, showsBefore: false)
            }
        } else if let total = item.total {
            // The balance counts up with the reward.
            let shownTotal = total - item.amount + shown
            ViewThatFits(in: .horizontal) {
                totalLine(shownTotal, withWord: true)
                totalLine(shownTotal, withWord: false)
            }
        } else {
            // Nothing to show here, but keep the row's lines level.
            Text(verbatim: " ")
                .font(DarkFantasyTheme.body)
                .frame(height: contextRowHeight)
                .hidden()
        }
    }

    private func bagLine(before: Int, after: Int, showsBefore: Bool) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text(showsBefore ? "Bag \(before.formatted()) →" : "Bag")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .monospacedDigit()
            Text(after.formatted())
                .font(DarkFantasyTheme.body.weight(.semibold))
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .monospacedDigit()
            Circle()
                .fill(DarkFantasyTheme.danger)
                .frame(width: 7, height: 7)
                .shadow(color: DarkFantasyTheme.dangerGlow, radius: 3)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(height: contextRowHeight)
    }

    private func totalLine(_ total: Int, withWord: Bool) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            if withWord {
                Text("Total")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
            }
            Text(total.formatted())
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .monospacedDigit()
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .frame(height: contextRowHeight)
    }

    /// `12 ▓▓▓▓░░░ 13`: what the hero had (dim), what this reward added (bright);
    /// `13 ▓░░░░░ LEVEL UP` once it spills into the next level.
    private func levelBar(_ bar: RewardCellLevel.Bar) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text("\(bar.level)")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .monospacedDigit()
            GeometryReader { geo in
                let width = geo.size.width
                let had = bar.fraction(of: bar.from)
                let now = bar.fraction(of: bar.xp)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(DarkFantasyTheme.xpRingTrack)
                    Rectangle()
                        .fill(DarkFantasyTheme.xpRing.opacity(0.45))
                        .frame(width: width * had)
                    Rectangle()
                        .fill(DarkFantasyTheme.xpGradient)
                        .overlay(BarFillHighlight(cornerRadius: LayoutConstants.radiusXS))
                        .frame(width: width * max(0, now - had))
                        .offset(x: width * had)
                    Rectangle()
                        .fill(DarkFantasyTheme.textPrimary)
                        .opacity(levelFlash ? 0.85 : 0)
                }
                .clipShape(Capsule())
                .frame(height: 6)
                .frame(maxHeight: .infinity)
            }
            Text(bar.spilled ? "LEVEL UP" : "\(bar.level + 1)")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(bar.spilled ? 1 : 0)
                .foregroundStyle(bar.spilled ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                .monospacedDigit()
                .fixedSize()
        }
        .frame(height: contextRowHeight)
    }

    // MARK: Motion

    /// A quick rise and a slower fade (opacity and glow only, no scale); the
    /// curves are the `.animation(_:value:)` modifiers on the cell.
    private func pulse(_ flag: Binding<Bool>) {
        flag.wrappedValue = true
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.pulseRise) {
            flag.wrappedValue = false
        }
    }

    private static let pulseRise: Double = 0.15

    private static func pulseAnimation(rising: Bool) -> Animation {
        rising ? .easeOut(duration: pulseRise) : .easeIn(duration: 0.5)
    }
}

// MARK: - Level bar data

/// The level bar an XP reward fills: where the hero was and where it left them.
struct RewardCellLevel: Equatable {
    struct Point: Equatable {
        let level: Int
        /// XP into `level`.
        let xp: Int
        /// XP that finishes `level`.
        let needed: Int
    }

    /// The bar at one moment of the count.
    struct Bar: Equatable {
        let level: Int
        /// Where the bar started in this level (0 once it spilled into the next).
        let from: Int
        let xp: Int
        let needed: Int
        /// The old level is finished; this is the next one.
        let spilled: Bool

        func fraction(of value: Int) -> CGFloat {
            guard needed > 0 else { return 0 }
            return CGFloat(min(max(Double(value) / Double(needed), 0), 1))
        }
    }

    let before: Point
    let after: Point

    var levelsUp: Bool { after.level > before.level }

    /// From the hero after `gained` XP (level and XP into it), with the
    /// client's mirror of the XP curve (`Character.xpToNextLevel`). nil when
    /// there is nothing to fill (no XP, the level cap). A reward worth more
    /// than one level reads as one.
    ///
    /// Takes either the server's hero or an optimistic one: an optimistic
    /// credit (`AppState.creditRewardOptimistically`) adds the XP without
    /// levelling up, so XP past the level's end is carried into the next level.
    static func after(level: Int, xp: Int, gained: Int) -> RewardCellLevel? {
        guard gained > 0, level >= 1 else { return nil }
        var level = level
        var xp = max(xp, 0)
        while level < Character.maxLevel, xp >= Character.xpToNextLevel(level) {
            xp -= Character.xpToNextLevel(level)
            level += 1
        }
        guard level < Character.maxLevel else { return nil }
        let needed = Character.xpToNextLevel(level)
        let now = Point(level: level, xp: xp, needed: needed)
        if xp >= gained || level == 1 {
            return RewardCellLevel(before: Point(level: level, xp: xp - min(gained, xp), needed: needed), after: now)
        }
        let previousNeeded = Character.xpToNextLevel(level - 1)
        let before = Point(level: level - 1, xp: max(0, previousNeeded - (gained - xp)), needed: previousNeeded)
        return RewardCellLevel(before: before, after: now)
    }

    /// The bar when `progress` (0…1) of the reward has counted up: it first
    /// finishes the old level, then fills the new one.
    func bar(at progress: Double) -> Bar {
        let p = min(max(progress, 0), 1)
        guard levelsUp else {
            let gained = max(0, after.xp - before.xp)
            let xp = before.xp + Int((Double(gained) * p).rounded())
            return Bar(level: before.level, from: before.xp, xp: xp, needed: before.needed, spilled: false)
        }
        let toFinish = Double(max(before.needed - before.xp, 0))
        let span = toFinish + Double(after.xp)
        let split = span > 0 ? toFinish / span : 1
        if p < split {
            let xp = before.xp + Int((toFinish * p / split).rounded())
            return Bar(level: before.level, from: before.xp, xp: min(xp, before.needed), needed: before.needed, spilled: false)
        }
        let rest = split < 1 ? (p - split) / (1 - split) : 1
        return Bar(level: after.level, from: 0, xp: Int((Double(after.xp) * rest).rounded()), needed: after.needed, spilled: true)
    }
}
