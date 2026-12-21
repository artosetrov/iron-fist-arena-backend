//
//  TalentDetailSheet.swift
//  Hexbound
//
//  The node card of the forged talent tree (2026-12-18 redesign). A bottom
//  panel that leaves the node in view above it (the tree parks the node there):
//
//    tag · name · rank            "TALENT · FAITH" / Iron Will / Rank 1 of 3
//    what it gives                +3% → +6% Magic resist, and what that means in a fight
//    rank chips                   each rank's value and SP
//    rune block                   keystones, ultimates and lesser runes: the rune and its die
//    path block                   locked node: the steps there, their SP, one tap to stage
//    needs / leads to · flavor
//    footer, always on screen     UNDO · LEARN / STAGE PATH / SOCKET IN DICE
//
//  Values are computed from the node's bonus (per rank, `build-stats.ts`),
//  rune lines from the rune engine (`runes.ts` via the tree API) — not from the
//  catalog descriptions, which promised things the server doesn't do.
//

import SwiftUI

struct TalentDetailSheet: View {
    let vm: PassiveTreeViewModel
    let node: PassiveNode
    let layout: TalentTreeLayout
    let path: TalentPath?
    let diceRunes: [DiceRuneEntry]
    let maxHeight: CGFloat
    let bottomInset: CGFloat
    let onClose: () -> Void
    let onOpenDice: () -> Void

    private var kind: TalentNodeKind { layout.kinds[node.id] ?? TalentNodeKind(node: node) }
    private var committed: Int { vm.committedRank(for: node.id) }
    private var eff: Int { vm.effectiveRank(for: node.id) }
    private var maxRank: Int { node.maxRankResolved }
    private var pathStyle: TalentLaneStyle { layout.pathStyle(of: node.id) }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(DarkFantasyTheme.talentPanelEdge.opacity(0.6))
                .frame(width: 40, height: 5)
                .padding(.top, LayoutConstants.spaceSM)
                .padding(.bottom, LayoutConstants.spaceXS)
                .accessibilityHidden(true)

            if vm.hasPendingChanges { stagedStrip }

            ViewThatFits(in: .vertical) {
                content
                ScrollView(showsIndicators: false) { content }
                    .mask {
                        VStack(spacing: 0) {
                            Color.black
                            LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                                .frame(height: 26)
                        }
                    }
            }

