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
                refusal: vm.pointsRefusal,
                refusalLevel: vm.pointsRefusal.flatMap { vm.levelBringing($0.missing) },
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
            tr("Reset All Talents?", "Сбросить все таланты?"),
            isPresented: $vm.showRespecConfirm,
            medal: .scroll,
            message: vm.respecIsFree
                ? tr("Every point comes back and your runes come off the dice. This reset is free; the next free one comes in a week.", "Все очки вернутся, руны снимутся с костей. Этот сброс бесплатный; следующий бесплатный будет через неделю.")
                : tr("Every point comes back and your runes come off the dice. Costs \(vm.respecGemCost) gems.", "Все очки вернутся, руны снимутся с костей. Стоит \(vm.respecGemCost) камней."),
            actions: [
                ForgedDialogAction(
                    title: vm.respecIsFree ? tr("Reset — Free", "Сброс — бесплатно") : tr("Reset — \(vm.respecGemCost) Gems", "Сброс — \(vm.respecGemCost) камней"),
                    role: .destructive
                ) { vm.respec() },
                .cancel(),
            ]
        )
    }

    // MARK: - Tree area

    private func cardMaxHeight(_ size: CGSize) -> CGFloat {
        // At 156 a small phone cut the line that says what the rank does
        // (QA 2026-12-28); one row of the tree still shows above the card.
        max(320, size.height - 112)
    }

    @ViewBuilder
    private func treeArea(size: CGSize, bottomInset: CGFloat) -> some View {
        ZStack(alignment: .bottom) {
            backdrop(size: size)

            if let layout {
                tree(layout: layout, size: size, bottomInset: bottomInset)
            } else if vm.isLoading || vm.nodes.isEmpty && vm.errorMessage == nil {
                HexPulseLoader(.standard, message: tr("Reading the talents", "Читаем таланты"))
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
            Text(vm.errorMessage ?? tr("Couldn't load your talents", "Таланты не загрузились"))
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
            Button(tr("Retry", "Ещё раз")) { Task { await vm.load() } }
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
                            // Placed with a spacer, not `.position`: that one lays the
                            // marker out at the top, and scrollTo went there.
                            VStack(spacing: 0) {
                                Color.clear.frame(width: 1, height: y)
                                Color.clear.frame(width: 1, height: 1)
                                    .id("park-" + node.id)
                            }
                            .allowsHitTesting(false)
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
            HStack(alignment: .center) {
                ForgedTag(text: tr("\(count) \(count == 1 ? "Change" : "Changes") Staged", "В наброске изменений: \(count)"),
                          ink: DarkFantasyTheme.talentStaged, dot: DarkFantasyTheme.talentStaged)
                Spacer()
                Text(tr("\(vm.pointsAvailableAfterPending) SP left", "Осталось \(vm.pointsAvailableAfterPending) оч."))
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
                Button(tr("Undo", "Вернуть")) { vm.resetPending() }
                    .buttonStyle(.ghost)
                    .frame(width: 110)
                    .disabled(vm.isMutating)
                Button(tr("Apply · \(vm.pendingCost) SP", "Применить · \(vm.pendingCost) оч.")) { vm.commitPending() }
                    .buttonStyle(.primary)
                    .buttonLoading(vm.isMutating)
            }
            .padding(.top, LayoutConstants.spaceXS)
        }
        .padding(.horizontal, TalentPanelMetrics.inset)
        .fixedSize(horizontal: false, vertical: true)
        .talentPanel(glow: DarkFantasyTheme.talentStaged.opacity(0.2), bottomInset: bottomInset)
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
            Text(tr("Talents Forged", "Таланты выкованы"))
                .font(DarkFantasyTheme.talentToastTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)
            if !moment.summary.isEmpty {
                Text(moment.summary)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.talentLabelLit)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.vertical, LayoutConstants.spaceMD)
        .frame(maxWidth: .infinity)
        .forgedPanel(small: true, glow: DarkFantasyTheme.goldGlow)
        .padding(.horizontal, LayoutConstants.spaceLG)
        .padding(.top, LayoutConstants.spaceMD)
        .allowsHitTesting(false)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.updatesFrequently)
    }
}
