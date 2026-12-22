//
//  TalentsTabView.swift
//  Hexbound
//
//  Hero → TALENTS, the forged talent tree (2026-12-18 redesign, Art's "Talent
//  tree" canvas). The tab owns the whole space under the tab switcher — it is
//  not inside the hero screen's ScrollView, so everything that must stay on
//  screen does:
//
//    points strip (pinned)   skill points left · BUILD · ?
//    the tree                scrolls over the vault backdrop
//    node card               bottom panel; the tree parks the node above it
//    staged dock             "3 CHANGES STAGED … UNDO · APPLY" pinned to the bottom
//    TALENTS FORGED          toast + nodes flash after APPLY
//    BUILD / ? sheets        over a scrim
//
//  The old CONFIRM bar sat at the end of the scrolled content, below the fold
//  after picking a talent — the bug that started this redesign.
//

import SwiftUI

struct TalentsTabView: View {
    @Bindable var vm: PassiveTreeViewModel
    /// The Dice tab's rune list — where each learned rune is socketed.
    let diceRunes: [DiceRuneEntry]
    let onOpenDice: () -> Void
    /// After APPLY — the dice loadout may have new runes.
    let onForged: () -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var layout: TalentTreeLayout?
    @State private var layoutKey = ""
    @State private var toast: TalentForgedMoment?

    var body: some View {
        VStack(spacing: 0) {
            TalentsSummaryCard(
                pointsLeft: vm.pointsAvailableAfterPending,
                stagedSP: vm.pendingCost,
                isLoading: vm.nodes.isEmpty && vm.errorMessage == nil,
                onBuild: { openSheet(.build) },
                onHelp: { openSheet(.help) }
            )
            .zIndex(2)

            GeometryReader { geo in
                treeArea(size: geo.size, bottomInset: geo.safeAreaInsets.bottom)
                    .task(id: "\(vm.nodes.count)|\(vm.connections.count)|\(Int(geo.size.width))") {
                        rebuildLayout(width: geo.size.width)
                    }
            }
            .ignoresSafeArea(edges: .bottom)
        }
        .task { await vm.load() }
        .onChange(of: vm.forged?.id) { _, id in
            guard id != nil, let moment = vm.forged else { return }
            showToast(moment)
            onForged()
        }
        .forgedDialog(
            "Reset All Talents?",
            isPresented: $vm.showRespecConfirm,
            medal: .scroll,
            message: vm.respecIsFree
                ? "Every point comes back and your runes come off the dice. This reset is free; the next free one comes in a week."
                : "Every point comes back and your runes come off the dice. Costs \(vm.respecGemCost) gems.",
            actions: [
                ForgedDialogAction(
                    title: vm.respecIsFree ? "Reset — Free" : "Reset — \(vm.respecGemCost) Gems",
                    role: .destructive
                ) { vm.respec() },
                .cancel(),
            ]
        )
    }

    // MARK: - Tree area

    private func cardMaxHeight(_ size: CGSize) -> CGFloat {
        max(320, size.height - 170)
    }

