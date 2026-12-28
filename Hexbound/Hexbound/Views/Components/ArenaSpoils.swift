import SwiftUI

// MARK: - The spoils card (a won fight on the arena's frame, 2026-12-26)
//
// Art on the victory card: "the stars are extra, and all of it could be cooler".
// Canvas: "Hexbound: карта победы на арене". The victory emblem has already said
// VICTORY and shown the rounds, so this card is what the fight paid:
//   · the beaten rival on a bounty notice, crossed out (a tap opens their profile)
//   · the arena medallion: the tier's crest in its ring, the gain drawn on the ring
//   · gold and XP on one forged panel, the level bar across it
//   · the first win of the day: a torn ribbon and a wax seal with the multiplier
// The stars are gone from it: they were counted on the client and paid nothing.
// `BattleResultCardView` lays these pieces out and runs their beats.

/// What the spoils card shows beyond `BattleResultConfig`.
struct ArenaSpoilsInfo {
    let rivalName: String
    let rivalLevel: Int
    let rivalClass: CharacterClass
    let rivalSkinKey: String?
    /// The rival's id: picks the pool portrait a skinless bot shows everywhere.
    let rivalSeed: String?
    /// The hero's rating after the fight; nil when the fight moved none.
    let ratingAfter: Int?
    /// The first win's multipliers, as the server's config has them.
    let firstWin: FirstWinMultipliers
    /// The server is still counting, and by the hero's own record this win is
    /// the day's first: the ribbon's room is kept, so the card does not grow
    /// when the answer lands. None of it shows until the server says so.
    let holdsFirstWinRoom: Bool
    /// The run of wins and what the next one adds; nil = no line (no streak here).
    var streak: WinStreakHook? = nil
    /// The hero is back from the server, so his run is the true one. Until then
    /// the line keeps its room, hidden.
    var isStreakKnown = false
    /// A tap on the notice; nil leaves it a picture.
    let onViewRival: (() -> Void)?
}

/// What the first win of the day multiplies gold and XP by: the server's own
/// figures (`first_win_bonus.*` in its live config, sent with /game/init), so
/// the seal and the struck-out amounts stay true when they are tuned.
struct FirstWinMultipliers: Equatable {
    let gold: Double
    let xp: Double

    /// What an ordinary win would have paid, given what this one did. The
    /// server multiplies and rounds down, so the division rounded down gives
    /// the amount back.
    func ordinaryGold(_ amount: Int) -> Int { Self.ordinary(amount, by: gold) }
    func ordinaryXp(_ amount: Int) -> Int { Self.ordinary(amount, by: xp) }

    /// The seal's "×2". Only when gold and XP are multiplied alike: otherwise
    /// the seal stays blank and the struck-out amounts tell it.
    var sealText: String? {
        guard gold > 1, gold == xp else { return nil }
        let figure = gold == gold.rounded() ? String(Int(gold)) : String(format: "%.1f", gold)
        return "×" + figure
    }

    private static func ordinary(_ amount: Int, by multiplier: Double) -> Int {
        guard multiplier > 1 else { return amount }
        return Int((Double(amount) / multiplier).rounded(.down))
    }
}

/// What a run of wins pays (2026-12-28). The server has always added gold from
/// the third win in a row on, and nothing in the app said so.
struct WinStreakHook: Equatable {
    /// Wins in a row so far.
    let run: Int
    /// How many more wins until the bonus below.
    let winsLeft: Int
    /// The bonus of that win, in per cent of its gold.
    let percent: Int

    /// Nil when no bonus is ahead. `bonuses` is the server's table by the run's
    /// length; past its end the last one stays.
    init?(run: Int, bonuses: [Double]) {
        guard !bonuses.isEmpty else { return nil }
        let run = max(0, run)
        let ahead = (run + 1)...max(run + 1, bonuses.count - 1)
        guard let win = ahead.first(where: { bonuses[min($0, bonuses.count - 1)] > 0 }) else { return nil }
        self.run = run
        winsLeft = win - run
        percent = Int((bonuses[min(win, bonuses.count - 1)] * 100).rounded())
    }

