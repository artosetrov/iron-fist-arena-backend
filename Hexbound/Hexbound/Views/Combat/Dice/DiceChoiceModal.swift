//
//  DiceChoiceModal.swift
//  Hexbound
//
//  The round's choice: once the dice lie on the table this opens over them, one
//  lane per blow. Rebuilt 2026-12-25 (Art: "my dice always on one side, the
//  enemy's on the other"; canvas "Твоё слева, его справа"): YOUR die is always on
//  the left, THEIRS on the right, on top your strike, below your guard. Between
//  them one fighter in two halves, yours and theirs. Swords or a shield behind a
//  die say what it does, paint shows where it goes (red strikes, blue guards, a
//  zone in two colours is a block), chalk rings what can be tapped.
//  A tap on a body part moves your die there (4 Focus, paid on FIGHT); Reroll
//  throws it again (2 Focus, at once). One change a round, the server's rule.
//  What can't be pressed isn't shown; with nothing to press at all the window
//  stays closed (`vm.offersChoice`).
//
//  Every number is the server's (`preview`, `face_preview`): the client never
//  re-derives the rules. Pieces: `RoundChoiceArt.swift`, `RoundGoblin.swift`.
//

import SwiftUI

struct DiceChoiceModal: View {
    @Bindable var vm: DiceBattleViewModel

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The dice have flown in from the table: the signs, the paint and the chalk come out.
    @State private var landed = false
    /// Which of the lanes' pieces are there already. What is not seen until the dice have landed is built
    /// while they fly, a piece a frame: all at once with the rest, it held the first frame of their flight.
    @State private var built = 0

    // Explicit init — the `@State private` var would make the memberwise one private.
    init(vm: DiceBattleViewModel) { _vm = Bindable(wrappedValue: vm) }

    private static let gap: CGFloat = 6
    private static let namesHeight: CGFloat = 26
    private static let footerHeight: CGFloat = 44
    private static let maxWidth: CGFloat = 440

    var body: some View {
        #if DEBUG
        let _ = BodyCount.add("choice")
        #endif
        GeometryReader { geo in
            let bare = geo.size.height - Self.footerHeight - 2 * Self.gap
            // A small phone gives the names' row to the lanes.
            let isNamed = (bare - Self.namesHeight - Self.gap) / 2 >= ChoiceLane.namedHeight
            let room = (isNamed ? bare - Self.namesHeight - Self.gap : bare) / 2
            let lane = max(ChoiceLane.minHeight, min(ChoiceLane.maxHeight, room))
            let width = min(Self.maxWidth, geo.size.width)
            ScrollView(showsIndicators: false) {
                VStack(spacing: Self.gap) {
                    if isNamed { names }
                    ChoiceLane(vm: vm, kind: .attack, size: CGSize(width: width, height: lane), landed: landed, built: built)
                        .guideAnchor(GuideAnchorID.battleStrikeLane)
                    ChoiceLane(vm: vm, kind: .guardDie, size: CGSize(width: width, height: lane), landed: landed, built: built - 1)
                        .guideAnchor(GuideAnchorID.battleGuardLane)
                    footer
                }
                .frame(width: width)
                .overlayPreferenceValue(ChoiceDieKey.self) { places in
                    GeometryReader { proxy in
                        ForEach(places.keys.sorted { $0.order < $1.order }, id: \.self) { slot in
                            if let place = places[slot] {
                                ChoiceDie(vm: vm, slot: slot, target: proxy[place],
                                          from: start(of: slot, in: proxy))
                            }
                        }
                    }
                }
                .frame(maxWidth: .infinity, minHeight: geo.size.height)
            }
            .scrollBounceBehavior(.basedOnSize)
            // The dice fly in from under the window's edge.
            .scrollClipDisabled(room >= ChoiceLane.minHeight)
            .overlay {
                if let seconds = vm.countdown { RoundCountdown(seconds: seconds) }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text("Choose where you strike and what you guard"))
        .task { await land() }
        .task {
            // The upper lane's three pieces, the lower lane's a frame behind them.
            while built < 4, !Task.isCancelled {
                try? await Task.sleep(for: .milliseconds(16))
                built += 1
            }
        }
    }

    /// Where the die lies on the table now, in the dice layer's own coordinates.
    private func start(of slot: DiceBattleViewModel.Slot, in proxy: GeometryProxy) -> CGRect? {
        guard !reduceMotion, let frame = vm.table?.dieFrame(slot) else { return nil }
        let origin = proxy.frame(in: .global).origin
        return frame.offsetBy(dx: -origin.x, dy: -origin.y)
    }

    private func land() async {
        if !reduceMotion, vm.table?.dieFrame(.pa) != nil {
            try? await Task.sleep(for: .seconds(MotionConstants.choiceFlight + MotionConstants.choiceFlightStagger))
            if Task.isCancelled { return }
            SFXManager.shared.play(.diceHit, level: 0.6)
        }
        withAnimation(.easeOut(duration: MotionConstants.fast)) { landed = true }
    }

    // MARK: - Whose side is whose

    private var names: some View {
        HStack {
            Text(tr("You", "Ты"))
                .foregroundStyle(DarkFantasyTheme.diceSheetSafeText)
            Spacer(minLength: LayoutConstants.spaceLG)
            // Their name is over their bar; here the round's ribbon leaves room for a word.
            Text(tr("Enemy", "Враг"))
                .foregroundStyle(DarkFantasyTheme.diceSheetHitText)
        }
        .font(DarkFantasyTheme.cardTitle)
        .lineLimit(1)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2, y: 1)
        .padding(.horizontal, LayoutConstants.spaceLG)
        .frame(height: Self.namesHeight)
        .accessibilityHidden(true)
    }

