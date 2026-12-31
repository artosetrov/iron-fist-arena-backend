//
//  DiceForgedLabels.swift
//  Hexbound
//
//  Lettering on the dice table.
//
//  The 3D table is built from the «Плита» kit (2026-12-19, Art's duel board
//  canvas, pick A): one verdict plate per lane between the dice, whose metal
//  says what the blow means for the player; ATTACK and GUARD on smoke plates
//  under the player's own two dice; the order of the round's blows on the
//  kit's round stud; the painted arrows for the way each blow travels. The
//  four slot ribbons, the "1ST" seal and the big code-drawn chips are gone.
//
//  Still drawn in code: the compact chip of the 2D lanes (a notched plaque,
//  a heater shield for a block). The round, the phase, fatigue, the throw cue
//  and the boss's next strike sit on the painted iron ribbon.
//

import SwiftUI

// MARK: - Shapes

/// A ribbon with swallowtail notches cut into both ends.
struct DiceRibbonShape: InsettableShape {
    var notch: CGFloat = 9
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let n = max(0, notch - insetAmount * 0.5)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - n, y: r.midY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + n, y: r.midY))
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> DiceRibbonShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}

/// A plate with its four corners cut off.
struct DiceNotchedPlateShape: InsettableShape {
    var cut: CGFloat = 11
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let c = max(0, cut - insetAmount * 0.6)
        var p = Path()
        p.move(to: CGPoint(x: r.minX + c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + c))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.maxX - c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX + c, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY - c))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + c))
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> DiceNotchedPlateShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}

/// A heater shield: flat top, straight sides down to `shoulder`, then a point.
struct DiceShieldShape: InsettableShape {
    var shoulder: CGFloat = 0.58
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.minY + r.height * shoulder))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.minX, y: r.minY + r.height * shoulder))
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> DiceShieldShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}

// MARK: - Forged plate (gold edge, coloured field, a faint top sheen)

struct DiceForgedPlate<S: InsettableShape>: View {
    let shape: S
    let top: Color
    let bottom: Color
    var edge: CGFloat = 2
    /// Accent glow around the plate — crits only.
    var glow: Color = .clear

    var body: some View {
        ZStack {
            shape.fill(LinearGradient(
                colors: [DarkFantasyTheme.diceForgeGoldLight, DarkFantasyTheme.gold, DarkFantasyTheme.diceForgeGoldDark],
                startPoint: .top, endPoint: .bottom))
            shape.inset(by: edge).fill(LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom))
            shape.inset(by: edge).fill(LinearGradient(
                colors: [Color.white.opacity(0.08), .clear], startPoint: .top, endPoint: .center))
        }
        .compositingGroup()
        .shadow(color: glow, radius: 14)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 4, y: 3)
    }
}

// MARK: - Iron ribbon

/// The round, the phase, fatigue, the throw cue, the boss's next strike —
/// bone lettering on the painted iron ribbon.
struct DiceForgedRibbon: View {
    let text: String
    var textColor: Color = DarkFantasyTheme.diceLetterBone

    // The painted iron ribbon (`dice-ribbon-iron`, docs/06_game_systems/PORTRAIT_FRAMES.md):
    // 40 pt tall at its native size; the plate is its top 73 %, the curled tails
    // hang below it. The forked ends and tails (54 pt each side) never stretch.
    private static let paintedHeight: CGFloat = 40
    private static let plateHeight: CGFloat = 29
    private static let capInset: CGFloat = 54
    private static let textInset: CGFloat = 30

    var body: some View {
        // Laid out as the plate alone; the tails spill below without pushing
        // the next ribbon down.
        Text(text)
            .font(DarkFantasyTheme.diceRibbon)
            .tracking(1.8)
            .foregroundStyle(textColor)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
            .padding(.horizontal, Self.textInset)
            .frame(minWidth: Self.capInset * 2, minHeight: Self.plateHeight, maxHeight: Self.plateHeight)
            .background(alignment: .top) {
                DuelArt.image("dice-ribbon-iron")
                    .resizable(capInsets: EdgeInsets(top: 0, leading: Self.capInset, bottom: 0, trailing: Self.capInset),
                               resizingMode: .stretch)
                    .frame(height: Self.paintedHeight)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 4, y: 3)
                    .accessibilityHidden(true)
            }
            .fixedSize()
    }
}

// MARK: - The 3D table: verdicts, lane labels, arrows

