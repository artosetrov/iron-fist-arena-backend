//
//  LairDuelView.swift
//  Hexbound
//
//  The duel in a guardian's own room (`LairScene`), full screen: her bar on top,
//  the room with the dice lying in it, your health, Focus and FIGHT at the
//  bottom. There is no choice sheet: tap one of your dice and it is changed
//  where it lies. Everything it shows and asks comes from `DiceBattleViewModel`.
//

import SwiftUI

struct LairDuelView: View {
    @Bindable var vm: DiceBattleViewModel
    /// Metal could not draw the room: the duel goes to the table.
    let onUnavailable: () -> Void

    @State private var scene: LairScene?
    /// The die whose choices are open.
    @State private var changing: DiceKind?
    @State private var touching = false

    // Explicit init — the `@State private` vars would make the memberwise one private.
    init(vm: DiceBattleViewModel, onUnavailable: @escaping () -> Void) {
        _vm = Bindable(wrappedValue: vm)
        self.onUnavailable = onUnavailable
    }

    private static let healthRow: CGFloat = 44
    private static let lineHeight: CGFloat = 44

    var body: some View {
        GeometryReader { geo in
            let layout = Self.layout(geo)
            ZStack {
                DarkFantasyTheme.bgAbyss
                if let scene {
                    room(scene, layout: layout)
                    VStack(spacing: 0) {
                        bossRow
                            .padding(.top, geo.safeAreaInsets.top + LayoutConstants.spaceMD)
                        Spacer(minLength: 0)
                        footer
                            .padding(.bottom, geo.safeAreaInsets.bottom + LayoutConstants.spaceSM)
                    }
                    .opacity(vm.finale == nil ? 1 : 0)
                    .animation(.easeOut(duration: 0.4), value: vm.finale)
                    if vm.finale?.won == false { swallowed }
                }
            }
            .ignoresSafeArea()
        }
        .onAppear(perform: open)
        .onDisappear {
            guard let scene else { return }
            vm.detachTable(scene)
            scene.close()
        }
        .onChange(of: vm.pick) { _, _ in showPick() }
        .onChange(of: vm.choosing) { _, open in
            if open { showPick() } else { changing = nil }
        }
        .onChange(of: vm.hasActed) { _, acted in if acted { changing = nil } }
        .onChange(of: vm.finale) { _, finale in
            guard let finale, let scene else { return }
            Task { await scene.finish(won: finale.won) }
        }
        .onChange(of: vm.playerHp) { _, hp in
            scene?.setPain(vm.playerMaxHp > 0 && Double(hp) / Double(vm.playerMaxHp) < 0.3)
        }
    }

    private func open() {
        guard scene == nil else { return }
        guard let new = LairScene() else {
            onUnavailable()
            return
        }
        let model = vm
        new.onTapDie = { slot in
            switch slot {
            case .pa: tap(.attack)
            case .pd: tap(.guardDie)
            default: model.tapTableDie(slot)
            }
        }
        // Greed fed her: every 10% of health over her own 640 shows on her.
        let fed = min(max(Float(vm.enemyMaxHp) / 640 - 1, 0), 0.5)
        new.engine.figure.height *= 1 + fed * 0.35
        scene = new
        new.refreshFaces({ vm.faceRunes($0) }, look: { vm.diceLook($0) })
        Task {
            await new.open()
            vm.attachTable(new)
        }
    }

    private func tap(_ kind: DiceKind) {
        guard vm.phase.isDeciding, !vm.autoMode else { return }
        if !vm.choosing { vm.openChoice() }
        HapticManager.selection()
        if vm.choiceLock(kind) == nil { changing = kind } else { changing = nil }
        vm.hint = lockLine(kind) ?? ""
    }

    /// The die turns to the face the player is about to pay for, and back.
    private func showPick() {
        guard vm.choosing, vm.phase.isDeciding, let scene else { return }
        scene.preview(.pa, face: vm.chosenFace(.attack))
        scene.preview(.pd, face: vm.chosenFace(.guardDie))
    }

    // MARK: - Layout