    // MARK: - Focus, the potion, your HP

    private var spending: Int { vm.pick == nil ? 0 : vm.setFaceCost }

    private var footer: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Focus", "Фокус"))
                .font(DarkFantasyTheme.diceRibbon)
                .foregroundStyle(DarkFantasyTheme.gold)
                .accessibilityHidden(true)
            FocusPipsView(focus: vm.playerFocus, max: vm.focusMax, spending: spending,
                          refusedCost: vm.focusRefusal?.cost ?? 0, refusals: vm.focusRefusals)
            Spacer(minLength: 0)
            if vm.focusRefusal != nil, vm.focusPotion == nil {
                FocusWaysOut(rerollCost: vm.focusRefusal?.face != nil && vm.playerFocus >= vm.rerollCost ? vm.rerollCost : nil)
                    .transition(.opacity)
            } else if let news {
                Text(news)
                    .font(DarkFantasyTheme.diceRibbon)
                    .foregroundStyle(vm.choiceNote != nil ? DarkFantasyTheme.diceSheetNeed : DarkFantasyTheme.goldBright)
                    .lineLimit(2)
                    .minimumScaleFactor(0.75)
                    .multilineTextAlignment(.trailing)
                    .transition(.opacity)
            } else {
                HStack(spacing: LayoutConstants.spaceSM) {
                    if let potion = vm.focusPotion { potionButton(potion) }
                    health
                }
                .transition(.opacity)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceXS)
        .frame(height: Self.footerHeight)
        .animation(.easeOut(duration: MotionConstants.instant), value: vm.focusRefusal != nil)
        .animation(.easeOut(duration: MotionConstants.instant), value: news)
    }

    private var health: some View {
        HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS) {
            if vm.focusPotion == nil {
                Text(tr("Your HP", "Твоё здоровье"))
                    .font(DarkFantasyTheme.diceRibbon)
                    .foregroundStyle(DarkFantasyTheme.gold)
            }
            Text("\(vm.playerHp) / \(vm.playerMaxHp)")
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .foregroundStyle(DarkFantasyTheme.textPrimary)
            // A mage's Arcane Ward against a monster: what it still absorbs.
            if ward > 0 {
                Text(tr("+\(ward) Ward", "+\(ward) оберег"))
                    .font(DarkFantasyTheme.diceRibbon)
                    .monospacedDigit()
                    .foregroundStyle(DarkFantasyTheme.info)
            }
        }
        .lineLimit(1)
        .fixedSize()
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(ward > 0
            ? tr("Your health \(vm.playerHp) of \(vm.playerMaxHp), ward \(ward)", "Твоё здоровье \(vm.playerHp) из \(vm.playerMaxHp), оберег \(ward)")
            : tr("Your health \(vm.playerHp) of \(vm.playerMaxHp)", "Твоё здоровье \(vm.playerHp) из \(vm.playerMaxHp)")))
    }

    private var ward: Int { vm.match?.p.ward ?? 0 }

    /// The few things the picture can't say: a refusal, the omen, what the rune on
    /// the picked face does. It takes the health's place while it is up.
    private var news: String? {
        if let note = vm.choiceNote { return note }
        if let pick = vm.pick, let rune = vm.rune(vm.playerRuneKey(pick.kind, face: pick.face)) {
            return "\(rune.name): \(rune.desc)"
        }
        if vm.match?.omen == true { return tr("Omen: all crit, no blocks", "Знамение: все удары криты, блоков нет") }
        return nil
    }

    /// The Focus potion of a dungeon boss fight, its price on the plate. It lights
    /// up when a tap was short of Focus.
    private func potionButton(_ potion: DiceFocusPotion) -> some View {
        let full = vm.playerFocus >= vm.focusMax
        return Button { vm.askPotion() } label: {
            HStack(spacing: LayoutConstants.spaceXS) {
                DuelArt.image("focus-potion")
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
        .accessibilityLabel(Text("Focus potion, fills your Focus, \(potion.price) gold" + (vm.canPayPotion ? "" : tr(", not enough gold", ", не хватает золота"))))
    }
}

// MARK: - The dice of the window

/// Where each die of the window goes. The lanes leave the room, the dice are drawn
/// over both of them, so they can cross the window on their way in.
private struct ChoiceDieKey: PreferenceKey {
    static let defaultValue: [DiceBattleViewModel.Slot: Anchor<CGRect>] = [:]
    static func reduce(value: inout [DiceBattleViewModel.Slot: Anchor<CGRect>],
                       nextValue: () -> [DiceBattleViewModel.Slot: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, new in new }
    }
}

private extension DiceBattleViewModel.Slot {
    /// Drawing order; the lower lane's dice fly over the upper one's.
    var order: Int {
        switch self {
        case .od: return 0
        case .pa: return 1
        case .oa2: return 2
        case .oa: return 3
        case .pd: return 4
        }
    }
    var isYours: Bool { self == .pa || self == .pd }
    var isGuard: Bool { self == .pd || self == .od }
    /// The upper lane's dice leave the table first.
    var isUpperLane: Bool { self == .pa || self == .od }
}

/// One die: flies from the table to its place, turning once; a broken guard die
/// comes with the goblin on it and does not turn.
private struct ChoiceDie: View {
    @Bindable var vm: DiceBattleViewModel
    let slot: DiceBattleViewModel.Slot
    let target: CGRect

    /// Where it lay when the window opened (the table hides its dice later on);
    /// nil = nothing to fly from: the 2D lanes, Reduce Motion.
    @State private var from: CGRect?
    @State private var across: CGFloat = 0
    @State private var down: CGFloat = 0
    @State private var isFlying = true

    init(vm: DiceBattleViewModel, slot: DiceBattleViewModel.Slot, target: CGRect, from: CGRect?) {
        _vm = Bindable(wrappedValue: vm)
        self.slot = slot
        self.target = target
        _from = State(initialValue: from)
    }

    private var isBroken: Bool { slot == .pd ? vm.match?.p.opened == true : slot == .od && vm.match?.o.opened == true }
    private var isDead: Bool {
        if isBroken { return true }
        guard !slot.isGuard else { return false }
        return (slot.isYours ? vm.match?.p.stunned : vm.match?.o.stunned) ?? false
    }

    private var face: Int {
        switch slot {
        case .pa: return vm.chosenFace(.attack)
        case .pd: return vm.chosenFace(.guardDie)
        default: return vm.face(slot) ?? 0
        }
    }

    var body: some View {
        let start = from ?? target
        let size = target.width
        Group {
            if isBroken {
                RoundGoblinDie(size: size, mirrored: !slot.isYours, kicking: isFlying && from != nil) { die(size) }
            } else {
                die(size)
                    .rotationEffect(.degrees(from == nil ? 0 : 360 * Double(down)))
                    .allowsHitTesting(false)
            }
        }
        .scaleEffect(size > 0 ? start.width / size + (1 - start.width / size) * down : 1)
        .position(x: start.midX + (target.midX - start.midX) * across,
                  y: start.midY + (target.midY - start.midY) * down)
        .onAppear(perform: fly)
        .task {
            guard from != nil else { return }
            try? await Task.sleep(for: .seconds(MotionConstants.choiceFlight + delay))
            if !Task.isCancelled { isFlying = false }
        }
    }

    private var delay: Double { slot.isUpperLane ? 0 : MotionConstants.choiceFlightStagger }

    /// Two curves, one per axis: the path bends.
    private func fly() {
        guard from != nil else {
            across = 1
            down = 1
            isFlying = false
            return
        }
        withAnimation(.timingCurve(0.3, 0, 0.4, 1, duration: MotionConstants.choiceFlight).delay(delay)) { across = 1 }
        withAnimation(.timingCurve(0.6, 0, 0.2, 1, duration: MotionConstants.choiceFlight).delay(delay)) { down = 1 }
    }

    private func die(_ size: CGFloat) -> some View {
        DiceDieView(kind: slot.isGuard ? .guardDie : .attack, face: face,
                    runeAsset: vm.faceRunes(slot)[safe: face] ?? nil,
                    size: size, tumbling: vm.tumbling.contains(slot),
                    faceRunes: vm.faceRunes(slot), look: vm.diceLook(slot))
            .saturation(isDead ? 0 : 1)
            .brightness(isDead ? -0.18 : 0)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 2)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(spoken))
    }

    private var spoken: String {
        let zone = DiceZone.of(face: face).label.lowercased()
        if isBroken { return slot.isYours ? tr("Your guard is broken", "Твоя защита сломана") : tr("Their guard is broken", "Его защита сломана") }
        if slot.isGuard { return (slot.isYours ? tr("You guard ", "Твоя защита: ") : tr("They guard ", "Его защита: ")) + zone }
        if isDead { return slot.isYours ? tr("You are stunned", "Ты в оглушении") : tr("They are stunned", "Соперник оглушён") }
        return (slot.isYours ? tr("You strike ", "Твой удар: ") : tr("They strike ", "Его удар: ")) + zone
    }
}

