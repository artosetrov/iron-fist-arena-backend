//
//  DiceChoiceModal.swift
//  Hexbound
//
//  The round's choice (2026-12-23, Art's canvas "Hexbound: выбор зоны на теле",
//  board Round): once the dice lie on the table this opens over them, one lane
//  per blow. In each lane the attack die stands left, the guard die right and
//  the body that is struck between them, with the arrow and the shield at the
//  height of their zones: same height = blocked. The verdict is under it.
//  A tap on a body part moves your die there (4 Focus, paid on FIGHT); Reroll
//  throws it again (2 Focus, at once). One change a round, the server's rule.
//  It replaced the die sheet of 2026-12-18 with its six faces.
//
//  Every number is the server's (`preview`, `face_preview`): the client never
//  re-derives the rules. Art: Assets.xcassets/DiceSheet, `duel-shield`, the kit.
//

import SwiftUI

struct DiceChoiceModal: View {
    @Bindable var vm: DiceBattleViewModel

    private static let gap: CGFloat = 6
    private static let footerHeight: CGFloat = 70

    var body: some View {
        GeometryReader { geo in
            let room = (geo.size.height - Self.footerHeight - 2 * Self.gap) / 2
            let lane = max(ChoiceLane.minHeight, min(ChoiceLane.maxHeight, room))
            ScrollView(showsIndicators: false) {
                VStack(spacing: Self.gap) {
                    ChoiceLane(vm: vm, kind: .attack, height: lane)
                        .guideAnchor(GuideAnchorID.battleStrikeLane)
                    ChoiceLane(vm: vm, kind: .guardDie, height: lane)
                        .guideAnchor(GuideAnchorID.battleGuardLane)
                    footer
                }
                .frame(maxWidth: 440)
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Choose where you strike and what you guard"))
    }

    // MARK: - Focus, your HP, one line of advice

    private var spending: Int { vm.pick == nil ? 0 : vm.setFaceCost }

    private var footer: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                Text("Focus")
                    .font(DarkFantasyTheme.diceRibbon)
                    .tracking(1)
                    .foregroundStyle(DarkFantasyTheme.gold)
                    .accessibilityHidden(true)
                FocusPipsView(focus: vm.playerFocus, max: vm.focusMax, spending: spending,
                              refusedCost: vm.focusRefusal?.cost ?? 0, refusals: vm.focusRefusals)
                Spacer(minLength: LayoutConstants.spaceSM)
                Text("Your HP")
                    .font(DarkFantasyTheme.diceRibbon)
                    .tracking(1)
                    .foregroundStyle(DarkFantasyTheme.gold)
                Text("\(vm.playerHp) / \(vm.playerMaxHp)")
                    .font(DarkFantasyTheme.numeral)
                    .monospacedDigit()
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
            }
            .lineLimit(1)
            .frame(height: 28)
            HStack(alignment: .center, spacing: LayoutConstants.spaceSM) {
                ZStack(alignment: .topLeading) {
                    if let refusal = vm.focusRefusal {
                        // Beside the potion there is no room for Reroll: its plate glows anyway.
                        FocusWaysOut(rerollCost: vm.focusPotion == nil && refusal.face != nil && vm.playerFocus >= vm.rerollCost
                                     ? vm.rerollCost : nil)
                            .transition(.opacity)
                    } else {
                        hintLine.transition(.opacity)
                    }
                }
                .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40, alignment: .topLeading)
                if let potion = vm.focusPotion { potionButton(potion) }
            }
            .animation(.easeOut(duration: MotionConstants.instant), value: vm.focusRefusal != nil)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .frame(height: Self.footerHeight, alignment: .top)
    }

    /// The Focus potion of a dungeon boss fight, its price on the plate. It lights
    /// up when a tap was short of Focus.
    private func potionButton(_ potion: DiceFocusPotion) -> some View {
        let full = vm.playerFocus >= vm.focusMax
        return Button { vm.askPotion() } label: {
            HStack(spacing: LayoutConstants.spaceXS) {
                Image(decorative: "focus-potion")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 24, height: 30)
                CurrencyDisplay(gold: potion.price, size: .mini, currencyType: .gold, animated: false,
                                textColorOverride: vm.canPayPotion ? nil : DarkFantasyTheme.danger)
            }
        }
        .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
        .fixedSize()
        .opacity(full ? 0.55 : 1)
        .disabled(full)
        .contentShape(Rectangle().inset(by: -6))
        .shadow(color: DarkFantasyTheme.goldBright.opacity(vm.focusRefusal != nil && vm.canPayPotion ? 0.9 : 0), radius: 9)
        .animation(.easeOut(duration: MotionConstants.fast), value: vm.focusRefusal)
        .focusShake(vm.potionRefusals)
        .accessibilityLabel(Text("Focus potion, fills your Focus, \(potion.price) gold" + (vm.canPayPotion ? "" : ", not enough gold")))
    }

    private var hintLine: some View {
        Text(hint)
            .font(DarkFantasyTheme.body)
            .foregroundStyle(vm.choiceNote != nil ? DarkFantasyTheme.diceSheetNeed
                             : vm.pick != nil ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textSecondary)
            .lineLimit(2)
            .minimumScaleFactor(0.875)
            .frame(maxWidth: .infinity, minHeight: 40, maxHeight: 40, alignment: .topLeading)
            .animation(.easeInOut(duration: MotionConstants.instant), value: hint)
    }

    private var hint: String {
        if let note = vm.choiceNote { return note }
        if vm.hasActed { return "One change a round, and it’s made. Fight." }
        if let pick = vm.pick {
            let cost = "Costs \(vm.setFaceCost) Focus on Fight."
            guard let rune = vm.rune(vm.playerRuneKey(pick.kind, face: pick.face)) else { return cost }
            return "\(cost) \(rune.name): \(rune.desc)"
        }
        if vm.match?.omen == true { return "Omen: every strike crits, nothing blocks." }
        if vm.choiceLock(.guardDie) == .guardBroken { return "Your guard is broken this round: keep your Focus or spend it on the strike." }
        if vm.playerFocus < vm.rerollCost { return "A reroll takes \(vm.rerollCost) Focus. +1 every round." }
        if vm.playerFocus < vm.setFaceCost { return "Reroll one die, or Fight. Another zone takes \(vm.setFaceCost) Focus." }
        return "Tap a body part to move your die there: \(vm.setFaceCost) Focus. One change a round."
    }
}