    @ViewBuilder
    private func treeArea(size: CGSize, bottomInset: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            backdrop(size: size)

            if let layout {
                tree(layout: layout, size: size, bottomInset: bottomInset)
            } else if vm.isLoading || vm.nodes.isEmpty && vm.errorMessage == nil {
                HexPulseLoader(.compact)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                loadFailed
            }

            if vm.hasPendingChanges && vm.selectedNode == nil && vm.sheet == nil {
                dock(bottomInset: bottomInset)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }

            if let node = vm.selectedNode, let layout, vm.sheet == nil {
                TalentDetailSheet(
                    vm: vm,
                    node: node,
                    layout: layout,
                    path: vm.pathTo(node),
                    diceRunes: diceRunes,
                    maxHeight: cardMaxHeight(size),
                    bottomInset: bottomInset,
                    onClose: { vm.selectedNode = nil },
                    onOpenDice: {
                        vm.selectedNode = nil
                        onOpenDice()
                    }
                )
                .transition(.move(edge: .bottom))
            }

            if let sheet = vm.sheet, let layout {
                Button {
                    vm.sheet = nil
                } label: {
                    Color.black.opacity(DarkFantasyTheme.opacityHeavy)
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Close")
                .transition(.opacity)

                Group {
                    switch sheet {
                    case .build:
                        TalentBuildSheet(
                            vm: vm,
                            layout: layout,
                            diceRunes: diceRunes,
                            maxHeight: size.height - 24,
                            bottomInset: bottomInset,
                            onClose: { vm.sheet = nil }
                        )
                    case .help:
                        TalentHelpSheet(
                            maxHeight: size.height - 24,
                            bottomInset: bottomInset,
                            onClose: { vm.sheet = nil }
                        )
                    }
                }
                .transition(.move(edge: .bottom))
            }

            if let toast {
                forgedToast(toast)
                    .frame(maxHeight: .infinity, alignment: .top)
                    .transition(.opacity)
            }
        }
        .frame(width: size.width, height: size.height)
        .animation(reduceMotion ? nil : MotionConstants.sheetSpring, value: vm.selectedNode?.id)
        .animation(reduceMotion ? nil : MotionConstants.sheetSpring, value: vm.sheet)
        .animation(reduceMotion ? nil : .easeOut(duration: MotionConstants.fast), value: vm.hasPendingChanges)
        .animation(.easeOut(duration: MotionConstants.fast), value: toast?.id)
    }

