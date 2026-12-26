import SwiftUI

// MARK: - Combat

struct DescentCombatStage: View {
    let combat: DescentCombat
    let hitToken: Int
    let isActive: Bool
    /// Back to the fork for 8% HP. Shown on the scene so the panel keeps one row
    /// of buttons; a guardian cannot be fled (`canFlee` false — the duel strip says so).
    var onFlee: (() -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var spriteHeightFraction: CGFloat {
        if combat.isBoss { return 0.8 }
        switch combat.size {
        case "small": return 0.52
        case "big": return 0.78
        default: return combat.isElite ? 0.74 : 0.68
        }
    }

    var body: some View {
        GeometryReader { geo in
            ZStack {
                // A dark stage, as on the arena: the painting sits low, the floor
                // fades into the panel and the foe stands on its own shadow. Its
                // name, health and traits are in the HUD's duel strip, off the art.
                DescentBackdrop(asset: combat.bg)
                DescentVignette(strength: 0.6)
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.7),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.55), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .allowsHitTesting(false)
                Ellipse()
                    .fill(RadialGradient(
                        colors: [DarkFantasyTheme.bgAbyss.opacity(0.85), .clear],
                        center: .center, startRadius: 0, endRadius: geo.size.width * 0.3
                    ))
                    .frame(width: geo.size.width * 0.6, height: max(12, geo.size.height * 0.06))
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.955)
                    .allowsHitTesting(false)

                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isActive)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    let bob = CGFloat(DescentMotion.wave(t, period: 3.4)) * 6
                    Image(combat.art)
                        .resizable()
                        .scaledToFit()
                        .overlay {
                            // Hit flash, as on the arena: the foe's own shape washes red for a beat.
                            Image(combat.art)
                                .resizable()
                                .scaledToFit()
                                .colorMultiply(DarkFantasyTheme.danger)
                                .modifier(DescentHitWash(token: hitToken))
                                .allowsHitTesting(false)
                        }
                        .frame(height: geo.size.height * spriteHeightFraction)
                        .frame(maxWidth: geo.size.width * 0.94)
                        .offset(y: -bob)
                        .position(x: geo.size.width / 2, y: geo.size.height * 0.96 - geo.size.height * spriteHeightFraction / 2)
                        .modifier(DescentHitReaction(token: hitToken))
                        .dualShadow(glowColor: combat.isBoss ? DarkFantasyTheme.danger.opacity(0.25) : .clear, glowRadius: 24, depth: .elevated)
                }
                .accessibilityLabel(combat.name)

                if combat.canFlee, let onFlee {
                    fleeButton(onFlee)
                        .padding(.leading, LayoutConstants.spaceMS)
                        .padding(.bottom, LayoutConstants.spaceMS)
                        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomLeading)
                }
            }
        }
    }

    private func fleeButton(_ action: @escaping () -> Void) -> some View {
        Button(action: action) {
            HStack(spacing: LayoutConstants.spaceXS) {
                Image("ui-arrow-left")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 14, height: 14)
                Text("Flee")
                    .tracking(1.5)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Text("−8% HP")
                    .foregroundStyle(DarkFantasyTheme.textDanger)
            }
            .frame(minHeight: 28)
        }
        .buttonStyle(.compactOutline(color: DarkFantasyTheme.textSecondary))
        // Opaque under the outline: it floats over the painting.
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.panelRadius)
                .fill(DarkFantasyTheme.bgSecondary)
        )
        .accessibilityLabel("Flee to the fork, costs 8% of your health")
    }
}

/// A small knock-back and a red rim each time the enemy is hit. No brightening:
/// the pale ink sprites blow out to white when lifted.
private struct DescentHitReaction: ViewModifier {
    let token: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: CGFloat(0), trigger: token) { view, v in
            view
                .offset(x: v * 10, y: -v * 3)
                .shadow(color: DarkFantasyTheme.danger.opacity(Double(v) * 0.6), radius: 14 * v)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(1, duration: 0.06)
                SpringKeyframe(0, duration: 0.3)
            }
        }
    }
}

/// Opacity of the red wash over the foe's shape on a hit (peak as on the arena boss, 0.45).
private struct DescentHitWash: ViewModifier {
    let token: Int