// MARK: - A lane: one blow, or the enraged boss's two

private struct ChoiceLane: View {
    @Bindable var vm: DiceBattleViewModel
    /// Which of your dice this lane is about: the attack die strikes them, the
    /// guard die takes their blow.
    let kind: DiceKind
    let height: CGFloat

    static let minHeight: CGFloat = 191
    static let maxHeight: CGFloat = 252
    private static let pad: CGFloat = 8
    private static let plateHeight: CGFloat = 40
    private static let buttonHeight: CGFloat = LayoutConstants.buttonHeightSM
    private static let captionHeight: CGFloat = 42
    private static let gap: CGFloat = 4

    private var mine: Bool { kind == .attack }
    private var lock: DiceBattleViewModel.ChoiceLock? { vm.choiceLock(kind) }

    /// The Focus this lane's last tap was short of.
    private var refusal: DiceBattleViewModel.FocusRefusal? {
        vm.focusRefusal?.kind == kind ? vm.focusRefusal : nil
    }

    /// Room over the verdict: the dice, the body.
    private var stage: CGFloat { height - 2 * Self.pad - Self.plateHeight - Self.gap }
    private var dieSize: CGFloat { max(44, min(74, stage - Self.captionHeight - Self.buttonHeight - 2 * Self.gap)) }

    // MARK: What lands where

    private var strikeSlot: DiceBattleViewModel.Slot { mine ? .pa : .oa }
    private var guardSlot: DiceBattleViewModel.Slot { mine ? .od : .pd }
    private var strikeFace: Int { mine ? vm.chosenFace(.attack) : vm.face(.oa) ?? 0 }
    private var guardFace: Int { mine ? vm.face(.od) ?? 0 : vm.chosenFace(.guardDie) }
    private var secondFace: Int? { mine ? nil : vm.face(.oa2) }

    private var strikerStunned: Bool { (mine ? vm.match?.p.stunned : vm.match?.o.stunned) ?? false }
    private var guardUp: Bool { !((mine ? vm.match?.o.opened : vm.match?.p.opened) ?? false) }

    private var verdict: LaneVerdict {
        LaneVerdict.make(mine ? vm.chosenStrike : vm.chosenIncoming, mine: mine, strikerStunned: strikerStunned)
    }
    private var secondVerdict: LaneVerdict? {
        guard secondFace != nil else { return nil }
        return LaneVerdict.make(vm.chosenSecond, mine: false, strikerStunned: strikerStunned)
    }

    /// The blows of this lane, on the body.
    private var blows: [BodyFigure.Blow] {
        guard !strikerStunned else { return [] }
        var list = [BodyFigure.Blow(id: 0, zone: DiceZone.of(face: strikeFace), stopped: verdict.isStopped, crit: verdict.isCrit)]
        if let secondFace, let second = secondVerdict {
            list.append(BodyFigure.Blow(id: 1, zone: DiceZone.of(face: secondFace), stopped: second.isStopped, crit: second.isCrit))
        }
        return list
    }

