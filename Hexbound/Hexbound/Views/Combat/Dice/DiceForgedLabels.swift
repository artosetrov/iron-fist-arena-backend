//
//  DiceForgedLabels.swift
//  Hexbound
//
//  Lettering on the dice table, made to look forged rather than like UI
//  pills (Art, 2026-12-10): gold-edged swallowtail ribbons for the slots
//  (red = strike, blue = guard), a gold seal for who strikes first, a
//  notched plaque with big numerals for a hit (bigger and hotter for a
//  crit), a steel heater shield for a block. On the 3D table the number
//  sits on top and its caption underneath ("HIT · SWEEP"), so the plaque
//  stays low and clear of the dice (Art, 2026-12-11). Shapes and fills are
//  code — no baked text — and colours come from the DarkFantasyTheme dice tokens.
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

// MARK: - Ribbons

enum DiceRibbonTone {
    case strike, guardSide, iron

    var top: Color {
        switch self {
        case .strike: return DarkFantasyTheme.diceStrikeTop
        case .guardSide: return DarkFantasyTheme.diceGuardTop
        case .iron: return DarkFantasyTheme.diceIronTop
        }
    }

    var bottom: Color {
        switch self {
        case .strike: return DarkFantasyTheme.diceStrikeBottom
        case .guardSide: return DarkFantasyTheme.diceGuardBottom
        case .iron: return DarkFantasyTheme.diceIronBottom
        }
    }
}

/// A slot name, the round, the phase — bone lettering on a gold-edged ribbon.
struct DiceForgedRibbon: View {
    let text: String
    var tone: DiceRibbonTone = .iron
    var textColor: Color = DarkFantasyTheme.diceLetterBone
    /// Fixed width so the two ribbons of a row match; nil = hug the text.
    var width: CGFloat? = nil

    // The painted iron ribbon (`dice-ribbon-iron`, docs/06_game_systems/PORTRAIT_FRAMES.md):
    // 40 pt tall at its native size; the plate is its top 73 %, the curled tails
    // hang below it. The forked ends and tails (54 pt each side) never stretch.
    private static let paintedHeight: CGFloat = 40
    private static let plateHeight: CGFloat = 29
    private static let capInset: CGFloat = 54
    private static let textInset: CGFloat = 30

    private var label: some View {
        Text(text)
            .font(DarkFantasyTheme.diceRibbon)
            .tracking(1.8)
            .foregroundStyle(textColor)
            .lineLimit(1)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
    }

    var body: some View {
        if tone == .iron {
            // Laid out as the plate alone; the tails spill below without pushing
            // the next ribbon down.
            label
                .padding(.horizontal, Self.textInset)
                .frame(minWidth: Self.capInset * 2, minHeight: Self.plateHeight, maxHeight: Self.plateHeight)
                .frame(width: width)
                .background(alignment: .top) {
                    Image("dice-ribbon-iron")
                        .resizable(capInsets: EdgeInsets(top: 0, leading: Self.capInset, bottom: 0, trailing: Self.capInset),
                                   resizingMode: .stretch)
                        .frame(height: Self.paintedHeight)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 4, y: 3)
                        .accessibilityHidden(true)
                }
                .fixedSize(horizontal: width == nil, vertical: true)
        } else {
            label
                .padding(.horizontal, 18)
                .padding(.vertical, LayoutConstants.space2XS + 1)
                .frame(width: width)
                .background(DiceForgedPlate(shape: DiceRibbonShape(), top: tone.top, bottom: tone.bottom, edge: 1.5))
                .fixedSize(horizontal: width == nil, vertical: true)
        }
    }
}

/// Who strikes first: a gold seal pinned to the end of the strike ribbon.
struct DiceFirstSeal: View {
    var size: CGFloat = 34

    var body: some View {
        Text("1ST")
            .font(DarkFantasyTheme.diceSeal)
            .foregroundStyle(DarkFantasyTheme.bgAbyss.opacity(0.85))
            .frame(width: size, height: size)
            .background(
                Circle().fill(RadialGradient(
                    colors: [DarkFantasyTheme.diceForgeGoldLight, DarkFantasyTheme.gold, DarkFantasyTheme.diceForgeGoldDark],
                    center: UnitPoint(x: 0.36, y: 0.3), startRadius: 1, endRadius: size * 0.62))
            )
            .overlay(Circle().strokeBorder(DarkFantasyTheme.diceForgeGoldDark, lineWidth: 1.5))
            .overlay(Circle().inset(by: 3.5).strokeBorder(DarkFantasyTheme.gold.opacity(0.5), lineWidth: 1))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
            .accessibilityLabel(Text("Strikes first"))
    }
}

