//
//  DiceActionSheet.swift
//  Hexbound
//
//  The die sheet (2026-12-18, from the dice prototype's sheet): tap your attack
//  or guard die and it shows what that die does this round on a painted
//  figure, what each of its six faces would do instead, and what Reroll and
//  Set face cost in Focus crystals. Every outcome is the server's
//  (`preview`, `face_preview`): the client never re-derives the rules.
//  Art: Assets.xcassets/DiceSheet. Glow, tints and lettering are code.
//

import SwiftUI

struct DiceActionSheet: View {
    @Bindable var vm: DiceBattleViewModel
    /// The face picked for Set face; the Set face card confirms it.
    @State private var pick: Int?
    /// The faces flash when Set face is tapped with nothing picked.
    @State private var nudge = false
    /// The crystals Set face would spend blink while a face is picked.
    @State private var blink = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let kind = vm.sheetDie {
            let model = DieSheetModel(vm: vm, kind: kind)
            ZStack(alignment: .bottom) {
                DarkFantasyTheme.bgAbyss.opacity(0.55)
                    .ignoresSafeArea()
                    .onTapGesture { vm.closeSheet() }
                    .accessibilityHidden(true)
                ViewThatFits(in: .vertical) {
                    panel(model)
                    ScrollView(showsIndicators: false) { panel(model) }
                        .scrollBounceBehavior(.basedOnSize)
                }
            }
            .task(id: pick) { await blinkSpend() }
        }
    }

    // MARK: - Panel

    private func panel(_ m: DieSheetModel) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            Capsule()
                .fill(DarkFantasyTheme.borderMedium)
                .frame(width: 38, height: 4)
                .frame(maxWidth: .infinity)
                .accessibilityHidden(true)
            header(m)
            if let rune = m.rune(at: m.current) {
                runePlaque(rune)
            }
            thisRound(m)
            faceGrid(m)
            focusRow(m)
            HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
                rerollCard(m)
                setFaceCard(m)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.top, LayoutConstants.spaceSM)
        .padding(.bottom, LayoutConstants.spaceMD)
        .background(
            RadialGlowBackground(
                baseColor: DarkFantasyTheme.bgSecondary,
                glowColor: DarkFantasyTheme.bgTertiary,
                glowIntensity: 0.4,
                cornerRadius: LayoutConstants.modalRadius
            )
        )
        .surfaceLighting(cornerRadius: LayoutConstants.modalRadius, topHighlight: 0.10, bottomShadow: 0.16)
        .innerBorder(cornerRadius: LayoutConstants.modalRadius - 2, inset: 2, color: DarkFantasyTheme.borderMedium.opacity(0.15))
        .cornerBrackets(color: m.accent.opacity(0.35), length: 18, thickness: 1.5)
        .cornerDiamonds(color: m.accent.opacity(0.45), size: 6)
        .compositingGroup()
        .shadow(color: m.accent.opacity(0.16), radius: 18)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 24, y: -4)
        .padding(.horizontal, LayoutConstants.spaceSM)
        .padding(.bottom, LayoutConstants.spaceSM)
        .transition(.move(edge: .bottom))
    }

    // MARK: - Header: the die, what it is for

    private func header(_ m: DieSheetModel) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
            DiceDieView(kind: m.kind, face: m.current, runeAsset: m.runeAsset(m.current),
                        size: 60, look: m.look)
                .padding(3)
                .background(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).fill(DarkFantasyTheme.bgAbyss))
                .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).stroke(m.accent, lineWidth: 2))
                .shadow(color: m.accent.opacity(0.45), radius: 10)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 2)
                .overlay(alignment: .bottomTrailing) {
                    Image(m.kind == .attack ? "icon-sword" : "icon-shield")
                        .resizable().scaledToFit()
                        .frame(width: 18, height: 18)
                        .frame(width: 28, height: 28)
                        .background(Circle().fill(m.accent))
                        .overlay(Circle().stroke(DarkFantasyTheme.bgSecondary, lineWidth: 2))
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 3, y: 2)
                        .offset(x: 9, y: 9)
                        .accessibilityHidden(true)
                }

            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(m.kind.title.uppercased())
                    .font(DarkFantasyTheme.diceSheetTitle)
                    .tracking(1.5)
                    .foregroundStyle(m.accentText)
                m.purpose
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            Button { vm.closeSheet() } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.closeButton)
            .accessibilityLabel(Text("Close"))
        }
    }

    // MARK: - Rune on the face showing now

    private func runePlaque(_ rune: DiceRuneInfo) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Image(rune.asset)
                .resizable().scaledToFit()
                .frame(width: 30, height: 34)
                .shadow(color: DarkFantasyTheme.diceSheetRuneEdge.opacity(0.7), radius: 6)
            VStack(alignment: .leading, spacing: 0) {
                Text("RUNE · " + rune.name.uppercased())
                    .font(DarkFantasyTheme.diceRibbon)
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.diceSheetRuneText)
                Text(rune.desc)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.diceSheetRuneDesc)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceSM)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .fill(LinearGradient(colors: [DarkFantasyTheme.diceSheetRuneTop, DarkFantasyTheme.diceSheetRuneBottom],
                                     startPoint: .leading, endPoint: .trailing))
        )
        .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
            .stroke(DarkFantasyTheme.diceSheetRuneEdge.opacity(0.55), lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    // MARK: - This round: the figure, the clash in words, the verdict

    private func thisRound(_ m: DieSheetModel) -> some View {
        HStack(spacing: LayoutConstants.spaceMS) {
            ZoneFigure(hitZone: m.hitZone,
                       guardZone: m.guardUp ? m.guardZone : nil,
                       blocked: m.nowBlocked,
                       crit: m.nowIsCrit,
                       struck: m.strikeComes)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text("THIS ROUND")
                    .font(DarkFantasyTheme.diceRibbon)
                    .tracking(2.5)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                nowLine(m)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)

            if let v = m.now { VerdictBox(verdict: v) }
        }
        .padding(LayoutConstants.spaceSM)
        .background(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).fill(DarkFantasyTheme.bgAbyss.opacity(0.7)))
        .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1))
        .accessibilityElement(children: .combine)
    }

    private func nowLine(_ m: DieSheetModel) -> Text {
        let hit = Text(m.hitZone.label.uppercased()).foregroundStyle(DarkFantasyTheme.diceSheetAttackText).bold()
        let cover = Text(m.guardZone.label.uppercased()).foregroundStyle(DarkFantasyTheme.diceSheetGuardText).bold()
        let down = Text("down").foregroundStyle(DarkFantasyTheme.textPrimary).bold()
        var line: Text
        if m.kind == .attack {
            line = m.strikeComes ? Text("You strike \(hit). ") : Text("You can't strike this round. ")
            line = m.guardUp ? Text("\(line)Their guard covers \(cover).") : Text("\(line)Their guard is \(down).")
        } else {
            line = m.strikeComes ? Text("They strike \(hit). ") : Text("They can't strike this round. ")
            line = m.guardUp ? Text("\(line)You cover \(cover).") : Text("\(line)Your guard is \(down).")
            if let second = m.secondStrike {
                let z = Text(second.label.uppercased()).foregroundStyle(DarkFantasyTheme.diceSheetAttackText).bold()
                line = Text("\(line) A second strike at \(z).")
            }
        }
        if m.omen { line = Text("\(line) Omen: every strike crits, nothing blocks.") }
        for note in m.now?.notes ?? [] { line = Text("\(line) \(note)") }
        return line
    }

    // MARK: - The six faces

    private func faceGrid(_ m: DieSheetModel) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            HStack(alignment: .firstTextBaseline) {
                Text("ITS 6 FACES")
                    .font(DarkFantasyTheme.diceRibbon)
                    .tracking(2.5)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Spacer(minLength: LayoutConstants.spaceSM)
                Text(m.gridHint(picking: m.canSet))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                    .multilineTextAlignment(.trailing)
            }
            HStack(spacing: 6) {
                ForEach(0..<6, id: \.self) { face in
                    faceCell(m, face)
                }
            }
            .padding(.top, LayoutConstants.spaceXS) // room for the NOW tag
        }
    }

    private func faceCell(_ m: DieSheetModel, _ face: Int) -> some View {
        let isNow = face == m.current
        let sameAsNow = m.isSameAsNow(face)
        let picked = pick == face
        let outcome = m.faces[face]
        let border: Color = picked ? DarkFantasyTheme.textPrimary
            : isNow ? DarkFantasyTheme.gold
            : nudge && !sameAsNow ? DarkFantasyTheme.goldBright
            : DarkFantasyTheme.borderSubtle
        return Button { tapFace(face, m) } label: {
            VStack(spacing: LayoutConstants.space2XS) {
                DiceDieView(kind: m.kind, face: face, runeAsset: m.runeAsset(face), size: 44, look: m.look)
                    .frame(maxWidth: .infinity)
                    .saturation(!m.canSet && !isNow ? 0.6 : 1)
                Text(outcome?.short ?? DiceZone.of(face: face).label.uppercased())
                    .font(DarkFantasyTheme.diceRibbon)
                    .foregroundStyle(outcome.map { faceColor($0) } ?? DarkFantasyTheme.textSecondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .allowsTightening(true)
            }
            .padding(.top, 3)
            .padding(.bottom, LayoutConstants.space2XS)
            .frame(maxWidth: .infinity)
            .background(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD).fill(DarkFantasyTheme.bgAbyss.opacity(0.75)))
            .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD).stroke(border, lineWidth: 2))
            .shadow(color: picked ? DarkFantasyTheme.goldBright.opacity(0.55) : .clear, radius: 8)
            .overlay(alignment: .top) {
                if isNow {
                    Text("NOW")
                        .font(DarkFantasyTheme.diceRibbon)
                        .tracking(1.2)
                        .foregroundStyle(DarkFantasyTheme.textOnGold)
                        .padding(.horizontal, LayoutConstants.spaceXS)
                        .background(Capsule().fill(DarkFantasyTheme.gold))
                        .offset(y: -11)
                }
            }
            .offset(y: picked ? -3 : 0)
        }
        .buttonStyle(SheetPressStyle())
        .accessibilityLabel(Text(m.faceAccessibility(face)))
        .accessibilityAddTraits(picked ? .isSelected : [])
    }

    private func faceColor(_ v: SheetVerdict) -> Color {
        switch v.tone {
        case .crit: return DarkFantasyTheme.diceSheetCritText
        case .hit, .take: return DarkFantasyTheme.diceSheetHitText
        case .safe: return DarkFantasyTheme.diceSheetSafeText
        case .blocked, .idle: return DarkFantasyTheme.diceSheetFaceDim
        }
    }

    private func tapFace(_ face: Int, _ m: DieSheetModel) {
        guard m.canSet, !m.isSameAsNow(face) else {
            HapticManager.warning()
            return
        }
        HapticManager.selection()
        withAnimation(.easeOut(duration: 0.15)) { pick = pick == face ? nil : face }
    }

    // MARK: - Focus

    private func focusRow(_ m: DieSheetModel) -> some View {
        let spend = pick != nil ? m.setCost : 0
        return HStack(spacing: LayoutConstants.spaceSM) {
            Text("FOCUS")
                .font(DarkFantasyTheme.diceRibbon)
                .tracking(2.5)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            HStack(spacing: 3) {
                ForEach(0..<m.focusMax, id: \.self) { i in
                    let lit = i < m.focus
                    let spending = spend > 0 && i >= m.focus - spend && i < m.focus
                    FocusCrystal(lit: lit, width: 12)
                        .opacity(spending ? (reduceMotion ? 0.55 : (blink ? 0.25 : 1)) : 1)
                }
            }
            Spacer(minLength: LayoutConstants.spaceSM)
            Text("+1 each round")
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text("Focus \(m.focus) of \(m.focusMax). Plus one each round."))
    }

    private func blinkSpend() async {
        blink = false
        guard pick != nil, !reduceMotion else { return }
        while !Task.isCancelled {
            try? await Task.sleep(for: .milliseconds(420))
            if Task.isCancelled { return }
            withAnimation(.easeInOut(duration: 0.35)) { blink.toggle() }
        }
    }

    // MARK: - Actions

    private func rerollCard(_ m: DieSheetModel) -> some View {
        let ok = m.canReroll
        let desc: Text
        if let n = m.goodCount {
            let odds = Text("\(n) of 6").foregroundStyle(DarkFantasyTheme.textPrimary).bold()
            desc = Text("Random face · \(odds) \(m.goodVerb)")
        } else {
            desc = Text("A random face of this die")
        }
        return Button {
            guard ok else { HapticManager.warning(); return }
            vm.reroll(m.kind)
        } label: {
            ActionCard(icon: "ui-dice", title: "REROLL", cost: m.rerollCost, focus: m.focus,
                       state: ok ? .ready : .locked, lockReason: m.lockReason, desc: desc)
        }
        .buttonStyle(SheetPressStyle())
        .accessibilityLabel(Text("Reroll, \(m.rerollCost) Focus"))
        .accessibilityHint(Text(ok ? "Rolls the die again" : (m.lockReason ?? "Not enough Focus")))
    }

    private func setFaceCard(_ m: DieSheetModel) -> some View {
        let ok = m.canSet
        let desc: Text
        if let p = pick {
            let zone = Text(DiceZone.of(face: p).label.uppercased()).foregroundStyle(DarkFantasyTheme.textPrimary).bold()
            if let v = m.faces[p] {
                let what = Text(v.confirmText).foregroundStyle(DarkFantasyTheme.textPrimary).bold()
                desc = Text("Set \(zone) → \(what)")
            } else {
                desc = Text("Set \(zone)")
            }
        } else {
            desc = Text("Pick a face above")
        }
        return Button {
            guard ok else { HapticManager.warning(); return }
            guard let p = pick else {
                HapticManager.warning()
                withAnimation(.easeOut(duration: 0.15)) { nudge = true }
                Task { @MainActor in
                    try? await Task.sleep(for: .milliseconds(650))
                    withAnimation(.easeIn(duration: 0.25)) { nudge = false }
                }
                return
            }
            vm.setFace(m.kind, face: p)
        } label: {
            ActionCard(icon: "icon-crit", title: "SET FACE", cost: m.setCost, focus: m.focus,
                       state: !ok ? .locked : (pick == nil ? .idle : .ready), lockReason: m.lockReason, desc: desc)
        }
        .buttonStyle(SheetPressStyle())
        .accessibilityLabel(Text("Set face, \(m.setCost) Focus"))
        .accessibilityHint(Text(!ok ? (m.lockReason ?? "Not enough Focus") : (pick == nil ? "Pick a face first" : "Sets the picked face")))
    }
}

