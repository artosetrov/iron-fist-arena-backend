//
//  DiceStrikeFX.swift
//  Hexbound
//
//  The dice duel in the Hearthstone layout (prototype H1, Art 2026-12-11/14):
//  the arched portrait frame, the guard die turned into a shield over its
//  owner's portrait, the damage burst when a strike lands, the throw cue
//  (gold chevrons with a light wave running up) and the AUTO icon. All code —
//  no baked text or glow; colours from the DarkFantasyTheme dice tokens.
//

import SwiftUI

// MARK: - Portrait frame

/// An arched top over a flat foot: the top corners are quarter ellipses
/// (48 % of the width across, 36 % of the height down).
struct DicePortraitArchShape: InsettableShape {
    var footRadius: CGFloat = LayoutConstants.radiusLG
    var insetAmount: CGFloat = 0

    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: insetAmount, dy: insetAmount)
        let rx = r.width * 0.48, ry = r.height * 0.36
        let foot = max(0, footRadius - insetAmount)
        let k: CGFloat = 0.5523   // cubic quarter-ellipse handle
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.minY + ry))
        p.addCurve(to: CGPoint(x: r.minX + rx, y: r.minY),
                   control1: CGPoint(x: r.minX, y: r.minY + ry * (1 - k)),
                   control2: CGPoint(x: r.minX + rx * (1 - k), y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX - rx, y: r.minY))
        p.addCurve(to: CGPoint(x: r.maxX, y: r.minY + ry),
                   control1: CGPoint(x: r.maxX - rx * (1 - k), y: r.minY),
                   control2: CGPoint(x: r.maxX, y: r.minY + ry * (1 - k)))
        p.addArc(tangent1End: CGPoint(x: r.maxX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.maxY), radius: foot)
        p.addArc(tangent1End: CGPoint(x: r.minX, y: r.maxY), tangent2End: CGPoint(x: r.minX, y: r.minY), radius: foot)
        p.closeSubpath()
        return p
    }

    func inset(by amount: CGFloat) -> DicePortraitArchShape {
        var shape = self
        shape.insetAmount += amount
        return shape
    }
}

// MARK: - Strike effects over a portrait

/// The shield and the damage burst for one side, centred on its portrait.
struct DiceStrikeFXOverlay: View {
    let vm: DiceBattleViewModel
    let side: DuelSide
    /// Portrait width.
    let width: CGFloat

