//
//  TalentNodeView.swift
//  Hexbound
//
//  One node of the forged talent tree (2026-12-18): a painted frame by kind
//  (stat ring, talent ring, keystone octagon, horned ultimate relic; lesser
//  runes are bare stones), the node's emblem in a socket that turns molten when
//  learned and pale gold while staged, rank pips on the rim, the value or name
//  under it, and a numbered badge when it is a step on the path to the open card.
//

import SwiftUI

/// Everything a node needs to draw itself — computed by `TalentTreeCanvas`.
struct TalentNodeLook: Equatable {
    enum Pip: Equatable { case on, staged, off }

    var kind: TalentNodeKind
    var label: String
    var iconAsset: String?
    /// Learned or staged.
    var lit = false
    /// Staged above its committed rank, not applied yet.
    var staged = false
    /// The next rank can be staged right now.
    var canLearn = false
    /// Reachable and not maxed, but short of points.
    var short = false
    /// Not reachable and not learned.
    var locked = true
    var selected = false
    /// 1-based step on the path to the selected node.
    var pathStep: Int?
    var flashing = false
    var pips: [Pip] = []
    var accessibility = ""
}

struct TalentNodeView: View {
    let look: TalentNodeLook
    /// Shared forge flash (1 → 0) after APPLY.
    let flash: Double

    private var box: CGSize { look.kind.box }

    var body: some View {
        ZStack {
            halo
            if look.kind != .rune { socket }
            icon
            if let frame = look.kind.frameAsset, UIImage(named: frame) != nil {
                Image(frame)
                    .resizable()
                    .frame(width: box.width, height: box.height)
                    .saturation(look.locked ? 0.35 : (look.short ? 0.6 : 1))
                    .brightness(look.locked ? -0.32 : (look.short ? -0.14 : 0))
            }
            if !look.pips.isEmpty { pips }
        }
        .frame(width: box.width, height: box.height)
        .overlay(alignment: .topTrailing) { stepBadge }
        .overlay(alignment: .top) { label }
        .compositingGroup()
    }

    // MARK: - Halo
    //
    // Glows are radial-gradient discs, not shadows: 26 nodes with blurred
    // shadows would each need an offscreen pass.

    private struct HaloStyle {
        var glow: Color?
        var glowAlpha: Double = 0
        var ring: Color?
        var ringWidth: CGFloat = 2
        var breathes = false
    }

    private var haloStyle: HaloStyle {
        if look.selected {
            return HaloStyle(glow: DarkFantasyTheme.talentStaged, glowAlpha: 0.55, ring: DarkFantasyTheme.talentStaged, ringWidth: 3)
        }
        if look.pathStep != nil {
            return HaloStyle(glow: DarkFantasyTheme.talentPath, glowAlpha: 0.4, ring: DarkFantasyTheme.talentPath.opacity(0.9), breathes: true)
        }
        if look.staged {
            return HaloStyle(glow: DarkFantasyTheme.talentStaged, glowAlpha: 0.55, ring: DarkFantasyTheme.talentStaged.opacity(0.85), breathes: true)
        }
        if look.canLearn {
            return HaloStyle(glow: DarkFantasyTheme.talentVeinGlow, glowAlpha: look.lit ? 0.55 : 0.45, ring: DarkFantasyTheme.talentVein.opacity(0.55), breathes: true)
        }
        if look.lit {
            return HaloStyle(glow: DarkFantasyTheme.talentVeinGlow, glowAlpha: 0.42)
        }
        return HaloStyle()
    }