// MARK: - What the sheet reads off the match

/// One outcome, as the sheet words it: the verdict box, the face label, the confirm line.
private struct SheetVerdict: Equatable {
    enum Tone: Equatable { case crit, hit, blocked, safe, take, idle }
    let tone: Tone
    /// Small caps over the number: CRIT, HIT, SWEEP, BLOCKED, YOU BLOCK, YOU TAKE…
    let label: String
    /// The big number; nil = the shield art.
    let value: String?
    /// The face grid's label: "128!", "80", "BLOCK", "−90".
    let short: String
    /// Counts toward "N of 6 hit / block".
    let good: Bool
    var notes: [String] = []

    /// "crit ~128", "blocked", "you take ~90".
    var confirmText: String {
        guard let value else { return label.lowercased() }
        return label.lowercased() + " " + value
    }

    /// `p` is the strike this face leads to: yours for the attack die, theirs for the guard die.
    static func make(_ p: DiceStrikePreview?, kind: DiceKind, strikerStunned: Bool) -> SheetVerdict? {
        if strikerStunned {
            return kind == .attack
                ? SheetVerdict(tone: .idle, label: "STUNNED", value: "0", short: "—", good: false)
                : SheetVerdict(tone: .safe, label: "NO STRIKE", value: nil, short: "SAFE", good: true)
        }
        guard let p else { return nil }
        let n = p.expected
        var notes: [String] = []
        if p.missChance > 0 { notes.append("\(Int((p.missChance * 100).rounded()))% chance it misses.") }
        if p.halved { notes.append(kind == .attack ? "Their rune cuts it down." : "Your rune cuts it down.") }
        if p.opens && p.out != "blocked" { notes.append(kind == .attack ? "Knocks their guard down." : "Knocks your guard down.") }
        switch (kind, p.out) {
        case (.attack, "blocked"):
            return SheetVerdict(tone: .blocked, label: "BLOCKED", value: nil, short: "BLOCK", good: false, notes: notes)
        case (.attack, "miss"):
            return SheetVerdict(tone: .blocked, label: "MISS", value: nil, short: "MISS", good: false, notes: notes)
        case (.attack, "crit"):
            return SheetVerdict(tone: .crit, label: "CRIT", value: "~\(n)", short: "\(n)!", good: true, notes: notes)
        case (.attack, "pierce"):
            return SheetVerdict(tone: .hit, label: "PIERCE", value: "~\(n)", short: "\(n)", good: true, notes: notes)
        case (.attack, _):
            return SheetVerdict(tone: .hit, label: p.opens ? "SWEEP" : "HIT", value: "~\(n)", short: "\(n)", good: true, notes: notes)
        case (.guardDie, "blocked"):
            return SheetVerdict(tone: .safe, label: "YOU BLOCK", value: nil, short: "BLOCK", good: true, notes: notes)
        case (.guardDie, "miss"):
            return SheetVerdict(tone: .safe, label: "THEY MISS", value: nil, short: "MISS", good: true, notes: notes)
        case (.guardDie, "crit"):
            return SheetVerdict(tone: .take, label: "YOU TAKE", value: "−\(n)", short: "−\(n)!", good: false, notes: notes)
        default:
            return SheetVerdict(tone: .take, label: p.out == "pierce" ? "PIERCED" : "YOU TAKE", value: "−\(n)", short: "−\(n)", good: false, notes: notes)
        }
    }
}