    func body(content: Content) -> some View {
        content.keyframeAnimator(initialValue: 0.0, trigger: token) { view, v in
            view.opacity(v)
        } keyframes: { _ in
            KeyframeTrack {
                LinearKeyframe(0.45, duration: 0.05)
                LinearKeyframe(0.45, duration: 0.07)
                LinearKeyframe(0, duration: 0.25)
            }
        }
    }
}

/// Wraps chips onto as many centred rows as they need.
struct DescentFlowLayout: Layout {
    var spacing: CGFloat = 4

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = arrange(subviews, width: proposal.width ?? .infinity)
        let height = rows.reduce(CGFloat(0)) { $0 + $1.height } + spacing * CGFloat(max(0, rows.count - 1))
        let width = rows.map(\.width).max() ?? 0
        return CGSize(width: min(width, proposal.width ?? width), height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in arrange(subviews, width: bounds.width) {
            var x = bounds.minX + (bounds.width - row.width) / 2
            for (index, size) in row.items {
                subviews[index].place(at: CGPoint(x: x, y: y), proposal: ProposedViewSize(size))
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var items: [(Int, CGSize)] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func arrange(_ subviews: Subviews, width maxWidth: CGFloat) -> [Row] {
        var rows: [Row] = [Row()]
        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let current = rows[rows.count - 1]
            if !current.items.isEmpty && current.width + spacing + size.width > maxWidth {
                rows.append(Row())
            }
            var row = rows[rows.count - 1]
            row.width += (row.items.isEmpty ? 0 : spacing) + size.width
            row.height = max(row.height, size.height)
            row.items.append((index, size))
            rows[rows.count - 1] = row
        }
        return rows.filter { !$0.items.isEmpty }
    }
}

// MARK: - A depth's gate

/// A depth's opening screen: its guardian waits in the gate at the top of the
/// stairs, his eyes lit by code (`DescentGeometry.gateEyes` — the painting
/// itself does not glow), and the depth's name rises under him with the
/// guardian's own. The line to read is the panel's tale.
struct DescentGateStage: View {
    let depthKey: String
    let roman: String
    let name: String
    let guardian: String
    /// `rush2-boss-<key>`, drawn waiting in the archway.
    let guardianKey: String
    let isActive: Bool

    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The guardian (the top third of the gate) stays on screen however short
    /// the scene is.
    private static let focusY: CGFloat = 0.3

    var body: some View {
        let arch = DescentGeometry.gateArches[depthKey]
        // A depth without a gate painting (a newer server) opens on its first fork.
        let asset = arch != nil ? "rush2-bg-\(depthKey)-gate" : "rush2-fork-\(depthKey)-1"
        GeometryReader { geo in
            let map = DescentSceneMapper(size: geo.size, focusY: Self.focusY)
            ZStack {
                DescentBackdrop(asset: asset, focusY: Self.focusY)
                if let arch {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isActive)) { ctx in
                        let t = ctx.date.timeIntervalSinceReferenceDate
                        // Waiting in the dark: barely lit, breathing.
                        DescentGuardianFigure(
                            guardianKey: guardianKey, arch: arch, map: map,
                            light: 0.32 + 0.06 * DescentMotion.wave(t, period: 3.4),
                            breath: DescentMotion.wave(t, period: 2.6)
                        )
                    }
                }
                DescentVignette(strength: 0.5)
                LinearGradient(
                    stops: [
                        .init(color: .clear, location: 0.54),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.7), location: 0.77),
                        .init(color: DarkFantasyTheme.bgAbyss.opacity(0.94), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .allowsHitTesting(false)
                title
                    .padding(.bottom, LayoutConstants.spaceLG)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        // Next runloop: the first frame is drawn hidden, then the title rises.
        .onAppear { DispatchQueue.main.async { shown = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Depth \(roman), \(name). Guardian: \(guardian).")
    }

    private var title: some View {
        let ember = DarkFantasyTheme.glowEmber
        return VStack(spacing: LayoutConstants.space2XS) {
            Text("Depth \(roman)")
                .font(DarkFantasyTheme.cardTitle)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.gold)
            DescentInkedTitle(text: name.uppercased())
            HStack(spacing: LayoutConstants.spaceSM) {
                LinearGradient(colors: [ember.opacity(0), ember.opacity(0.85)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 22, height: 1)
                Text("GUARDIAN · \(guardian)")
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .foregroundStyle(ember)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
                LinearGradient(colors: [ember.opacity(0.85), ember.opacity(0)], startPoint: .leading, endPoint: .trailing)
                    .frame(width: 22, height: 1)
            }
            .padding(.top, LayoutConstants.space2XS)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
        .opacity(shown || reduceMotion ? 1 : 0)
        .offset(y: shown || reduceMotion ? 0 : 10)
        .animation(.easeOut(duration: 0.7).delay(0.25), value: shown)
    }
}

/// A depth's name as a game title: hand-drawn gothic (`DarkFantasyTheme.depthTitle`,
/// Pirata One), cream fading to antique gold down the letters, an ink outline and
/// a deep shadow — all code, the canvas "Descent run screen", row "Шрифт названий
/// глубин", variant F. The longest name (THE SHADOW WARRENS) shrinks to fit a line.
struct DescentInkedTitle: View {
    let text: String
    /// The gate screen reuses the treatment at its own size.
    var font: Font = DarkFantasyTheme.depthTitle

    var body: some View {
        let ink = DarkFantasyTheme.titleInk
        Text(text)
            .font(font)
            .tracking(1)
            .lineLimit(1)
            .minimumScaleFactor(0.6)
            .foregroundStyle(LinearGradient(
                colors: [DarkFantasyTheme.titleEnamelTop, DarkFantasyTheme.titleEnamelMid, DarkFantasyTheme.titleEnamelBottom],
                startPoint: .top, endPoint: .bottom
            ))
            // The outline: the letters' own shape, stamped in ink on four sides.
            .shadow(color: ink, radius: 0, x: 1.5, y: 0)
            .shadow(color: ink, radius: 0, x: -1.5, y: 0)
            .shadow(color: ink, radius: 0, x: 0, y: 1.5)
            .shadow(color: ink, radius: 0, x: 0, y: -1.5)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 7, y: 4)
    }
}

/// An ember burning in a guardian's eye socket.
struct DescentEyeGlow: View {
    let diameter: CGFloat
    /// 0…1, breathing with the timeline.
    let intensity: Double

    var body: some View {
        Circle()
            .fill(RadialGradient(
                stops: [
                    .init(color: DarkFantasyTheme.glowWarm.opacity(0.95), location: 0),
                    .init(color: DarkFantasyTheme.glowEmber.opacity(0.5), location: 0.3),
                    .init(color: DarkFantasyTheme.glowEmber.opacity(0), location: 0.7),
                ],
                center: .center, startRadius: 0, endRadius: diameter * 0.71
            ))
            .frame(width: diameter, height: diameter)
            .opacity(intensity)
    }
}

// MARK: - Depth cleared

/// The guardian is dead: the arena he kept, DEPTH CLEARED slammed across it
/// (a painted stamp, like the kill stamps) and the way down opening under it.
/// The choice — deeper or out — is the panel's two cards.
struct DescentDepthClearStage: View {
    let depthKey: String
    let roman: String

    @State private var shown = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `rush2-stamp-depth-cleared` is 960 × 274.
    private static let stampAspect: CGFloat = 960.0 / 274.0

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 2 * LayoutConstants.spaceLG, 340)
            let lift: CGFloat = 18
            ZStack {
                DescentBackdrop(asset: "rush2-bg-\(depthKey)-arena", dim: 0.25)
                DescentVignette()
                DescentStampSlam(asset: "rush2-stamp-depth-cleared", width: width)
                    .offset(y: -lift)
                Text("The Way Down Opens")
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.gold)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3, y: 1)
                    .opacity(shown || reduceMotion ? 1 : 0)
                    .offset(y: shown || reduceMotion ? 0 : 8)
                    .animation(.easeOut(duration: 0.5).delay(0.7), value: shown)
                    .position(
                        x: geo.size.width / 2,
                        y: geo.size.height / 2 - lift + width / Self.stampAspect / 2 + LayoutConstants.spaceMD + 10
                    )
            }
        }
        // Next runloop: the first frame is drawn hidden, then the title rises.
        .onAppear { DispatchQueue.main.async { shown = true } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Depth \(roman) cleared. The way down opens.")
    }
}

// MARK: - Chest

struct DescentChestStage: View {
    let chest: DescentChest
    let openToken: Int
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var glow: Color {
        switch chest.tier {
        case "gold": DarkFantasyTheme.goldBright
        case "iron": DarkFantasyTheme.glowTreasure
        default: DarkFantasyTheme.glowEmber
        }
    }

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width * 0.72, geo.size.height * 0.85)
            ZStack {
                DescentBackdrop(asset: "rush2-bg-treasure")
                DescentVignette(strength: 0.55)
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isActive)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    ZStack {
                        if chest.opened {
                            DescentChestRays(color: glow, t: t)
                                .frame(width: width * 1.6, height: width * 1.6)
                                .position(x: geo.size.width / 2, y: geo.size.height * 0.58)
                        }
                        Ellipse()
                            .fill(EllipticalGradient(colors: [glow.opacity(chest.opened ? 0.55 : 0.22), glow.opacity(0)],
                                                     center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5))
                            .frame(width: width * 1.3, height: width * 0.7)
                            .opacity(0.75 + 0.25 * DescentMotion.wave(t, period: 2.6))
                            .blendMode(.screen)
                            .position(x: geo.size.width / 2, y: geo.size.height * 0.66)
                    }
                }
                .allowsHitTesting(false)

                Image(chest.opened ? "rush2-chest-\(chest.tier)-open" : "rush2-chest-\(chest.tier)-closed")
                    .resizable()
                    .scaledToFit()
                    .frame(width: width)
                    .position(x: geo.size.width / 2, y: geo.size.height * 0.62)
                    .dualShadow(glowColor: glow.opacity(chest.opened ? 0.45 : 0.15), glowRadius: 28, depth: .elevated)
                    .keyframeAnimator(initialValue: CGFloat(0), trigger: openToken) { view, v in
                        view.offset(y: -v * 14).rotationEffect(.degrees(Double(v) * 2.5))
                    } keyframes: { _ in
                        KeyframeTrack {
                            LinearKeyframe(1, duration: 0.08)
                            LinearKeyframe(-0.6, duration: 0.1)
                            SpringKeyframe(0, duration: 0.35)
                        }
                    }
                    .accessibilityLabel(chest.name)

                Text(chest.name)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .tracking(0.5)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .shadow(color: DarkFantasyTheme.bgAbyss, radius: 3)
                    .padding(.top, LayoutConstants.spaceMD)
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
    }
}