    var body: some View {
        VStack(spacing: Self.gap) {
            HStack(alignment: .top, spacing: 0) {
                strikeColumn.frame(maxWidth: .infinity)
                figure(height: stage)
                guardColumn.frame(maxWidth: .infinity)
            }
            .frame(height: stage)
            verdicts
        }
        .padding(Self.pad)
        .frame(height: height)
        .background(ForgedPanel(small: true))
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 6, y: 3)
    }

    private func figure(height: CGFloat) -> some View {
        BodyFigure(
            height: height,
            blows: blows,
            guardZone: guardUp ? DiceZone.of(face: guardFace) : nil,
            cells: cells,
            locked: lock != nil,
            refusal: refusal,
            focus: vm.playerFocus,
            onTap: { vm.choose(kind, face: $0) }
        )
    }

    // MARK: The body's tappable parts

    /// One cell per zone; two when the zone's two faces carry different runes.
    private var cells: [BodyFigure.Cell] {
        let slot: DiceBattleViewModel.Slot = mine ? .pa : .pd
        let rolled = vm.face(slot) ?? 0
        let chosen = vm.chosenFace(kind)
        let runes = vm.faceRunes(slot)
        return DiceZone.allCases.enumerated().flatMap { index, zone -> [BodyFigure.Cell] in
            let pair = [index * 2, index * 2 + 1]
            let same = vm.playerRuneKey(kind, face: pair[0]) == vm.playerRuneKey(kind, face: pair[1])
            let faces = same ? [pair.contains(rolled) ? rolled : pair[0]] : pair
            return faces.enumerated().map { place, face in
                let twin = same && DiceZone.of(face: chosen) == zone
                return BodyFigure.Cell(
                    face: face, zone: zone, place: place, count: faces.count,
                    rune: runes[safe: face] ?? nil,
                    isChosen: twin || chosen == face,
                    label: spoken(face, zone: zone)
                )
            }
        }
    }

    private func spoken(_ face: Int, zone: DiceZone) -> String {
        var line = (mine ? "Strike " : "Guard ") + zone.label.lowercased()
        if let rune = vm.rune(vm.playerRuneKey(kind, face: face)) { line += ", rune \(rune.name)" }
        return line + (vm.isRolled(kind, face: face) ? ", rolled, free" : ", \(vm.setFaceCost) Focus")
    }

    // MARK: The dice

    private var strikeColumn: some View {
        VStack(spacing: Self.gap) {
            caption(mine ? "You strike" : "They strike", yours: mine, word: strikeWord)
            HStack(alignment: .bottom, spacing: 2) {
                die(strikeSlot, .attack, face: strikeFace, yours: mine, size: secondFace == nil ? dieSize : dieSize * 0.76)
                if let secondFace {
                    die(.oa2, .attack, face: secondFace, yours: false, size: dieSize * 0.56)
                }
            }
            .frame(height: dieSize, alignment: .bottom)
            if mine { action }
        }
    }

    private var guardColumn: some View {
        VStack(spacing: Self.gap) {
            caption(mine ? "They guard" : "You guard", yours: !mine,
                    word: guardUp ? DiceZone.of(face: guardFace).label : "Broken")
            die(guardSlot, .guardDie, face: guardFace, yours: !mine, size: dieSize)
            if !mine { action }
        }
    }

    private var strikeWord: String {
        if strikerStunned { return "Stunned" }
        let first = DiceZone.of(face: strikeFace).label
        guard let secondFace else { return first }
        let second = DiceZone.of(face: secondFace).label
        return first == second ? "\(first) ×2" : "\(first) + \(second)"
    }

    private func caption(_ who: String, yours: Bool, word: String) -> some View {
        VStack(spacing: 0) {
            Text(who.uppercased())
                .font(DarkFantasyTheme.diceRibbon)
                .tracking(0.6)
                .foregroundStyle(yours ? DarkFantasyTheme.diceSheetSafeText : DarkFantasyTheme.diceSheetHitText)
            Text(word.uppercased())
                .font(DarkFantasyTheme.numeral)
                .tracking(0.6)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 0, y: 1)
        .frame(height: Self.captionHeight)
        .accessibilityElement(children: .combine)
    }

    private func die(_ slot: DiceBattleViewModel.Slot, _ dieKind: DiceKind, face: Int, yours: Bool, size: CGFloat) -> some View {
        let dead = dieKind == .attack ? strikerStunned : !guardUp
        return DiceDieView(kind: dieKind, face: face, runeAsset: vm.faceRunes(slot)[safe: face] ?? nil,
                           size: size, tumbling: vm.tumbling.contains(slot),
                           faceRunes: vm.faceRunes(slot), look: vm.diceLook(slot))
            .overlay {
                if yours {
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .stroke(DarkFantasyTheme.goldBright, lineWidth: 2)
                        .padding(-2)
                }
            }
            .saturation(dead ? 0 : 1)
            .brightness(dead ? -0.18 : 0)
            .shadow(color: yours && !dead ? DarkFantasyTheme.gold.opacity(0.45) : .clear, radius: 7)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 2)
            .accessibilityHidden(true)
    }

    /// Reroll with its price in crystals, or the reason there is nothing to press.
    @ViewBuilder
    private var action: some View {
        if let lock {
            Text(Self.reason(lock))
                .font(DarkFantasyTheme.diceRibbon)
                .foregroundStyle(lock == .acted ? DarkFantasyTheme.gold : DarkFantasyTheme.diceSheetNeed)
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(height: Self.buttonHeight)
        } else {
            let short = vm.playerFocus < vm.rerollCost
            // Refused another zone: this is what the Focus still buys, so it lights up.
            let offered = refusal?.face != nil && !short
            Button { vm.reroll(kind) } label: {
                HStack(spacing: 3) {
                    Text("Reroll")
                    ForEach(0..<max(0, vm.rerollCost), id: \.self) { i in
                        FocusCrystal(lit: i < vm.playerFocus, width: 8)
                    }
                }
            }
            .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
            .fixedSize()
            .opacity(short && refusal == nil ? 0.55 : 1)
            .shadow(color: DarkFantasyTheme.goldBright.opacity(offered ? 0.9 : 0), radius: 9)
            .shadow(color: DarkFantasyTheme.danger.opacity(short && refusal != nil ? 0.8 : 0), radius: 7)
            .animation(.easeOut(duration: MotionConstants.fast), value: refusal)
            .focusShake(refusal?.face == nil ? refusal?.id ?? 0 : 0)
            // The plate stays 36 pt; the tap area reaches the 48 pt floor.
            .contentShape(Rectangle().inset(by: -6))
            .accessibilityLabel(Text("Reroll your \(mine ? "attack" : "guard") die, \(vm.rerollCost) Focus"))
            .guideAnchor(mine ? nil : GuideAnchorID.battleReroll)
        }
    }

    private static func reason(_ lock: DiceBattleViewModel.ChoiceLock) -> String {
        switch lock {
        case .frozen: return "Frozen"
        case .stunned: return "You’re stunned"
        case .guardBroken: return "Nothing to block"
        case .noStrike: return "They’re stunned"
        case .acted: return "Locked in"
        }
    }

    // MARK: The verdict

    private var verdicts: some View {
        HStack(spacing: Self.gap) {
            LaneVerdictPlate(verdict: verdict, zone: secondVerdict == nil ? nil : DiceZone.of(face: strikeFace),
                              order: vm.match == nil ? nil : (vm.playerStrikesFirst == mine ? 1 : 2))
            if let secondFace, let second = secondVerdict {
                LaneVerdictPlate(verdict: second, zone: DiceZone.of(face: secondFace), order: nil)
            }
        }
        .frame(height: Self.plateHeight)
        .animation(.easeOut(duration: MotionConstants.instant), value: verdict)
    }
}

