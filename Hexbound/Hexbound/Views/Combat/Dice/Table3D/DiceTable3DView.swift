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
            if vm.opensWithCurtain && vm.match == nil {
                // Behind the closed curtain: the match picks the dice skins, so
                // faces painted now would be thrown away a moment later. Only a
                // server slower than the curtain gets the stand-in look.
                Task { @MainActor in
                    try? await Task.sleep(for: .seconds(0.8))
                    if vm.match == nil { scene.refreshFaces({ vm.faceRunes($0) }, look: { vm.diceLook($0) }) }
                }
            } else {
                scene.refreshFaces({ vm.faceRunes($0) }, look: { vm.diceLook($0) })
            }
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
                    if let r = Self.box([overlay.slotPoints[.oa], overlay.slotPoints[.od],
                                         vm.face(.oa2) != nil ? overlay.slotPoints[.oa2] : nil], pad: die * 0.8) {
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
                DiceLaneLabel(text: "Attack").scaleEffect(scale).position(p)
            }
            if let p = overlay.labelPoints[.yourGuard] {
                DiceLaneLabel(text: "Guard").scaleEffect(scale).position(p)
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
                DiceForgedRibbon(text: "Next: \(DiceZone.of(face: next).label)",
                                 textColor: DarkFantasyTheme.btnPurpleBright)
                    .position(p)
            }

            // What you can change sits on the table under the die: a rune seal
            // that turns, breathes and sends out a ring, plus a turn badge on
            // the die's corner (Art, 2026-12-21: no one saw the dice were
            // tappable; the gold squares sat off the dice).
            ForEach([DiceBattleViewModel.Slot.pa, .pd], id: \.self) { slot in
                if let p = overlay.slotPoints[slot], vm.canAct || vm.changed.contains(slot) {
                    let changed = vm.changed.contains(slot)
                    DiceTapReticle(size: overlay.dieSize, strong: changed, pulses: vm.canAct && !changed)
                        .position(x: p.x, y: p.y + overlay.dieSize * DiceTapReticle.centerDrop)
                    if vm.canAct {
                        DiceSwapBadge(changed: changed)
                            .position(x: p.x + overlay.dieSize * 0.55, y: p.y - overlay.dieSize * 0.47)
                    }
                }
            }

            ForEach(statusTags(m), id: \.slot) { tag in
                if let p = overlay.slotPoints[tag.slot] {
                    ForgedTag(text: tag.text, ink: tag.color, height: 24)
                        // On the die's top edge: at 0.7 it rode up into the
                        // chip and the old slot ribbon (Art, 2026-12-16).
                        .position(x: p.x, y: p.y - overlay.dieSize * 0.46)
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

        }
        .opacity(visible ? 1 : 0)
        .animation(.easeOut(duration: 0.2), value: visible)
    }

    private func bossDieGlow(_ color: Color, icon: String, size: CGFloat, ring: CGFloat = 1.22) -> some View {
        ZStack {
            DiceTapReticle(size: size * ring / 1.22, tint: color, strong: true, pulses: false)
                .offset(y: size * DiceTapReticle.centerDrop)
            Image(systemName: icon)
                .font(DarkFantasyTheme.badge)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .frame(width: 28, height: 28)
                .background(ForgedIconPlate(kind: .round))
                .overlay(Circle().fill(color.opacity(0.35)).padding(5).blendMode(.plusLighter))
                .offset(x: size * 0.5, y: -size * 0.36)
        }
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
        if m.p.frozen { tags.append(StatusTag(slot: .pa, text: "Frozen", color: DarkFantasyTheme.cyan)) }
        else if m.p.stunned { tags.append(StatusTag(slot: .pa, text: "Stunned", color: DarkFantasyTheme.gold)) }
        if m.o.frozen { tags.append(StatusTag(slot: .oa, text: "Frozen", color: DarkFantasyTheme.cyan)) }
        else if m.o.stunned { tags.append(StatusTag(slot: .oa, text: "Stunned", color: DarkFantasyTheme.gold)) }
        if m.p.opened { tags.append(StatusTag(slot: .pd, text: "Open", color: DarkFantasyTheme.danger)) }
        if m.o.opened { tags.append(StatusTag(slot: .od, text: "Open", color: DarkFantasyTheme.danger)) }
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


// MARK: - Tap affordance

/// Four gold corner brackets framing a die you can change — around it, never
/// over it (a flat ring drawn over the 3D die read as a squashed disc on top
/// of it, Art 2026-12-21). They breathe outward and glow while the die waits
/// for a tap; set solid once it's changed.
struct DiceTapReticle: View {
    /// From the slot point (the die's top face) to the middle of the whole
    /// die as it stands on the table, top face and front side together.
    static let centerDrop: CGFloat = 0.1

    let size: CGFloat
    var tint: Color = DarkFantasyTheme.goldBright
    var strong: Bool = false
    var pulses: Bool = true

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || !pulses)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            let k = (reduceMotion || !pulses) ? 0.5 : 0.5 + 0.5 * sin(t * 2 * .pi / 1.4)
            let spread = 3 + 4 * k
            let w = size * 1.06 + spread * 2
            let h = size * 1.14 + spread * 2
            ZStack {
                DiceCornerBrackets(arm: size * 0.2)
                    .stroke(DarkFantasyTheme.bgAbyss.opacity(0.85), style: StrokeStyle(lineWidth: 6.5, lineCap: .round, lineJoin: .round))
                DiceCornerBrackets(arm: size * 0.2)
                    .stroke(LinearGradient(colors: [DarkFantasyTheme.forgedGlowCore, tint], startPoint: .top, endPoint: .bottom),
                            style: StrokeStyle(lineWidth: 3.5, lineCap: .round, lineJoin: .round))
                    .shadow(color: tint.opacity(strong ? 0.9 : 0.4 + 0.5 * k), radius: 4 + 4 * k)
            }
            .frame(width: w, height: h)
            .frame(width: size * 1.6, height: size * 1.8)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The four L-shaped corners of a rectangle, `arm` points long.
struct DiceCornerBrackets: Shape {
    let arm: CGFloat

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let a = min(arm, rect.width / 2, rect.height / 2)
        // top-left
        p.move(to: CGPoint(x: rect.minX, y: rect.minY + a))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.minX + a, y: rect.minY))
        // top-right
        p.move(to: CGPoint(x: rect.maxX - a, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.minY + a))
        // bottom-right
        p.move(to: CGPoint(x: rect.maxX, y: rect.maxY - a))
        p.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.maxX - a, y: rect.maxY))
        // bottom-left
        p.move(to: CGPoint(x: rect.minX + a, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        p.addLine(to: CGPoint(x: rect.minX, y: rect.maxY - a))
        return p
    }
}

/// A round forged stud with a turning arrow on a die's corner: "this one
/// can be changed". It bobs while you can act; gold once you changed it.
struct DiceSwapBadge: View {
    let changed: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1.0 / 30, paused: reduceMotion || changed)) { timeline in
            let t = timeline.date.timeIntervalSinceReferenceDate
            ZStack {
                ForgedIconPlate(kind: changed ? .gold : .round)
                DiceCycleArrowShape()
                    .stroke(changed ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.goldBright,
                            style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
                    .padding(8)
                    .rotationEffect(.degrees(reduceMotion || changed ? 0 : sin(t * 2 * .pi / 1.6) * 25))
            }
            .frame(width: 30, height: 30)
            .offset(y: reduceMotion || changed ? 0 : -2.5 * abs(sin(t * .pi / 1.6)))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 3, y: 2)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