    private var halo: some View {
        let style = haloStyle
        let inner = box.width * 0.44
        let outer = box.width * 0.5 + 18
        return ZStack {
            if let glow = style.glow {
                Circle()
                    .fill(RadialGradient(
                        colors: [glow.opacity(style.glowAlpha), glow.opacity(0)],
                        center: .center, startRadius: inner, endRadius: outer
                    ))
            }
            if let ring = style.ring {
                Circle()
                    .strokeBorder(ring, lineWidth: style.ringWidth)
                    .frame(width: box.width + 10, height: box.width + 10)
            }
            if look.selected {
                Circle()
                    .strokeBorder(DarkFantasyTheme.bgPrimary.opacity(0.8), lineWidth: 3)
                    .frame(width: box.width + 16, height: box.width + 16)
            }
            if look.flashing && flash > 0 {
                Circle()
                    .fill(RadialGradient(
                        colors: [DarkFantasyTheme.talentVeinCore.opacity(0.9 * flash), DarkFantasyTheme.talentVeinGlow.opacity(0.7 * flash), DarkFantasyTheme.talentVeinGlow.opacity(0)],
                        center: .center, startRadius: 0, endRadius: outer + 22 * flash
                    ))
            }
        }
        .frame(width: outer * 2 + 44, height: outer * 2 + 44)
        .modifier(TalentBreathe(active: style.breathes))
        .allowsHitTesting(false)
    }

    // MARK: - Socket

    private var socketRect: CGRect {
        let s = look.kind.socket
        let d = box.width * s.diameter
        return CGRect(x: box.width * s.center.x - d / 2, y: box.height * s.center.y - d / 2, width: d, height: d)
    }

    private var socketFill: RadialGradient {
        if look.staged {
            return RadialGradient(
                colors: [DarkFantasyTheme.talentStaged, DarkFantasyTheme.talentStagedDeep, DarkFantasyTheme.talentStagedEdge],
                center: UnitPoint(x: 0.5, y: 0.45), startRadius: 0, endRadius: socketRect.width * 0.62
            )
        }
        if look.lit {
            return RadialGradient(
                colors: [DarkFantasyTheme.talentMoltenLight, DarkFantasyTheme.talentMoltenMid, DarkFantasyTheme.talentMoltenDeep, DarkFantasyTheme.talentMoltenEdge],
                center: UnitPoint(x: 0.5, y: 0.46), startRadius: 0, endRadius: socketRect.width * 0.6
            )
        }
        return RadialGradient(
            colors: [DarkFantasyTheme.talentSocketTop, DarkFantasyTheme.talentSocketBottom],
            center: UnitPoint(x: 0.5, y: 0.42), startRadius: 0, endRadius: socketRect.width * 0.6
        )
    }