    var body: some View {
        ZStack {
            if let shield = vm.strikeShield, shield.side == side {
                DiceShieldFXView(shield: shield, width: width * 0.66)
                    .id(shield.id)
            }
            if let splat = vm.splat, splat.side == side {
                DiceSplatView(splat: splat)
                    .id(splat.id)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// The guard die as a heater shield: drops onto the portrait, rings on a block,
/// flies apart when the strike goes through.
struct DiceShieldFXView: View {
    let shield: DiceBattleViewModel.StrikeShield
    let width: CGFloat

    @State private var landed = false

    var body: some View {
        let broken = shield.stage == .broken
        let visible = landed && shield.stage != .broken && shield.stage != .gone
        DiceForgedPlate(shape: DiceShieldShape(), top: DarkFantasyTheme.diceGuardTop,
                        bottom: DiceFXColors.shieldDeep, edge: 3,
                        glow: DarkFantasyTheme.zoneChest.opacity(0.7))
            .overlay {
                Image(shield.emblem)
                    .resizable()
                    .scaledToFit()
                    .frame(width: width * 0.56)
                    .offset(y: -width * 0.07)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 2, y: 1)
            }
            .frame(width: width, height: width * 1.12)
            .rotationEffect(.degrees(broken ? 12 : 0))
            .offset(y: landed ? (broken ? 16 : 0) : -18)
            .opacity(visible ? 0.96 : 0)
            .keyframeAnimator(initialValue: 0.0, trigger: shield.stage == .clang) { content, angle in
                content.rotationEffect(.degrees(angle))
            } keyframes: { _ in
                KeyframeTrack {
                    CubicKeyframe(-6, duration: 0.08)
                    CubicKeyframe(4, duration: 0.11)
                    CubicKeyframe(0, duration: 0.16)
                }
            }
            .animation(.spring(response: 0.22, dampingFraction: 0.55), value: landed)
            .animation(.easeOut(duration: broken ? 0.3 : 0.35), value: shield.stage)
            .onAppear { landed = true }
    }
}

/// "−47" on a starburst; a crit is bigger, gold and says so.
struct DiceSplatView: View {
    let splat: DiceBattleViewModel.Splat

    @State private var stage = 0   // 0 hidden · 1 shown · 2 floating off

    var body: some View {
        let size: CGFloat = splat.crit ? 128 : 96
        VStack(spacing: 0) {
            if splat.crit {
                Text("CRIT")
                    .font(DarkFantasyTheme.diceChipKeyword)
                    .tracking(2.5)
                    .foregroundStyle(DarkFantasyTheme.diceForgeGoldLight)
            }
            Text("−\(splat.damage)")
                .font(splat.crit ? DarkFantasyTheme.diceChipCrit : DarkFantasyTheme.diceChipValue)
                .monospacedDigit()
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .shadow(color: splat.crit ? DiceFXColors.critEmber : DiceFXColors.bloodDeep, radius: 0, y: 3)
                .shadow(color: DarkFantasyTheme.bgAbyss, radius: 6)
        }
        .frame(width: size, height: size)
        .background {
            DiceStarburstShape()
                .fill(RadialGradient(colors: splat.crit
                                     ? [DarkFantasyTheme.diceForgeGoldLight, DarkFantasyTheme.diceNumberHot, DiceFXColors.critEmber]
                                     : [DiceFXColors.bloodBright, DarkFantasyTheme.danger, DiceFXColors.bloodDeep],
                                     center: .center, startRadius: 2, endRadius: size * 0.55))
                .shadow(color: splat.crit ? DarkFantasyTheme.diceNumberHot.opacity(0.8) : .clear, radius: 16)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 4, y: 4)
        }
        .offset(y: stage == 0 ? 12 : (stage == 1 ? 0 : -28))
        .opacity(stage == 1 ? 1 : 0)
        .task {
            withAnimation(.spring(response: 0.2, dampingFraction: 0.5)) { stage = 1 }
            try? await Task.sleep(for: .seconds(0.9))
            withAnimation(.easeIn(duration: 0.4)) { stage = 2 }
        }
    }
}

/// An 18-point burst (the prototype's splat outline, in unit coordinates).
struct DiceStarburstShape: Shape {
    private static let xs: [CGFloat] = [0.50, 0.59, 0.82, 0.74, 1.00, 0.78, 0.96, 0.70, 0.64,
                                        0.50, 0.36, 0.30, 0.04, 0.22, 0.00, 0.26, 0.18, 0.41]
    private static let ys: [CGFloat] = [0.00, 0.22, 0.08, 0.32, 0.38, 0.52, 0.74, 0.70, 0.96,
                                        0.78, 0.96, 0.70, 0.74, 0.52, 0.38, 0.32, 0.08, 0.22]

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let corners = zip(Self.xs, Self.ys).map { x, y in
            CGPoint(x: rect.minX + x * rect.width, y: rect.minY + y * rect.height)
        }
        p.addLines(corners)
        p.closeSubpath()
        return p
    }
}

/// Splat and shield shades, named for what they do here.
private enum DiceFXColors {
    static let bloodBright = DarkFantasyTheme.diceSplatHot
    static let bloodDeep = DarkFantasyTheme.diceStrikeBottom
    static let critEmber = DarkFantasyTheme.diceCritEmber
    static let shieldDeep = DarkFantasyTheme.diceGuardBottom
}

// MARK: - Throw cue

/// Three big gold chevrons that stay put while a light wave runs up them
/// (bottom first) and the stack bobs — no position jumps at the loop seam —
/// over a FLICK ribbon. Pinned by its bottom edge above your dice.
struct DiceThrowCue: View {
    static let height: CGFloat = 126