/// What one lane's blow comes to, on the kit's plate. The metal says what it
/// means for the player, whichever die it is: gold — you hit, ember — your
/// crit, iron — your blow went into their shield, cobalt — you blocked theirs,
/// crimson — they hit you, smoke — a miss or nothing yet. The words follow the
/// action sheet's verdicts: BLOCKED in your lane, YOU BLOCK in theirs.
struct DiceVerdictPlate: View {
    enum Lane {
        /// Your strike die against their guard.
        case attack
        /// Their strike die against your guard.
        case defense
    }

    let chip: DiceBattleViewModel.Chip
    let lane: Lane
    /// 1 or 2: which blow of the round lands first. nil hides the coin.
    var order: Int?

    /// One size for both lanes, so the two plates match whatever they say.
    static let size = CGSize(width: 136, height: 40)
    /// Clear of the plate's riveted end caps (Art, 2026-12-20: the words sat
    /// crooked — centred on the whole plate, half under the coin, the right end
    /// touching the cap). The words centre between the coin and the far cap.
    private static let capInset: CGFloat = 13
    private static let coinSize: CGFloat = 30
    private static let tabHeight: CGFloat = 26

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// Light that runs off the plate when its verdict turns (a reroll made BLOCKED a HIT).
    @State private var flare: Double = 0

    // Explicit init — the `@State private` var would make the memberwise one private.
    init(chip: DiceBattleViewModel.Chip, lane: Lane, order: Int? = nil) {
        self.chip = chip
        self.lane = lane
        self.order = order
    }

    var family: ForgedPlateFamily {
        switch (lane, chip.style) {
        case (_, .wait), (_, .miss): return .smoke
        case (.attack, .hit), (.attack, .pierce): return .gold
        case (.attack, .crit): return .ember
        case (.attack, .blocked): return .iron
        case (.defense, .blocked): return .cobalt
        case (.defense, .hit), (.defense, .pierce), (.defense, .crit): return .crimson
        }
    }

    /// "HIT ~42" → ("HIT", "42"); "CRIT −90" → ("CRIT", "−90"); "BLOCKED" →
    /// ("BLOCKED", nil), or ("YOU BLOCK", nil) in their lane.
    private var parts: (keyword: String, value: String?) {
        for separator in [" ~", " −"] {
            let pieces = chip.text.components(separatedBy: separator)
            if pieces.count == 2 {
                return (pieces[0], separator == " −" ? "−" + pieces[1] : pieces[1])
            }
        }
        if lane == .defense, chip.style == .blocked { return (tr("YOU BLOCK", "ТВОЙ БЛОК"), nil) }
        return (chip.text, nil)
    }

    /// A crit keeps its heat: warm on yours, red on theirs.
    private var glow: Color {
        guard chip.style == .crit else { return .clear }
        return lane == .attack ? DarkFantasyTheme.diceNumberHot : DarkFantasyTheme.danger
    }

    private var flareColor: Color {
        switch family {
        case .gold: return DarkFantasyTheme.goldBright
        case .ember: return DarkFantasyTheme.diceNumberHot
        case .cobalt: return DarkFantasyTheme.zoneChest
        case .crimson: return DarkFantasyTheme.danger
        case .iron, .smoke, .amethyst: return DarkFantasyTheme.diceLetterBone
        }
    }