/// Slowly turning light rays behind an open chest.
private struct DescentChestRays: View {
    let color: Color
    let t: Double

    var body: some View {
        ZStack {
            ForEach(0..<10, id: \.self) { i in
                Capsule()
                    .fill(LinearGradient(colors: [color.opacity(0.0), color.opacity(0.35), color.opacity(0.0)],
                                         startPoint: .top, endPoint: .bottom))
                    .frame(width: 18, height: 420)
                    .rotationEffect(.degrees(Double(i) * 18 + t * 6))
            }
        }
        .blur(radius: 6)
        .blendMode(.screen)
        .mask {
            RadialGradient(colors: [DarkFantasyTheme.bgAbyss, .clear], center: .center, startRadius: 20, endRadius: 210)
        }
    }
}

// MARK: - Event (with the rune door)

struct DescentEventStage: View {
    let event: DescentEvent
    let isActive: Bool
    var onRune: ((Int) -> Void)?

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isRunes: Bool { event.runes != nil }

    var body: some View {
        GeometryReader { geo in
            let aspect = event.scene == "rush2-ev-runedoor" ? DescentGeometry.runeDoorAspect : DescentGeometry.sceneAspect
            let map = DescentSceneMapper(size: geo.size, aspect: aspect, focusY: 0.5)
            ZStack {
                DescentBackdrop(asset: event.scene, aspect: aspect, focusY: 0.5)
                DescentVignette(strength: 0.5)
                if let runes = event.runes {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isActive)) { ctx in
                        let t = ctx.date.timeIntervalSinceReferenceDate
                        ZStack {
                            ForEach(runes) { rune in
                                runeGlow(rune, map: map, t: t)
                            }
                        }
                    }
                    .allowsHitTesting(false)
                    ForEach(runes) { rune in
                        let center = map.point(DescentGeometry.runes[min(rune.i, 2)])
                        let side = DescentGeometry.runeRadius * map.imageRect.width * 2.2
                        Button {
                            onRune?(rune.i)
                        } label: {
                            Color.clear.frame(width: side, height: side).contentShape(Circle())
                        }
                        .buttonStyle(.plain)
                        .position(center)
                        .accessibilityLabel(runeLabel(rune))
                    }
                }
            }
        }
    }

    private func runeColor(_ rune: DescentRune) -> Color {
        switch rune.state {
        case "trap": DarkFantasyTheme.danger
        case "safe": DarkFantasyTheme.success
        default: DarkFantasyTheme.rankMaster
        }
    }

    private func runeLabel(_ rune: DescentRune) -> String {
        let n = ["First", "Second", "Third"][min(rune.i, 2)]
        switch rune.state {
        case "trap": return "\(n) rune — the trap"
        case "safe": return "\(n) rune — safe"
        default: return "\(n) rune"
        }
    }

    private func runeGlow(_ rune: DescentRune, map: DescentSceneMapper, t: Double) -> some View {
        let center = map.point(DescentGeometry.runes[min(rune.i, 2)])
        let r = DescentGeometry.runeRadius * map.imageRect.width
        let color = runeColor(rune)
        let pulse = 0.55 + 0.45 * DescentMotion.wave(t, period: 2.4, phase: Double(rune.i) * 0.25)
        return ZStack {
            Circle()
                .fill(RadialGradient(colors: [color.opacity(0.8), color.opacity(0.22), color.opacity(0)],
                                     center: .center, startRadius: 0, endRadius: r * 1.63))
                .frame(width: r * 3.26, height: r * 3.26)
                .opacity(pulse)
                .blendMode(.screen)
            Circle()
                .stroke(color, lineWidth: 3)
                .frame(width: r * 2, height: r * 2)
                .opacity(0.5 + 0.5 * pulse)
        }
        .position(center)
    }
}

