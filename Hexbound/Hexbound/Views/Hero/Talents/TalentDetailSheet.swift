//
//  TalentDetailSheet.swift
//  Hexbound
//
//  The node card of the forged talent tree (2026-12-18 redesign). A bottom
//  panel that leaves the node in view above it (the tree parks the node there):
//
//    medallion · name · tag       the node as it stands on the tree
//    rank track                   one forged socket per rank on a rail: learned ones
//                                 are molten, the next one breathes; SP under each
//    rune block                   keystones, ultimates and lesser runes: the rune and its die
//    path block                   locked node: the steps there, their SP, one tap to stage
//    needs / opens · flavor
//    footer, always on screen     Undo · Learn / Stage Path / Socket in Dice
//
//  2026-12-23 (Art: "templated"): kit pieces only. The forged panel, wells and
//  tags replaced the rounded boxes, and the rank track replaced the
//  "+1% → +2%" line and the three chips under it, which said the same twice.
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

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var buttonShakes = false

    /// The hero has just pressed this node's button without the points for it.
    private var isRefused: Bool { vm.pointsRefusal?.nodeId == node.id }

    private var kind: TalentNodeKind { layout.kinds[node.id] ?? TalentNodeKind(node: node) }
    private var committed: Int { vm.committedRank(for: node.id) }
    private var eff: Int { vm.effectiveRank(for: node.id) }
    private var maxRank: Int { node.maxRankResolved }
    private var pathStyle: TalentLaneStyle { layout.pathStyle(of: node.id) }

    var body: some View {
        VStack(spacing: 0) {
            // With nothing more to learn here, the footer itself is APPLY.
            if vm.hasPendingChanges && primary.enabled { stagedStrip }

            // A short screen gives up the flavor line first, then the neighbours (they stand on
            // the tree above), then scrolls: the line that says when a rune fires was cut
            // behind the button (QA 2026-12-29).
            ViewThatFits(in: .vertical) {
                content()
                content(flavor: false)
                content(flavor: false, neighbours: false)
                TalentPanelScroll { content() }
            }

            footer
        }
        .talentPanel(glow: eff > 0 ? DarkFantasyTheme.talentVeinGlow.opacity(0.22) : pathStyle.color.opacity(0.14),
                     maxHeight: maxHeight, bottomInset: bottomInset)
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
    }

    // MARK: - Staged strip

    private var stagedStrip: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text(vm.pendingSummary.isEmpty ? tr("Changes staged", "Есть набросок") : vm.pendingSummary)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.talentStaged)
                .lineLimit(2)
                .frame(maxWidth: .infinity, alignment: .leading)
            Button(tr("Apply · \(vm.pendingCost) SP", "Применить · \(vm.pendingCost) оч.")) { vm.commitPending() }
                .buttonStyle(.compactPrimary)
                .frame(minHeight: 44)
                .disabled(vm.isMutating)
        }
        .padding(.leading, LayoutConstants.spaceMD)
        .padding(.trailing, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceSM)
        .forgedWell(tint: DarkFantasyTheme.talentStaged)
        .padding(.horizontal, TalentPanelMetrics.inset)
        .padding(.bottom, LayoutConstants.spaceMS)
    }

    // MARK: - Content

    private func content(flavor showsFlavor: Bool = true, neighbours showsNeighbours: Bool = true) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            header
            if node.isRanked && node.raisesStat {
                if path == nil { rankBlock } else { lockedRankLine }
            }
            if node.rune != nil { runeBlock }
            if let path { pathBlock(path) }
            if path == nil, showsNeighbours { links }
            if showsFlavor, let flavor = node.flavor, !flavor.isEmpty { flavorLine(flavor) }
        }
        .padding(.horizontal, TalentPanelMetrics.inset)
        .padding(.bottom, LayoutConstants.spaceMS)
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Header

    private var tag: String {
        switch kind {
        case .rune:
            return "\(runeTierWord) · \(dieWord)"
        case .stat:
            return tr("Stat · Foundation", "Стат · Основа")
        default:
            return "\(kind.cardTag.capitalized) · \(pathStyle.name.capitalized)"
        }
    }

    private var tagColor: Color {
        switch kind {
        case .rune: return DarkFantasyTheme.talentMuted
        case .stat: return DarkFantasyTheme.talentLaneNeutral
        default: return pathStyle.color
        }
    }

    /// Only what the card doesn't show elsewhere: ranks stand on the track, a
    /// locked node's price on its path, a new one's on the button.
    private var stateLine: String? {
        guard maxRank == 1, eff > 0 else { return nil }
        return eff > committed ? tr("Staged · press Apply", "В наброске · жми «Применить»") : tr("Learned", "Выучен")
    }

    private var header: some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceMS) {
            TalentCardArt(kind: kind, icon: layout.icons[node.id], lit: eff > 0, staged: eff > committed,
                          locked: kind != .rune && !vm.isReachable(node) && eff == 0, size: 76)
                .background {
                    // A rune has no ring of its own: its stone lies on an iron plate.
                    if kind == .rune { ForgedIconPlate(kind: .iron) }
                }
                .shadow(color: eff > 0 ? DarkFantasyTheme.talentVeinGlow.opacity(0.5) : .clear, radius: 12)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 5, y: 3)
            VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                Text(node.cardName)
                    .font(DarkFantasyTheme.talentCardName)
                    .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)
                ForgedTag(text: tag, ink: tagColor)
                if let stateLine {
                    Text(stateLine)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(eff > committed ? DarkFantasyTheme.talentStaged : DarkFantasyTheme.talentGood)
                }
            }
            // All the room there is: a spacer beside it took half, and "Momentum"
            // broke in the middle of the word (QA, 2026-12-28).
            .frame(maxWidth: .infinity, alignment: .leading)
            Button(action: onClose) {
                GameGlyph("xmark")
            }
            .buttonStyle(.closeButton)
            .accessibilityLabel("Close")
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: Ranks

    /// What the next rank means in a fight (the learned one once it's maxed).
    private var fightLine: String {
        let stat = node.talentStat
        let rank = min(maxRank, eff + 1)
        if stat == .maxHp, let hp = vm.maxHpPreview(node: node, atRank: rank) {
            return eff < maxRank ? tr("Your Max HP: \(hp.now) → \(hp.next)", "Твоё макс. здоровье: \(hp.now) → \(hp.next)") : tr("Your Max HP: \(hp.now)", "Твоё макс. здоровье: \(hp.now)")
        }
        return stat.meaning(node.statValue(atRank: rank))
    }

    private var refusalLine: String {
        let cost = vm.nextRankCost(for: node) ?? node.cost
        let what = maxRank > 1 ? tr("Rank \(eff + 1)", "Ранг \(eff + 1)") : tr("This", "Это")
        return tr("\(what) costs \(cost) SP, you have \(vm.pointsAvailableAfterPending).", "\(what) стоит \(cost) оч., у тебя \(vm.pointsAvailableAfterPending).")
    }

    private func rankState(_ rank: Int) -> TalentRankTrack.RankState {
        if rank <= committed { return .learned }
        if rank <= eff { return .staged }
        return rank == eff + 1 ? .next : .ahead
    }

    /// Spelled out step by step: as one `map` inside the view the compiler ran
    /// out of time on it (CI, 2026-12-23).
    private var trackRanks: [TalentRankTrack.Rank] {
        let stat = node.talentStat
        let costs = node.rankCostSchedule
        var ranks: [TalentRankTrack.Rank] = []
        for rank in 1...max(1, maxRank) {
            let value: String = stat.format(node.statValue(atRank: rank))
            let cost: Int = costs.indices.contains(rank - 1) ? costs[rank - 1] : node.cost
            ranks.append(TalentRankTrack.Rank(value: value, cost: cost, state: rankState(rank)))
        }
        return ranks
    }

    private var rankBlock: some View {
        let stat = node.talentStat
        return VStack(spacing: LayoutConstants.spaceSM) {
            Text(stat.name)
                .font(DarkFantasyTheme.statPlateName)
                .foregroundStyle(DarkFantasyTheme.gold)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
            TalentRankTrack(ranks: trackRanks, refused: isRefused)
            // Short of points, the reason takes the line's place: the card keeps its height.
            Text(isRefused ? refusalLine : fightLine)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(isRefused
                                 ? DarkFantasyTheme.itemSlotPriceShort
                                 : (stat.isDeadInDice ? DarkFantasyTheme.talentBad : DarkFantasyTheme.talentLabelLit))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .forgedWell(tint: eff > 0 ? DarkFantasyTheme.talentVeinGlow : nil)
    }

    /// A locked node is about the way there: its ranks shrink to one line, so
    /// the path stands on the card without scrolling.
    private var lockedRankLine: some View {
        let stat = node.talentStat
        return HStack(alignment: .firstTextBaseline, spacing: LayoutConstants.spaceSM) {
            Text(stat.name)
                .font(DarkFantasyTheme.statPlateName)
                .foregroundStyle(stat.isDeadInDice ? DarkFantasyTheme.talentBad : DarkFantasyTheme.gold)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
            Spacer(minLength: LayoutConstants.spaceSM)
            Text(trackRanks.map(\.value).joined(separator: " · "))
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(DarkFantasyTheme.talentLabelLit)
        }
        .lineLimit(1)
        .minimumScaleFactor(0.8)
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .forgedWell()
        .accessibilityElement(children: .combine)
    }

    // MARK: Rune

    private var dieWord: String { node.rune?.die == "grd" ? tr("Guard Die", "Кость защиты") : tr("Attack Die", "Кость атаки") }

    private var runeTierWord: String {
        switch node.rune?.tier {
        case "great": return tr("Great Rune", "Великая руна")
        case "path": return tr("Path Rune", "Руна Пути")
        default: return tr("Lesser Rune", "Малая руна")
        }
    }

    /// Where a learned rune sits on the dice, from the Dice tab's loadout.
    private var socketLine: (text: String, ok: Bool)? {
        guard committed > 0, let entry = diceRunes.first(where: { $0.nodeKey == node.nodeKey }) else { return nil }
        if let placed = entry.socketed {
            let die = placed.die == "grd" ? "guard" : "attack"
            return (tr("On the \(DiceZone.of(face: placed.face).label.uppercased()) face of your \(die) die", "Стоит на грани «\(DiceZone.of(face: placed.face).label.uppercased())», кость: \(die)"), true)
        }
        return (tr("Not socketed yet — put it on a face in Dice", "Пока не вставлена: поставь её на грань во вкладке «Кости»"), false)
    }

    @ViewBuilder
    private var runeBlock: some View {
        if let rune = node.rune {
            VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
                if kind == .keystone || kind == .ultimate, node.raisesStat {
                    HStack(alignment: .firstTextBaseline) {
                        Text(tr("Always on", "Работает всегда"))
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
                    ForgedDivider(showsBoss: false, railHeight: 6)
                }
                HStack(alignment: .top, spacing: LayoutConstants.spaceMS) {
                    if kind != .rune, UIImage(named: rune.asset) != nil {
                        Image(rune.asset)
                            .resizable()
                            .scaledToFit()
                            .frame(width: 34, height: 42)
                            .shadow(color: committed > 0 ? DarkFantasyTheme.talentVeinGlow.opacity(0.9) : .clear, radius: 6)
                            .frame(width: 60, height: 60)
                            .background(ForgedIconPlate(kind: .iron))
                            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 4, y: 2)
                            .accessibilityHidden(true)
                    }
                    VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                        if kind != .rune {
                            Text("\(runeTierWord) · \(dieWord)")
                                .font(DarkFantasyTheme.talentCardTag)
                                .tracking(1.5)
                                .foregroundStyle(DarkFantasyTheme.talentLaneFaith)
                        }
                        Text(rune.desc.tr)
                            .font(DarkFantasyTheme.talentCardValueSmall)
                            .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                Text(kind == .rune
                     ? tr("Fires when its face of the \(dieWord.lowercased()) lands: about 1 round in 6.", "Срабатывает, когда выпадает её грань (\(dieWord.lowercased())): примерно 1 раунд из 6.")
                     : tr("Socket: \(dieWord.lowercased()) · fires about 1 round in 6", "Гнездо: \(dieWord.lowercased()) · срабатывает примерно в 1 раунде из 6"))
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
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(LayoutConstants.spaceMD)
            .forgedWell(tint: committed > 0 ? DarkFantasyTheme.talentVeinGlow : nil)
        }
    }

    // MARK: Path

    private func pathBlock(_ path: TalentPath) -> some View {
        let have = vm.pointsAvailableAfterPending
        let missing = path.total - have
        let when: String = vm.levelBringing(missing).map { tr("by level \($0)", "к уровню \($0)") } ?? "needed"
        let haveLine: String = missing <= 0
            ? tr("You have \(have) SP , enough for all of it.", "У тебя \(have) оч., хватит на всё.")
            : tr("You have \(have) SP · \(missing) more \(when).", "У тебя \(have) оч. · ещё \(missing) \(when).")
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            HStack(alignment: .firstTextBaseline) {
                Text(tr("The Way There", "Путь к нему"))
                    .font(DarkFantasyTheme.statPlateName)
                    .foregroundStyle(DarkFantasyTheme.gold)
                Spacer()
                Text(tr("\(path.steps.count) \(path.steps.count == 1 ? "step" : "steps") · \(path.total) SP", "\(path.steps.count) \(ruPlural(path.steps.count, "шаг", "шага", "шагов")) · \(path.total) оч."))
                    .font(DarkFantasyTheme.talentCardTag)
                    .tracking(1)
                    .foregroundStyle(DarkFantasyTheme.talentPath)
            }
            TalentFlowLayout(spacing: LayoutConstants.spaceMD) {
                ForEach(Array(path.steps.enumerated()), id: \.element.id) { i, step in
                    let isGoal = step.id == node.id
                    TalentNodeChip(
                        kind: layout.kinds[step.id] ?? TalentNodeKind(node: step),
                        icon: layout.icons[step.id],
                        name: step.cardName,
                        note: tr("\(step.rankCostSchedule.first ?? step.cost) SP", "\(step.rankCostSchedule.first ?? step.cost) оч."),
                        lit: vm.effectiveRank(for: step.id) > 0,
                        ink: isGoal ? DarkFantasyTheme.goldBright : DarkFantasyTheme.talentLabelLit,
                        step: i + 1
                    )
                }
            }
            Text(haveLine)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(isRefused ? DarkFantasyTheme.itemSlotPriceShort : DarkFantasyTheme.talentMuted)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(LayoutConstants.spaceMD)
        .forgedWell(tint: DarkFantasyTheme.talentPath)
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
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            if !node.isStartNode, !from.isEmpty {
                linkRow(from.count > 1 ? tr("Needs one of", "Нужен один из") : tr("Needs", "Нужен"), from,
                        color: anyLit ? DarkFantasyTheme.talentGood : DarkFantasyTheme.talentBad)
            }
            if !to.isEmpty {
                linkRow(tr("Opens", "Открывает"), to, color: DarkFantasyTheme.talentHint)
            }
        }
    }

    /// Neighbours as the tree shows them: their medallions, not a line of names.
    private func linkRow(_ word: String, _ nodes: [PassiveNode], color: Color) -> some View {
        HStack(alignment: .center, spacing: LayoutConstants.spaceMS) {
            Text(word)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(color)
                .fixedSize()
            TalentFlowLayout(spacing: LayoutConstants.spaceMS) {
                ForEach(nodes) { n in
                    TalentNodeChip(
                        kind: layout.kinds[n.id] ?? TalentNodeKind(node: n),
                        icon: layout.icons[n.id],
                        name: n.cardName,
                        lit: vm.effectiveRank(for: n.id) > 0
                    )
                }
            }
        }
        .accessibilityElement(children: .combine)
    }

    private func flavorLine(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.talentFlavorFont)
            .foregroundStyle(DarkFantasyTheme.talentFlavor)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .fixedSize(horizontal: false, vertical: true)
    }

    // MARK: - Footer (always on screen)

    private enum Action {
        case learn, socket, stagePath(maxSteps: Int?), apply, none
        /// Short of points: the plate is grey, but a press says why.
        case refuse(cost: Int)

        var isRefusal: Bool {
            if case .refuse = self { return true }
            return false
        }
    }

    private var primary: (label: String, enabled: Bool, action: Action, note: String?) {
        if kind == .rune && committed > 0 {
            return (tr("Socket in Dice", "Вставить в кость"), true, .socket, nil)
        }
        if eff >= maxRank {
            return (maxRank > 1 ? tr("Max Rank", "Макс. ранг") : (eff > committed ? tr("Staged", "В наброске") : tr("Learned", "Выучен")), false, .none, nil)
        }
        if !vm.isReachable(node) {
            guard let path else { return (tr("Locked", "Закрыто"), false, .none, nil) }
            let can = vm.affordablePrefix(of: path)
            if can.steps == path.steps.count {
                return (tr("Stage Path · \(path.total) SP", "Набросать путь · \(path.total) оч."), true, .stagePath(maxSteps: nil), nil)
            }
            if can.steps > 0 {
                let word = can.steps == 1 ? tr("Step", "Шаг") : tr("Steps", "Шаги")
                return (tr("Stage First \(can.steps) \(word) · \(can.sp) SP", "Набросать первые шаги: \(can.steps) · \(can.sp) оч."), true, .stagePath(maxSteps: can.steps), nil)
            }
            return (tr("Need \(path.total) SP", "Нужно \(path.total) оч."), false, .refuse(cost: path.total), nil)
        }
        let next = vm.nextRankCost(for: node) ?? 0
        guard vm.canStageRankUp(node) else {
            // The button says what is missing; one point comes with every level.
            let short = max(1, next - vm.pointsAvailableAfterPending)
            let when = vm.levelBringing(short).map { tr(" · Level \($0)", " · Уровень \($0)") } ?? ""
            return (tr("Need \(short) More SP\(when)", "Нужно ещё \(short) оч.\(when)"), false, .refuse(cost: next), nil)
        }
        return ((eff > 0 ? tr("Learn Rank \(eff + 1)", "Выучить ранг \(eff + 1)") : tr("Learn", "Выучить")) + tr(" · \(next) SP", " · \(next) оч."), true, .learn, nil)
    }

    /// One main action at a time: while changes wait and this node has nothing
    /// left to press, the big plate applies them.
    private var footerAction: (label: String, enabled: Bool, action: Action, note: String?) {
        let p = primary
        guard vm.hasPendingChanges, !p.enabled else { return p }
        // Apply takes every staged change, not only this node's: say which.
        let appliesMore = !vm.pendingSummary.isEmpty && (vm.pendingRanks.count > 1 || eff == committed)
        return (tr("Apply · \(vm.pendingCost) SP", "Применить · \(vm.pendingCost) оч."), true, .apply,
                appliesMore ? tr("Forges \(vm.pendingSummary)", "Выкует: \(vm.pendingSummary)") : nil)
    }

    private var footer: some View {
        let p = footerAction
        let canUndo = eff > committed
        return VStack(spacing: LayoutConstants.spaceSM) {
            if let note = p.note {
                Text(note)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentMuted)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: LayoutConstants.spaceSM + 2) {
                if canUndo {
                    Button(maxRank > 1 ? tr("Undo Rank \(eff)", "Вернуть ранг \(eff)") : tr("Undo", "Вернуть")) { vm.unstageRankStep(node) }
                        .buttonStyle(.ghost)
                        .frame(width: maxRank > 1 ? 150 : 110)
                        .disabled(vm.isMutating)
                }
                Button(p.label) { perform(p.action) }
                    // Grey by its style, not `.disabled`: a refused press has to land.
                    .buttonStyle(.primary(enabled: p.enabled))
                    .buttonLoading(vm.isMutating)
                    .disabled(!(p.enabled || p.action.isRefusal) || vm.isMutating)
                    .screenShake(trigger: $buttonShakes, intensity: 6)
            }
        }
        .padding(.horizontal, TalentPanelMetrics.inset)
        .padding(.top, LayoutConstants.spaceXS)
    }

    private func perform(_ action: Action) {
        switch action {
        case .learn:
            vm.stageNextRank(node)
        case .socket:
            onOpenDice()
        case .apply:
            vm.commitPending()
        case .stagePath(let maxSteps):
            vm.stagePath(to: node, maxSteps: maxSteps)
        case .refuse(let cost):
            vm.refusePoints(for: node, cost: cost)
            if !reduceMotion { buttonShakes = true }
        case .none:
            break
        }
    }
}