@MainActor
private struct DieSheetModel {
    let kind: DiceKind
    let current: Int
    let runeKeys: [String?]
    let runeAssets: [String?]
    let runeInfo: [String: DiceRuneInfo]
    let look: DiceLook
    /// This round, as it stands.
    let now: SheetVerdict?
    /// Per face; all nil when the server sends no `face_preview`.
    let faces: [SheetVerdict?]
    /// Where the strike lands and which zone the guard covers.
    let hitZone: DiceZone
    let guardZone: DiceZone
    let guardUp: Bool
    /// The striker isn't stunned.
    let strikeComes: Bool
    /// The strike meets the guard (clash star) / crits (bigger slash).
    let nowBlocked: Bool
    let nowIsCrit: Bool
    /// A boss in phase 2 strikes twice; the guard covers one zone.
    let secondStrike: DiceZone?
    let omen: Bool
    let focus: Int
    let focusMax: Int
    let rerollCost: Int
    let setCost: Int
    /// Frost holds the attack die: it can't change this round.
    let frozen: Bool

    init(vm: DiceBattleViewModel, kind: DiceKind) {
        self.kind = kind
        let mine: DiceBattleViewModel.Slot = kind == .attack ? .pa : .pd
        current = vm.face(mine) ?? 0
        runeKeys = kind == .attack ? (vm.match?.p.atk ?? []) : (vm.match?.p.grd ?? [])
        runeAssets = vm.faceRunes(mine)
        var info: [String: DiceRuneInfo] = [:]
        for key in runeKeys.compactMap({ $0 }) { if let r = vm.rune(key) { info[key] = r } }
        runeInfo = info
        look = vm.diceLook(mine)
        omen = vm.match?.omen ?? false
        focus = vm.playerFocus
        focusMax = max(vm.focusMax, vm.playerFocus)
        rerollCost = vm.rerollCost
        setCost = vm.setFaceCost
        frozen = kind == .attack && vm.playerFrozen

        let match = vm.match
        if kind == .attack {
            hitZone = DiceZone.of(face: current)
            guardZone = DiceZone.of(face: vm.face(.od) ?? 0)
            guardUp = !(match?.o.opened ?? false)
            let stunned = match?.p.stunned ?? false
            strikeComes = !stunned
            now = SheetVerdict.make(match?.preview.p, kind: kind, strikerStunned: stunned)
            faces = (0..<6).map { f in
                match?.facePreview?.a[safe: f].flatMap { SheetVerdict.make($0, kind: kind, strikerStunned: stunned) }
            }
            secondStrike = nil
            nowBlocked = match?.preview.p?.out == "blocked"
            nowIsCrit = match?.preview.p?.out == "crit"
        } else {
            hitZone = DiceZone.of(face: vm.face(.oa) ?? 0)
            guardZone = DiceZone.of(face: current)
            guardUp = !(match?.p.opened ?? false)
            let stunned = match?.o.stunned ?? false
            strikeComes = !stunned
            now = SheetVerdict.make(match?.preview.o, kind: kind, strikerStunned: stunned)
            faces = (0..<6).map { f in
                match?.facePreview?.d[safe: f].flatMap { SheetVerdict.make($0, kind: kind, strikerStunned: stunned) }
            }
            secondStrike = stunned ? nil : vm.face(.oa2).map { DiceZone.of(face: $0) }
            nowBlocked = match?.preview.o?.out == "blocked"
            nowIsCrit = match?.preview.o?.out == "crit"
        }
    }