    var text: String {
        winsLeft == 1 ? "Win again: +\(percent)% gold" : "\(winsLeft) more in a row: +\(percent)% gold"
    }
}

/// The flame, the run, and what the next win brings.
struct WinStreakLine: View {
    let hook: WinStreakHook

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Image(decorative: "fx-fire-flame")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
            if hook.run > 0 {
                Text("\(hook.run)")
                    .font(DarkFantasyTheme.numeralLarge)
                    .monospacedDigit()
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
            Text(hook.text)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.75)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(hook.run > 0 ? "\(hook.run) wins in a row. \(hook.text)" : hook.text))
    }
}

enum ArenaSpoilsLayout {
    // The notice's painting is 710 × 1005 px at the master's cut. Its portrait
    // window, as shares of the painting, is what `scripts/arena_spoils_assets.py`
    // measures and prints: a new sheet means new numbers here.
    static let noticeAspect: CGFloat = 710.0 / 1005.0
    static let windowLeft: CGFloat = 104.0 / 710.0
    static let windowTop: CGFloat = 151.0 / 1005.0
    static let windowWidth: CGFloat = 505.0 / 710.0
    static let windowHeight: CGFloat = 503.0 / 1005.0
    /// Where the name starts under the window, and how wide the lines may run.
    static let nameTop: CGFloat = 0.665
    static let textWidth: CGFloat = 0.86
    /// The cross is this share of the notice's width, a little turned.
    static let crossWidth: CGFloat = 0.825
    static let crossTurn: Double = 3
    /// The notice hangs a little askew, and swings in from further.
    static let noticeTurn: Double = -2.5
    static let noticeSwing: Double = -8
    static let noticeFall: CGFloat = 46

    /// The header's own height in the card's column. With the card's title
    /// overlap it puts the notice's torn edge 10 pt under the illustration.
    static let headerHeight: CGFloat = 36
    /// How far under the illustration's top the notice starts: its nails stand
    /// beside the crest's blades, its top margin under the shield.
    static let noticeDrop: CGFloat = 24
    /// A notice lower than this has no room for the class line; lower than the
    /// second, none for the name (the short cards of small phones).
    static let roomForLine: CGFloat = 200
    static let roomForName: CGFloat = 140

    /// The notice's height on a card whose illustration is `artHeight` tall:
    /// from `noticeDrop` under its top to the header's bottom edge.
    static func noticeHeight(artHeight: CGFloat) -> CGFloat {
        max(0, artHeight + LayoutConstants.spaceSM - RewardCardLayout.titleOverlap + headerHeight - noticeDrop)
    }

    static let crestRing: CGFloat = 66
    static let ringWidth: CGFloat = 5
    static let amountIcon: CGFloat = 36
    static let barHeight: CGFloat = 24
    static let ribbonWidth: CGFloat = 150
    static let ribbonHeight: CGFloat = 40
    static let sealSize: CGFloat = 54
    /// How far the ribbon and the seal ride above the panel's top edge.
    static let ribbonRise: CGFloat = 20
}

// MARK: - Bounty notice

/// The beaten rival on a bounty notice: printed in ink on the paper, crossed
/// out in blood. The paper with its nails and the cross are painted
/// (`RewardArt/reward-bounty-notice`, `reward-bounty-cross`); the name and the
/// line under it are set in code.
struct BountyNotice: View {
    let info: ArenaSpoilsInfo
    /// The notice's height; its width follows the painting.
    let height: CGFloat
    /// It has dropped onto its nails.
    var hung: Bool = true
    /// The cross has landed.
    var struck: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var width: CGFloat { height * ArenaSpoilsLayout.noticeAspect }