// MARK: - Campfire

struct DescentCampStage: View {
    let rested: Bool
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            let map = DescentSceneMapper(size: geo.size, focusY: 0.62)
            ZStack {
                // The fire lights the cave inside the grade (`DescentLight.campfire`):
                // the floor, the pack, the pot and the walls catch it as it breathes.
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isActive)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    let fire = map.point(DescentGeometry.campfire)
                    ZStack {
                        DescentBackdrop(
                            asset: "rush2-bg-campfire",
                            focusY: 0.62,
                            lights: DescentLight.campfire(flicker: DescentMotion.flicker(t, period: 1.3), rested: rested)
                        )
                        DescentTorchGlow(center: CGPoint(x: fire.x, y: fire.y - 5 * map.k), radius: 170 * map.k, t: t, phase: 0.6,
                                         color: DarkFantasyTheme.goldBright)
                            .allowsHitTesting(false)
                    }
                }
                DescentVignette(strength: 0.5)
            }
        }
    }
}

// MARK: - Merchant

struct DescentMerchantStage: View {
    let isActive: Bool

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// The merchant is painted behind her counter (2026-12-21); the code lights
    /// her lantern, which breathes with a flame's flicker.
    var body: some View {
        GeometryReader { geo in
            let map = DescentSceneMapper(size: geo.size, focusY: 0.5)
            ZStack {
                TimelineView(.animation(minimumInterval: 1.0 / 30.0, paused: reduceMotion || !isActive)) { ctx in
                    let t = ctx.date.timeIntervalSinceReferenceDate
                    let f = DescentMotion.flicker(t, period: 1.1)
                    let lantern = map.point(DescentGeometry.merchantLantern)
                    ZStack {
                        DescentBackdrop(
                            asset: "rush2-bg-merchant",
                            focusY: 0.5,
                            lights: [
                                DescentLight(center: DescentGeometry.merchantLantern, radius: 0.42 * (0.97 + 0.03 * f), strength: 0.7 + 0.08 * f),
                                DescentLight(center: CGPoint(x: 0.55, y: 0.45), radius: 0.5, strength: 0.28 + 0.05 * f),
                            ]
                        )
                        DescentTorchGlow(center: lantern, radius: 120 * map.k, t: t, phase: 0.3, color: DarkFantasyTheme.goldBright)
                            .allowsHitTesting(false)
                    }
                }
                DescentVignette(strength: 0.5)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("The wandering merchant behind her counter")
        }
    }
}


// MARK: - The guardian in its gate
//
// Each run draws its depth's guardian from a pool (server `guardians`, 2026-12-21),
// so the gate paintings are empty archways and the guardian is drawn into them.
// The depth's opening card shows it waiting in the dark; the guardian fight
// opens on `DescentGuardianIntro`, the cinematic entrance.

/// Where a guardian stands in its depth's gate painting (0…1 of the painting).
struct DescentGateArch: Equatable {
    let centerX: CGFloat
    /// The top of the archway's dark void.
    let top: CGFloat
    /// The threshold the guardian stands on.
    let floor: CGFloat
}

extension DescentGeometry {
    /// Measured on the empty gate paintings (`rush2-bg-<depth>-gate`, 2026-12-21).
    /// A depth listed here has a gate painting.
    static let gateArches: [String: DescentGateArch] = [
        "ossuary": DescentGateArch(centerX: 0.5, top: 0.15, floor: 0.68),
        "warrens": DescentGateArch(centerX: 0.5, top: 0.18, floor: 0.64),
        "molten": DescentGateArch(centerX: 0.5, top: 0.15, floor: 0.65),
    ]