    var body: some View {
        caption
            .frame(maxWidth: .infinity)
            .padding(.leading, order == nil ? Self.capInset : Self.coinSize * 0.5 + LayoutConstants.spaceSM)
            .padding(.trailing, Self.capInset)
            .frame(width: Self.size.width, height: Self.size.height)
            .background(ForgedPlate(family: family))
            .shadow(color: glow.opacity(0.7), radius: 10)
            .shadow(color: flareColor.opacity(flare * 0.85), radius: 16)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 4, y: 3)
            .overlay(alignment: .leading) { coin }
            .overlay(alignment: .bottom) { detailTab }
            .opacity(chip.style == .wait ? 0.75 : 1)
            .animation(.easeOut(duration: 0.15), value: chip)
            .onChange(of: family) { _, _ in flareUp() }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(spoken))
    }

    @ViewBuilder
    private var caption: some View {
        let p = parts
        Group {
            if let value = p.value {
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS + 2) {
                    Text(p.keyword)
                        .font(DarkFantasyTheme.diceVerdictKeyword)
                        .tracking(2.5)
                    Text(value)
                        .font(DarkFantasyTheme.diceVerdictValue)
                        .monospacedDigit()
                }
            } else {
                Text(p.keyword)
                    .font(DarkFantasyTheme.diceVerdictWord)
                    .tracking(2)
            }
        }
        .foregroundStyle(family.ink)
        .shadow(color: family.inkShadow, radius: 0, y: 1)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
    }

    /// Which blow lands first, pinned to the plate's outer end.
    @ViewBuilder
    private var coin: some View {
        if let order {
            Text("\(order)")
                .font(DarkFantasyTheme.diceOrderCoin)
                .foregroundStyle(order == 1 ? DarkFantasyTheme.goldBright : DarkFantasyTheme.diceLetterBone.opacity(0.8))
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
                .frame(width: Self.coinSize, height: Self.coinSize)
                .background(ForgedIconPlate(kind: .round))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
                .offset(x: -Self.coinSize * 0.5)
                .accessibilityHidden(true)
        }
    }

    /// SWEEP, 40% MISS, CUT — on an iron tab hanging under the plate.
    @ViewBuilder
    private var detailTab: some View {
        if let detail = chip.detail {
            Text(detail)
                .font(DarkFantasyTheme.diceChipTag)
                .tracking(1.2)
                .foregroundStyle(ForgedPlateFamily.iron.ink)
                .shadow(color: ForgedPlateFamily.iron.inkShadow, radius: 0, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                .padding(.horizontal, LayoutConstants.spaceMS)
                .frame(height: Self.tabHeight)
                .background(ForgedPlate(family: .iron))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 2)
                .fixedSize()
                .offset(y: Self.tabHeight - 4)
                .accessibilityHidden(true)
        }
    }

    private var spoken: String {
        let p = parts
        var line = (lane == .attack ? tr("Your strike: ", "Твой удар: ") : tr("Their strike: ", "Его удар: "))
            + ([p.keyword, p.value].compactMap { $0 }.joined(separator: " ")).lowercased()
        if let order { line += order == 1 ? tr(", lands first", ", бьёт первым") : tr(", lands second", ", бьёт вторым") }
        if let detail = chip.detail { line += ", \(detail.lowercased())" }
        return line
    }

    private func flareUp() {
        guard !reduceMotion else { return }
        flare = 1
        withAnimation(.easeOut(duration: MotionConstants.reward)) { flare = 0 }
    }
}

/// Under the player's two dice: what each of them is for, in the words of the
/// die sheet and the hints (attack die, guard die). The opponent's dice carry no label: they sit on top, and the
/// lane's arrow shows where their blow goes.
struct DiceLaneLabel: View {
    let text: String

    static let size = CGSize(width: 128, height: 32)

    var body: some View {
        Text(text)
            .font(DarkFantasyTheme.diceLaneLabel)
            .tracking(3)
            .foregroundStyle(ForgedPlateFamily.smoke.ink)
            .shadow(color: ForgedPlateFamily.smoke.inkShadow, radius: 0, y: 1)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, Self.size.height * 0.3)
            .frame(width: Self.size.width, height: Self.size.height)
            .background(ForgedPlate(family: .smoke))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 2)
    }
}

/// The way a lane's blow travels: up from your strike die into their guard,
/// down from their strike die into yours.
struct DiceLaneArrow: View {
    let up: Bool
    var size: CGFloat = 32

    var body: some View {
        Image(up ? "ui-arrow-up" : "ui-arrow-down")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(width: size, height: size)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
            .accessibilityHidden(true)
    }
}

// MARK: - Compact chip (the 2D lanes)

/// The expected outcome of a strike in the 2D lanes: a notched plaque with
/// the keyword over big numerals, a steel heater shield for a block.
struct DiceChipView: View {
    let chip: DiceBattleViewModel.Chip

    /// "CRIT ~90" → ("CRIT", "90"); "HIT −28" → ("HIT", "−28"); "BLOCKED" →
    /// ("BLOCKED", nil). The tilde goes: the digits sit centred under the
    /// keyword (Art, 2026-12-10).
    private var parts: (keyword: String, value: String?) {
        for separator in [" ~", " −"] {
            let pieces = chip.text.components(separatedBy: separator)
            if pieces.count == 2 {
                return (pieces[0], separator == " −" ? "−" + pieces[1] : pieces[1])
            }
        }
        return (chip.text, nil)
    }

    private var isCrit: Bool { chip.style == .crit }