// MARK: - The body

/// The painted figure of whoever this lane's blow is aimed at. A struck zone is
/// washed red under a slash, the guarded one blue; the arrow comes in from the
/// striker's side at the height it aims at, the shield stands at the height it
/// covers and closes on the arrow when it stops the blow.
private struct BodyFigure: View {
    struct Blow: Identifiable, Equatable {
        let id: Int
        let zone: DiceZone
        /// Blocked, or sure to miss: no slash.
        let stopped: Bool
        let crit: Bool
    }

    struct Cell: Identifiable, Equatable {
        let face: Int
        let zone: DiceZone
        /// Left or right half when the zone holds two choices.
        let place: Int
        let count: Int
        let rune: String?
        let isChosen: Bool
        let label: String
        var id: Int { face }
    }

    let height: CGFloat
    let blows: [Blow]
    /// nil = the guard is broken.
    let guardZone: DiceZone?
    let cells: [Cell]
    let locked: Bool
    let refusal: DiceBattleViewModel.FocusRefusal?
    let focus: Int
    let onTap: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let aspect: CGFloat = 169.0 / 360.0
    /// The figure and room for the arrow and the shield beside it.
    private var width: CGFloat { max(124, height * 0.72) }
    private var figure: CGSize { CGSize(width: height * Self.aspect, height: height) }