    private static let period = 1.3
    private static let chevron = CGSize(width: 52, height: 26)

    var body: some View {
        VStack(spacing: 22) {
            TimelineView(.animation) { context in
                let t = context.date.timeIntervalSinceReferenceDate
                VStack(spacing: -3) {
                    ForEach(0..<3, id: \.self) { i in
                        DiceChevronShape()
                            .stroke(LinearGradient(colors: [DarkFantasyTheme.diceForgeGoldLight, DarkFantasyTheme.gold],
                                                   startPoint: .top, endPoint: .bottom),
                                    style: StrokeStyle(lineWidth: 8, lineCap: .round, lineJoin: .round))
                            .frame(width: Self.chevron.width, height: Self.chevron.height)
                            .shadow(color: DarkFantasyTheme.bgAbyss, radius: 1.5, y: 2)
                            .shadow(color: DarkFantasyTheme.goldBright.opacity(0.55), radius: 8)
                            .opacity(Self.light(t, index: i))
                    }
                }
                .offset(y: -1 + 6 * sin(2 * .pi * t / (Self.period * 2)))
            }
            DiceForgedRibbon(text: "FLICK", textColor: DarkFantasyTheme.goldBright)
        }
        .frame(height: Self.height, alignment: .bottom)
        .accessibilityHidden(true)
    }

    /// 0.45…1: the bottom chevron (index 2) peaks first, each one above it 0.25 s later.
    private static func light(_ t: TimeInterval, index: Int) -> Double {
        let lag = Double(2 - index) * 0.25
        return 0.45 + 0.55 * (0.5 + 0.5 * cos(2 * .pi * (t - lag) / period))
    }
}

/// An upward chevron as an open polyline.
struct DiceChevronShape: Shape {
    func path(in rect: CGRect) -> Path {
        let r = rect.insetBy(dx: 4, dy: 4)
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        return p
    }
}

// MARK: - AUTO icon

/// A die inside a turning arrow — the AUTO toggle, icon only.
struct DiceAutoIcon: View {
    let active: Bool

    var body: some View {
        ZStack {
            DiceCycleArrowShape()
                .stroke(active ? DarkFantasyTheme.textOnGold : DarkFantasyTheme.gold,
                        style: StrokeStyle(lineWidth: 3, lineCap: .round, lineJoin: .round))
            Image("ui-dice")
                .resizable()
                .scaledToFit()
                .frame(width: 20, height: 20)
        }
        .frame(width: 34, height: 34)
        .accessibilityHidden(true)
    }
}

/// Most of a circle, clockwise, ending in an arrowhead.
struct DiceCycleArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        let c = CGPoint(x: rect.midX, y: rect.midY)
        let radius = min(rect.width, rect.height) / 2 - 2
        let end = Angle.degrees(215)
        var p = Path()
        // Screen coordinates (y down): increasing angles run clockwise.
        p.addArc(center: c, radius: radius, startAngle: .degrees(-55), endAngle: end, clockwise: false)
        let a = CGFloat(end.radians)
        let tip = CGPoint(x: c.x + radius * cos(a), y: c.y + radius * sin(a))
        let along = CGPoint(x: -sin(a), y: cos(a))    // direction of travel at the tip
        let out = CGPoint(x: cos(a), y: sin(a))
        let s = radius * 0.5
        p.move(to: CGPoint(x: tip.x - along.x * s + out.x * s * 0.6, y: tip.y - along.y * s + out.y * s * 0.6))
        p.addLine(to: CGPoint(x: tip.x + along.x * s * 0.15, y: tip.y + along.y * s * 0.15))
        p.addLine(to: CGPoint(x: tip.x - along.x * s - out.x * s * 0.6, y: tip.y - along.y * s - out.y * s * 0.6))
        return p
    }
}