    private var spoken: String {
        "Victory. You beat \(info.rivalName), level \(info.rivalLevel) \(info.rivalClass.displayName)"
    }

    private var turn: Double {
        hung || reduceMotion ? ArenaSpoilsLayout.noticeTurn : ArenaSpoilsLayout.noticeTurn + ArenaSpoilsLayout.noticeSwing
    }

    var body: some View {
        Group {
            if let open = info.onViewRival {
                Button {
                    HapticManager.light()
                    open()
                } label: {
                    paper
                }
                .buttonStyle(.plain)
                .accessibilityLabel(Text(spoken))
                .accessibilityHint(Text("Opens their profile"))
            } else {
                paper
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(Text(spoken))
            }
        }
        .accessibilityAddTraits(.isHeader)
        .rotationEffect(.degrees(turn), anchor: .top)
        .offset(y: hung || reduceMotion ? 0 : -ArenaSpoilsLayout.noticeFall)
        .opacity(hung ? 1 : 0)
        .animation(MotionConstants.springBouncy, value: hung)
    }

    private var paper: some View {
        let w = width
        let side = w * ArenaSpoilsLayout.windowWidth
        let windowH = height * ArenaSpoilsLayout.windowHeight
        let crossW = w * ArenaSpoilsLayout.crossWidth
        let centreX = w * (ArenaSpoilsLayout.windowLeft + ArenaSpoilsLayout.windowWidth / 2)
        let centreY = height * (ArenaSpoilsLayout.windowTop + ArenaSpoilsLayout.windowHeight / 2)

        return ZStack(alignment: .topLeading) {
            Image("reward-bounty-notice")
                .resizable()
                .interpolation(.high)
                .frame(width: w, height: height)

            // Printed, not pasted: no colour, the blacks lifted to the ink's
            // brown (invert, multiply by the ink's inverse, invert back), and
            // the print soaked into the paper under it.
            AvatarImageView(
                skinKey: info.rivalSkinKey,
                characterClass: info.rivalClass,
                size: side,
                deterministicSeed: info.rivalSeed,
                showsFallbackPlate: false
            )
            .scaleEffect(x: -1, y: 1)
            .saturation(0)
            .contrast(1.15)
            .colorInvert()
            .colorMultiply(DarkFantasyTheme.bountyInkInverse)
            .colorInvert()
            .frame(width: side, height: windowH, alignment: .top)
            .clipped()
            .blendMode(.multiply)
            .opacity(0.93)
            .offset(x: w * ArenaSpoilsLayout.windowLeft, y: height * ArenaSpoilsLayout.windowTop)

            words
                .frame(width: w * ArenaSpoilsLayout.textWidth)
                .offset(x: w * (1 - ArenaSpoilsLayout.textWidth) / 2, y: height * ArenaSpoilsLayout.nameTop)

            Image("reward-bounty-cross")
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .frame(width: crossW, height: crossW)
                .rotationEffect(.degrees(ArenaSpoilsLayout.crossTurn))
                // The slam: one of the card's two scales, the stamp pattern
                // (as SLAIN comes down), approved with the prototype.
                .scaleEffect(struck || reduceMotion ? 1 : 2.2)
                .blendMode(.multiply)
                .opacity(struck ? 0.8 : 0)
                .animation(.easeOut(duration: MotionConstants.instant), value: struck)
                .offset(x: centreX - crossW / 2, y: centreY - crossW / 2)
        }
        .frame(width: w, height: height, alignment: .topLeading)
        // One layer: the print and the cross multiply into the paper only.
        .compositingGroup()
        .depthShadow(.card)
    }