// MARK: - Pieces shared by the card, dock and sheets

enum TalentPanelMetrics {
    /// Content inset from the panel's edge: clear of its iron rails.
    static let inset: CGFloat = 22
}

/// The tree's bottom panels (node card, staged dock, Build, ?): the kit's forged
/// panel clasped by the divider's boss, as tall as its content up to `maxHeight`,
/// over a pool of dark so the tree doesn't fight it.
private struct TalentPanelModifier: ViewModifier {
    let glow: Color
    let maxHeight: CGFloat
    let bottomInset: CGFloat

    func body(content: Content) -> some View {
        content
            .frame(maxWidth: .infinity)
            .padding(.vertical, TalentPanelMetrics.inset)
            .forgedPanel(glow: glow)
            .overlay(alignment: .top) {
                Image("fk-divider-boss")
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: 30)
                    .offset(y: -10)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, LayoutConstants.spaceXS)
            .padding(.bottom, max(bottomInset - LayoutConstants.spaceMS, LayoutConstants.spaceSM))
            .background {
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0), location: 0),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.9), location: 0.3),
                        .init(color: DarkFantasyTheme.bgAbyss, location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .padding(.top, -LayoutConstants.space2XL)
                .allowsHitTesting(false)
            }
            .frame(maxHeight: maxHeight, alignment: .bottom)
    }
}