    /// Painted zone bands down the figure (helmet / torso to the tunic hem / legs).
    private static func band(_ z: DiceZone) -> (top: CGFloat, height: CGFloat) {
        switch z {
        case .head: return (0, 0.161)
        case .chest: return (0.161, 0.474)
        case .legs: return (0.635, 0.365)
        }
    }

    /// The part a finger gets: the head's reaches down to the shoulders.
    private static func touch(_ z: DiceZone) -> (top: CGFloat, height: CGFloat) {
        switch z {
        case .head: return (0, 0.245)
        case .chest: return (0.255, 0.365)
        case .legs: return (0.63, 0.37)
        }
    }

    /// Where a mark sits on a zone, as a share of the figure's height.
    private static func mid(_ z: DiceZone) -> CGFloat {
        switch z {
        case .head: return 0.105
        case .chest: return 0.41
        case .legs: return 0.81
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(cells) { cell in cellPlate(cell) }
            painted
                .frame(width: figure.width, height: figure.height)
                .position(x: width / 2, y: height / 2)
                .allowsHitTesting(false)
            marks
                .allowsHitTesting(false)
            ForEach(cells) { cell in cellButton(cell) }
            if let refusal, let cell = cells.first(where: { $0.face == refusal.face }) {
                price(refusal, on: cell)
            }
        }
        .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.instant), value: refusal)
        .frame(width: width, height: height)
        .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.instant), value: blows)
        .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.instant), value: guardZone)
    }

    // MARK: Cells

    private func frame(_ cell: Cell) -> CGRect {
        let t = Self.touch(cell.zone)
        let w = width / CGFloat(max(1, cell.count))
        return CGRect(x: w * CGFloat(cell.place), y: height * t.top, width: w, height: height * t.height)
            .insetBy(dx: 1.5, dy: 0)
    }

    private func cellPlate(_ cell: Cell) -> some View {
        let box = frame(cell)
        let shape = RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
        return shape
            .fill(cell.isChosen ? DarkFantasyTheme.gold.opacity(0.2) : DarkFantasyTheme.diceLetterBone.opacity(locked ? 0.03 : 0.07))
            .overlay {
                shape.stroke(cell.isChosen ? DarkFantasyTheme.goldBright : DarkFantasyTheme.gold.opacity(locked ? 0.12 : 0.35),
                             lineWidth: cell.isChosen ? 2 : 1)
            }
            .shadow(color: cell.isChosen ? DarkFantasyTheme.gold.opacity(0.4) : .clear, radius: 6)
            .frame(width: box.width, height: box.height)
            .position(x: box.midX, y: box.midY)
            .accessibilityHidden(true)
    }

    /// Refused: the zone goes red and its price hangs on it, the crystals you
    /// have lit, the ones you lack burning in their sockets.
    private func price(_ refusal: DiceBattleViewModel.FocusRefusal, on cell: Cell) -> some View {
        let box = frame(cell)
        let shape = RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
        return ZStack {
            shape.fill(DarkFantasyTheme.danger.opacity(0.22))
                .overlay { shape.stroke(DarkFantasyTheme.danger, lineWidth: 2) }
                .shadow(color: DarkFantasyTheme.danger.opacity(0.6), radius: 7)
                .frame(width: box.width, height: box.height)
                .position(x: box.midX, y: box.midY)
            FocusPriceTag(cost: refusal.cost, focus: focus, refusals: refusal.id)
                .focusShake(refusal.id)
                .position(x: width / 2, y: max(FocusPriceTag.height / 2, box.midY))
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .transition(.opacity)
    }

    private func cellButton(_ cell: Cell) -> some View {
        let box = frame(cell)
        return Button { onTap(cell.face) } label: {
            Color.clear
                .contentShape(Rectangle())
                // The rune this choice would show, on the cell's outer foot.
                .overlay(alignment: cell.count == 2 && cell.place == 0 ? .bottomLeading : .bottomTrailing) {
                    if let rune = cell.rune {
                        Image(rune)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 20, height: 23)
                            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
                            .shadow(color: DarkFantasyTheme.diceSheetRuneEdge.opacity(0.8), radius: 4)
                            .padding(3)
                    }
                }
        }
        .buttonStyle(.plain)
        .frame(width: box.width, height: box.height)
        .position(x: box.midX, y: box.midY)
        .disabled(locked)
        .accessibilityLabel(Text(cell.label))
        .accessibilityAddTraits(cell.isChosen ? .isSelected : [])
    }

    // MARK: The painted figure and its washes

    private var painted: some View {
        ZStack(alignment: .topLeading) {
            Image("dice-zone-figure").resizable().interpolation(.high)
            // Zone washes, clipped to the figure: hue from the wash, shading from the art.
            bands { wash($0) }.blendMode(.color)
            bands { glow($0) }.blendMode(.overlay)
            bands { isQuiet($0) ? DarkFantasyTheme.bgAbyss.opacity(0.42) : Color.clear }
        }
        .compositingGroup()
        .accessibilityHidden(true)
    }

    /// One colour per zone band, cut to the figure's silhouette.
    private func bands(_ fill: @escaping (DiceZone) -> Color) -> some View {
        let w = figure.width, h = figure.height
        return ZStack(alignment: .topLeading) {
            ForEach(DiceZone.allCases, id: \.self) { z in
                fill(z)
                    .frame(width: w, height: h * Self.band(z).height)
                    .offset(y: h * Self.band(z).top)
            }
        }
        .frame(width: w, height: h, alignment: .topLeading)
        .mask(Image("dice-zone-figure").resizable())
    }

    private func isStruck(_ z: DiceZone) -> Bool { blows.contains { $0.zone == z && !$0.stopped } }
    private func isQuiet(_ z: DiceZone) -> Bool { !isStruck(z) && z != guardZone }

    private func wash(_ z: DiceZone) -> Color {
        if isStruck(z) { return DarkFantasyTheme.diceSheetHitTint.opacity(0.85) }
        if z == guardZone { return DarkFantasyTheme.diceSheetGuardTint.opacity(0.65) }
        return .clear
    }

    private func glow(_ z: DiceZone) -> Color {
        if isStruck(z) { return DarkFantasyTheme.diceSplatHot.opacity(0.3) }
        if z == guardZone { return DarkFantasyTheme.diceSheetGuardGlow.opacity(0.18) }
        return .clear
    }

    // MARK: Slash, arrow, shield

    /// The shield meets a blow: it moves in front of the body.
    private var shieldHolds: Bool { blows.contains { $0.stopped && $0.zone == guardZone } }

    private var marks: some View {
        ZStack(alignment: .topLeading) {
            ForEach(blows) { blow in
                if !blow.stopped {
                    Image("dice-zone-slash")
                        .resizable().scaledToFit()
                        .frame(width: height * (blow.crit ? 0.36 : 0.3))
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 2)
                        .position(x: width / 2, y: height * Self.mid(blow.zone))
                }
            }
            if let guardZone {
                let size = height * (shieldHolds ? 0.27 : 0.2)
                Image("duel-shield")
                    .resizable().scaledToFit()
                    .frame(width: size, height: size)
                    .shadow(color: DarkFantasyTheme.diceSheetGuardGlow.opacity(0.85), radius: 6)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 2)
                    .position(x: shieldHolds ? width / 2 : width - size / 2 + 2,
                              y: markY(guardZone, size: size))
            }
            ForEach(blows) { blow in
                let size = height * (blow.id == 0 ? 0.24 : 0.19)
                Image("ui-arrow-right")
                    .resizable().scaledToFit()
                    .frame(width: size, height: size)
                    .shadow(color: DarkFantasyTheme.diceSheetAttack, radius: 5)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 2)
                    .position(x: size / 2 - 4, y: markY(blow.zone, size: size) + stagger(blow))
            }
        }
        .frame(width: width, height: height, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    /// A mark at a zone's height, kept inside the lane.
    private func markY(_ zone: DiceZone, size: CGFloat) -> CGFloat {
        max(size / 2, min(height - size / 2, height * Self.mid(zone)))
    }

    /// Two blows at one zone come in one under the other.
    private func stagger(_ blow: Blow) -> CGFloat {
        guard blows.count == 2, blows[0].zone == blows[1].zone else { return 0 }
        return (blow.id == 0 ? -1 : 1) * height * 0.09 + (blow.zone == .head ? height * 0.05 : 0)
    }
}