    /// The guardian of a run from a server without the pool.
    static func defaultGuardian(_ depthKey: String) -> String {
        switch depthKey {
        case "warrens": "lordshadows"
        case "molten": "warden"
        default: "boneking"
        }
    }
}

/// The guardian standing in its archway: `light` 0 is a black shape in the dark,
/// 1 the painting's own colours; `step` brings it forward over the threshold.
struct DescentGuardianFigure: View {
    let guardianKey: String
    let arch: DescentGateArch
    let map: DescentSceneMapper
    var light: Double = 0.55
    var step: CGFloat = 0
    var breath: Double = 0
    var rim: Color = DarkFantasyTheme.danger

    var body: some View {
        let w = map.imageRect.width
        let h = map.imageRect.height
        let height = (arch.floor - arch.top) * h * 0.92 * (1 + 0.16 * step)
        let foot = map.point(CGPoint(x: arch.centerX, y: arch.floor))
        Image("rush2-boss-\(guardianKey)")
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .frame(maxWidth: w * 0.62 * (1 + 0.16 * step), maxHeight: height)
            .scaleEffect(1 + 0.012 * breath, anchor: .bottom)
            .brightness(-0.75 * (1 - light))
            .saturation(0.35 + 0.65 * light)
            // A red rim from the dark behind it: what you see before you see it.
            .shadow(color: rim.opacity(0.55 * (1 - light * 0.6)), radius: 18 * map.k)
            .frame(width: w, height: height, alignment: .bottom)
            .position(x: foot.x, y: foot.y + 24 * map.k * step - height / 2)
            .allowsHitTesting(false)
    }
}

// MARK: - The cinematic entrance

/// Before a guardian fight: the dark, two coals of light, the gate shakes, the
/// guardian steps into the light and its name is slammed across the screen in
/// blood ink. About 3.6 s; a tap skips it. Then the duel opens.
struct DescentGuardianIntro: View {
    let guardianKey: String
    let guardianName: String
    let depthKey: String
    let depthName: String
    /// False while the walk to the gate is still on screen: the clock waits.
    var isActive: Bool = true
    let onDone: () -> Void