    var accent: Color { kind == .attack ? DarkFantasyTheme.diceSheetAttack : DarkFantasyTheme.diceSheetGuard }
    var accentText: Color { kind == .attack ? DarkFantasyTheme.diceSheetAttackText : DarkFantasyTheme.diceSheetGuardText }

    /// What the die is for, in one line.
    var purpose: Text {
        func em(_ word: String) -> Text { Text(word).foregroundStyle(DarkFantasyTheme.textPrimary).bold() }
        return kind == .attack
            ? Text("Strikes the zone it lands on. \(em("Head")) crits, \(em("legs")) knock their guard down.")
            : Text("Covers the zone it lands on. Their strike there is \(em("blocked")).")
    }

    var lockReason: String? { frozen ? "Frost holds it this round" : nil }
    var canReroll: Bool { !frozen && focus >= rerollCost }
    var canSet: Bool { !frozen && focus >= setCost }

    /// "4 of 6 hit" for the attack die, "2 of 6 block" for the guard; nil without face data.
    var goodCount: Int? {
        guard faces.allSatisfy({ $0 != nil }) else { return nil }
        return faces.filter { $0?.good == true }.count
    }
    var goodVerb: String { kind == .attack ? "hit" : "block" }

    func gridHint(picking: Bool) -> String {
        if frozen { return "Frozen this round" }
        if picking { return "Tap one to set it" }
        if let n = goodCount { return "\(n) of 6 \(goodVerb) right now" }
        return "Set face needs \(setCost) Focus"
    }