// MARK: - A lane: one blow, or the enraged boss's two

private struct ChoiceLane: View {
    @Bindable var vm: DiceBattleViewModel
    /// Which of your dice this lane is about: the attack die strikes them, the
    /// guard die takes their blow.
    let kind: DiceKind
    let size: CGSize
    let landed: Bool
    /// Of its signs, its verdicts and its button, in this order.
    let built: Int

    static let minHeight: CGFloat = 164
    /// Shorter than this, the lanes take the names' row too.
    static let namedHeight: CGFloat = 191
    static let maxHeight: CGFloat = 252
    private static let pad: CGFloat = 8
    private static let plateHeight: CGFloat = 40
    private static let buttonHeight: CGFloat = LayoutConstants.buttonHeightSM
    private static let gap: CGFloat = 4

    private var mine: Bool { kind == .attack }
    private var lock: DiceBattleViewModel.ChoiceLock? { vm.choiceLock(kind) }

    /// The Focus this lane's last tap was short of.
    private var refusal: DiceBattleViewModel.FocusRefusal? {
        vm.focusRefusal?.kind == kind ? vm.focusRefusal : nil
    }

    // MARK: Measures

    /// Room over the verdict, and its scale against the canvas (190 pt).
    private var stage: CGFloat { size.height - 2 * Self.pad - Self.plateHeight - Self.gap }
    private var k: CGFloat { stage / 190 }
    private var inner: CGFloat { size.width - 2 * Self.pad }
    /// The dice's distance from the seam between the two halves.
    private var side: CGFloat { min(134, max(108, inner / 2 - 52)) }
    private var yourX: CGFloat { inner / 2 - side }
    private var theirX: CGFloat { inner / 2 + side }
    private var dieY: CGFloat { 68 * k }

