//
//  DiceDieView.swift
//  Hexbound
//
//  One die face as players see it in combat and in Hero → Dice:
//  skin frame tile + code-drawn attack/guard panel (DicePanelArt) + the
//  owner's class emblem + the socketed rune stone in the corner. Glow,
//  cracks and tags are code, not art (ART_STYLE_GUIDE: "AI paints, code rules").
//  Same layers as the 3D face texture (DiceFaceArt).
//

import SwiftUI

struct DiceDieView: View {
    let kind: DiceKind
    /// Face 0…5, nil = not rolled yet (blank die).
    let face: Int?
    /// Asset of the rune on this face, nil = bare face.
    let runeAsset: String?
    var size: CGFloat = 96
    /// While true the face flickers through random faces with a wobble.
    var tumbling: Bool = false
    /// Changes whenever the rune fires — drives a short highlight on the stone.
    var runePulse: Int = 0
    var opened: Bool = false
    var frozen: Bool = false
    var stunned: Bool = false
    var highlighted: Bool = false
    /// Runes on every face of this die — so a tumbling die flashes real runes.
    var faceRunes: [String?] = []
    /// Frame skin and class emblems of the die's owner.
    var look: DiceLook = .default

    // Explicit init — the `@State private` vars below would otherwise make the
    // synthesized memberwise init private (see TalentNodeView).
    init(kind: DiceKind,
         face: Int?,
         runeAsset: String?,
         size: CGFloat = 96,
         tumbling: Bool = false,
         runePulse: Int = 0,
         opened: Bool = false,
         frozen: Bool = false,
         stunned: Bool = false,
         highlighted: Bool = false,
         faceRunes: [String?] = [],
         look: DiceLook = .default) {
        self.kind = kind
        self.face = face
        self.runeAsset = runeAsset
        self.size = size
        self.tumbling = tumbling
        self.runePulse = runePulse
        self.opened = opened
        self.frozen = frozen
        self.stunned = stunned
        self.highlighted = highlighted
        self.faceRunes = faceRunes
        self.look = look
    }

    @Environment(\.displayScale) private var displayScale

    @State private var flickerFace: Int = 0
    @State private var wobble: Bool = false
    @State private var pulseOn: Bool = false

    private var shownFace: Int? { tumbling ? flickerFace : face }
    /// The code-drawn panel covers the skin tile's own inner panel.
    private var panelSide: CGFloat { size * (look.skin.panelBox.hi - look.skin.panelBox.lo) }
    private var shownRune: String? {
        if tumbling {
            return faceRunes.indices.contains(flickerFace) ? faceRunes[flickerFace] : nil
        }
        return runeAsset
    }

    private var sign: DiceRuneSign? { DiceRuneSign(asset: shownRune) }
    private var runeColor: Color? { sign.map { Color(uiColor: $0.power.color) } }

    var body: some View {
        ZStack {
            DuelArt.image(look.skin.tileAsset(kind))
                .resizable()
                .interpolation(.high)
                .scaledToFit()

            Image(uiImage: DicePanelArt.image(kind: kind, side: panelSide * displayScale))
                .resizable()
                .interpolation(.high)
                .frame(width: panelSide, height: panelSide)

            if shownFace != nil, let sign {
                DiceRuneGlow(sign: sign, side: size, isFlashing: pulseOn)
                    .mask { DuelArt.image(look.skin.tileAsset(kind)).resizable().scaledToFit() }
            }

            if let f = shownFace {
                DuelArt.image(look.emblemAsset(DiceZone.of(face: f)))
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size * DiceLook.emblemScale, height: size * DiceLook.emblemScale)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 2, x: 1, y: 2)
                    // Lit from behind by the rune.
                    .shadow(color: runeColor?.opacity(0.95) ?? .clear, radius: runeColor == nil ? 0 : size * 0.05)
            } else {
                Image(look.emblemAsset(.head))
                    .resizable()
                    .scaledToFit()
                    .frame(width: size * DiceLook.emblemScale, height: size * DiceLook.emblemScale)
                    .opacity(0.15)
            }