    @ViewBuilder
    private var words: some View {
        if height >= ArenaSpoilsLayout.roomForName {
            VStack(spacing: 0) {
                Text(info.rivalName)
                    .font(DarkFantasyTheme.bountyName)
                    .foregroundStyle(DarkFantasyTheme.parchmentInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.65)
                if height >= ArenaSpoilsLayout.roomForLine {
                    Text("Lv \(info.rivalLevel) · \(info.rivalClass.displayName)")
                        .font(DarkFantasyTheme.bountyLine)
                        .foregroundStyle(DarkFantasyTheme.parchmentInkSoft)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
            }
        }
    }
}

// MARK: - Rating medallion

/// The arena's medallion on the spoils card: the tier's crest in its ring,
/// what this fight added drawn on the ring in green, the rating counting up,
/// the rank and what is left to the next one. The ring and the rank are those
/// the hero holds after the fight, so nothing jumps while the number counts.
struct SpoilsRatingMedallion: View {
    /// Rating before the fight.
    let before: Int
    /// What the fight changed it by.
    let change: Int
    /// How much of the change has counted up (the card ticks it).
    let shown: Int

    var body: some View {
        let ladder = PvPLadder.current
        let after = before + change
        let now = before + shown
        let rank = ladder.rank(for: after)
        let progress = ladder.progress(for: after)

        HStack(spacing: LayoutConstants.spaceMS) {
            crest(rank: rank, progress: progress, now: now)
            VStack(alignment: .leading, spacing: 0) {
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                    Text("\(now)")
                        .font(DarkFantasyTheme.arenaRating)
                        .foregroundStyle(DarkFantasyTheme.textPrimary)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    gain
                }
                rankLine(rank: rank, progress: progress, now: now)
            }
        }
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken(rank: rank, progress: progress, after: after)))
    }

    private var gain: some View {
        let up = change >= 0
        return HStack(spacing: LayoutConstants.space2XS) {
            Image(up ? "reward-rating-up" : "reward-rating-down")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconLG, height: LayoutConstants.iconLG)
            Text(up ? "+\(change)" : "\(change)")
                .font(DarkFantasyTheme.numeralLarge)
                .monospacedDigit()
                .foregroundStyle(up ? DarkFantasyTheme.success : DarkFantasyTheme.danger)
        }
    }

    private func crest(rank: PvPRank, progress: PvPRankProgress?, now: Int) -> some View {
        let had = Self.share(of: before, in: progress)
        let has = Self.share(of: now, in: progress)
        let stroke = StrokeStyle(lineWidth: ArenaSpoilsLayout.ringWidth, lineCap: .butt)

        return ZStack {
            Circle()
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.85))
            Circle()
                .stroke(DarkFantasyTheme.borderMedium.opacity(0.35), lineWidth: ArenaSpoilsLayout.ringWidth)
            if progress != nil {
                // What the hero had, in the tier's metal…
                Circle()
                    .trim(from: 0, to: min(had, has))
                    .stroke(rank.color, style: stroke)
                    .rotationEffect(.degrees(-90))
                // …and what this fight added, in green.
                Circle()
                    .trim(from: min(had, has), to: max(had, has))
                    .stroke(DarkFantasyTheme.success, style: stroke)
                    .rotationEffect(.degrees(-90))
            }
            if let asset = ArenaRankMedallion.crestAsset(forTierKey: rank.key) {
                Image(asset)
                    .resizable()
                    .scaledToFit()
                    .padding(LayoutConstants.spaceSM + 2)
            } else {
                Image(systemName: rank.icon)
                    .font(DarkFantasyTheme.iconLarge)
                    .foregroundStyle(rank.color)
            }
        }
        .frame(width: ArenaSpoilsLayout.crestRing, height: ArenaSpoilsLayout.crestRing)
        .animation(.easeOut(duration: MotionConstants.fast), value: has)
        .compositingGroup()
        .dualShadow(glowColor: rank.color.opacity(0.35), glowRadius: 12, depth: .card)
    }

    private func rankLine(rank: PvPRank, progress: PvPRankProgress?, now: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text(rank.label)
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(rank.color)
            if let progress {
                let left = max(0, progress.rangeEnd - now)
                // One more win like this one and the rank is theirs: said in gold.
                Text("· \(left) to \(progress.next.label)")
                    .font(DarkFantasyTheme.body)
                    .monospacedDigit()
                    .foregroundStyle(left <= max(change, 0) ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
    }

    /// Where a rating stands in the range the hero is in after the fight, 0…1.
    private static func share(of rating: Int, in progress: PvPRankProgress?) -> CGFloat {
        guard let progress, progress.rangeEnd > progress.rangeStart else { return 0 }
        let span = Double(progress.rangeEnd - progress.rangeStart)
        return CGFloat(min(max(Double(rating - progress.rangeStart) / span, 0), 1))
    }

    private func spoken(rank: PvPRank, progress: PvPRankProgress?, after: Int) -> String {
        var text = "Arena rating \(change >= 0 ? "up" : "down") \(abs(change)), \(before) to \(after), \(rank.label)"
        if let progress {
            text += ", \(progress.ratingToNext) to \(progress.next.label)"
        }
        return text
    }
}

// MARK: - Spoils panel

/// Gold and XP on one forged panel, the level bar across it. On the first win
/// of the day a torn ribbon rides its top edge, a wax seal with the multiplier
/// is stamped onto the ribbon, and each amount the bonus raised shows, struck
/// out, what an ordinary win would have paid.
struct SpoilsPanel: View {
    struct Amount {
        let amount: Int
        /// The count on screen.
        let shown: Int
        var isVisible: Bool = true
    }

    let gold: Amount?
    let xp: Amount?
    /// The level bar the XP fills; nil = none (no XP, the level cap).
    let level: RewardCellLevel?
    /// The first win's multipliers; nil = an ordinary win, no ribbon.
    var firstWin: FirstWinMultipliers? = nil
    var ribbonShown: Bool = true
    var sealShown: Bool = true
    /// The amounts have run on to their multiplied values: the old ones stand
    /// struck out over them.
    var struckShown: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            HStack(alignment: .bottom, spacing: 0) {
                if let gold {
                    cell(gold, ordinary: firstWin?.ordinaryGold(gold.amount),
                         icon: "reward-gold", color: DarkFantasyTheme.goldBright, spoken: "gold")
                }
                if let xp {
                    cell(xp, ordinary: firstWin?.ordinaryXp(xp.amount),
                         icon: "reward-xp", color: DarkFantasyTheme.xpRing, spoken: "experience")
                }
            }
            if let xp, let level {
                levelRow(level.bar(at: Self.share(xp)))
                    .opacity(xp.isVisible ? 1 : 0)
                    .animation(.easeOut(duration: MotionConstants.rewardItemFadeIn), value: xp.isVisible)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.top, firstWin == nil ? LayoutConstants.spaceMS : LayoutConstants.spaceXL)
        .padding(.bottom, LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity)
        .forgedPanel(small: true)
        .overlay(alignment: .top) {
            if let firstWin {
                ribbon(sealText: firstWin.sealText)
                    .offset(y: -ArenaSpoilsLayout.ribbonRise)
            }
        }
        // Room for the ribbon over the edge.
        .padding(.top, firstWin == nil ? 0 : ArenaSpoilsLayout.ribbonRise)
    }

    /// How much of an amount has counted up, 0…1.
    private static func share(_ item: Amount) -> Double {
        guard item.amount > 0 else { return 1 }
        return min(max(Double(item.shown) / Double(item.amount), 0), 1)
    }

    /// `ordinary`: what an ordinary win would have paid; nil on an ordinary win.
    private func cell(_ item: Amount, ordinary: Int?, icon: String, color: Color, spoken: String) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image(icon)
                .resizable()
                .scaledToFit()
                .frame(width: ArenaSpoilsLayout.amountIcon, height: ArenaSpoilsLayout.amountIcon)
            VStack(alignment: .leading, spacing: 0) {
                if let ordinary {
                    // Laid out on every first win, so both amounts stand on
                    // one line; shown where the bonus raised the amount.
                    Text("\(ordinary)")
                        .font(DarkFantasyTheme.spoilsStruck)
                        .monospacedDigit()
                        .strikethrough()
                        .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                        .opacity(struckShown && ordinary < item.amount ? 1 : 0)
                        .animation(.easeOut(duration: MotionConstants.fast), value: struckShown)
                }
                Text("+\(item.shown)")
                    .font(DarkFantasyTheme.numeralLarge)
                    .monospacedDigit()
                    .foregroundStyle(color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 2, y: 1)
            }
        }
        .frame(maxWidth: .infinity)
        .opacity(item.isVisible ? 1 : 0)
        .animation(.easeOut(duration: MotionConstants.rewardItemFadeIn), value: item.isVisible)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("\(item.amount) \(spoken)"))
        .accessibilityHidden(!item.isVisible)
    }

    /// `12 [ had · gained ] 13`: what the hero had is dim, what this fight added
    /// bright; "Level up" at its end once the XP spills into the next level.
    private func levelRow(_ bar: RewardCellLevel.Bar) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text("\(bar.level)")
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .foregroundStyle(DarkFantasyTheme.goldBright)
            ForgedProgressBar(
                fraction: Double(bar.fraction(of: bar.xp)),
                height: ArenaSpoilsLayout.barHeight,
                tint: DarkFantasyTheme.xpRing,
                base: Double(bar.fraction(of: bar.from))
            )
            Text(bar.spilled ? "Level up" : "\(bar.level + 1)")
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .foregroundStyle(bar.spilled ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
                .fixedSize()
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(bar.spilled
            ? "Level up, level \(bar.level)"
            : "Level \(bar.level), \(bar.xp) of \(bar.needed) experience"))
    }

    /// The torn ribbon over the panel's edge and the seal stamped on its end.
    private func ribbon(sealText: String?) -> some View {
        let spoken: String = sealText.map { "First win of the day, rewards " + $0 } ?? "First win of the day"
        return HStack(spacing: -LayoutConstants.spaceLG) {
            ZStack {
                Image("reward-first-win-ribbon")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: ArenaSpoilsLayout.ribbonWidth, height: ArenaSpoilsLayout.ribbonHeight)
                Text("First win")
                    .font(DarkFantasyTheme.spoilsRibbon)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.spoilsBone)
                    .shadow(color: DarkFantasyTheme.spoilsBoneShade, radius: 1, y: 1)
                    .padding(.trailing, LayoutConstants.spaceMD)
            }
            .rotationEffect(.degrees(-2))
            .offset(y: ribbonShown || reduceMotion ? 0 : -LayoutConstants.spaceSM)
            .opacity(ribbonShown ? 1 : 0)
            .animation(.easeOut(duration: MotionConstants.fast), value: ribbonShown)

            ZStack {
                Image("reward-seal-blank")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: ArenaSpoilsLayout.sealSize, height: ArenaSpoilsLayout.sealSize)
                if let sealText {
                    Text(sealText)
                        .font(DarkFantasyTheme.spoilsSeal)
                        .foregroundStyle(DarkFantasyTheme.spoilsBone)
                        .shadow(color: DarkFantasyTheme.spoilsBoneShade, radius: 1, y: 1)
                }
            }
            .rotationEffect(.degrees(sealShown || reduceMotion ? 12 : 37))
            // Stamped on: the card's second scale, the same stamp pattern.
            .scaleEffect(sealShown || reduceMotion ? 1 : 2.2)
            .opacity(sealShown ? 1 : 0)
            .animation(.easeOut(duration: MotionConstants.instant), value: sealShown)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
        // Until the ribbon is in, VoiceOver has nothing to read here.
        .accessibilityHidden(!ribbonShown)
    }
}