    // MARK: What lands where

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
    private var blows: [ChoiceBody.Blow] {
        guard !strikerStunned else { return [] }
        var list = [ChoiceBody.Blow(id: 0, zone: DiceZone.of(face: strikeFace), stopped: verdict.isStopped, crit: verdict.isCrit)]
        if let secondFace, let second = secondVerdict {
            list.append(ChoiceBody.Blow(id: 1, zone: DiceZone.of(face: secondFace), stopped: second.isStopped, crit: second.isCrit))
        }
        return list
    }

    var body: some View {
        VStack(spacing: Self.gap) {
            ZStack {
                if built > 0 { signs }
                ChoiceBody(
                    size: CGSize(width: inner, height: stage),
                    yours: RoundFighterLook(profile: vm.attackerProfile, isMonster: false),
                    theirs: RoundFighterLook(profile: vm.defenderProfile, isMonster: vm.fightsMonster),
                    youStrike: mine,
                    blows: blows,
                    guardZone: guardUp ? DiceZone.of(face: guardFace) : nil,
                    cells: cells,
                    landed: landed,
                    locked: lock != nil,
                    refusal: refusal,
                    focus: vm.playerFocus,
                    onTap: { vm.choose(kind, face: $0) }
                )
                dice
                if built > 2 {
                    action
                        .position(x: yourX, y: stage - Self.buttonHeight / 2)
                        .opacity(landed ? 1 : 0)
                }
            }
            .frame(width: inner, height: stage)
            Group {
                if built > 1 { verdicts } else { Color.clear.frame(height: Self.plateHeight) }
            }
            .opacity(landed ? 1 : 0)
        }
        .padding(Self.pad)
        .frame(width: size.width, height: size.height)
        .background(ForgedPanel(small: true))
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 6, y: 3)
    }

    // MARK: The body's tappable parts

    /// One cell per zone; two when the zone's two faces carry different runes.
    private var cells: [ChoiceBody.Cell] {
        let slot: DiceBattleViewModel.Slot = mine ? .pa : .pd
        let rolled = vm.face(slot) ?? 0
        let chosen = vm.chosenFace(kind)
        let runes = vm.faceRunes(slot)
        return DiceZone.allCases.enumerated().flatMap { index, zone -> [ChoiceBody.Cell] in
            let pair = [index * 2, index * 2 + 1]
            let same = vm.playerRuneKey(kind, face: pair[0]) == vm.playerRuneKey(kind, face: pair[1])
            let faces = same ? [pair.contains(rolled) ? rolled : pair[0]] : pair
            return faces.enumerated().map { place, face in
                let twin = same && DiceZone.of(face: chosen) == zone
                let isChosen = twin || chosen == face
                let isFree = vm.isRolled(kind, face: face)
                return ChoiceBody.Cell(
                    face: face, zone: zone, place: place, count: faces.count,
                    rune: runes[safe: face] ?? nil,
                    isChosen: isChosen,
                    price: isFree ? 0 : vm.setFaceCost,
                    isOpen: lock == nil && !isChosen && (isFree || vm.playerFocus >= vm.setFaceCost),
                    label: spoken(face, zone: zone)
                )
            }
        }
    }

    private func spoken(_ face: Int, zone: DiceZone) -> String {
        var line = (mine ? tr("Strike ", "Удар: ") : tr("Guard ", "Защита: ")) + zone.label.lowercased()
        if let rune = vm.rune(vm.playerRuneKey(kind, face: face)) { line += tr(", rune \(rune.name)", ", руна \(rune.name.tr)") }
        return line + (vm.isRolled(kind, face: face) ? tr(", rolled, free", ", выпало, бесплатно") : tr(", \(vm.setFaceCost) Focus", ", фокус: \(vm.setFaceCost)"))
    }

    // MARK: The dice and what lies behind them

    /// The dice themselves are drawn over both lanes (`ChoiceDie`); this is their room.
    @ViewBuilder
    private var dice: some View {
        let yours: CGFloat = 84 * k, theirs: CGFloat = 64 * k
        place(mine ? .pa : .pd, yours)
            .position(x: yourX, y: dieY)
        if secondFace == nil {
            place(mine ? .od : .oa, theirs)
                .position(x: theirX, y: dieY)
        } else {
            place(.oa, theirs * 0.86)
                .position(x: theirX - 14 * k, y: dieY - 10 * k)
            place(.oa2, theirs * 0.66)
                .position(x: theirX + 27 * k, y: dieY + 34 * k)
        }
    }

    private func place(_ slot: DiceBattleViewModel.Slot, _ edge: CGFloat) -> some View {
        Color.clear
            .frame(width: edge, height: edge)
            .anchorPreference(key: ChoiceDieKey.self, value: .bounds) { [slot: $0] }
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var signs: some View {
        let yours: RoundSign.Kind = mine ? .strike : guardUp ? .guardUp : .guardBroken
        let theirs: RoundSign.Kind = !mine ? .strike : guardUp ? .guardUp : .guardBroken
        sign(yours, height: 140, dead: mine && strikerStunned)
            .position(x: yourX, y: dieY + (yours == .strike ? 0 : 4 * k))
        sign(theirs, height: 109, dead: !mine && strikerStunned)
            .position(x: theirX, y: dieY + (theirs == .strike ? 0 : 3 * k))
    }

    private func sign(_ kind: RoundSign.Kind, height: CGFloat, dead: Bool) -> some View {
        RoundSign(kind: kind, height: height * k, dead: dead)
            .offset(y: landed ? 0 : -10)
            .opacity(landed ? 1 : 0)
    }

    /// Reroll with its price in crystals. Nothing to press: nothing here, except
    /// a word where the picture alone would not say why.
    @ViewBuilder
    private var action: some View {
        if let word = lock.flatMap(Self.reason) {
            ForgedTag(text: word, ink: DarkFantasyTheme.diceSheetNeed)
        } else if lock == nil, vm.playerFocus >= vm.rerollCost {
            // Refused another zone: this is what the Focus still buys, so it lights up.
            let offered = refusal?.face != nil
            Button { vm.reroll(kind) } label: {
                HStack(spacing: 3) {
                    Text(tr("Reroll", "Перебросить"))
                    ForEach(0..<max(0, vm.rerollCost), id: \.self) { _ in
                        FocusCrystal(lit: true, width: 8)
                    }
                }
            }
            .buttonStyle(.compactOutline(color: DarkFantasyTheme.gold))
            .fixedSize()
            .shadow(color: DarkFantasyTheme.goldBright.opacity(offered ? 0.9 : 0), radius: 9)
            .animation(.easeOut(duration: MotionConstants.fast), value: refusal)
            // The plate stays 36 pt; the tap area reaches the 48 pt floor.
            .contentShape(Rectangle().inset(by: -6))
            .accessibilityLabel(Text("Reroll your \(mine ? "attack" : "guard") die, \(vm.rerollCost) Focus"))
            .guideAnchor(mine ? nil : GuideAnchorID.battleReroll)
        }
    }

    /// A broken guard has its split shield and its goblin, a made change is on the
    /// die: they need no word.
    private static func reason(_ lock: DiceBattleViewModel.ChoiceLock) -> String? {
        switch lock {
        case .frozen: return tr("Frozen", "Заморожен")
        case .flooded: return tr("Flooded", "Залит")
        case .stunned: return tr("You’re stunned", "Ты в оглушении")
        case .noStrike: return tr("They’re stunned", "Он оглушён")
        case .guardBroken, .acted: return nil
        }
    }

    // MARK: The verdict

    private var verdicts: some View {
        HStack(spacing: Self.gap) {
            LaneVerdictPlate(verdict: verdict, zone: secondVerdict == nil ? nil : DiceZone.of(face: strikeFace),
                             isFirst: vm.match != nil && vm.playerStrikesFirst == mine)
            if let secondFace, let second = secondVerdict {
                LaneVerdictPlate(verdict: second, zone: DiceZone.of(face: secondFace), isFirst: false)
            }
        }
        .frame(height: Self.plateHeight)
        .animation(.easeOut(duration: MotionConstants.instant), value: verdict)
    }
}