    private func backdrop(size: CGSize) -> some View {
        ZStack {
            DarkFantasyTheme.bgPrimary
            if UIImage(named: "talent-vault-bg") != nil {
                Image("talent-vault-bg")
                    .resizable()
                    .scaledToFill()
                    .frame(width: size.width, height: size.height, alignment: .top)
                    .clipped()
                    .opacity(0.62)
            }
            RadialGradient(
                colors: [DarkFantasyTheme.bgAbyss.opacity(0.35), DarkFantasyTheme.bgAbyss.opacity(0.78), DarkFantasyTheme.bgAbyss.opacity(0.94)],
                center: UnitPoint(x: 0.5, y: 0.38), startRadius: 0, endRadius: size.height * 0.75
            )
            LinearGradient(
                colors: [DarkFantasyTheme.bgAbyss.opacity(0.55), DarkFantasyTheme.bgAbyss.opacity(0.25), DarkFantasyTheme.bgAbyss.opacity(0.7)],
                startPoint: .top, endPoint: .bottom
            )
        }
        .frame(width: size.width, height: size.height)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var loadFailed: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            Text(vm.errorMessage ?? "Couldn't load your talents")
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Button("Retry") { Task { await vm.load() } }
                .buttonStyle(.compactPrimary)
                .frame(minHeight: 44)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    // MARK: - Tree

    /// Room under the tree so its last rows can scroll above the card or dock.
    private func bottomRoom(size: CGSize, bottomInset: CGFloat) -> CGFloat {
        if vm.selectedNode != nil { return cardMaxHeight(size) }
        if vm.hasPendingChanges { return 200 + bottomInset }
        return 24 + bottomInset
    }

    /// Where the node card parks a node: frame and label just above the card.
    private func parkY(_ node: PassiveNode, layout: TalentTreeLayout, size: CGSize) -> CGFloat? {
        guard let p = layout.positions[node.id] else { return nil }
        let kind = layout.kinds[node.id] ?? TalentNodeKind(node: node)
        let visible = size.height - cardMaxHeight(size)
        let wantTop = max(8, visible - 46 - kind.box.height)
        return max(0, p.y - kind.box.height / 2 - wantTop)
    }

    private func tree(layout: TalentTreeLayout, size: CGSize, bottomInset: CGFloat) -> some View {
        let path = vm.selectedNode.flatMap { vm.pathTo($0) }
        return ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                ZStack(alignment: .topLeading) {
                    TalentTreeCanvas(
                        vm: vm,
                        layout: layout,
                        path: path,
                        bottomInset: bottomRoom(size: size, bottomInset: bottomInset),
                        onTap: select
                    )
                    ForEach(vm.nodes) { node in
                        if let y = parkY(node, layout: layout, size: size) {
                            Color.clear
                                .frame(width: 1, height: 1)
                                .id("park-" + node.id)
                                .position(x: 0.5, y: y + 0.5)
                                .accessibilityHidden(true)
                        }
                    }
                }
            }
            .onChange(of: vm.selectedNode?.id) { _, id in
                guard let id else { return }
                // Let the card's room under the tree land first, then park the node.
                DispatchQueue.main.async {
                    withAnimation(reduceMotion ? nil : .easeInOut(duration: MotionConstants.normal)) {
                        proxy.scrollTo("park-" + id, anchor: .top)
                    }
                }
            }
        }
    }

    private func select(_ node: PassiveNode) {
        HapticManager.selection()
        SFXManager.shared.play(.uiTap)
        vm.sheet = nil
        vm.selectedNode = node
    }

    private func openSheet(_ sheet: TalentSheet) {
        HapticManager.selection()
        vm.selectedNode = nil
        toast = nil
        vm.sheet = sheet
    }

    private func rebuildLayout(width: CGFloat) {
        guard width > 0, !vm.nodes.isEmpty else { return }
        let key = "\(vm.nodes.count)|\(vm.connections.count)|\(Int(width))|\(vm.nodes.first?.id ?? "")"
        guard key != layoutKey else { return }
        layoutKey = key
        layout = TalentTreeLayout(nodes: vm.nodes, connections: vm.connections, width: width)
    }

    // MARK: - Staged dock

    private func dock(bottomInset: CGFloat) -> some View {
        let count = vm.pendingRanks.count
        return VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            HStack(alignment: .firstTextBaseline) {
                Text("\(count) \(count == 1 ? "CHANGE" : "CHANGES") STAGED")
                    .font(DarkFantasyTheme.talentLabelFont)
                    .tracking(2)
                    .foregroundStyle(DarkFantasyTheme.talentStaged)
                Spacer()
                Text("\(vm.pointsAvailableAfterPending) SP left")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentMuted)
            }
            if !vm.pendingSummary.isEmpty {
                Text(vm.pendingSummary)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack(spacing: LayoutConstants.spaceSM + 2) {
                Button("Undo") { vm.resetPending() }
                    .buttonStyle(.ghost)
                    .frame(width: 110)
                    .disabled(vm.isMutating)
                Button {
                    vm.commitPending()
                } label: {
                    HStack(spacing: LayoutConstants.spaceXS) {
                        if vm.isMutating {
                            ProgressView().tint(DarkFantasyTheme.textOnGold)
                        }
                        Text("APPLY · \(vm.pendingCost) SP")
                    }
                }
                .buttonStyle(.primary)
                .disabled(vm.isMutating)
            }
            .padding(.top, LayoutConstants.spaceXS)
        }
        .padding(.horizontal, LayoutConstants.spaceMD + 2)
        .padding(.top, LayoutConstants.spaceMD)
        .padding(.bottom, max(bottomInset, LayoutConstants.spaceMS) + LayoutConstants.spaceSM)
        .frame(maxWidth: .infinity)
        .background(TalentPanelBackground())
    }

    // MARK: - TALENTS FORGED

    private func showToast(_ moment: TalentForgedMoment) {
        toast = moment
        Task { @MainActor in
            try? await Task.sleep(for: .seconds(2.6))
            if toast?.id == moment.id { toast = nil }
        }
    }

    private func forgedToast(_ moment: TalentForgedMoment) -> some View {
        VStack(spacing: LayoutConstants.spaceXS) {
            Text("Talents Forged")
                .font(DarkFantasyTheme.talentToastTitle)
                .tracking(2)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            if !moment.summary.isEmpty {
                Text(moment.summary)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .fill(LinearGradient(colors: [DarkFantasyTheme.talentPanelTop, DarkFantasyTheme.talentPanelBottom], startPoint: .top, endPoint: .bottom))
                .overlay(
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .strokeBorder(DarkFantasyTheme.gold, lineWidth: 1)
                )
        )
        .shadow(color: DarkFantasyTheme.goldGlow, radius: 18)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 12, y: 8)
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.top, LayoutConstants.spaceMD)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