    @State private var start: Date?
    @State private var cues = Set<Int>()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let duration: Double = 3.6

    var body: some View {
        let arch = DescentGeometry.gateArches[depthKey] ?? DescentGateArch(centerX: 0.5, top: 0.15, floor: 0.66)
        GeometryReader { geo in
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { ctx in
                let t = reduceMotion ? 2.6 : start.map { ctx.date.timeIntervalSince($0) } ?? 0
                let map = DescentSceneMapper(size: geo.size, focusY: 0.34)
                let shake = Self.shake(t)
                ZStack {
                    Color.black
                    DescentBackdrop(asset: "rush2-bg-\(depthKey)-gate", focusY: 0.34)
                        .opacity(Self.ramp(t, 1.05, 1.35))
                    DescentGuardianFigure(
                        guardianKey: guardianKey,
                        arch: arch,
                        map: map,
                        light: Self.ramp(t, 1.2, 2.0),
                        step: CGFloat(Self.ease(Self.ramp(t, 1.2, 2.3))),
                        breath: DescentMotion.wave(t, period: 2.2)
                    )
                    .opacity(Self.ramp(t, 0.35, 1.0))
                    // Embers and the red backlight in the void.
                    RadialGradient(colors: [DarkFantasyTheme.danger.opacity(0.45), .clear],
                                   center: UnitPoint(x: arch.centerX, y: (arch.top + arch.floor) / 2 * 0.9),
                                   startRadius: 0, endRadius: geo.size.width * 0.7)
                        .blendMode(.screen)
                        .opacity(0.4 + 0.6 * Self.ramp(t, 0.3, 1.2) * (1 - 0.5 * Self.ramp(t, 2.0, 3.0)))
                    DescentVignette(strength: 0.75)
                    // The lightning flash when the gate gives.
                    Color.white.opacity(0.55 * Self.pulse(t, at: 1.2, width: 0.18)).blendMode(.screen)
                    nameplate(t)
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, geo.size.height * 0.1)
                    Text("Tap to fight")
                        .font(DarkFantasyTheme.caption)
                        .foregroundStyle(DarkFantasyTheme.textTertiary)
                        .opacity(Self.ramp(t, 2.6, 3.0))
                        .frame(maxHeight: .infinity, alignment: .bottom)
                        .padding(.bottom, LayoutConstants.spaceLG)
                }
                .offset(x: shake.width, y: shake.height)
                .opacity(1 - Self.ramp(t, Self.duration - 0.3, Self.duration))
                .onChange(of: Int(t * 20)) { _, _ in if start != nil { cue(t) } }
            }
        }
        .ignoresSafeArea()
        .contentShape(Rectangle())
        .onTapGesture { finish() }
        .onAppear { if isActive { begin() } }
        .onChange(of: isActive) { _, active in if active { begin() } }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("The guardian of \(depthName): \(guardianName).")
        .accessibilityAddTraits(.isButton)
        .accessibilityHint("Starts the fight")
    }