    /// From the bottom up: the buttons, your health, one line of news, your dice, hers.
    private static func layout(_ geo: GeometryProxy) -> LairScene.Layout {
        let safe = geo.safeAreaInsets
        let size = CGSize(width: geo.size.width + safe.leading + safe.trailing,
                          height: geo.size.height + safe.top + safe.bottom)
        let die = min(80, size.width * 0.2)
        let footer = safe.bottom + LayoutConstants.spaceSM + LayoutConstants.buttonHeightLG
            + LayoutConstants.spaceSM + healthRow + lineHeight
        let mine = size.height - footer - DiceLaneLabel.size.height - die * 0.5 - 14
        return LairScene.Layout(size: size, mineY: mine, theirsY: mine - die * 1.95, die: die)
    }

    // MARK: - The room

    @ViewBuilder
    private func room(_ scene: LairScene, layout: LairScene.Layout) -> some View {
        ZStack {
            LairMetalView(scene: scene)
                .accessibilityHidden(true)
            DarkFantasyTheme.bgAbyss
                .opacity(scene.isStaged ? 0 : 1)
                .animation(.easeOut(duration: 0.6), value: scene.isStaged)
                .allowsHitTesting(false)
            Color.clear
                .contentShape(Rectangle())
                .gesture(touch(scene))
                .accessibilityHidden(true)
            marks(scene, layout: layout)
            words(scene, layout: layout)
                .allowsHitTesting(false)
        }
        .onAppear { place(scene, layout) }
        .onChange(of: layout) { _, new in place(scene, new) }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(summary(scene)))
        .accessibilityAction(named: Text("Throw the dice")) { scene.throwNow() }
    }

    private func place(_ scene: LairScene, _ layout: LairScene.Layout) {
        // The scene ignores the safe area, so it starts at the window's corner.
        scene.origin = .zero
        scene.setLayout(layout)
        // The duel asks these where its fighters are: her body, your face.
        let w = layout.size.width, h = layout.size.height
        vm.portraitFrames = [
            .enemy: CGRect(x: w * 0.25, y: h * 0.2, width: w * 0.5, height: h * 0.35),
            .player: CGRect(x: w * 0.25, y: h * 0.4, width: w * 0.5, height: h * 0.2),
        ]
    }

    private func touch(_ scene: LairScene) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .local)
            .onChanged { value in
                if !touching {
                    touching = true
                    scene.touchBegan(value.startLocation)
                }
                scene.touchMoved(value.location)
            }
            .onEnded { value in
                touching = false
                scene.touchEnded(value.location)
            }
    }

    /// Verdicts between the dice, names under yours, a frame on the die that can be changed.
    @ViewBuilder
    private func marks(_ scene: LairScene, layout: LairScene.Layout) -> some View {
        let shown = scene.labelsVisible
        ZStack {
            DiceVerdictPlate(chip: strikeChip, lane: .attack, order: order(mine: true))
                .position(x: layout.strikeX, y: layout.verdictY)
            DiceVerdictPlate(chip: incomingChip, lane: .defense, order: order(mine: false))
                .position(x: layout.guardX, y: layout.verdictY)
            DiceLaneLabel(text: tr("Attack", "Атака"))
                .position(x: layout.strikeX, y: layout.labelY)
            DiceLaneLabel(text: tr("Guard", "Защита"))
                .position(x: layout.guardX, y: layout.labelY)
            if let changing {
                DiceTapReticle(size: layout.die, strong: true)
                    .position(changing == .attack ? layout.home(.pa) : layout.home(.pd))
            }
            ForEach(tags) { tag in
                let home = layout.home(tag.slot)
                ForgedTag(text: tag.text, ink: tag.ink, height: 24)
                    .position(x: home.x, y: home.y - layout.die * 0.68)
            }
        }
        .allowsHitTesting(false)
        .opacity(shown ? 1 : 0)
        .animation(.easeOut(duration: 0.2), value: shown)

        // The dice are drawn by Metal: VoiceOver taps these.
        if shown, vm.choosing {
            ForEach([DiceKind.attack, .guardDie], id: \.self) { kind in
                Color.clear
                    .frame(width: layout.die, height: layout.die)
                    .accessibilityElement()
                    .accessibilityLabel(Text(kind == .attack ? "Change your attack die" : "Change your guard die"))
                    .accessibilityAddTraits(.isButton)
                    .accessibilityAction { tap(kind) }
                    .allowsHitTesting(false)
                    .position(kind == .attack ? layout.home(.pa) : layout.home(.pd))
            }
        }

        if scene.awaitingThrow, !scene.holding {
            DiceThrowCue()
                .position(x: layout.size.width / 2, y: layout.mineY - layout.die * 0.5 - DiceThrowCue.height / 2 - 10)
                .allowsHitTesting(false)
                .transition(.opacity)
        }
    }

    private struct Tag: Identifiable {
        let slot: DiceBattleViewModel.Slot
        let text: String
        let ink: Color
        var id: DiceBattleViewModel.Slot { slot }
    }

    private var tags: [Tag] {
        guard let m = vm.match else { return [] }
        var out: [Tag] = []
        if m.p.frozen { out.append(Tag(slot: .pa, text: tr("Frozen", "Заморожен"), ink: DarkFantasyTheme.cyan)) }
        else if m.p.stunned { out.append(Tag(slot: .pa, text: tr("Stunned", "Оглушён"), ink: DarkFantasyTheme.gold)) }
        if m.o.frozen { out.append(Tag(slot: .oa, text: tr("Frozen", "Заморожен"), ink: DarkFantasyTheme.cyan)) }
        else if m.o.stunned { out.append(Tag(slot: .oa, text: tr("Stunned", "Оглушён"), ink: DarkFantasyTheme.gold)) }
        if m.p.opened { out.append(Tag(slot: .pd, text: tr("Open", "Открыта"), ink: DarkFantasyTheme.danger)) }
        if m.o.opened { out.append(Tag(slot: .od, text: tr("Open", "Открыта"), ink: DarkFantasyTheme.danger)) }
        return out
    }

    private func order(mine: Bool) -> Int? {
        guard vm.match != nil else { return nil }
        return vm.playerStrikesFirst == mine ? 1 : 2
    }

    /// With a face picked but not paid for, the plates already read its numbers.
    private var strikeChip: DiceBattleViewModel.Chip {
        guard vm.choosing, vm.pick?.kind == .attack else { return vm.chipP }
        return DiceBattleViewModel.chip(vm.chosenStrike, stunned: vm.match?.p.stunned ?? false)
    }

    private var incomingChip: DiceBattleViewModel.Chip {
        guard vm.choosing, vm.pick?.kind == .guardDie else { return vm.chipO }
        return DiceBattleViewModel.chip(vm.chosenIncoming, stunned: vm.match?.o.stunned ?? false)
    }

    // MARK: - Words over the scene

    @ViewBuilder
    private func words(_ scene: LairScene, layout: LairScene.Layout) -> some View {
        let middle = CGPoint(x: layout.size.width / 2, y: layout.size.height * 0.5)
        ForEach(vm.splats.filter { $0.damage > 0 }) { splat in
            let at = scene.hitPoints[splat.side] ?? middle
            LairWord(text: splat.crit ? "\(splat.damage)!" : "\(splat.damage)",
                     color: splat.side == .player ? DarkFantasyTheme.danger
                         : splat.crit ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textPrimary,
                     font: splat.crit ? DarkFantasyTheme.diceStrikeNumberCrit : DarkFantasyTheme.diceStrikeNumber)
                .position(x: at.x, y: at.y - 30)
        }
        ForEach([DuelSide.enemy, .player], id: \.self) { side in
            // Newest at the bottom; the older ones have already risen.
            VStack(spacing: 0) {
                ForEach(vm.damagePopups.filter { $0.onDefender == (side == .enemy) }) { popup in
                    LairWord(text: popup.text, color: popup.color, font: DarkFantasyTheme.section)
                }
            }
            .position(x: layout.size.width / 2, y: layout.size.height * (side == .enemy ? 0.27 : 0.56))
        }
    }

    private var swallowed: some View {
        LairSwallowed()
            .allowsHitTesting(false)
    }

    // MARK: - Her corner

    private var bossRow: some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Text(vm.enemyName)
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 4, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            ForgedHPBar(
                current: vm.enemyHp,
                maximum: vm.enemyMaxHp,
                style: .boss,
                effects: HPBarEffects(dice: vm.match?.o, enrageAt: phase2, enraged: enraged),
                hugsRails: true
            )
            .padding(.vertical, LayoutConstants.spaceXS)
            HStack(spacing: LayoutConstants.spaceSM) {
                DuelStatusRow(
                    effects: HPBarEffects(dice: vm.match?.o),
                    next: vm.match?.bossNext.map { DiceZone.of(face: $0).label },
                    enraged: enraged
                )
                Spacer(minLength: 0)
                Text(roundLine)
                    .font(DarkFantasyTheme.diceRibbon)
                    .foregroundStyle(vm.fatigueLabel == nil ? DarkFantasyTheme.textSecondary : DarkFantasyTheme.danger)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceLG)
        .background(alignment: .top) {
            LinearGradient(colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), .clear], startPoint: .top, endPoint: .bottom)
                .padding(.top, -120)
                .padding(.bottom, -30)
        }
        .allowsHitTesting(false)
    }

    private var roundLine: String {
        let round = tr("Round \(min(vm.round, vm.maxRounds))", "Раунд \(min(vm.round, vm.maxRounds))")
        guard let fatigue = vm.fatigueLabel else { return round }
        return "\(round) · \(fatigue)"
    }

    private var enraged: Bool { vm.match?.roll.o.a2 != nil }

    private var phase2: Double? {
        guard let t = vm.match?.rules.bossPhase2Hp, t > 0, t < 1 else { return nil }
        return t
    }

    // MARK: - Your corner

    private var footer: some View {
        VStack(spacing: 0) {
            Text(line)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .minimumScaleFactor(0.875)
                .frame(maxWidth: .infinity, minHeight: Self.lineHeight, maxHeight: Self.lineHeight)
                .animation(.easeInOut(duration: 0.2), value: line)
                .allowsHitTesting(false)
            HStack(spacing: LayoutConstants.spaceLG) {
                ForgedHPBar(
                    current: vm.playerHp,
                    maximum: vm.playerMaxHp,
                    style: .hero,
                    effects: HPBarEffects(dice: vm.match?.p),
                    hugsRails: true
                )
                FocusPipsView(focus: vm.playerFocus, max: vm.focusMax,
                              spending: vm.pick == nil ? 0 : vm.setFaceCost,
                              refusedCost: vm.focusRefusal?.cost ?? 0, refusals: vm.focusRefusals,
                              brims: vm.focusBrims[.player] ?? 0)
            }
            .frame(height: Self.healthRow)
            .allowsHitTesting(false)
            controls
                .frame(height: LayoutConstants.buttonHeightLG)
                .padding(.top, LayoutConstants.spaceSM)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .background {
            LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.9)], startPoint: .top, endPoint: .center)
                .padding(.horizontal, -LayoutConstants.screenPadding)
                .padding(.bottom, -60)
                .allowsHitTesting(false)
        }
    }

    @ViewBuilder
    private var controls: some View {
        if let changing, vm.choosing {
            HStack(spacing: LayoutConstants.spaceXS + 2) {
                choice(tr("Reroll", "Перебросить"), cost: vm.rerollCost, dim: vm.playerFocus < vm.rerollCost) {
                    vm.reroll(changing)
                    if vm.focusRefusal == nil { self.changing = nil }
                }
                ForEach([0, 2, 4], id: \.self) { face in
                    let zone = DiceZone.of(face: face)
                    let same = DiceZone.of(face: vm.face(changing == .attack ? .pa : .pd) ?? 0) == zone
                    choice(zone.label.capitalized, cost: same ? nil : vm.setFaceCost,
                           dim: !same && vm.playerFocus < vm.setFaceCost) {
                        vm.choose(changing, face: same ? (vm.face(changing == .attack ? .pa : .pd) ?? face) : face)
                        if vm.focusRefusal == nil { self.changing = nil }
                    }
                }
                Button { self.changing = nil } label: { GameGlyph("xmark") }
                    .buttonStyle(.closeButton)
                    .accessibilityLabel("Back")
            }
            .transition(.opacity)
        } else {
            HStack(spacing: LayoutConstants.spaceSM + 2) {
                Button { vm.toggleAuto() } label: { DiceAutoIcon(active: vm.autoMode) }
                    .buttonStyle(.combatToggle(isActive: vm.autoMode, height: LayoutConstants.buttonHeightLG))
                    .frame(width: LayoutConstants.buttonHeightLG)
                    .accessibilityLabel("Auto battle")
                    .accessibilityValue(vm.autoMode ? "On" : "Off")
                DiceFightButton(enabled: vm.phase.isDeciding, action: { vm.fight() })
            }
            .transition(.opacity)
        }
    }

    private func choice(_ title: String, cost: Int?, dim: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            VStack(spacing: 0) {
                Text(title)
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                Text(cost.map { tr("\($0) Focus", "Фокус: \($0)") } ?? tr("Rolled", "Выпало"))
                    .font(DarkFantasyTheme.diceRibbon)
                    .foregroundStyle(dim ? DarkFantasyTheme.danger : DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
            }
        }
        .buttonStyle(.combatToggle(isActive: false, height: LayoutConstants.buttonHeightLG))
        .accessibilityLabel(Text(cost.map { "\(title), \($0) Focus" } ?? "\(title), as rolled"))
    }

    /// One line: what just happened, else what can be done.
    private var line: String {
        if vm.awaitingThrow { return tr("Grab your dice and fling them at her.", "Хватай кости и швыряй в неё.") }
        if let note = vm.choiceNote { return note }
        if !vm.hint.isEmpty { return vm.hint }
        guard vm.phase.isDeciding, vm.choosing else { return "" }
        if let changing { return changing == .attack ? tr("Where do you strike?", "Куда бьёшь?") : tr("What do you guard?", "Что закрываешь?") }
        if vm.pick != nil { return tr("Changed. Fight pays \(vm.setFaceCost) Focus.", "Заменено. Удар будет стоить \(vm.setFaceCost) фокуса.") }
        if vm.hasActed { return tr("Your roll is set.", "Бросок сделан.") }
        return vm.canAct ? tr("Tap one of your dice to change it.", "Нажми на свою кость, чтобы её сменить.") : ""
    }

    private func lockLine(_ kind: DiceKind) -> String? {
        switch vm.choiceLock(kind) {
        case .frozen: tr("Frost holds your attack die.", "Мороз держит твою кость атаки.")
        case .flooded: tr("The blood throws your attack die: only the head.", "Твою кость атаки бросает кровь: только в голову.")
        case .stunned: tr("You are stunned. No strike this round.", "Ты в оглушении. В этом раунде без удара.")
        case .guardBroken: tr("Your guard is broken. Nothing blocks this round.", "Твоя защита сломана. В этом раунде ничто не блокирует.")
        case .noStrike: tr("She is stunned. Nothing to guard against.", "Она оглушена. Закрываться не от чего.")
        case .acted: tr("One change a round, and it is made.", "Одна замена за раунд, и она сделана.")
        case nil: nil
        }
    }

    private func summary(_ scene: LairScene) -> String {
        guard let s = vm.shown, scene.labelsVisible else {
            return scene.awaitingThrow ? tr("Your dice are ready to throw.", "Кости готовы к броску.") : vm.enemyName
        }
        return tr("Your strike \(DiceZone.of(face: s.p.a).label) against her guard \(DiceZone.of(face: s.o.d).label). ", "Твой удар: \(DiceZone.of(face: s.p.a).label), её защита: \(DiceZone.of(face: s.o.d).label). ")
            + tr("Her strike \(DiceZone.of(face: s.o.a).label) against your guard \(DiceZone.of(face: s.p.d).label).", "Её удар: \(DiceZone.of(face: s.o.a).label), твоя защита: \(DiceZone.of(face: s.p.d).label).")
    }
}