            footer
        }
        .frame(maxWidth: .infinity)
        .frame(maxHeight: maxHeight, alignment: .top)
        .background(TalentPanelBackground())
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    // MARK: - Staged strip

    private var stagedStrip: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(vm.pendingSummary.isEmpty ? "Changes staged" : vm.pendingSummary)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentStaged)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button("APPLY \(vm.pendingCost) SP") { vm.commitPending() }
                .buttonStyle(.compactPrimary)
                .frame(minHeight: 44)
                .disabled(vm.isMutating)
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceXS)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                .fill(DarkFantasyTheme.talentStaged.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                        .strokeBorder(DarkFantasyTheme.talentStaged.opacity(0.35), style: StrokeStyle(lineWidth: 1, dash: [4, 4]))
                )
        )
        .padding(.horizontal, LayoutConstants.spaceMD + 2)
        .padding(.bottom, LayoutConstants.spaceSM)
    }

    // MARK: - Content

    private var content: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            header
            if node.isRanked && node.raisesStat { valueBlock }
            if showRanks { rankChips }
            if node.rune != nil { runeBlock }
            if let path { pathBlock(path) }
            if path == nil { links }
            if let flavor = node.flavor, !flavor.isEmpty { flavorLine(flavor) }
        }
        .padding(.horizontal, LayoutConstants.spaceMD + 2)
        .padding(.bottom, LayoutConstants.spaceMS)
        .fixedSize(horizontal: false, vertical: true)
    }

    private var showRanks: Bool { maxRank > 1 && node.raisesStat && path == nil }

    // MARK: Header

    private var tag: String {
        switch kind {
        case .rune:
            return "RUNE · \(dieWord)"
        case .stat:
            return "STAT · FOUNDATION"
        default:
            return "\(kind.cardTag) · \(pathStyle.name)"
        }
    }

    private var tagColor: Color {
        switch kind {
        case .rune: return DarkFantasyTheme.talentMuted
        case .stat: return DarkFantasyTheme.talentLaneNeutral
        default: return pathStyle.color
        }
    }

    private var rankLine: String {
        if maxRank > 1 {
            if eff == 0 { return "Not learned · \(maxRank) ranks" }
            return "Rank \(eff) of \(maxRank)" + (eff > committed ? " · staged" : "")
        }
        if eff == 0 { return "Not learned · \(node.rankCostSchedule.first ?? node.cost) SP" }
        return eff > committed ? "Staged · press Apply" : "Learned"
    }

    private var header: some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceMS) {
            TalentCardArt(kind: kind, icon: layout.icons[node.id], lit: eff > 0, staged: eff > committed, locked: !vm.isReachable(node) && eff == 0)
            VStack(alignment: .leading, spacing: 2) {
                Text(tag)
                    .font(DarkFantasyTheme.talentCardTag)
                    .tracking(1.5)
                    .foregroundStyle(tagColor)
                    .lineLimit(1)
                    .minimumScaleFactor(0.9)
                Text(node.cardName)
                    .font(DarkFantasyTheme.talentCardName)
                    .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(rankLine)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentMuted)
            }
            Spacer(minLength: 0)
            Button(action: onClose) {
                Image(systemName: "xmark")
            }
            .buttonStyle(.closeButton)
            .accessibilityLabel("Close")
        }
        .padding(.top, LayoutConstants.spaceXS)
    }

    // MARK: Value

    private var valueBlock: some View {
        let stat = node.talentStat
        let nowText = eff > 0 ? stat.format(node.statValue(atRank: eff)) : "—"
        let nextRank = min(maxRank, eff + 1)
        let nextText = eff < maxRank ? stat.format(node.statValue(atRank: nextRank)) : "MAX"
        let fight: String = {
            if stat == .maxHp, let hp = vm.maxHpPreview(node: node, atRank: nextRank) {
                return eff < maxRank ? "Your Max HP: \(hp.now) → \(hp.next)" : "Your Max HP: \(hp.now)"
            }
            return stat.meaning(node.statValue(atRank: nextRank))
        }()
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
                Text(nowText)
                    .font(DarkFantasyTheme.talentCardValue)
                    .foregroundStyle(eff > 0 ? DarkFantasyTheme.talentLabelLit : DarkFantasyTheme.talentMuted)
                Text("→")
                    .font(DarkFantasyTheme.talentCardValueSmall)
                    .foregroundStyle(DarkFantasyTheme.talentMuted)
                    .accessibilityLabel("then")
                Text(nextText)
                    .font(DarkFantasyTheme.talentCardValue)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
                Text(stat.name)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentMuted)
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
            }
            Rectangle().fill(DarkFantasyTheme.talentBlockEdge.opacity(0.7)).frame(height: 1)
            Text(fight)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(stat.isDeadInDice ? DarkFantasyTheme.talentBad : DarkFantasyTheme.talentLabelLit)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(LayoutConstants.spaceMS + 2)
        .background(TalentBlockBackground())
    }

    private var rankChips: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            ForEach(1...maxRank, id: \.self) { r in
                let cost = node.rankCostSchedule.indices.contains(r - 1) ? node.rankCostSchedule[r - 1] : node.cost
                let isOn = r <= committed
                let isStaged = r > committed && r <= eff
                HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceXS) {
                    Text(node.talentStat.format(node.statValue(atRank: r)))
                        .font(DarkFantasyTheme.itemCardValue)
                        .foregroundStyle(isOn ? DarkFantasyTheme.goldBright : (isStaged ? DarkFantasyTheme.talentStaged : DarkFantasyTheme.talentLabel))
                    Text("\(cost) SP")
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.talentHint)
                }
                .frame(maxWidth: .infinity, minHeight: 44)
                .background(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                        .fill(isOn ? DarkFantasyTheme.gold.opacity(0.12) : DarkFantasyTheme.talentBlockFill.opacity(0.5))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                        .strokeBorder(
                            isOn ? DarkFantasyTheme.gold.opacity(0.8) : (isStaged ? DarkFantasyTheme.talentStaged.opacity(0.8) : DarkFantasyTheme.talentBlockEdge),
                            style: StrokeStyle(lineWidth: 1, dash: isStaged ? [4, 3] : [])
                        )
                )
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Rank \(r): \(node.talentStat.format(node.statValue(atRank: r))) for \(cost) skill points\(isOn ? ", learned" : (isStaged ? ", staged" : ""))")
            }
        }
    }

    // MARK: Rune

    private var dieWord: String { node.rune?.die == "grd" ? "GUARD DIE" : "ATTACK DIE" }

    private var runeTierWord: String {
        switch node.rune?.tier {
        case "great": return "GREAT RUNE"
        case "path": return "PATH RUNE"
        default: return "LESSER RUNE"
        }
    }

    /// Where a learned rune sits on the dice, from the Dice tab's loadout.
    private var socketLine: (text: String, ok: Bool)? {
        guard committed > 0, let entry = diceRunes.first(where: { $0.nodeKey == node.nodeKey }) else { return nil }
        if let placed = entry.socketed {
            let die = placed.die == "grd" ? "guard" : "attack"
            return ("On the \(DiceZone.of(face: placed.face).label.uppercased()) face of your \(die) die", true)
        }
        return ("Not socketed yet — put it on a face in Dice", false)
    }

    @ViewBuilder
    private var runeBlock: some View {
        if let rune = node.rune {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                if kind == .keystone || kind == .ultimate, node.raisesStat {
                    HStack(alignment: .firstTextBaseline) {
                        Text("Always on")
                            .font(DarkFantasyTheme.talentCardTag)
                            .tracking(1.5)
                            .foregroundStyle(DarkFantasyTheme.talentHint)
                        Spacer(minLength: LayoutConstants.spaceSM)
                        Text("\(node.talentStat.format(node.statValue(atRank: 1))) \(node.talentStat.name)")
                            .font(DarkFantasyTheme.talentCardValueSmall)
                            .foregroundStyle(node.talentStat.isDeadInDice ? DarkFantasyTheme.talentBad : DarkFantasyTheme.goldBright)
                    }
                    if node.talentStat.isDeadInDice {
                        Text(node.talentStat.meaning(0))
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.talentBad)
                    }
                    Rectangle().fill(DarkFantasyTheme.talentBlockEdge.opacity(0.7)).frame(height: 1)
                }
                HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
                    if UIImage(named: rune.asset) != nil {
                        Image(rune.asset)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 34, height: 42)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                        Text("\(runeTierWord) · \(dieWord)")
                            .font(DarkFantasyTheme.talentCardTag)
                            .tracking(1.5)
                            .foregroundStyle(DarkFantasyTheme.talentLaneFaith)
                        Text(rune.desc)
                            .font(DarkFantasyTheme.talentCardValueSmall)
                            .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(kind == .rune
                     ? "Fires when its face of the \(dieWord.lowercased()) lands: about 1 round in 6."
                     : "Socket: \(dieWord.lowercased()) · fires about 1 round in 6")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentHint)
                    .fixedSize(horizontal: false, vertical: true)
                if let line = socketLine {
                    Text(line.text)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(line.ok ? DarkFantasyTheme.talentGood : DarkFantasyTheme.talentStaged)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(LayoutConstants.spaceMS + 2)
            .background(TalentBlockBackground())
        }
    }

    // MARK: Path

    private func pathBlock(_ path: TalentPath) -> some View {
        let have = vm.pointsAvailableAfterPending
        let level = vm.level
        let haveLine = path.total <= have
            ? "You have \(have) SP — enough for all of it."
            : "You have \(have) SP · \(path.total - have) more by level \(level + path.total - have)."
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            HStack(alignment: .firstTextBaseline) {
                Text("Path")
                    .font(DarkFantasyTheme.talentCardTag)
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.talentHint)
                Spacer()
                Text("\(path.steps.count) \(path.steps.count == 1 ? "step" : "steps") · \(path.total) SP")
                    .font(DarkFantasyTheme.talentCardTag)
                    .tracking(1)
                    .foregroundStyle(DarkFantasyTheme.talentPath)
            }
            TalentFlowLayout(spacing: LayoutConstants.spaceSM - 2) {
                ForEach(Array(path.steps.enumerated()), id: \.element.id) { i, step in
                    let isGoal = step.id == node.id
                    HStack(spacing: LayoutConstants.spaceXS + 2) {
                        Text("\(i + 1)")
                            .font(DarkFantasyTheme.talentStepNumber)
                            .foregroundStyle(DarkFantasyTheme.textOnGold)
                            .frame(minWidth: 24, minHeight: 24)
                            .background(Circle().fill(DarkFantasyTheme.talentPath))
                        Text(step.cardName)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(isGoal ? DarkFantasyTheme.goldBright : DarkFantasyTheme.talentLabelLit)
                        Text("\(step.rankCostSchedule.first ?? step.cost) SP")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.talentHint)
                    }
                    .padding(.leading, 3)
                    .padding(.trailing, LayoutConstants.spaceSM + 2)
                    .padding(.vertical, 3)
                    .background(Capsule().fill(DarkFantasyTheme.talentPath.opacity(0.08)))
                    .overlay(Capsule().strokeBorder(isGoal ? DarkFantasyTheme.goldBright : DarkFantasyTheme.talentPath.opacity(0.35), lineWidth: 1))
                }
            }
            Text(haveLine)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(LayoutConstants.spaceMS + 2)
        .background(TalentBlockBackground())
    }

    // MARK: Links + flavor

    private var links: some View {
        let myY = layout.positions[node.id]?.y ?? 0
        let neighbors = (layout.adjacency[node.id] ?? []).compactMap { vm.node($0) }
        let isRune = kind == .rune
        let from = isRune ? neighbors : neighbors.filter { n in
            let y = layout.positions[n.id]?.y ?? 0
            return y < myY || (y == myY && layout.kinds[n.id] != .rune)
        }
        let to = isRune ? [] : neighbors.filter { n in
            (layout.positions[n.id]?.y ?? 0) > myY && layout.kinds[n.id] != .rune
        }
        let anyLit = from.contains { vm.effectiveRank(for: $0.id) > 0 }
        return VStack(alignment: .leading, spacing: 2) {
            if node.isStartNode {
                Text("✓ Open from the start")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentGood)
            } else if !from.isEmpty {
                Text((anyLit ? "✓ Needs " : "✕ Needs ") + from.map(\.cardName).joined(separator: " or "))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(anyLit ? DarkFantasyTheme.talentGood : DarkFantasyTheme.talentBad)
            }
            if !to.isEmpty {
                Text("Leads to " + to.map(\.cardName).joined(separator: ", "))
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentHint)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    private func flavorLine(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            Rectangle().fill(DarkFantasyTheme.talentPanelEdge.opacity(0.22)).frame(height: 1)
            Text(text)
                .font(DarkFantasyTheme.talentFlavorFont)
                .foregroundStyle(DarkFantasyTheme.talentFlavor)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    // MARK: - Footer (always on screen)

    private enum Action {
        case learn, socket, stagePath(maxSteps: Int?), none
    }

    private var primary: (label: String, enabled: Bool, action: Action, note: String?) {
        if kind == .rune && committed > 0 {
            return ("SOCKET IN DICE", true, .socket, nil)
        }
        if eff >= maxRank {
            return (maxRank > 1 ? "MAX RANK" : (eff > committed ? "STAGED" : "LEARNED"), false, .none, nil)
        }
        if !vm.isReachable(node) {
            guard let path else { return ("LOCKED", false, .none, nil) }
            let can = vm.affordablePrefix(of: path)
            if can.steps == path.steps.count {
                return ("STAGE PATH · \(path.total) SP", true, .stagePath(maxSteps: nil), nil)
            }
            if can.steps > 0 {
                let word = can.steps == 1 ? "STEP" : "STEPS"
                return ("STAGE FIRST \(can.steps) \(word) · \(can.sp) SP", true, .stagePath(maxSteps: can.steps), nil)
            }
            return ("NEED \(path.total) SP", false, .none, "Next point at level \(vm.level + 1).")
        }
        let next = vm.nextRankCost(for: node) ?? 0
        let label = (eff > 0 ? "LEARN RANK \(eff + 1)" : "LEARN") + " · \(next) SP"
        let enabled = vm.canStageRankUp(node)
        let left = vm.pointsAvailableAfterPending
        let note = enabled ? nil : "Need \(next) SP — you have \(left). Next point at level \(vm.level + 1)."
        return (label, enabled, .learn, note)
    }

    private var footer: some View {
        let p = primary
        let canUndo = eff > committed
        return VStack(spacing: LayoutConstants.spaceSM) {
            if let note = p.note {
                Text(note)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentHint)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: LayoutConstants.spaceSM + 2) {
                if canUndo {
                    Button(maxRank > 1 ? "UNDO RANK \(eff)" : "UNDO") { vm.unstageRankStep(node) }
                        .buttonStyle(.ghost)
                        .frame(width: maxRank > 1 ? 150 : 110)
                        .disabled(vm.isMutating)
                }
                Button(p.label) { perform(p.action) }
                    .buttonStyle(.primary)
                    .disabled(!p.enabled || vm.isMutating)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD + 2)
        .padding(.top, LayoutConstants.spaceMS)
        .padding(.bottom, max(bottomInset, LayoutConstants.spaceMS) + LayoutConstants.spaceSM)
        .background(
            DarkFantasyTheme.talentPanelBottom
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: -6)
                .mask { Rectangle().padding(.top, -20) }
        )
    }

    private func perform(_ action: Action) {
        switch action {
        case .learn:
            vm.stageNextRank(node)
        case .socket:
            onOpenDice()
        case .stagePath(let maxSteps):
            vm.stagePath(to: node, maxSteps: maxSteps)
        case .none:
            break
        }
    }
}