    func runeKey(_ face: Int) -> String? { runeKeys.indices.contains(face) ? runeKeys[face] : nil }
    func runeAsset(_ face: Int) -> String? { runeAssets.indices.contains(face) ? runeAssets[face] : nil }
    func rune(at face: Int) -> DiceRuneInfo? { runeKey(face).flatMap { runeInfo[$0] } }

    /// Same zone and same rune as the face showing: setting it changes nothing.
    func isSameAsNow(_ face: Int) -> Bool {
        DiceZone.of(face: face) == DiceZone.of(face: current) && runeKey(face) == runeKey(current)
    }

    func faceAccessibility(_ face: Int) -> String {
        var s = DiceZone.of(face: face).label
        if let r = rune(at: face) { s += ", rune \(r.name)" }
        if let v = faces[face] { s += ": " + v.confirmText }
        if face == current { s += ", showing now" }
        return s
    }
}

// MARK: - Pieces

/// The painted figure: the struck zone washed red under a slash, the covered
/// zone washed blue under a shield; a block puts the clash star behind the shield.
private struct ZoneFigure: View {
    let hitZone: DiceZone
    /// nil = the guard is down.
    let guardZone: DiceZone?
    let blocked: Bool
    let crit: Bool
    /// False when the striker is stunned: no slash at all.
    let struck: Bool