// MARK: - The verdict in words

/// What one blow comes to for the player, on a plate in the duel board's metals:
/// gold you hit, ember you crit, iron they block, crimson you take it, cobalt you
/// block, smoke nothing happens.
private struct LaneVerdict: Equatable {
    let family: ForgedPlateFamily
    let label: String
    /// The number, "about": the blow still rolls its spread.
    var value: String? = nil
    /// "40% miss", "guard breaks".
    var detail: String? = nil
    /// Blocked, missed or never struck.
    var isStopped = false
    var isCrit = false

    static func make(_ p: DiceStrikePreview?, mine: Bool, strikerStunned: Bool) -> LaneVerdict {
        if strikerStunned {
            return LaneVerdict(family: mine ? .smoke : .cobalt, label: mine ? "No strike" : "They can’t strike", isStopped: true)
        }
        // An older server: the zones are on the body, the number isn't known.
        guard let p else { return LaneVerdict(family: .smoke, label: mine ? "Strike" : "Incoming") }
        if p.out == "blocked" {
            return LaneVerdict(family: mine ? .iron : .cobalt, label: mine ? "They block" : "You block", isStopped: true)
        }
        if p.out == "miss" {
            return LaneVerdict(family: mine ? .smoke : .cobalt, label: mine ? "You miss" : "They miss", isStopped: true)
        }
        let crit = p.out == "crit"
        let label: String
        if !mine {
            label = "You take"
        } else if crit {
            label = "Crit"
        } else {
            label = p.out == "pierce" ? "Pierce" : p.opens ? "Sweep" : "Hit"
        }
        var notes: [String] = []
        if p.missChance > 0 { notes.append("\(Int((p.missChance * 100).rounded()))% miss") }
        if p.opens { notes.append("guard breaks") }
        return LaneVerdict(family: mine ? (crit ? .ember : .gold) : .crimson, label: label, value: "~\(p.expected)",
                            detail: notes.isEmpty ? nil : notes.joined(separator: " · "), isCrit: crit)
    }
}