    private func nameplate(_ t: Double) -> some View {
        let slam = Self.ramp(t, 2.0, 2.18)
        return VStack(spacing: LayoutConstants.spaceXS) {
            Text("GUARDIAN OF \(depthName)")
                .font(DarkFantasyTheme.buttonLabelCompact)
                .tracking(0.5)
                .foregroundStyle(DarkFantasyTheme.glowEmber)
                .opacity(Self.ramp(t, 2.15, 2.5))
            Text(guardianName.uppercased())
                .font(DarkFantasyTheme.depthTitle)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .foregroundStyle(LinearGradient(
                    colors: [Color(hex: 0xFF6B5E), DarkFantasyTheme.danger, Color(hex: 0x5A0A12)],
                    startPoint: .top, endPoint: .bottom
                ))
                .shadow(color: .black, radius: 0, x: 2, y: 2)
                .shadow(color: DarkFantasyTheme.danger.opacity(0.7), radius: 14)
                .scaleEffect(2.4 - 1.4 * slam)
                .opacity(slam)
        }
        .padding(.horizontal, LayoutConstants.screenPadding)
    }

    private func cue(_ t: Double) {
        func once(_ i: Int, _ at: Double, _ f: () -> Void) {
            guard t >= at, !cues.contains(i) else { return }
            cues.insert(i)
            f()
        }
        once(0, 0.0) { SFXManager.shared.play(.creatureGrowl); HapticManager.light() }
        once(1, 1.2) { SFXManager.shared.play(.thunderRumble); SFXManager.shared.play(.rockCrumble); HapticManager.heavy() }
        once(2, 2.0) { SFXManager.shared.play(.dungeonBossAppear); HapticManager.error() }
    }

    private func begin() {
        guard start == nil else { return }
        start = Date()
        if reduceMotion { cue(0); cue(1.25); cue(2.05) }
        DispatchQueue.main.asyncAfter(deadline: .now() + Self.duration) { finish() }
    }

    private func finish() {
        guard start != nil, !cues.contains(99) else { return }
        cues.insert(99)
        onDone()
    }

    // MARK: Timing

    /// 0 before `a`, 1 after `b`, linear between.
    static func ramp(_ t: Double, _ a: Double, _ b: Double) -> Double {
        min(1, max(0, (t - a) / (b - a)))
    }

    static func ease(_ x: Double) -> Double { 1 - pow(1 - x, 3) }

    /// A spike at `at` that dies off over `width`.
    static func pulse(_ t: Double, at: Double, width: Double) -> Double {
        guard t >= at else { return 0 }
        return max(0, 1 - (t - at) / width)
    }

    /// The gate giving way (1.2 s) and the name landing (2.0 s).
    static func shake(_ t: Double) -> CGSize {
        guard GraphicsLoad.shakes else { return .zero }
        let a = 9 * pulse(t, at: 1.2, width: 0.6) + 6 * pulse(t, at: 2.0, width: 0.4)
        return CGSize(width: a * sin(t * 71), height: a * cos(t * 53))
    }
}