    private static let width: CGFloat = 56
    private static let height: CGFloat = 119   // the art is 169 × 360

    /// Zone bands down the figure (helmet / torso to the tunic hem / legs).
    private static func band(_ z: DiceZone) -> (top: CGFloat, height: CGFloat) {
        switch z {
        case .head: return (0, 0.161)
        case .chest: return (0.161, 0.474)
        case .legs: return (0.635, 0.365)
        }
    }

    /// Where a mark sits on a zone, as a share of the figure's height.
    private static func mid(_ z: DiceZone) -> CGFloat {
        switch z {
        case .head: return 0.073
        case .chest: return 0.396
        case .legs: return 0.81
        }
    }

    var body: some View {
        ZStack(alignment: .topLeading) {
            Image("dice-zone-figure").resizable()
            // Zone washes, clipped to the figure: hue from the wash, shading from the art.
            bands { z in wash(z) }.blendMode(.color)
            bands { z in glow(z) }.blendMode(.overlay)
            bands { z in isDim(z) ? DarkFantasyTheme.bgAbyss.opacity(0.5) : Color.clear }

            if struck && blocked {
                mark("dice-zone-clash", width: 52, at: hitZone)
            }
            if let guardZone {
                mark("dice-zone-shield", width: blocked ? 27 : 24, at: guardZone)
            }
            if struck && !blocked {
                mark("dice-zone-slash", width: crit ? 52 : 44, at: hitZone)
            }
        }
        .frame(width: Self.width, height: Self.height)
        .compositingGroup()
    }