private struct LaneVerdictPlate: View {
    let verdict: LaneVerdict
    /// Named when the lane holds two blows: which one this plate is about.
    let zone: DiceZone?
    /// 1 or 2: which blow of the round lands first.
    let order: Int?

    private var tight: Bool { zone != nil }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS + 2) {
            if let zone {
                Text(zone.label.uppercased())
                    .font(DarkFantasyTheme.diceRibbon)
                    .opacity(0.8)
            }
            Text(label)
                .font(tight ? DarkFantasyTheme.diceRibbon : DarkFantasyTheme.diceVerdictWord)
                .tracking(tight ? 0.4 : 1.6)
            if let value = verdict.value {
                Text(value)
                    .font(tight ? DarkFantasyTheme.numeral : DarkFantasyTheme.diceVerdictValue)
                    .monospacedDigit()
            }
            if !tight, let detail = verdict.detail {
                Text(detail)
                    .font(DarkFantasyTheme.diceRibbon)
                    .opacity(0.85)
            }
        }
        .foregroundStyle(verdict.family.ink)
        .shadow(color: verdict.family.inkShadow, radius: 0, y: 1)
        .lineLimit(1)
        .minimumScaleFactor(0.7)
        .padding(.leading, order == nil ? 14 : 34)
        .padding(.trailing, order == nil ? 14 : 18)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ForgedPlate(family: verdict.family))
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 2)
        .overlay(alignment: .leading) { coin }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
    }

    /// Two plates share the row: "Block" says it, the metal says whose.
    private var label: String {
        guard tight else { return verdict.label.uppercased() }
        return verdict.value != nil ? "TAKE" : verdict.isStopped ? "BLOCKED" : verdict.label.uppercased()
    }

    @ViewBuilder
    private var coin: some View {
        if let order {
            Text("\(order)")
                .font(DarkFantasyTheme.diceOrderCoin)
                .foregroundStyle(order == 1 ? DarkFantasyTheme.goldBright : DarkFantasyTheme.diceLetterBone.opacity(0.8))
                .frame(width: 28, height: 28)
                .background(ForgedIconPlate(kind: .round))
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
                .padding(.leading, 3)
                .accessibilityHidden(true)
        }
    }

    private var spoken: String {
        [zone?.label, verdict.label, verdict.value?.replacingOccurrences(of: "~", with: "about "), verdict.detail,
         order == 1 ? "lands first" : order == 2 ? "lands second" : nil]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

// MARK: - Focus crystals

/// One Focus crystal, lit or empty.
struct FocusCrystal: View {
    let lit: Bool
    let width: CGFloat

    var body: some View {
        Image(lit ? "focus-crystal" : "focus-crystal-empty")
            .resizable()
            .scaledToFit()
            .frame(width: width, height: width * 84 / 37)
            .shadow(color: lit ? DarkFantasyTheme.goldBright.opacity(0.45) : .clear, radius: 3)
    }
}

/// A side's Focus as painted crystals (2026-12-23, Art: "the crystals are here,
/// but not in the fight"). `spending` of the lit ones blink: what FIGHT will take.
struct FocusPipsView: View {
    let focus: Int
    let max: Int
    var spending: Int = 0
    var width: CGFloat = 11
    /// What the player just tried to pay (0 = nothing refused): the sockets short
    /// of it burn red, the row shakes on every new `refusals`.
    var refusedCost: Int = 0
    var refusals: Int = 0

    static let height: CGFloat = 26

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false

    // Explicit init — the `@State private` var would make the memberwise one private.
    init(focus: Int, max: Int, spending: Int = 0, width: CGFloat = 11,
         refusedCost: Int = 0, refusals: Int = 0) {
        self.focus = focus
        self.max = max
        self.spending = spending
        self.width = width
        self.refusedCost = refusedCost
        self.refusals = refusals
    }

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<Swift.max(1, max), id: \.self) { i in
                let leaving = spending > 0 && i < focus && i >= focus - spending
                FocusCrystal(lit: i < focus, width: width)
                    .opacity(leaving ? (reduceMotion ? 0.5 : dim ? 0.25 : 1) : 1)
                    .overlay {
                        if i >= focus && i < refusedCost {
                            MissingCrystal(width: width, refusals: refusals)
                        }
                    }
            }
        }
        .frame(height: Self.height)
        .focusShake(refusals)
        .animation(.easeOut(duration: 0.2), value: focus)
        .task(id: spending) { await blink() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Focus \(focus) of \(max)" + (spending > 0 ? ", \(spending) to spend" : "")))
    }

    private func blink() async {
        dim = false
        guard spending > 0, !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(420))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: 0.35)) { dim.toggle() }
        }
    }
}

