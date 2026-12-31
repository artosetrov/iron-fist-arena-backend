//
//  TalentTreeCanvas.swift
//  Hexbound
//
//  The forged talent tree (2026-12-18): lane banners and names, the links
//  (an empty groove for every link, molten veins where both ends are learned,
//  running light where they're staged, a dotted chain to each lesser rune, a
//  dashed path to the node whose card is open) and the nodes on top.
//  Positions come from `TalentTreeLayout`; state from `PassiveTreeViewModel`.
//

import SwiftUI

struct TalentTreeCanvas: View {
    let vm: PassiveTreeViewModel
    let layout: TalentTreeLayout
    /// Path to the selected locked node (numbered steps + dashed links).
    let path: TalentPath?
    /// Extra scroll room under the tree while the card or dock covers the bottom.
    let bottomInset: CGFloat
    let onTap: (PassiveNode) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var dashPhase: CGFloat = 0
    @State private var flash: Double = 0

    var body: some View {
        let pathIndex = Dictionary(
            (path?.steps ?? []).enumerated().map { ($1.id, $0 + 1) },
            uniquingKeysWith: { a, _ in a }
        )
        let sets = edgeSets(pathIds: Set(pathIndex.keys))

        ZStack(alignment: .topLeading) {
            banners
            staticEdges(sets)
            flowingEdges(sets)
            // Lane names over the links: the vertical veins ran through the
            // letters ("RESI|ENCE", "EXECUT|ONER") — QA 2026-12-20, B26.
            laneNames
            ForEach(vm.nodes) { node in
                if let p = layout.positions[node.id] {
                    let nodeLook = makeLook(for: node, pathIndex: pathIndex)
                    Button {
                        onTap(node)
                    } label: {
                        TalentNodeView(look: nodeLook, flash: flash)
                            .contentShape(Circle().inset(by: nodeLook.kind == .rune ? -4 : -2))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(nodeLook.accessibility)
                    .position(p)
                }
            }
        }
        .frame(width: layout.width, height: layout.height + bottomInset, alignment: .topLeading)
        .onAppear(perform: startFlow)
        .onDisappear(perform: stopFlow)
        .onChange(of: vm.forged?.id) { _, id in
            guard id != nil else { return }
            flashNow()
        }
    }

    // MARK: - Banners

    private var banners: some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.lanes) { lane in
                if let banner = lane.style.banner, UIImage(named: banner) != nil {
                    Image(banner)
                        .resizable()
                        .scaledToFit()
                        .frame(width: TalentTreeLayout.bannerSize.width, height: TalentTreeLayout.bannerSize.height)
                        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 5, y: 4)
                        .position(x: lane.x, y: layout.bannerTop + TalentTreeLayout.bannerSize.height / 2)
                        .accessibilityHidden(true)
                }
            }
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    private var laneNames: some View {
        ZStack(alignment: .topLeading) {
            ForEach(layout.lanes) { lane in
                Text(lane.style.name)
                    .font(DarkFantasyTheme.talentLaneName)
                    .tracking(0.8)
                    .foregroundStyle(lane.style.color)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                    .fixedSize()
                    .shadow(color: .black, radius: 2, y: 1)
                    .shadow(color: .black.opacity(0.9), radius: 6)
                    .position(x: lane.x, y: layout.laneNameY)
            }
        }
        .frame(width: layout.width, height: layout.height, alignment: .topLeading)
        .allowsHitTesting(false)
    }

    // MARK: - Links

    private struct EdgeSets {
        var groove = Path()
        var chain = Path()
        var chainLit = Path()
        var reach = Path()
        var bridge = Path()
        var lit = Path()
        var staged = Path()
        var path = Path()
    }

    private func edgeSets(pathIds: Set<String>) -> EdgeSets {
        var s = EdgeSets()
        for edge in layout.edges {
            let p = layout.path(for: edge)
            let ea = vm.effectiveRank(for: edge.from) > 0
            let eb = vm.effectiveRank(for: edge.to) > 0
            if edge.shape == .chain {
                if ea && eb { s.chainLit.addPath(p) } else { s.chain.addPath(p) }
                continue
            }
            s.groove.addPath(p)
            if edge.shape == .bridge { s.bridge.addPath(p) }
            let ca = vm.committedRank(for: edge.from) > 0
            let cb = vm.committedRank(for: edge.to) > 0
            let onPath = (pathIds.contains(edge.from) || pathIds.contains(edge.to))
                && (pathIds.contains(edge.from) || ea)
                && (pathIds.contains(edge.to) || eb)
            if ea && eb {
                if ca && cb { s.lit.addPath(p) } else { s.staged.addPath(p) }
            } else if onPath {
                s.path.addPath(p)
            } else if ea || eb {
                s.reach.addPath(p)
            }
        }
        return s
    }

    /// Groove, chains, frontier and learned veins — one Canvas pass.
    private func staticEdges(_ s: EdgeSets) -> some View {
        Canvas { ctx, _ in
            let round = StrokeStyle(lineWidth: 9, lineCap: .round, lineJoin: .round)
            ctx.stroke(s.groove, with: .color(DarkFantasyTheme.talentGrooveEdge.opacity(0.92)), style: round)
            ctx.stroke(s.groove, with: .color(DarkFantasyTheme.talentGroove), style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            ctx.stroke(s.bridge, with: .color(DarkFantasyTheme.talentMuted.opacity(0.28)), style: StrokeStyle(lineWidth: 1.5, dash: [4, 5]))
            ctx.stroke(s.chain, with: .color(DarkFantasyTheme.talentChain), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, dash: [0.1, 7]))
            ctx.stroke(s.chainLit, with: .color(DarkFantasyTheme.talentVeinGlow.opacity(0.35)), style: StrokeStyle(lineWidth: 9, lineCap: .round, dash: [0.1, 7]))
            ctx.stroke(s.chainLit, with: .color(DarkFantasyTheme.talentVein), style: StrokeStyle(lineWidth: 4.5, lineCap: .round, dash: [0.1, 7]))
            ctx.stroke(s.reach, with: .color(DarkFantasyTheme.talentReach.opacity(0.42)), style: StrokeStyle(lineWidth: 2, lineCap: .round, dash: [2, 6]))
            // Learned: a molten vein — wide soft glow, the vein, a hot core.
            ctx.stroke(s.lit, with: .color(DarkFantasyTheme.talentVeinGlow.opacity(0.16)), style: StrokeStyle(lineWidth: 14, lineCap: .round, lineJoin: .round))
            ctx.stroke(s.lit, with: .color(DarkFantasyTheme.talentVeinGlow.opacity(0.3)), style: StrokeStyle(lineWidth: 7, lineCap: .round, lineJoin: .round))
            ctx.stroke(s.lit, with: .color(DarkFantasyTheme.talentVein), style: StrokeStyle(lineWidth: 3.4, lineCap: .round, lineJoin: .round))
            ctx.stroke(s.lit, with: .color(DarkFantasyTheme.talentVeinCore), style: StrokeStyle(lineWidth: 1.1, lineCap: .round, lineJoin: .round))
        }
        .frame(width: layout.width, height: layout.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// Staged links run with light; the path to a locked node marches toward it.
    private func flowingEdges(_ s: EdgeSets) -> some View {
        ZStack {
            TalentLinkShape(line: s.staged)
                .stroke(DarkFantasyTheme.talentStaged.opacity(0.35), style: StrokeStyle(lineWidth: 8, lineCap: .round))
            TalentLinkShape(line: s.staged)
                .stroke(DarkFantasyTheme.talentStaged, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [7, 9], dashPhase: dashPhase))
            TalentLinkShape(line: s.path)
                .stroke(DarkFantasyTheme.talentPath.opacity(0.3), style: StrokeStyle(lineWidth: 7, lineCap: .round))
            TalentLinkShape(line: s.path)
                .stroke(DarkFantasyTheme.talentPath, style: StrokeStyle(lineWidth: 3, lineCap: .round, dash: [1, 8], dashPhase: dashPhase * 0.75))
        }
        .frame(width: layout.width, height: layout.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func startFlow() {
        guard !reduceMotion else { return }
        dashPhase = 0
        withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
            dashPhase = -32
        }
    }

    private func stopFlow() {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { dashPhase = 0 }
    }

    private func flashNow() {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { flash = 1 }
        DispatchQueue.main.async {
            withAnimation(.easeOut(duration: reduceMotion ? 0.3 : 1.4)) { flash = 0 }
        }
    }

    // MARK: - Node looks

    private func makeLook(for node: PassiveNode, pathIndex: [String: Int]) -> TalentNodeLook {
        let kind = layout.kinds[node.id] ?? TalentNodeKind(node: node)
        let committed = vm.committedRank(for: node.id)
        let eff = vm.effectiveRank(for: node.id)
        let maxRank = node.maxRankResolved
        let reachable = vm.isReachable(node)
        let canLearn = vm.canStageRankUp(node)

        var look = TalentNodeLook(kind: kind, label: label(for: node, kind: kind, rank: eff), iconAsset: layout.icons[node.id])
        look.lit = eff > 0
        look.staged = eff > committed
        look.canLearn = canLearn
        look.short = reachable && eff == 0 && !canLearn
        look.locked = !reachable && eff == 0
        look.selected = vm.selectedNode?.id == node.id
        look.pathStep = pathIndex[node.id]
        look.flashing = vm.forged?.nodeIds.contains(node.id) ?? false
        if maxRank > 1 {
            look.pips = (1...maxRank).map { i -> TalentNodeLook.Pip in i <= committed ? .on : (i <= eff ? .staged : .off) }
        }

        var a11y = node.cardName
        if maxRank > 1 {
            a11y += eff > 0 ? tr(", rank \(eff) of \(maxRank)", ", ранг \(eff) из \(maxRank)") : tr(", not learned", ", не выучен")
        } else {
            a11y += eff > 0 ? tr(", learned", ", выучен") : tr(", not learned", ", не выучен")
        }
        if look.staged { a11y += tr(", staged", ", в наброске") }
        if canLearn { a11y += tr(", can learn", ", можно выучить") } else if look.locked { a11y += tr(", locked", ", закрыт") }
        look.accessibility = a11y
        return look
    }

    private func label(for node: PassiveNode, kind: TalentNodeKind, rank: Int) -> String {
        switch kind {
        case .rune:
            return node.cardName
        case .keystone, .ultimate:
            return node.crownLabel
        case .stat, .talent:
            guard node.raisesStat else { return node.name }
            let stat = node.talentStat
            return "\(stat.format(node.statValue(atRank: max(rank, 1)))) \(stat.short)"
        }
    }
}

/// A fixed path as a Shape, so its stroke's dash phase can animate.
struct TalentLinkShape: Shape {
    let line: Path
    func path(in rect: CGRect) -> Path { line }
}