// MARK: - Result chip (the expected outcome of a strike)

struct DiceChipView: View {
    let chip: DiceBattleViewModel.Chip
    /// Smaller type and plate for lists and lanes (the 2D table, the Descent);
    /// the full size is for the 3D table.
    var compact: Bool = false

    /// "CRIT ~90" → ("CRIT", "90"); "HIT −28" → ("HIT", "−28"); "BLOCKED" →
    /// ("BLOCKED", nil). The tilde goes: the digits sit centred under the
    /// keyword (Art, 2026-12-10). The resolved hit used to keep "HIT −28" on
    /// one line and looked like a different plate (Art, 2026-12-16).
    private var parts: (keyword: String, value: String?) {
        for separator in [" ~", " −"] {
            let pieces = chip.text.components(separatedBy: separator)
            if pieces.count == 2 {
                return (pieces[0], separator == " −" ? "−" + pieces[1] : pieces[1])
            }
        }
        return (chip.text, nil)
    }

    /// One size for every chip on the 3D table, so the two columns match
    /// whatever they say — "HIT · SWEEP" next to "HIT" made one plate bigger
    /// than the other (Art, 2026-12-16).
    private static let tableChipSize = CGSize(width: 124, height: 84)

    private var isCrit: Bool { chip.style == .crit }

    var body: some View {
        Group {
            if compact {
                if chip.style == .blocked { shield } else { plate }
            } else {
                if chip.style == .blocked { tableShield } else { tablePlate }
            }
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
                .font(p.value == nil ? (compact ? DarkFantasyTheme.cardTitle : DarkFantasyTheme.section)
                                     : (compact ? DarkFantasyTheme.diceChipTag : DarkFantasyTheme.diceChipKeyword))
                .tracking(p.value == nil ? 2 : 4)
                .foregroundStyle(keywordColor)
                .lineLimit(1)
                .minimumScaleFactor(0.7)
                .padding(.leading, p.value == nil ? 2 : 4)   // tracking adds space after the last letter — balance it
            if let value = p.value {
                Text(value)
                    .font(compact ? (isCrit ? DarkFantasyTheme.title : DarkFantasyTheme.section)
                                  : (isCrit ? DarkFantasyTheme.diceChipCrit : DarkFantasyTheme.diceChipValue))
                    .foregroundStyle(LinearGradient(colors: valueColors, startPoint: .top, endPoint: .bottom))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                    .shadow(color: isCrit ? DarkFantasyTheme.diceNumberHot.opacity(0.6) : .clear, radius: 10)
            }
        }
        .padding(.horizontal, compact ? LayoutConstants.spaceMS : LayoutConstants.spaceMD)
        .padding(.top, compact ? LayoutConstants.spaceXS + 2 : LayoutConstants.spaceSM)
        .padding(.bottom, chip.detail == nil ? LayoutConstants.spaceSM + 2 : LayoutConstants.spaceMD)
        .frame(minWidth: compact ? 84 : (isCrit ? 128 : 108))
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
        let word = p.keyword == "BLOCKED" ? "BLOCK" : p.keyword
        return Text(word)
            .font(compact ? DarkFantasyTheme.section : DarkFantasyTheme.title)
            .tracking(2)
            .padding(.leading, 2)
            .foregroundStyle(LinearGradient(colors: [DarkFantasyTheme.textPrimary, DarkFantasyTheme.zoneChest], startPoint: .top, endPoint: .bottom))
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .padding(.horizontal, LayoutConstants.spaceMD)
            .padding(.top, LayoutConstants.spaceSM)
            .padding(.bottom, compact ? LayoutConstants.spaceMD + 2 : LayoutConstants.spaceLG)
            .frame(minWidth: compact ? 90 : 116)
            .background(DiceForgedPlate(shape: DiceShieldShape(), top: DarkFantasyTheme.diceGuardTop,
                                        bottom: DarkFantasyTheme.diceGuardBottom))
            .overlay(alignment: .bottom) {
                if let detail = chip.detail {
                    tag(detail, colors: [DarkFantasyTheme.textPrimary, DarkFantasyTheme.zoneChest, DarkFantasyTheme.diceGuardTop])
                        .offset(y: 9)
                }
            }
    }