    var body: some View {
        Group {
            if chip.style == .blocked { shield } else { plate }
        }
        .animation(.easeOut(duration: 0.15), value: chip)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text([chip.text, chip.detail].compactMap { $0 }.joined(separator: ", ")))
    }

    // MARK: Plate — hit, crit, pierce, miss, waiting

    private var plate: some View {
        let p = parts
        return VStack(spacing: LayoutConstants.space2XS) {
            Text(p.keyword)
                .font(p.value == nil ? DarkFantasyTheme.cardTitle : DarkFantasyTheme.diceChipTag)
                .tracking(p.value == nil ? 2 : 4)
                .foregroundStyle(keywordColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.leading, p.value == nil ? 2 : 4)   // tracking adds space after the last letter — balance it
            if let value = p.value {
                Text(value)
                    .font(isCrit ? DarkFantasyTheme.title : DarkFantasyTheme.section)
                    .foregroundStyle(LinearGradient(colors: valueColors, startPoint: .top, endPoint: .bottom))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                    .shadow(color: isCrit ? DarkFantasyTheme.diceNumberHot.opacity(0.6) : .clear, radius: 10)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.top, LayoutConstants.spaceXS + 2)
        .padding(.bottom, chip.detail == nil ? LayoutConstants.spaceSM + 2 : LayoutConstants.spaceMD)
        .frame(minWidth: 84)
        .background(
            DiceForgedPlate(shape: DiceNotchedPlateShape(), top: plateTop, bottom: plateBottom,
                            glow: isCrit ? DarkFantasyTheme.diceNumberHot.opacity(0.55) : .clear)
        )
        .opacity(chip.style == .wait ? 0.7 : 1)
        .overlay(alignment: .bottom) {
            if let detail = chip.detail {
                tag(detail, colors: [DarkFantasyTheme.diceForgeGoldLight, DarkFantasyTheme.gold, DarkFantasyTheme.diceForgeGoldDark])
                    .offset(y: 11)
            }
        }
    }

    private var plateTop: Color {
        switch chip.style {
        case .crit: return DarkFantasyTheme.diceCritTop
        case .hit: return DarkFantasyTheme.diceStrikeTop
        case .pierce: return DarkFantasyTheme.dicePierceTop
        case .blocked: return DarkFantasyTheme.diceGuardTop
        case .miss, .wait: return DarkFantasyTheme.diceIronTop
        }
    }

    private var plateBottom: Color {
        switch chip.style {
        case .crit, .hit: return DarkFantasyTheme.diceStrikeBottom
        case .pierce, .blocked: return DarkFantasyTheme.diceGuardBottom
        case .miss, .wait: return DarkFantasyTheme.diceIronBottom
        }
    }

    private var keywordColor: Color {
        switch chip.style {
        case .crit: return DarkFantasyTheme.goldBright
        case .hit: return DarkFantasyTheme.diceLetterBone.opacity(0.8)
        case .pierce: return DarkFantasyTheme.cyan
        case .blocked: return DarkFantasyTheme.zoneChest
        case .miss, .wait: return DarkFantasyTheme.textTertiary
        }
    }

    private var valueColors: [Color] {
        switch chip.style {
        case .crit: return [DarkFantasyTheme.textPrimary, DarkFantasyTheme.diceForgeGoldLight, DarkFantasyTheme.diceNumberHot]
        case .pierce: return [DarkFantasyTheme.textPrimary, DarkFantasyTheme.cyan]
        default: return [DarkFantasyTheme.textPrimary, DarkFantasyTheme.diceForgeGoldLight, DarkFantasyTheme.gold]
        }
    }

    // MARK: Shield — block

    private var shield: some View {
        let p = parts
        let word = p.keyword == "BLOCKED" ? tr("BLOCK", "БЛОК") : p.keyword
        return Text(word)
            .font(DarkFantasyTheme.section)
            .tracking(0.5)
            .padding(.leading, 2)
            .foregroundStyle(LinearGradient(colors: [DarkFantasyTheme.textPrimary, DarkFantasyTheme.zoneChest], startPoint: .top, endPoint: .bottom))
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.top, LayoutConstants.spaceSM)
            .padding(.bottom, LayoutConstants.spaceMD + 2)
            .frame(minWidth: 90)
            .background(DiceForgedPlate(shape: DiceShieldShape(), top: DarkFantasyTheme.diceGuardTop,
                                        bottom: DarkFantasyTheme.diceGuardBottom))
            .overlay(alignment: .bottom) {
                if let detail = chip.detail {
                    tag(detail, colors: [DarkFantasyTheme.textPrimary, DarkFantasyTheme.zoneChest, DarkFantasyTheme.diceGuardTop])
                        .offset(y: 9)
                }
            }
    }

    // MARK: Tag — the detail line (SWEEP, 40% MISS, …) on a small ribbon

    private func tag(_ text: String, colors: [Color]) -> some View {
        Text(text)
            .font(DarkFantasyTheme.diceChipTag)
            .tracking(1.5)
            .foregroundStyle(DarkFantasyTheme.bgAbyss)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.vertical, 3)
            .background(DiceRibbonShape(notch: 6).fill(LinearGradient(colors: colors, startPoint: .top, endPoint: .bottom)))
            .fixedSize()
    }
}