extension View {
    func talentPanel(glow: Color = .clear, maxHeight: CGFloat = .infinity, bottomInset: CGFloat) -> some View {
        modifier(TalentPanelModifier(glow: glow, maxHeight: maxHeight, bottomInset: bottomInset))
    }
}

/// Panel content too tall for the screen: scrolls, and fades into the footer so
/// it reads as going on.
struct TalentPanelScroll<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView(showsIndicators: false) {
            // The last line can be pulled clear of the fade.
            content.padding(.bottom, LayoutConstants.spaceLG)
        }
            .mask {
                VStack(spacing: 0) {
                    Color.black
                    LinearGradient(colors: [.black, .clear], startPoint: .top, endPoint: .bottom)
                        .frame(height: 26)
                }
            }
    }
}

/// One forged socket per rank on a rail, in the tree's own language: learned
/// ranks are molten and joined by a vein, a staged one is pale gold, the next
/// one breathes. The value sits in the socket, its price on a tag under it.
struct TalentRankTrack: View {
    enum RankState { case learned, staged, next, ahead }

    struct Rank {
        let value: String
        let cost: Int
        let state: RankState
    }

    let ranks: [Rank]
    /// The next rank was pressed without the points: its price burns red.
    var refused = false

    private static let stud: CGFloat = 76

    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ForEach(Array(ranks.enumerated()), id: \.offset) { i, rank in
                VStack(spacing: LayoutConstants.spaceXS) {
                    stud(rank)
                    ForgedTag(text: caption(rank),
                              ink: refused && rank.state == .next ? DarkFantasyTheme.itemSlotPriceShort : ink(rank.state))
                }
                .frame(maxWidth: .infinity)
                .background(alignment: .top) { links(i) }
                .zIndex(rank.state == .next ? 1 : 0)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Rank \(i + 1): \(rank.value) for \(rank.cost) skill points\(spoken(rank.state))")
            }
        }
    }

    private func isLit(_ i: Int) -> Bool {
        guard ranks.indices.contains(i) else { return false }
        return ranks[i].state == .learned || ranks[i].state == .staged
    }

    /// The rail from this socket to its neighbours; molten between lit ones.
    private func links(_ i: Int) -> some View {
        HStack(spacing: 0) {
            link(shown: i > 0, lit: isLit(i))
            link(shown: i < ranks.count - 1, lit: isLit(i + 1))
        }
        .frame(height: Self.stud)
    }

    private func link(shown: Bool, lit: Bool) -> some View {
        ZStack {
            Rectangle().fill(DarkFantasyTheme.talentGrooveEdge).frame(height: 10)
            Rectangle().fill(DarkFantasyTheme.talentGroove).frame(height: 6)
            if lit {
                Rectangle()
                    .fill(DarkFantasyTheme.talentVein)
                    .frame(height: 4)
                    .overlay(Rectangle().fill(DarkFantasyTheme.talentVeinCore).frame(height: 1))
                    .shadow(color: DarkFantasyTheme.talentVeinGlow, radius: 4)
            }
        }
        .opacity(shown ? 1 : 0)
    }

    private func stud(_ rank: Rank) -> some View {
        ZStack {
            if rank.state == .next {
                Circle()
                    .fill(RadialGradient(
                        colors: [DarkFantasyTheme.talentVeinGlow.opacity(0.55), DarkFantasyTheme.talentVeinGlow.opacity(0)],
                        center: .center, startRadius: Self.stud * 0.4, endRadius: Self.stud * 0.68
                    ))
                    .frame(width: Self.stud * 1.36, height: Self.stud * 1.36)
                    .modifier(TalentBreathe(active: true))
            }
            TalentCardArt(kind: .stat, icon: nil,
                          lit: rank.state == .learned || rank.state == .staged,
                          staged: rank.state == .staged,
                          locked: rank.state == .ahead, size: Self.stud)
            Text(rank.value)
                .font(DarkFantasyTheme.numeral)
                .monospacedDigit()
                .foregroundStyle(valueInk(rank.state))
                .shadow(color: rank.state == .staged ? .clear : DarkFantasyTheme.bgAbyss, radius: 1, y: 1)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(width: Self.stud * 0.58)
        }
        .frame(width: Self.stud, height: Self.stud)
    }

    private func caption(_ rank: Rank) -> String {
        switch rank.state {
        case .learned: return tr("Learned", "Выучен")
        case .staged: return tr("Staged", "В наброске")
        case .next, .ahead: return tr("\(rank.cost) SP", "\(rank.cost) оч.")
        }
    }

    private func valueInk(_ state: RankState) -> Color {
        switch state {
        case .learned: return DarkFantasyTheme.talentLabelLit
        case .staged: return DarkFantasyTheme.textOnGold
        case .next: return DarkFantasyTheme.goldBright
        case .ahead: return DarkFantasyTheme.talentHint
        }
    }

    private func ink(_ state: RankState) -> Color {
        switch state {
        case .learned: return DarkFantasyTheme.talentVein
        case .staged: return DarkFantasyTheme.talentStaged
        case .next: return DarkFantasyTheme.goldBright
        case .ahead: return DarkFantasyTheme.talentHint
        }
    }

    private func spoken(_ state: RankState) -> String {
        switch state {
        case .learned: return tr(", learned", ", выучен")
        case .staged: return tr(", staged", ", в наброске")
        case .next: return tr(", next", ", следующий")
        case .ahead: return ""
        }
    }
}

/// A node named in the card: its medallion as on the tree, the name, a second line.
struct TalentNodeChip: View {
    let kind: TalentNodeKind
    let icon: String?
    let name: String
    var note: String? = nil
    var lit = false
    var ink: Color = DarkFantasyTheme.talentLabelLit
    /// The step's number on a path, on a round stud.
    var step: Int? = nil

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            TalentCardArt(kind: kind, icon: icon, lit: lit, size: 40)
                .overlay(alignment: .topLeading) {
                    if let step {
                        Text("\(step)")
                            .font(DarkFantasyTheme.talentStepNumber)
                            .foregroundStyle(DarkFantasyTheme.goldBright)
                            .frame(width: 24, height: 24)
                            .background(ForgedIconPlate(kind: .round))
                            .offset(x: -8, y: -8)
                    }
                }
            VStack(alignment: .leading, spacing: 0) {
                Text(name)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(ink)
                if let note {
                    Text(note)
                        .font(DarkFantasyTheme.body)
                        .foregroundStyle(DarkFantasyTheme.talentHint)
                }
            }
            .lineLimit(1)
        }
        .accessibilityElement(children: .combine)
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