    @ViewBuilder
    private var socket: some View {
        let r = socketRect
        Group {
            if look.kind == .keystone {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusLG).fill(socketFill)
            } else {
                Circle().fill(socketFill)
            }
        }
        .frame(width: r.width, height: r.height)
        .shadow(color: look.lit && !look.staged ? DarkFantasyTheme.talentVeinGlow.opacity(0.45) : .clear, radius: 7)
        .position(x: r.midX, y: r.midY)
        .frame(width: box.width, height: box.height)
    }

    // MARK: - Icon

    @ViewBuilder
    private var icon: some View {
        if let asset = look.iconAsset {
            let r = socketRect
            let size: CGSize = look.kind == .rune
                ? CGSize(width: 36, height: 44)
                : CGSize(width: r.width * 0.9, height: r.height * (look.kind == .talent || look.kind == .stat ? 0.9 : 0.94))
            Image(asset)
                .resizable()
                .scaledToFit()
                .frame(width: size.width, height: size.height)
                .grayscale(look.locked ? 1 : (look.short ? 0.7 : 0))
                .brightness(look.locked ? -0.42 : (look.short ? -0.28 : 0))
                .contrast(look.locked ? 1.15 : 1)
                .shadow(color: look.lit ? Color.black.opacity(0.85) : .clear, radius: 1, y: 1)
                .shadow(color: look.kind == .rune && look.lit ? DarkFantasyTheme.talentVeinGlow.opacity(0.9) : .clear, radius: 6)
                .position(x: look.kind == .rune ? box.width / 2 : r.midX, y: look.kind == .rune ? box.height / 2 : r.midY)
                .frame(width: box.width, height: box.height)
        }
    }

    // MARK: - Pips

    private var pips: some View {
        HStack(spacing: 6) {
            ForEach(Array(look.pips.enumerated()), id: \.offset) { _, pip in
                pipView(pip)
            }
        }
        .frame(width: box.width, height: box.height, alignment: .bottom)
        .offset(y: 6)
        .allowsHitTesting(false)
    }

    @ViewBuilder
    private func pipView(_ pip: TalentNodeLook.Pip) -> some View {
        let fill: AnyShapeStyle = {
            switch pip {
            case .on: return AnyShapeStyle(LinearGradient(colors: [DarkFantasyTheme.talentVeinCore, DarkFantasyTheme.talentPipOn], startPoint: .topLeading, endPoint: .bottomTrailing))
            case .staged: return AnyShapeStyle(DarkFantasyTheme.talentStaged)
            case .off: return AnyShapeStyle(DarkFantasyTheme.talentPipOff)
            }
        }()
        Rectangle()
            .fill(fill)
            .overlay(Rectangle().strokeBorder(pip == .off ? DarkFantasyTheme.talentPipOffEdge : Color.black, lineWidth: 1))
            .frame(width: 9, height: 9)
            .rotationEffect(.degrees(45))
            .shadow(color: pip == .off ? .clear : DarkFantasyTheme.talentVeinGlow.opacity(pip == .staged ? 0.95 : 0.9), radius: pip == .staged ? 4 : 3)
            .modifier(TalentBreathe(active: pip == .staged))
    }

    // MARK: - Label + step badge

    private var labelColor: Color {
        if look.staged { return DarkFantasyTheme.talentStaged }
        if look.lit { return DarkFantasyTheme.talentLabelLit }
        if look.locked { return DarkFantasyTheme.talentLabelLocked }
        return DarkFantasyTheme.talentLabel
    }

    private var label: some View {
        let crown = look.kind == .keystone || look.kind == .ultimate
        return Text(look.label)
            .font(DarkFantasyTheme.talentLabelFont)
            .tracking(crown ? 1 : 0.3)
            .foregroundStyle(labelColor)
            .lineLimit(1)
            .minimumScaleFactor(0.8)
            .fixedSize()
            .shadow(color: .black, radius: 2, y: 1)
            .shadow(color: .black.opacity(0.9), radius: 6)
            .offset(y: box.height + (look.kind == .rune ? 1 : (crown ? 4 : 9)))
            .allowsHitTesting(false)
    }

    @ViewBuilder
    private var stepBadge: some View {
        if let step = look.pathStep {
            Text("\(step)")
                .font(DarkFantasyTheme.talentStepNumber)
                .foregroundStyle(DarkFantasyTheme.textOnGold)
                .frame(minWidth: 24, minHeight: 24)
                .background(Circle().fill(DarkFantasyTheme.talentPath))
                .overlay(Circle().strokeBorder(DarkFantasyTheme.bgPrimary, lineWidth: 2))
                .shadow(color: DarkFantasyTheme.talentPath.opacity(0.6), radius: 5)
                .offset(x: 8, y: -8)
                .allowsHitTesting(false)
        }
    }
}

/// Slow opacity breathing for "you can act here" halos (0.55 ↔ 1). Restarts when
/// it turns active, stops on disappear, holds still with Reduce Motion.
struct TalentBreathe: ViewModifier {
    let active: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var up = false

    func body(content: Content) -> some View {
        content
            .opacity(active && !reduceMotion ? (up ? 1 : 0.55) : 1)
            .onAppear { restart() }
            .onChange(of: active) { _, _ in restart() }
            .onDisappear { stop() }
    }

    private func stop() {
        var t = Transaction()
        t.disablesAnimations = true
        withTransaction(t) { up = false }
    }

    private func restart() {
        stop()
        guard active, !reduceMotion else { return }
        DispatchQueue.main.async {
            withAnimation(MotionConstants.pulse) { up = true }
        }
    }
}