// MARK: - The body

/// The fighter in two halves, yours on the left. A blow crosses the seam from the
/// striker's half into the other one, where the wound or the shield is. The paint
/// lies under the figure, the chalk round what can be tapped.
private struct ChoiceBody: View {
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
        /// Focus; 0 = the rolled zone, free to go back to.
        let price: Int
        /// It can be tapped and paid for.
        let isOpen: Bool
        let label: String
        var id: Int { face }
    }

    let size: CGSize
    let yours: RoundFighterLook
    let theirs: RoundFighterLook
    /// The blow goes left to right; otherwise it comes at you.
    let youStrike: Bool
    let blows: [Blow]
    /// nil = the guard is broken.
    let guardZone: DiceZone?
    let cells: [Cell]
    let landed: Bool
    let locked: Bool
    let refusal: DiceBattleViewModel.FocusRefusal?
    let focus: Int
    let onTap: (Int) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var k: CGFloat { size.height / 190 }
    private var seam: CGFloat { size.width / 2 }
    /// +1: towards the one who is struck.
    private var way: CGFloat { youStrike ? 1 : -1 }
    /// Half the width a finger and a chalk ring get.
    private var reach: CGFloat { 68 * k }

    var body: some View {
        ZStack(alignment: .topLeading) {
            if landed {
                paint
                ForEach(cells.filter { $0.isOpen || $0.face == refusal?.face }) { cell in
                    let box = frame(cell)
                    RoundChalk(burning: refusal?.face == cell.face)
                        .frame(width: box.width, height: box.height + 2)
                        .position(x: box.midX, y: box.midY)
                }
            }
            figure.allowsHitTesting(false)
            if landed { marks.allowsHitTesting(false) }
            ForEach(cells) { cell in cellButton(cell) }
            if let refusal, cells.contains(where: { $0.face == refusal.face }) {
                price(refusal)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.instant), value: refusal)
        .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.instant), value: blows)
        .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.instant), value: guardZone)
    }

    // MARK: Paint

    private var strikeZones: Set<DiceZone> { Set(blows.map(\.zone)) }

    private var paint: some View {
        ForEach(DiceZone.allCases, id: \.self) { zone in
            let struck = strikeZones.contains(zone), covered = guardZone == zone
            if struck { stroke(zone, strikes: true, fromLeft: youStrike, half: covered) }
            if covered { stroke(zone, strikes: false, fromLeft: !youStrike, half: struck) }
        }
    }

    private func stroke(_ zone: DiceZone, strikes: Bool, fromLeft: Bool, half: Bool) -> some View {
        let band = RoundZone.band(zone)
        let height = size.height * band.height + 10 * k
        return RoundStroke(strikes: strikes, fromLeft: fromLeft, half: half,
                           size: CGSize(width: 194 * k, height: height))
            .position(x: seam, y: size.height * (band.top + band.height / 2))
    }

    // MARK: The two halves

    private var figure: some View {
        HStack(spacing: 0) {
            half(yours, left: true)
            half(theirs, left: false)
        }
        .overlay {
            Rectangle()
                .fill(DarkFantasyTheme.gold.opacity(0.5))
                .frame(width: 1.5)
        }
        .position(x: seam, y: size.height / 2)
        .accessibilityHidden(true)
    }

    private func half(_ look: RoundFighterLook, left: Bool) -> some View {
        let isTarget = left != youStrike
        return RoundFighterHalf(
            look: look, left: left, height: size.height, lit: isTarget,
            struck: isTarget && landed ? Set(blows.filter { !$0.stopped }.map(\.zone)) : [],
            guarded: isTarget && landed ? guardZone : nil
        )
    }

    // MARK: Cells

    private func frame(_ cell: Cell) -> CGRect {
        let band = RoundZone.band(cell.zone)
        let width = 2 * reach / CGFloat(max(1, cell.count))
        return CGRect(x: seam - reach + width * CGFloat(cell.place), y: size.height * band.top,
                      width: width, height: size.height * band.height)
    }

    /// Not enough Focus: the price hangs on the zone, the crystals you have lit,
    /// the ones you lack burning in their sockets.
    private func price(_ refusal: DiceBattleViewModel.FocusRefusal) -> some View {
        let zone = DiceZone.of(face: refusal.face ?? 0)
        let band = RoundZone.band(zone)
        return FocusPriceTag(cost: refusal.cost, focus: focus, refusals: refusal.id)
            .focusShake(refusal.id)
            .position(x: seam, y: max(FocusPriceTag.height / 2, size.height * (band.top + band.height / 2)))
            .allowsHitTesting(false)
            .accessibilityHidden(true)
            .transition(.opacity)
    }

    private func cellButton(_ cell: Cell) -> some View {
        let box = frame(cell)
        return Button { onTap(cell.face) } label: {
            Color.clear
                .contentShape(Rectangle())
                .overlay(alignment: youStrike ? .topLeading : .topTrailing) {
                    if landed, cell.isOpen, refusal == nil { tag(cell) }
                }
                // The rune this choice would show, on the cell's outer foot.
                .overlay(alignment: cell.count == 2 && cell.place == 0 ? .bottomLeading : .bottomTrailing) {
                    if let rune = cell.rune {
                        DuelArt.image(rune)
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

    @ViewBuilder
    private func tag(_ cell: Cell) -> some View {
        HStack(spacing: 3) {
            Text(cell.price == 0 ? tr("Free", "Бесплатно") : "\(cell.price)")
                .font(DarkFantasyTheme.diceRibbon)
                .foregroundStyle(DarkFantasyTheme.diceLetterBone)
            if cell.price > 0 { FocusCrystal(lit: true, width: 8) }
        }
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 2)
        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
        .padding(.horizontal, 7)
        .padding(.top, 3)
        .fixedSize()
    }

    // MARK: Slash, arrow, shield

    /// The shield meets a blow: it moves in front of the body.
    private var shieldHolds: Bool { blows.contains { $0.stopped && $0.zone == guardZone } }

    private var marks: some View {
        ZStack(alignment: .topLeading) {
            ForEach(blows) { blow in
                if !blow.stopped {
                    DuelArt.image("dice-zone-slash")
                        .resizable().scaledToFit()
                        .frame(width: (blow.crit ? 68 : 56) * k)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 2)
                        .position(x: seam + way * 28 * k, y: size.height * RoundZone.mid(blow.zone))
                }
            }
            if let guardZone {
                let edge = (shieldHolds ? 52 : 36) * k
                DuelArt.image("duel-shield")
                    .resizable().scaledToFit()
                    .frame(width: edge, height: edge)
                    .shadow(color: DarkFantasyTheme.diceSheetGuardGlow.opacity(0.85), radius: 6)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 2)
                    .position(x: seam + way * (shieldHolds ? 26 : 55) * k, y: size.height * RoundZone.mid(guardZone))
            }
            ForEach(blows) { blow in
                let edge = (blow.id == 0 ? 46 : 38) * k
                DuelArt.image("ui-arrow-right")
                    .resizable().scaledToFit()
                    .frame(width: edge, height: edge)
                    .scaleEffect(x: way)
                    .brightness(0.22)
                    .shadow(color: DarkFantasyTheme.diceSheetAttack, radius: 5)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 2)
                    .position(x: seam - way * 23 * k, y: size.height * RoundZone.mid(blow.zone) + stagger(blow))
            }
        }
        .frame(width: size.width, height: size.height, alignment: .topLeading)
        .accessibilityHidden(true)
    }

    /// Two blows at one zone come in one under the other.
    private func stagger(_ blow: Blow) -> CGFloat {
        guard blows.count == 2, blows[0].zone == blows[1].zone else { return 0 }
        return (blow.id == 0 ? -1 : 1) * size.height * 0.09 + (blow.zone == .head ? size.height * 0.05 : 0)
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
    /// "40% miss", "breaks guard".
    var detail: String? = nil
    /// Blocked, missed or never struck.
    var isStopped = false
    var isCrit = false

    static func make(_ p: DiceStrikePreview?, mine: Bool, strikerStunned: Bool) -> LaneVerdict {
        if strikerStunned {
            return LaneVerdict(family: mine ? .smoke : .cobalt, label: mine ? tr("No strike", "Без удара") : tr("They can’t strike", "Он не бьёт"), isStopped: true)
        }
        // An older server: the zones are on the body, the number isn't known.
        guard let p else { return LaneVerdict(family: .smoke, label: mine ? tr("Strike", "Удар") : tr("Incoming", "Летит в тебя")) }
        if p.out == "blocked" {
            return LaneVerdict(family: mine ? .iron : .cobalt, label: mine ? tr("They block", "Он блокирует") : tr("You block", "Твой блок"), isStopped: true)
        }
        if p.out == "miss" {
            return LaneVerdict(family: mine ? .smoke : .cobalt, label: mine ? tr("You miss", "Ты мажешь") : tr("They miss", "Он мажет"), isStopped: true)
        }
        let crit = p.out == "crit"
        let label: String
        if !mine {
            label = tr("You take", "Получишь")
        } else if crit {
            label = tr("Crit", "Крит")
        } else {
            label = p.out == "pierce" ? tr("Pierce", "Пробой") : tr("You hit", "Твой удар")
        }
        var notes: [String] = []
        if p.missChance > 0 { notes.append(tr("\(Int((p.missChance * 100).rounded()))% miss", "\(Int((p.missChance * 100).rounded()))% промах")) }
        if p.opens { notes.append(tr("breaks guard", "ломает защиту")) }
        return LaneVerdict(family: mine ? (crit ? .ember : .gold) : .crimson, label: label, value: "~\(p.expected)",
                            detail: notes.isEmpty ? nil : notes.joined(separator: " · "), isCrit: crit)
    }
}