            if shownFace != nil, let rune = shownRune {
                DuelArt.image(rune)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFit()
                    .frame(width: size * DiceRuneSign.stoneShare, height: size * DiceRuneSign.stoneShare, alignment: .bottomTrailing)
                    // A dark edge parts it from the veins, its own light comes when it fires.
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.95), radius: size * 0.02)
                    .shadow(color: pulseOn ? runeColor ?? DarkFantasyTheme.goldBright : DarkFantasyTheme.bgAbyss.opacity(0.7),
                            radius: size * (pulseOn ? 0.12 : 0.04))
                    .rotationEffect(.degrees(pulseOn ? -10 : 0))
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(size * 0.01)
            }

            if opened { statusTag(tr("Open", "Открыта"), color: DarkFantasyTheme.danger) }
            else if frozen { statusTag(tr("FROZEN", "ЗАМОРОЖЕНА"), color: DarkFantasyTheme.cyan) }
            else if stunned { statusTag(tr("STUNNED", "ОГЛУШЕНИЕ"), color: DarkFantasyTheme.gold) }
        }
        .frame(width: size, height: size)
        .overlay {
            if highlighted {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                    .stroke(DarkFantasyTheme.goldBright.opacity(0.65), lineWidth: 2)
                    .padding(-3)
            }
            if frozen {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                    .fill(DarkFantasyTheme.cyan.opacity(0.12))
                    .allowsHitTesting(false)
            }
        }
        .rotationEffect(.degrees(tumbling ? (wobble ? 9 : -9) : 0))
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 8, y: 6)
        // Every rune this die may turn up, not only the one on top: it tumbles through them all.
        .task(id: faceRunes) {
            await DiceRuneLight.paint(Set((faceRunes + [runeAsset]).compactMap { DiceRuneSign(asset: $0) }), side: size * displayScale)
        }
        .task(id: tumbling) {
            guard tumbling else { wobble = false; return }
            while !Task.isCancelled {
                flickerFace = Int.random(in: 0...5)
                withAnimation(.linear(duration: 0.07)) { wobble.toggle() }
                try? await Task.sleep(for: .milliseconds(70))
            }
        }
        .onChange(of: runePulse) { _, _ in
            withAnimation(.easeOut(duration: 0.18)) { pulseOn = true }
            Task { @MainActor in
                try? await Task.sleep(for: .milliseconds(520))
                withAnimation(.easeIn(duration: 0.25)) { pulseOn = false }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(accessibilityText))
    }

    private func statusTag(_ text: String, color: Color) -> some View {
        Text(text)
            .font(DarkFantasyTheme.badge)
            .tracking(1.2)
            .foregroundStyle(DarkFantasyTheme.bgAbyss)
            .padding(.horizontal, LayoutConstants.spaceXS)
            .padding(.vertical, LayoutConstants.space2XS)
            .background(RoundedRectangle(cornerRadius: LayoutConstants.radiusXS).fill(color))
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .offset(y: -LayoutConstants.spaceSM)
    }

    private var accessibilityText: String {
        guard let f = face else { return tr("\(kind.title), not rolled", "\(kind.title.tr), не брошена") }
        var s = "\(kind.title): \(DiceZone.of(face: f).label)"
        if runeAsset != nil { s += tr(", rune", ", руна") }
        if opened { s += tr(", guard broken", ", защита сломана") }
        if frozen { s += tr(", frozen", ", заморожена") }
        return s
    }
}

/// The rune's veins over a flat face, breathing slowly (`DiceRunePower`).
private struct DiceRuneGlow: View {
    let sign: DiceRuneSign
    let side: CGFloat
    let isFlashing: Bool
    @Environment(\.displayScale) private var displayScale
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var isDim = false
    /// How many lights have come since this view asked for them.
    @State private var painted = 0

    var body: some View {
        let _ = painted
        let light = DiceRuneLight.image(sign, side: side * displayScale)
        ZStack {
            veins(turned: false)
            if sign.isGreat { veins(turned: true) }
            // It breathes from the start, also if the light comes a moment later.
            ZStack {
                if let light { Image(uiImage: light).resizable() }
            }
            .opacity(isDim ? 0.68 : 1)
            if isFlashing, let light {
                Image(uiImage: light).resizable()
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
        .task(id: sign) {
            guard DiceRuneLight.image(sign, side: side * displayScale) == nil else { return }
            await DiceRuneLight.paint([sign], side: side * displayScale)
            painted += 1
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.3).repeatForever(autoreverses: true)) { isDim = true }
        }
        .onDisappear { isDim = false }
    }

    /// The metal under the veins is dulled, or their colour washes out on it.
    private func veins(turned: Bool) -> some View {
        DuelArt.image(sign.power.veinsAsset)
            .renderingMode(.template)
            .resizable()
            .foregroundStyle(DarkFantasyTheme.bgAbyss)
            .opacity(0.75)
            .rotationEffect(.degrees(turned ? 180 : 0))
    }
}
