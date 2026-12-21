//
//  DiceTable3DView.swift
//  Hexbound
//
//  The 3D dice table in the battle screen: the RealityKit view, the touch
//  layer (hold · shake · flick, tap a die) and the SwiftUI pieces drawn over
//  it — the lane verdicts, ATTACK / GUARD under your dice, the arrows of
//  the two blows, status tags, the throw cue. Replaces the 2D lanes
//  (DiceTableView) unless Reduce Motion is on.
//

import RealityKit
import SwiftUI

struct DiceTable3DView: View {
    @Bindable var vm: DiceBattleViewModel
    /// The boss kill overlay takes over the victory beat in dungeon fights.
    var hideEndCard: Bool = false
    /// Where the mat goes inside this view — the duel screen runs the table
    /// under its header and buttons and frames the mat between them.
    var frameInsets = EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4)
    /// Full screen (the duel): no rounded clip, the tabletop runs to the edges.
    var fullBleed = false

    @State private var scene = DiceTableScene()
    @State private var touching = false

    // Explicit init — the `@State private` vars would make the memberwise one private.
    init(vm: DiceBattleViewModel, hideEndCard: Bool = false,
         frameInsets: EdgeInsets = EdgeInsets(top: 4, leading: 4, bottom: 4, trailing: 4),
         fullBleed: Bool = false) {
        _vm = Bindable(wrappedValue: vm)
        self.hideEndCard = hideEndCard
        self.frameInsets = frameInsets
        self.fullBleed = fullBleed
    }

    var body: some View {
        let overlay = scene.overlay
        ZStack {
            DiceARViewContainer(scene: scene)
                .accessibilityHidden(true)

            // Covers the table while the camera frames it (ARView keeps rendering underneath).
            DarkFantasyTheme.bgAbyss
                .opacity(overlay.ready ? 0 : 1)
                .animation(.easeOut(duration: 0.35), value: overlay.ready)
                .allowsHitTesting(false)

            Color.clear
                .contentShape(Rectangle())
                .gesture(touchGesture)

            labels(overlay)
                .allowsHitTesting(false)

            if GuideManager.shared.isRunning {
                guideMarkers(overlay)
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
            }

            if overlay.awaitingThrow && !overlay.holding {
                // Bottom edge on the cue point, just above your dice in the tray.
                DiceThrowCue()
                    .position(x: overlay.cuePoint.x, y: overlay.cuePoint.y - DiceThrowCue.height / 2)
                    .allowsHitTesting(false)
                    .transition(.opacity)
            }

            if !hideEndCard {
                switch vm.phase {
                case .ending, .completing: DiceEndCard(vm: vm)
                default: EmptyView()
                }
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: fullBleed ? 0 : LayoutConstants.cardRadius))
        .guideAnchor(GuideAnchorID.battleTable)
        .animation(.easeOut(duration: 0.2), value: overlay.awaitingThrow)
        .animation(.easeOut(duration: 0.2), value: overlay.holding)
        .accessibilityElement(children: .contain)
        .accessibilityLabel(Text(accessibilitySummary))
        .accessibilityAction(named: Text("Throw the dice")) { scene.throwNow() }
        .accessibilityAction(named: Text("Change the attack die")) { vm.tapDie(.attack) }
        .accessibilityAction(named: Text("Change the guard die")) { vm.tapDie(.guardDie) }
        .onAppear {
            DiceThrowLibrary.shared.warmUp()
            scene.resume()
            let model = vm
            scene.onTapDie = { [weak model] slot in model?.tapTableDie(slot) }
            scene.setMat(vm.tableMat)
            scene.setScenery(vm.tableScenery)
            scene.setFrameInsets(Self.uiInsets(frameInsets))
            scene.refreshFaces({ vm.faceRunes($0) }, look: { vm.diceLook($0) })
            vm.attachTable(scene)
        }
        .onDisappear {
            vm.detachTable(scene)
            scene.teardown()
        }
        .onChange(of: vm.tableMat) { _, mat in scene.setMat(mat) }
        .onChange(of: frameInsets) { _, insets in scene.setFrameInsets(Self.uiInsets(insets)) }
    }

    private static func uiInsets(_ e: EdgeInsets) -> UIEdgeInsets {
        UIEdgeInsets(top: e.top, left: e.leading, bottom: e.bottom, right: e.trailing)
    }

    // MARK: - Touch

    private var touchGesture: some Gesture {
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

    // MARK: - Guided tutorial marks

    /// Invisible rects the guided tutorial lights (2026-12-21): the tray you
    /// throw from, their two dice, the two verdicts, your guard die. Only
    /// while the guide runs; the dice must be at rest except for the tray.
    @ViewBuilder
    private func guideMarkers(_ overlay: DiceTableOverlay) -> some View {
        GeometryReader { geo in
            let bounds = CGRect(origin: .zero, size: geo.size)
            let die = overlay.dieSize
            ZStack(alignment: .topLeading) {
                if overlay.ready && overlay.awaitingThrow {
                    let cue = overlay.cuePoint
                    let tray = CGRect(x: cue.x - 150, y: cue.y - 30, width: 300, height: 190)
                    Self.mark(tray.intersection(bounds), GuideAnchorID.battleTray)
                }
                if overlay.ready && overlay.labelsVisible {
                    if let r = Self.box([overlay.slotPoints[.oa], overlay.slotPoints[.od], overlay.slotPoints[.oa2]], pad: die * 0.8) {
                        Self.mark(r.intersection(bounds), GuideAnchorID.battleTheirDice)
                    }
                    if let r = Self.box([overlay.labelPoints[.chipMine], overlay.labelPoints[.chipTheirs]], padX: 80, padY: 30) {
                        Self.mark(r.intersection(bounds), GuideAnchorID.battleVerdicts)
                    }
                    if let r = Self.box([overlay.slotPoints[.pd]], pad: die * 0.85) {
                        Self.mark(r.intersection(bounds), GuideAnchorID.battleGuardDie)
                    }
                }
            }
        }
    }

    private static func mark(_ raw: CGRect, _ id: String) -> some View {
        // No overlap with the view gives `.null` (infinite origin): draw nothing there.
        let rect: CGRect = (raw.isNull || raw.isInfinite) ? CGRect.zero : raw
        return Color.clear
            .frame(width: max(1, rect.width), height: max(1, rect.height))
            .guideAnchor(rect.isEmpty ? nil : id)
            // Padding, not offset: the anchor reports its laid-out frame.
            .padding(.leading, max(0, rect.minX))
            .padding(.top, max(0, rect.minY))
    }

    private static func box(_ points: [CGPoint?], pad: CGFloat) -> CGRect? {
        box(points, padX: pad, padY: pad)
    }

    private static func box(_ points: [CGPoint?], padX: CGFloat, padY: CGFloat) -> CGRect? {
        let ps = points.compactMap { $0 }
        guard let minX = ps.map(\.x).min(), let maxX = ps.map(\.x).max(),
              let minY = ps.map(\.y).min(), let maxY = ps.map(\.y).max() else { return nil }
        return CGRect(x: minX - padX, y: minY - padY, width: maxX - minX + 2 * padX, height: maxY - minY + 2 * padY)
    }

    // MARK: - Overlay

    /// The board, all of it from the «Плита» kit (2026-12-19, Art's duel board
    /// canvas, pick A): a verdict plate per lane between the dice, ATTACK and
    /// GUARD under your own two dice, an arrow for the way each blow goes, and
    /// on the verdicts the order the two blows land in.
    @ViewBuilder
    private func labels(_ overlay: DiceTableOverlay) -> some View {
        let visible = overlay.labelsVisible && overlay.ready
        let m = vm.match
        // Grow with the dice on big phones, never below the 16 pt type floor.
        let scale = max(1, min(1.1, overlay.dieSize / 72))
        ZStack {
            if let p = overlay.labelPoints[.yourStrike] {
                DiceLaneLabel(text: "ATTACK").scaleEffect(scale).position(p)
            }
            if let p = overlay.labelPoints[.yourGuard] {
                DiceLaneLabel(text: "GUARD").scaleEffect(scale).position(p)
            }

            laneArrow(up: true, verdict: overlay.labelPoints[.chipMine], scale: scale, overlay: overlay)
            laneArrow(up: false, verdict: overlay.labelPoints[.chipTheirs], scale: scale, overlay: overlay)

            if let p = overlay.labelPoints[.chipMine] {
                DiceVerdictPlate(chip: vm.chipP, lane: .attack, order: order(m, mine: true))
                    .scaleEffect(scale)
                    .position(p)
            }
            if let p = overlay.labelPoints[.chipTheirs] {
                DiceVerdictPlate(chip: vm.chipO, lane: .defense, order: order(m, mine: false))
                    .scaleEffect(scale)
                    .position(p)
            }

            if let next = m?.bossNext, let p = overlay.labelPoints[.bossNext] {
                // Violet like the "shows next strike" power it belongs to.
                DiceForgedRibbon(text: "NEXT: \(DiceZone.of(face: next).label.uppercased())",
                                 textColor: DarkFantasyTheme.btnPurpleBright)
                    .position(p)
            }

            ForEach(statusTags(m), id: \.slot) { tag in
                if let p = overlay.slotPoints[tag.slot] {
                    Text(tag.text)
                        .font(DarkFantasyTheme.badge)
                        .tracking(1.2)
                        .foregroundStyle(DarkFantasyTheme.bgAbyss)
                        .padding(.horizontal, LayoutConstants.spaceXS)
                        .padding(.vertical, LayoutConstants.space2XS)
                        .background(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS).fill(tag.color))
                        // On the die's top edge: at 0.7 it rode up into the
                        // chip and the old slot ribbon (Art, 2026-12-16).
                        .position(x: p.x, y: p.y - overlay.dieSize * 0.38)
                }
            }

            // Boss powers on its dice, matching the header (Art, 2026-12-16):
            // the foretold attack die glows violet, the enraged second die red.
            if m?.o.boss == true {
                if let p = overlay.slotPoints[.oa] {
                    bossDieGlow(DarkFantasyTheme.rarityEpic, icon: "eye.fill", size: overlay.dieSize).position(p)
                }
                if m?.roll.o.a2 != nil, let p = overlay.slotPoints[.oa2] {
                    // Tight to the small die: it sits right beside the main one.
                    bossDieGlow(DarkFantasyTheme.danger, icon: "flame.fill", size: overlay.dieSize * 0.72, ring: 1.08).position(p)
                }
            }

            ForEach([DiceBattleViewModel.Slot.pa, .pd], id: \.self) { slot in
                if let p = overlay.slotPoints[slot], vm.canAct || vm.changed.contains(slot) {
                    RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                        .stroke(DarkFantasyTheme.goldBright.opacity(vm.changed.contains(slot) ? 1 : 0.65), lineWidth: 2)
                        .frame(width: overlay.dieSize * 1.3, height: overlay.dieSize * 1.3)
                        .position(p)
                }
            }
        }
        .opacity(visible ? 1 : 0)
        .animation(.easeOut(duration: 0.2), value: visible)
    }

    private func bossDieGlow(_ color: Color, icon: String, size: CGFloat, ring: CGFloat = 1.22) -> some View {
        ZStack(alignment: .bottomTrailing) {
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .stroke(color.opacity(0.5), lineWidth: 7)
                .blur(radius: 5)
                .frame(width: size * ring, height: size * ring)
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .stroke(color, lineWidth: 2.5)
                .frame(width: size * ring, height: size * ring)
            Image(systemName: icon)
                .font(DarkFantasyTheme.badge)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .padding(LayoutConstants.spaceXS)
                .background(Circle().fill(color))
                .offset(x: LayoutConstants.spaceSM, y: LayoutConstants.spaceSM)
        }
        .frame(width: size * ring, height: size * ring)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    /// 1 for the blow that lands first this round, 2 for the other; none before the match.
    private func order(_ m: DiceMatchView?, mine: Bool) -> Int? {
        guard m != nil else { return nil }
        return vm.playerStrikesFirst == mine ? 1 : 2
    }

    /// In the gap between a lane's verdict and the opponent's die above it,
    /// sized to that gap; left out where the table is too tight for it.
    @ViewBuilder
    private func laneArrow(up: Bool, verdict: CGPoint?, scale: CGFloat, overlay: DiceTableOverlay) -> some View {
        if let verdict, let front = overlay.labelPoints[.theirFront] {
            let plateTop = verdict.y - DiceVerdictPlate.size.height * scale / 2
            let gap = plateTop - front.y
            if gap >= 22 {
                DiceLaneArrow(up: up, size: min(32, gap - 6))
                    .position(x: verdict.x, y: (front.y + plateTop) / 2)
            }
        }
    }

    private struct StatusTag {
        let slot: DiceBattleViewModel.Slot
        let text: String
        let color: Color
    }

    private func statusTags(_ m: DiceMatchView?) -> [StatusTag] {
        guard let m else { return [] }
        var tags: [StatusTag] = []
        if m.p.frozen { tags.append(StatusTag(slot: .pa, text: "FROZEN", color: DarkFantasyTheme.cyan)) }
        else if m.p.stunned { tags.append(StatusTag(slot: .pa, text: "STUNNED", color: DarkFantasyTheme.gold)) }
        if m.o.frozen { tags.append(StatusTag(slot: .oa, text: "FROZEN", color: DarkFantasyTheme.cyan)) }
        else if m.o.stunned { tags.append(StatusTag(slot: .oa, text: "STUNNED", color: DarkFantasyTheme.gold)) }
        if m.p.opened { tags.append(StatusTag(slot: .pd, text: "OPEN", color: DarkFantasyTheme.danger)) }
        if m.o.opened { tags.append(StatusTag(slot: .od, text: "OPEN", color: DarkFantasyTheme.danger)) }
        return tags
    }

    private var accessibilitySummary: String {
        guard let s = vm.shown, scene.overlay.labelsVisible else {
            return scene.overlay.awaitingThrow ? "Dice table. Your dice are ready to throw." : "Dice table."
        }
        return "Your strike \(DiceZone.of(face: s.p.a).label) against their guard \(DiceZone.of(face: s.o.d).label). "
            + "Their strike \(DiceZone.of(face: s.o.a).label) against your guard \(DiceZone.of(face: s.p.d).label)."
    }
}

/// Hosts the scene's ARView.
private struct DiceARViewContainer: UIViewRepresentable {
    let scene: DiceTableScene

    func makeUIView(context: Context) -> ARView { scene.makeView() }
    func updateUIView(_ uiView: ARView, context: Context) {}
}