private struct LaneVerdictPlate: View {
    let verdict: LaneVerdict
    /// Named when the lane holds two blows: which one this plate is about.
    let zone: DiceZone?
    /// This blow of the round lands first.
    let isFirst: Bool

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
        .padding(.leading, isFirst && !tight ? 62 : 14)
        .padding(.trailing, 14)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(ForgedPlate(family: verdict.family))
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 3, y: 2)
        .overlay(alignment: .leading) { first }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(spoken))
    }

    /// Two plates share the row: "Block" says it, the metal says whose.
    private var label: String {
        guard tight else { return verdict.label.uppercased() }
        return verdict.value != nil ? tr("TAKE", "ПОЛУЧИШЬ") : verdict.isStopped ? tr("BLOCKED", "БЛОК") : verdict.label.uppercased()
    }

    /// Said on the first blow only; the other is second without a word.
    @ViewBuilder
    private var first: some View {
        if isFirst, !tight {
            Text(tr("FIRST", "ПЕРВЫМ"))
                .font(DarkFantasyTheme.diceRibbon)
                .tracking(0.4)
                .foregroundStyle(verdict.family.ink)
                .shadow(color: verdict.family.inkShadow, radius: 0, y: 1)
                .padding(.leading, 14)
        }
    }

    private var spoken: String {
        [zone?.label, verdict.label, verdict.value?.replacingOccurrences(of: "~", with: "about "), verdict.detail,
         isFirst ? tr("lands first", "бьёт первым") : tr("lands second", "бьёт вторым")]
            .compactMap { $0 }.joined(separator: ", ")
    }
}