// MARK: - Not enough Focus (2026-12-24, Art: "a red caption is unclear and boring")

/// A crystal that isn't there: a red ghost in its socket, two flares, then a glow
/// that holds as long as the refusal does.
private struct MissingCrystal: View {
    let width: CGFloat
    let refusals: Int

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var flare = 1.0

    var body: some View {
        Image(decorative: "focus-crystal")
            .resizable()
            .scaledToFit()
            .frame(width: width, height: width * 84 / 37)
            .saturation(0)
            .colorMultiply(DarkFantasyTheme.danger)
            .shadow(color: DarkFantasyTheme.danger.opacity(0.9), radius: 5)
            .opacity(flare)
            .task(id: refusals) { await burn() }
    }

    private func burn() async {
        flare = 1
        guard !reduceMotion else { return }
        for level in [0.15, 1, 0.15, 1, 0.7] {
            try? await Task.sleep(for: .milliseconds(130))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: MotionConstants.instant)) { flare = level }
        }
    }
}

/// The price in crystals on an iron plate: yours lit, the missing ones burning.
private struct FocusPriceTag: View {
    let cost: Int
    let focus: Int
    let refusals: Int

    static let height: CGFloat = 40
    private static let crystal: CGFloat = 13

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<max(1, cost), id: \.self) { i in
                FocusCrystal(lit: i < focus, width: Self.crystal)
                    .overlay {
                        if i >= focus { MissingCrystal(width: Self.crystal, refusals: refusals) }
                    }
            }
        }
        .padding(.horizontal, 16)
        .frame(height: Self.height)
        .background(ForgedPlate(family: .iron))
        .shadow(color: DarkFantasyTheme.danger.opacity(0.55), radius: 9)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4, y: 3)
        .fixedSize()
    }
}

/// Where Focus comes from and what it still buys, under the shaken crystals.
private struct FocusWaysOut: View {
    /// nil = not even a reroll.
    let rerollCost: Int?

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            HStack(spacing: 5) {
                Text("+1")
                    .font(DarkFantasyTheme.numeral)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                FocusCrystal(lit: true, width: 9)
                Text("every round")
            }
            if let rerollCost {
                Text("or")
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                HStack(spacing: 4) {
                    Text("Reroll")
                    ForEach(0..<max(0, rerollCost), id: \.self) { _ in FocusCrystal(lit: true, width: 9) }
                }
                .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
        .font(DarkFantasyTheme.diceRibbon)
        .foregroundStyle(DarkFantasyTheme.textPrimary)
        .lineLimit(1)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Focus grows by 1 every round." + (rerollCost.map { " A reroll takes \($0)." } ?? "")))
    }
}

/// A refusal's shake: sideways, dying out. Still with Reduce Motion.
private struct FocusShake: ViewModifier {
    let trigger: Int
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var kick = 0

    func body(content: Content) -> some View {
        content
            .keyframeAnimator(initialValue: CGFloat.zero, trigger: kick) { view, dx in
                view.offset(x: dx)
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(-7, duration: 0.05)
                    CubicKeyframe(7, duration: 0.07)
                    CubicKeyframe(-5, duration: 0.07)
                    CubicKeyframe(4, duration: 0.07)
                    CubicKeyframe(-2, duration: 0.06)
                    CubicKeyframe(0, duration: 0.06)
                }
            }
            // Also on appearing with a refusal (the price tag); 0 = nothing to shake for.
            .onChange(of: trigger, initial: true) { old, new in
                guard new > 0, !reduceMotion, old != new || kick == 0 else { return }
                kick += 1
            }
    }
}

private extension View {
    func focusShake(_ trigger: Int) -> some View { modifier(FocusShake(trigger: trigger)) }
}