// MARK: - Pieces shared by the card, dock and sheets

/// The panel material: dark leather-brown, a bronze top edge, rounded top corners.
struct TalentPanelBackground: View {
    var body: some View {
        UnevenRoundedRectangle(topLeadingRadius: LayoutConstants.radius2XL, topTrailingRadius: LayoutConstants.radius2XL)
            .fill(LinearGradient(colors: [DarkFantasyTheme.talentPanelTop, DarkFantasyTheme.talentPanelBottom], startPoint: .top, endPoint: .bottom))
            .overlay(
                UnevenRoundedRectangle(topLeadingRadius: LayoutConstants.radius2XL, topTrailingRadius: LayoutConstants.radius2XL)
                    .stroke(DarkFantasyTheme.talentPanelEdge.opacity(0.9), lineWidth: 1)
                    .mask { LinearGradient(colors: [.black, .black.opacity(0)], startPoint: .top, endPoint: .center) }
            )
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 22, y: -10)
            .ignoresSafeArea(edges: .bottom)
    }
}

/// An inset block inside a panel.
struct TalentBlockBackground: View {
    var body: some View {
        RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
            .fill(DarkFantasyTheme.talentBlockFill.opacity(0.55))
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                    .strokeBorder(DarkFantasyTheme.talentBlockEdge, lineWidth: 1)
            )
    }
}