// MARK: - Words

/// A word slammed onto the scene; it rises a little and goes.
private struct LairWord: View {
    let text: String
    let color: Color
    let font: Font
    @State private var landed = false
    @State private var gone = false

    // Explicit init — the `@State private` vars would make the memberwise one private.
    init(text: String, color: Color, font: Font) {
        self.text = text
        self.color = color
        self.font = font
    }

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(color)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1, x: 2, y: 2)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 5)
            .fixedSize()
            // A number thrown at the glass: particle motion, not a control.
            .scaleEffect(landed ? 1 : 2.1)
            .offset(y: gone ? -34 : 0)
            .opacity(gone ? 0 : 1)
            .onAppear {
                withAnimation(.easeOut(duration: 0.12)) { landed = true }
                withAnimation(.easeIn(duration: 0.55).delay(0.5)) { gone = true }
            }
    }
}

/// She got you.
private struct LairSwallowed: View {
    @State private var shown = false

    init() {}

    var body: some View {
        Text(tr("Swallowed", "Проглочен"))
            .font(DarkFantasyTheme.combatCalloutLarge)
            .foregroundStyle(DarkFantasyTheme.danger)
            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 8)
            .opacity(shown ? 1 : 0)
            .onAppear {
                withAnimation(.easeOut(duration: 0.5).delay(1.3)) { shown = true }
            }
    }
}