    /// One colour per zone band, cut to the figure's silhouette.
    private func bands(_ fill: @escaping (DiceZone) -> Color) -> some View {
        let w = Self.width, h = Self.height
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

    private func isStruck(_ z: DiceZone) -> Bool { struck && z == hitZone && !blocked }

    private func isDim(_ z: DiceZone) -> Bool { !isStruck(z) && z != guardZone }

    private func wash(_ z: DiceZone) -> Color {
        if isStruck(z) { return DarkFantasyTheme.diceSheetHitTint.opacity(0.85) }
        if z == guardZone { return DarkFantasyTheme.diceSheetGuardTint.opacity(0.6) }
        return .clear
    }

    private func glow(_ z: DiceZone) -> Color {
        if isStruck(z) { return DarkFantasyTheme.diceSplatHot.opacity(0.3) }
        if z == guardZone { return DarkFantasyTheme.diceSheetGuardGlow.opacity(0.15) }
        return .clear
    }

    private func mark(_ asset: String, width: CGFloat, at zone: DiceZone) -> some View {
        Image(asset)
            .resizable()
            .scaledToFit()
            .frame(width: width)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 2)
            .position(x: Self.width / 2, y: Self.height * Self.mid(zone))
    }
}

/// CRIT ~128 / BLOCKED (shield) / YOU TAKE −90 — the round's outcome in one box.
private struct VerdictBox: View {
    let verdict: SheetVerdict

    var body: some View {
        let style = Self.style(verdict.tone)
        VStack(spacing: LayoutConstants.space2XS) {
            Text(verdict.label)
                .font(DarkFantasyTheme.diceRibbon)
                .tracking(1.2)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .allowsTightening(true)
            if let value = verdict.value {
                Text(value)
                    .font(DarkFantasyTheme.diceSheetVerdict)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            } else {
                Image("dice-zone-shield")
                    .resizable().scaledToFit()
                    .frame(height: 32)
            }
        }
        .foregroundStyle(style.text)
        .frame(width: 96)
        .padding(.vertical, LayoutConstants.spaceSM)
        .background(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).fill(style.fill))
        .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).stroke(style.edge, lineWidth: 1))
        .shadow(color: style.glow, radius: 10)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 4, y: 2)
    }

    private static func style(_ tone: SheetVerdict.Tone) -> (text: Color, fill: Color, edge: Color, glow: Color) {
        switch tone {
        case .crit:
            return (DarkFantasyTheme.diceSheetCritText, DarkFantasyTheme.diceSheetCritFill,
                    DarkFantasyTheme.diceSheetCritEdge, DarkFantasyTheme.diceSheetCritEdge.opacity(0.3))
        case .hit, .take:
            return (DarkFantasyTheme.diceSheetHitText, DarkFantasyTheme.diceSheetHitFill,
                    DarkFantasyTheme.danger, .clear)
        case .blocked:
            return (DarkFantasyTheme.diceSheetBlockText, DarkFantasyTheme.diceSheetBlockFill,
                    DarkFantasyTheme.diceSheetGuard, .clear)
        case .safe:
            return (DarkFantasyTheme.diceSheetSafeText, DarkFantasyTheme.diceSheetSafeFill,
                    DarkFantasyTheme.success, DarkFantasyTheme.success.opacity(0.25))
        case .idle:
            return (DarkFantasyTheme.textSecondary, DarkFantasyTheme.bgAbyss,
                    DarkFantasyTheme.borderMedium, .clear)
        }
    }
}