/// The node's frame and emblem, small, for card headers and the help sheet.
struct TalentCardArt: View {
    let kind: TalentNodeKind
    let icon: String?
    var lit = false
    var staged = false
    var locked = false
    var size: CGFloat = 64

    var body: some View {
        let s = kind.socket
        let d = size * max(s.diameter, 0.6)
        ZStack {
            if kind != .rune {
                Group {
                    if kind == .keystone {
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    } else {
                        Circle()
                    }
                }
                .foregroundStyle(
                    RadialGradient(
                        colors: staged
                            ? [DarkFantasyTheme.talentStaged, DarkFantasyTheme.talentStagedDeep, DarkFantasyTheme.talentStagedEdge]
                            : (lit
                               ? [DarkFantasyTheme.talentMoltenLight, DarkFantasyTheme.talentMoltenMid, DarkFantasyTheme.talentMoltenDeep, DarkFantasyTheme.talentMoltenEdge]
                               : [DarkFantasyTheme.talentSocketTop, DarkFantasyTheme.talentSocketBottom]),
                        center: .center, startRadius: 0, endRadius: d * 0.6
                    )
                )
                .frame(width: d, height: d)
                .offset(x: (s.center.x - 0.5) * size, y: (s.center.y - 0.5) * size)
            }
            if let icon {
                Image(icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: kind == .rune ? size * 0.62 : d * 0.9, height: kind == .rune ? size * 0.76 : d * 0.9)
                    .offset(x: (s.center.x - 0.5) * size, y: (s.center.y - 0.5) * size)
                    .grayscale(locked ? 1 : 0)
                    .brightness(locked ? -0.35 : 0)
            }
            if let frame = kind.frameAsset, UIImage(named: frame) != nil {
                Image(frame)
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
                    .saturation(locked ? 0.4 : 1)
                    .brightness(locked ? -0.25 : 0)
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}

/// Wraps chips onto as many lines as they need.
struct TalentFlowLayout: Layout {
    var spacing: CGFloat = 6

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let maxWidth = proposal.width ?? .infinity
        var x: CGFloat = 0
        var y: CGFloat = 0
        var lineHeight: CGFloat = 0
        var widest: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > 0 && x + size.width > maxWidth {
                y += lineHeight + spacing
                x = 0
                lineHeight = 0
            }
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
            widest = max(widest, x - spacing)
        }
        return CGSize(width: proposal.width ?? widest, height: y + lineHeight)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var x = bounds.minX
        var y = bounds.minY
        var lineHeight: CGFloat = 0
        for view in subviews {
            let size = view.sizeThatFits(.unspecified)
            if x > bounds.minX && x + size.width > bounds.maxX {
                y += lineHeight + spacing
                x = bounds.minX
                lineHeight = 0
            }
            view.place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
            x += size.width + spacing
            lineHeight = max(lineHeight, size.height)
        }
    }
}