// MARK: - Focus crystals

/// One Focus crystal, lit or empty.
struct FocusCrystal: View {
    let lit: Bool
    let width: CGFloat

    var body: some View {
        DuelArt.image(lit ? "focus-crystal" : "focus-crystal-empty")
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
    /// Bumped when a crystal is won and every socket is taken: the row flares.
    var brims: Int = 0

    static let height: CGFloat = 26

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dim = false
    /// Crystals sitting in their sockets; behind `focus` while the new ones fall.
    @State private var seated: Int
    /// The ones on their way, socket → how long each waits before it drops.
    @State private var falling: [Int: Double] = [:]

    // Explicit init — the `@State private` var would make the memberwise one private.
    init(focus: Int, max: Int, spending: Int = 0, width: CGFloat = 11,
         refusedCost: Int = 0, refusals: Int = 0, brims: Int = 0) {
        self.focus = focus
        self.max = max
        self.spending = spending
        self.width = width
        self.refusedCost = refusedCost
        self.refusals = refusals
        self.brims = brims
        _seated = State(initialValue: focus)
    }

    var body: some View {
        HStack(spacing: 5) {
            ForEach(0..<Swift.max(1, max), id: \.self) { i in
                let leaving = spending > 0 && i < focus && i >= focus - spending
                FocusCrystal(lit: i < seated, width: width)
                    .opacity(leaving ? (reduceMotion ? 0.5 : dim ? 0.25 : 1) : 1)
                    .overlay {
                        if let delay = falling[i] {
                            FallingCrystal(width: width, delay: delay) { seat(i) }
                        }
                    }
                    .overlay {
                        if i >= focus && i < refusedCost {
                            MissingCrystal(width: width, refusals: refusals)
                        }
                    }
            }
        }
        .frame(height: Self.height)
        .modifier(FocusBrim(trigger: brims))
        .focusShake(refusals)
        .onChange(of: focus) { _, now in settle(now) }
        .task(id: spending) { await blink() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Focus \(focus) of \(max)" + (spending > 0 ? ", \(spending) to spend" : "")))
    }

    /// Spent crystals go out where they sit; won ones fall into their sockets.
    private func settle(_ now: Int) {
        falling = falling.filter { $0.key < now }
        if now <= seated || reduceMotion {
            withAnimation(MotionConstants.snappy) { seated = now }
            falling = [:]
            return
        }
        // A second gain in the same breath: the first ones keep falling.
        let new = (seated..<now).filter { falling[$0] == nil }
        for (order, socket) in new.enumerated() {
            falling[socket] = Double(order) * MotionConstants.focusDropStagger
        }
    }

    /// Not animated: the lit crystal takes the fallen one's place on the same frame.
    private func seat(_ socket: Int) {
        guard falling.removeValue(forKey: socket) != nil else { return }
        seated = Swift.max(seated, socket + 1)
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

// MARK: - A crystal won (2026-12-29, Art: "it should fall into the Stance crystals, not
// fly out of the avatar, and lock in, so you see that it was added")

/// One new crystal: it drops out of the air over its socket, straightens as it knocks
/// into place, hops, throws sparks and glows out. Tells when it may be replaced by the
/// ordinary lit one.
private struct FallingCrystal: View {
    let width: CGFloat
    let delay: Double
    let onSeated: () -> Void

    private static let sparks = 8

    private struct Pose {
        var y: CGFloat = -64
        var tilt = -24.0
        var shown = 0.0
        var trail = 0.0
        var flash = 0.0
        /// 0…1, the sparks' way out.
        var burst = 0.0
    }

    @State private var dropped = false

    private var height: CGFloat { width * 84 / 37 }

    var body: some View {
        KeyframeAnimator(initialValue: Pose(), trigger: dropped) { pose in
            ZStack {
                Capsule()
                    .fill(LinearGradient(colors: [DarkFantasyTheme.goldBright.opacity(0), DarkFantasyTheme.goldBright],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: width * 0.55, height: 42)
                    .offset(y: pose.y - 21)
                    .opacity(pose.trail)
                sparks(pose.burst)
                FocusCrystal(lit: true, width: width)
                    .overlay {
                        DuelArt.image("focus-crystal")
                            .resizable()
                            .scaledToFit()
                            .brightness(0.7)
                            .opacity(pose.flash)
                    }
                    .shadow(color: DarkFantasyTheme.goldBright.opacity(pose.flash), radius: 9)
                    .rotationEffect(.degrees(pose.tilt))
                    .offset(y: pose.y)
                    .opacity(pose.shown)
            }
        } keyframes: { _ in
            let drop = MotionConstants.focusDrop, hop = MotionConstants.focusSettle, glow = MotionConstants.focusGlow
            let wait = max(0.001, delay)
            KeyframeTrack(\.y) {
                LinearKeyframe(-64, duration: wait)
                LinearKeyframe(0, duration: drop, timingCurve: .easeIn)
                LinearKeyframe(-7, duration: hop * 0.45, timingCurve: .easeOut)
                LinearKeyframe(0, duration: hop * 0.55, timingCurve: .easeIn)
                LinearKeyframe(0, duration: 1)
            }
            KeyframeTrack(\.tilt) {
                LinearKeyframe(-24, duration: wait)
                LinearKeyframe(8, duration: drop)
                LinearKeyframe(-4, duration: hop * 0.45)
                LinearKeyframe(0, duration: hop * 0.55)
                LinearKeyframe(0, duration: 1)
            }
            KeyframeTrack(\.shown) {
                LinearKeyframe(0, duration: wait)
                LinearKeyframe(1, duration: 0.06)
                LinearKeyframe(1, duration: 2)
            }
            KeyframeTrack(\.trail) {
                LinearKeyframe(0, duration: wait)
                LinearKeyframe(0.75, duration: drop * 0.6)
                LinearKeyframe(0.6, duration: drop * 0.4)
                LinearKeyframe(0, duration: 0.1)
                LinearKeyframe(0, duration: 2)
            }
            KeyframeTrack(\.flash) {
                LinearKeyframe(0, duration: wait + drop - 0.02)
                LinearKeyframe(1, duration: 0.04)
                LinearKeyframe(0, duration: glow, timingCurve: .easeOut)
                LinearKeyframe(0, duration: 1)
            }
            KeyframeTrack(\.burst) {
                LinearKeyframe(0, duration: wait + drop)
                LinearKeyframe(1, duration: glow * 0.8, timingCurve: .easeOut)
                LinearKeyframe(1, duration: 1)
            }
        }
        .frame(width: width, height: height)
        .allowsHitTesting(false)
        .onAppear { dropped = true }
        .task {
            try? await Task.sleep(for: .seconds(delay + MotionConstants.focusDrop + MotionConstants.focusGlow + 0.05))
            if !Task.isCancelled { onSeated() }
        }
    }

    /// Off the socket's foot, up and to the sides.
    private func sparks(_ way: Double) -> some View {
        ForEach(0..<Self.sparks, id: \.self) { i in
            let angle = Double.pi * (1.08 + 0.84 * Double(i) / Double(Self.sparks - 1))
            let reach = CGFloat(way) * (i.isMultiple(of: 2) ? 24 : 16)
            Circle()
                .fill(i.isMultiple(of: 3) ? DarkFantasyTheme.forgedGlowCore : DarkFantasyTheme.goldBright)
                .frame(width: 3, height: 3)
                .offset(x: CGFloat(Foundation.cos(angle)) * reach,
                        y: height * 0.4 + CGFloat(Foundation.sin(angle)) * reach)
                .opacity(way > 0 ? 1 - way : 0)
        }
    }
}

/// A crystal won with nowhere to go: the full row flares once.
private struct FocusBrim: ViewModifier {
    let trigger: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: trigger) { row, light in
            row
                .brightness(light * 0.45)
                .shadow(color: DarkFantasyTheme.goldBright.opacity(light), radius: 8)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(1, duration: MotionConstants.instant)
                LinearKeyframe(0, duration: MotionConstants.focusGlow, timingCurve: .easeOut)
            }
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
        DuelArt.image("focus-crystal")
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
                Text(tr("every round", "каждый раунд"))
            }
            if let rerollCost {
                Text(tr("or", "или"))
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                HStack(spacing: 4) {
                    Text(tr("Reroll", "Перебросить"))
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