    // MARK: 3D table — number on top, caption underneath

    private var tablePlate: some View {
        let p = parts
        return VStack(spacing: 0) {
            if let value = p.value {
                Text(value)
                    .font(isCrit ? DarkFantasyTheme.diceChipCrit : DarkFantasyTheme.diceChipValue)
                    .foregroundStyle(LinearGradient(colors: valueColors, startPoint: .top, endPoint: .bottom))
                    .monospacedDigit()
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
                    .shadow(color: isCrit ? DarkFantasyTheme.diceNumberHot.opacity(0.6) : .clear, radius: 10)
                    .padding(.bottom, -LayoutConstants.spaceXS)   // Oswald's line box runs tall under the digits
            }
            caption(keyword: p.keyword, big: p.value == nil)
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
        .padding(.top, LayoutConstants.space2XS)
        .padding(.bottom, LayoutConstants.spaceXS)
        .frame(width: Self.tableChipSize.width, height: Self.tableChipSize.height)
        .background(
            DiceForgedPlate(shape: DiceNotchedPlateShape(), top: plateTop, bottom: plateBottom,
                            glow: isCrit ? DarkFantasyTheme.diceNumberHot.opacity(0.55) : .clear)
        )
        .opacity(chip.style == .wait ? 0.7 : 1)
    }

    /// Under a number: one line, "HIT · SWEEP", shrunk to fit the plate.
    /// A word with no number (MISSED, STUNNED) is the headline, so its detail
    /// takes a second line.
    @ViewBuilder
    private func caption(keyword: String, big: Bool) -> some View {
        let word = Text(keyword)
            .font(big ? DarkFantasyTheme.section : DarkFantasyTheme.diceChipKeyword)
            .tracking(big ? 2 : 2.5)
            .foregroundStyle(keywordColor)
        if let detail = chip.detail {
            let rest = Text(detail)
                .font(DarkFantasyTheme.diceChipTag)
                .tracking(1.2)
                .foregroundStyle(DarkFantasyTheme.diceForgeGoldLight)
            if big {
                VStack(spacing: 0) {
                    word.lineLimit(1).minimumScaleFactor(0.6)
                    rest.lineLimit(1).minimumScaleFactor(0.6)
                }
            } else {
                (word + Text(" · ").font(DarkFantasyTheme.diceChipTag).foregroundStyle(keywordColor) + rest)
                    .lineLimit(1)
                    .minimumScaleFactor(0.55)
            }
        } else {
            word.lineLimit(1).minimumScaleFactor(0.6)
        }
    }

    private var tableShield: some View {
        let p = parts
        let word = p.keyword == "BLOCKED" ? "BLOCK" : p.keyword
        return VStack(spacing: 0) {
            Text(word)
                .font(DarkFantasyTheme.section)
                .tracking(2)
                .padding(.leading, 2)
                .foregroundStyle(LinearGradient(colors: [DarkFantasyTheme.textPrimary, DarkFantasyTheme.zoneChest], startPoint: .top, endPoint: .bottom))
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 2)
            if let detail = chip.detail {
                Text(detail)
                    .font(DarkFantasyTheme.diceChipTag)
                    .tracking(1.2)
                    .foregroundStyle(DarkFantasyTheme.zoneChest)
            }
        }
        .lineLimit(1)
        .minimumScaleFactor(0.6)
        .padding(.horizontal, LayoutConstants.spaceSM)
        .padding(.bottom, LayoutConstants.spaceMD)   // room for the point
        .frame(width: Self.tableChipSize.width, height: Self.tableChipSize.height)
        .background(DiceForgedPlate(shape: DiceShieldShape(shoulder: 0.66), top: DarkFantasyTheme.diceGuardTop,
                                    bottom: DarkFantasyTheme.diceGuardBottom))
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