/// One Focus crystal, lit or empty.
private struct FocusCrystal: View {
    let lit: Bool
    var missing = false
    let width: CGFloat

    var body: some View {
        Image(lit ? "focus-crystal" : "focus-crystal-empty")
            .resizable()
            .scaledToFit()
            .frame(width: width, height: width * 2)
            .shadow(color: lit ? DarkFantasyTheme.goldBright.opacity(0.45) : (missing ? DarkFantasyTheme.danger.opacity(0.9) : .clear),
                    radius: lit ? 3 : 1.5)
    }
}

/// Reroll / Set face: icon and title, the cost in crystals, one line on what it does.
private struct ActionCard: View {
    enum Look { case ready, idle, locked }
    let icon: String
    let title: String
    let cost: Int
    let focus: Int
    let state: Look
    let lockReason: String?
    let desc: Text

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            HStack(spacing: LayoutConstants.spaceSM) {
                if state == .locked {
                    Image("icon-padlock").resizable().scaledToFit().frame(width: 24, height: 24)
                        .saturation(0.2)
                } else {
                    Image(icon).resizable().scaledToFit().frame(width: 26, height: 26)
                }
                Text(title)
                    .font(DarkFantasyTheme.diceSheetAction)
                    .tracking(1.2)
                    .foregroundStyle(state == .locked ? DarkFantasyTheme.textTertiaryAA : DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            HStack(spacing: LayoutConstants.spaceXS) {
                HStack(spacing: 2) {
                    ForEach(0..<max(0, cost), id: \.self) { i in
                        FocusCrystal(lit: i < focus, missing: i >= focus, width: 10)
                    }
                }
                Text("\(cost) FOCUS")
                    .font(DarkFantasyTheme.diceRibbon)
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
            }
            if state == .locked {
                if let lockReason {
                    Text(lockReason)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textSecondary)
                } else {
                    Text("NEED \(max(0, cost - focus)) MORE")
                        .font(DarkFantasyTheme.diceRibbon)
                        .tracking(1.2)
                        .foregroundStyle(DarkFantasyTheme.diceSheetNeed)
                    Text("Focus fills +1 each round")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
                        .fixedSize(horizontal: false, vertical: true)
                }
            } else {
                desc
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity, minHeight: 104, alignment: .topLeading)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .fill(state == .locked
                      ? AnyShapeStyle(DarkFantasyTheme.bgAbyss.opacity(0.6))
                      : AnyShapeStyle(LinearGradient(colors: [DarkFantasyTheme.bgElevated, DarkFantasyTheme.bgSecondary],
                                                     startPoint: .top, endPoint: .bottom)))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .strokeBorder(state == .ready ? DarkFantasyTheme.gold : DarkFantasyTheme.borderMedium,
                              style: StrokeStyle(lineWidth: state == .ready ? 1.5 : 1, dash: state == .locked ? [5, 4] : []))
        )
        .shadow(color: state == .ready ? DarkFantasyTheme.gold.opacity(0.25) : .clear, radius: 8)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 6, y: 3)
        .contentShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG))
    }
}

private struct SheetPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.06 : 0)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { SFXManager.shared.play(.uiTap) }
            }
    }
}
