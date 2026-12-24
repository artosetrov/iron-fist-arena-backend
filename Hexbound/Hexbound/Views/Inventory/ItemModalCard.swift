import SwiftUI

// MARK: - Painted item card
//
// Every item opens as a collectible card (2026-12-18, from the "Hexbound — Item
// cards" canvas): a painted frame per rarity, a leather card face with an
// arcane circle behind the art, and the art itself large, without a tile,
// floating over a rarity glow. `ItemDetailSheet` fills it.

/// The upgrade roll's result, shown on the card while it stays open.
enum ItemUpgradeOutcome: Equatable {
    /// Up one level.
    case success(level: Int)
    /// Failed, and a Protection Scroll kept the level.
    case protected(level: Int)
    /// Failed at the drop threshold or above and lost a level.
    case dropped(level: Int)
    /// Failed below the drop threshold: only the gold is gone.
    case failed(level: Int)

    var level: Int {
        switch self {
        case .success(let level), .protected(let level), .dropped(let level), .failed(let level):
            level
        }
    }
}

/// How the art is drawn: a broken or locked item loses its colour.
enum ItemModalArtTreatment {
    case normal
    /// Level-locked: the art stays, a little darker.
    case dimmed
    /// Broken, or a failed upgrade that cost a level.
    case drained

    var saturation: Double {
        switch self {
        case .normal, .dimmed: 1
        case .drained: 0.15
        }
    }

    var brightness: Double {
        switch self {
        case .normal: 0
        case .dimmed: -0.15
        case .drained: -0.3
        }
    }

    var glows: Bool { self == .normal }
}

// MARK: - Frame metrics

/// Numbers for the painted frames in `ItemCardFrames/item-frame-<rarity>`.
///
/// The frames are drawn for a 370 pt wide card. The cap insets keep the
/// corners, the crest and the bottom ornament at that scale; only the rails and
/// the plain bars between the ornaments stretch. The numbers come out of
/// `scripts/item_card_frames.py` — regenerate them together with the art.
enum ItemModalCardStyle {
    static func frameAsset(_ rarity: ItemRarity) -> String {
        "item-frame-\(rarity.rawValue)"
    }

    static func capInsets(_ rarity: ItemRarity) -> EdgeInsets {
        switch rarity {
        case .common: EdgeInsets(top: 36.67, leading: 28.33, bottom: 35, trailing: 28.33)
        case .uncommon: EdgeInsets(top: 37, leading: 28.67, bottom: 31.67, trailing: 29)
        case .rare: EdgeInsets(top: 46.67, leading: 28, bottom: 36.33, trailing: 28.33)
        case .epic: EdgeInsets(top: 87, leading: 26.67, bottom: 67, trailing: 26.67)
        case .legendary: EdgeInsets(top: 83.67, leading: 27, bottom: 71, trailing: 27.33)
        }
    }

    /// How far the crest rises above the card's top edge.
    static func crestRise(_ rarity: ItemRarity) -> CGFloat {
        switch rarity {
        case .common: 5
        case .uncommon: 2.4
        case .rare: 6.7
        case .epic: 23.3
        case .legendary: 11.3
        }
    }

    /// How far the bottom ornament hangs below the card's bottom edge.
    static func ornamentDrop(_ rarity: ItemRarity) -> CGFloat {
        switch rarity {
        case .common: 4
        case .uncommon: 2.4
        case .rare: 0
        case .epic: 10.2
        case .legendary: 4.1
        }
    }

    /// Room the content leaves above the bottom ornament.
    static func bottomClearance(_ rarity: ItemRarity) -> CGFloat {
        capInsets(rarity).bottom - ornamentDrop(rarity) + LayoutConstants.spaceSM
    }

    /// Art edge for a card of this height.
    static func artSize(forCardHeight height: CGFloat) -> CGFloat {
        min(LayoutConstants.itemCardArtMax,
            max(LayoutConstants.itemCardArtMin, height * LayoutConstants.itemCardArtShare))
    }
}

// MARK: - The card

/// The painted card: face, glow, art, frame. `stage` draws over the art
/// (tags, badge, stamps); `content` fills the space under it and should scroll.
struct ItemModalCard<Stage: View, Content: View>: View {
    let item: Item
    let artSize: CGFloat
    var treatment: ItemModalArtTreatment = .normal
    /// The blacksmith's hammer on this item (`ItemForgeFX.swift`).
    var forge: ItemForgePhase = .idle
    @ViewBuilder var stage: () -> Stage
    @ViewBuilder var content: () -> Content

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var floating = false
    @State private var strikeStart: Date?
    @State private var landStart: Date?
    @State private var landed: ItemUpgradeOutcome?
    @State private var blows: Task<Void, Never>?

    private var rarity: ItemRarity { item.rarity }
    private var tint: Color { DarkFantasyTheme.rarityColor(for: rarity) }
    private var stageHeight: CGFloat { LayoutConstants.itemCardCrestClear + artSize }

    var body: some View {
        ZStack(alignment: .top) {
            ItemModalCardFace(
                tint: tint,
                artCenterY: LayoutConstants.itemCardCrestClear + artSize / 2 - LayoutConstants.itemCardFaceInset,
                scrimTop: stageHeight - LayoutConstants.itemCardFaceInset - LayoutConstants.spaceLG,
                lit: treatment.glows
            )
            .padding(LayoutConstants.itemCardFaceInset)

            floorShadow
            art

            stage()
                .frame(maxWidth: .infinity)
                .frame(height: stageHeight, alignment: .top)

            content()
                .padding(.top, stageHeight - LayoutConstants.spaceXS)
                .padding(.horizontal, LayoutConstants.itemCardContentInset)
                .padding(.bottom, ItemModalCardStyle.bottomClearance(rarity))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)

            ItemModalFrame(rarity: rarity)
                .allowsHitTesting(false)
        }
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(MotionConstants.breathing) { floating = true }
        }
        .onDisappear {
            floating = false
            blows?.cancel()
        }
        .onChange(of: forge) { _, phase in forgeChanged(phase) }
    }

    // MARK: Forge

    private func forgeChanged(_ phase: ItemForgePhase) {
        blows?.cancel()
        guard !reduceMotion else { return }
        switch phase {
        case .idle:
            strikeStart = nil
            landStart = nil
            landed = nil
        case .striking:
            landStart = nil
            landed = nil
            strikeStart = .now
            // A blow of the hammer on every beat while the server rolls,
            // in step with the hammer on the clock.
            blows = Task { @MainActor in
                try? await Task.sleep(for: .seconds(ItemForgeLook.firstBlow))
                while !Task.isCancelled {
                    SFXManager.shared.play(.anvilStrike)
                    HapticManager.light()
                    try? await Task.sleep(for: .seconds(ItemForgeLook.blowPeriod))
                }
            }
        case .landed(let outcome):
            strikeStart = nil
            landed = outcome
            landStart = .now
            blows = Task { @MainActor in
                // The last blow lands.
                try? await Task.sleep(for: .seconds(ItemForgeLook.finalBlow))
                guard !Task.isCancelled else { return }
                switch outcome {
                case .success, .protected: HapticManager.heavy()
                case .failed, .dropped:
                    SFXManager.shared.play(.uiUpgradeFail)
                    HapticManager.heavy()
                }
                // Stop the clock once the verdict has played.
                try? await Task.sleep(for: .seconds(ItemForgeLook.landDuration - ItemForgeLook.finalBlow))
                guard !Task.isCancelled else { return }
                landStart = nil
            }
        }
    }

    private var forgeRunning: Bool {
        if strikeStart != nil { return true }
        if let landStart { return Date.now.timeIntervalSince(landStart) < ItemForgeLook.landDuration }
        return false
    }

    private func look(at date: Date) -> ItemForgeLook {
        if let strikeStart { return .striking(date.timeIntervalSince(strikeStart)) }
        if let landStart, let landed {
            let l = date.timeIntervalSince(landStart)
            if l < ItemForgeLook.landDuration { return .landed(landed, l) }
        }
        return ItemForgeLook()
    }

    private var art: some View {
        TimelineView(.animation(paused: !forgeRunning)) { ctx in
            let look = self.look(at: ctx.date)
            ZStack(alignment: .top) {
                if look.bloom > 0 {
                    // Centred on the art (the bloom is 1.6 × the art).
                    ItemForgeBloom(amount: look.bloom, size: artSize)
                        .offset(y: LayoutConstants.itemCardCrestClear - artSize * 0.3)
                }
                forgedArt(look)
            }
            .frame(maxWidth: .infinity, alignment: .top)
        }
    }

    private func artImage() -> some View {
        ItemImageView(
            imageKey: item.resolvedImageKey,
            imageUrl: item.imageUrl,
            systemIcon: item.consumableIcon,
            systemIconColor: item.consumableIconColor,
            placeholderIcon: item.itemType.icon
        )
        .autoLoad()
        .frame(width: artSize, height: artSize)
    }

    private func forgedArt(_ look: ItemForgeLook) -> some View {
        artImage()
            .saturation(look.ashen ? min(treatment.saturation, 0.5) : treatment.saturation)
            .brightness(treatment.brightness)
            // Heat in the metal: ember from below, the front climbing up.
            .overlay {
                if look.heat > 0 {
                    heatFill(look)
                        .mask { artImage() }
                        .blendMode(.screen)
                        .opacity(look.heat)
                }
            }
            // The gold glint once it has cooled.
            .overlay {
                if look.glint >= 0 {
                    LinearGradient(
                        stops: [
                            .init(color: .clear, location: max(0, look.glint - 0.18)),
                            .init(color: DarkFantasyTheme.goldBright.opacity(0.85), location: look.glint),
                            .init(color: .clear, location: min(1, look.glint + 0.18)),
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .mask { artImage() }
                    .blendMode(.plusLighter)
                }
            }
            // The white of the blow.
            .overlay {
                if look.flash > 0 {
                    Color.white.mask { artImage() }.opacity(look.flash)
                }
            }
            .shadow(color: tint.opacity(treatment.glows ? DarkFantasyTheme.opacityStrong : 0), radius: 16)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 10, y: 12)
            // Knocked back in depth by the blow, away from the hammer.
            .rotation3DEffect(.degrees(look.tilt), axis: (x: 1, y: -0.45, z: 0),
                              anchor: .bottom, perspective: 0.55)
            .offset(x: look.shake, y: look.jolt)
            .overlay { ItemForgeOverlay(look: look, size: artSize) }
            .offset(y: LayoutConstants.itemCardCrestClear
                + (floating ? -MotionConstants.itemCardFloat : MotionConstants.itemCardFloat))
            .accessibilityHidden(true)
    }

    private func heatFill(_ look: ItemForgeLook) -> some View {
        let front = look.heatBand < 0 ? 1.0 : look.heatBand
        return LinearGradient(
            stops: [
                .init(color: DarkFantasyTheme.itemForgeHeatCore, location: 0),
                .init(color: DarkFantasyTheme.itemForgeHeat, location: max(0, front - 0.25)),
                .init(color: .clear, location: min(1, front + 0.05)),
            ],
            startPoint: .bottom,
            endPoint: .top
        )
    }

    private var floorShadow: some View {
        Ellipse()
            .fill(
                RadialGradient(
                    colors: [DarkFantasyTheme.bgAbyss.opacity(0.8), DarkFantasyTheme.bgAbyss.opacity(0)],
                    center: .center,
                    startRadius: 0,
                    endRadius: artSize / 2
                )
            )
            .frame(width: artSize, height: 24)
            .offset(y: stageHeight - 22)
            .accessibilityHidden(true)
    }
}

// MARK: - Face

/// Leather card face: the arcane circle centred behind the art, the rarity glow,
/// slow light rays, and a dark scrim under the text.
struct ItemModalCardFace: View {
    let tint: Color
    /// Centre of the art, in the face's own coordinates.
    let artCenterY: CGFloat
    /// Where the scrim under the text starts.
    let scrimTop: CGFloat
    /// False for a broken or failed item: no glow, no rays.
    let lit: Bool

    var body: some View {
        GeometryReader { geo in
            let w = geo.size.width
            let h = geo.size.height
            let circleY = w * LayoutConstants.itemCardFaceCircle
            ZStack(alignment: .top) {
                DarkFantasyTheme.itemCardFace

                Image("item-card-face")
                    .resizable()
                    .scaledToFill()
                    .frame(width: w, height: h, alignment: .top)
                    .offset(y: min(0, artCenterY - circleY))

                if lit {
                    RadialGradient(
                        colors: [tint.opacity(0.55), tint.opacity(0.16), tint.opacity(0)],
                        center: UnitPoint(x: 0.5, y: artCenterY / max(h, 1)),
                        startRadius: 0,
                        endRadius: w * 0.62
                    )

                    ItemModalRays(tint: tint, diameter: w * 1.05)
                        .position(x: w / 2, y: artCenterY)
                }

                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.itemCardScrim.opacity(0), location: 0),
                        .init(color: DarkFantasyTheme.itemCardScrim.opacity(0.84), location: 0.15),
                        .init(color: DarkFantasyTheme.itemCardScrim.opacity(0.92), location: 1),
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: max(0, h - scrimTop))
                .offset(y: scrimTop)
            }
            .frame(width: w, height: h, alignment: .top)
            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusLG))
        }
        .accessibilityHidden(true)
    }
}

/// Light rays turning slowly behind the art. Stops when the card goes away
/// and never runs with Reduce Motion.
private struct ItemModalRays: View {
    let tint: Color
    let diameter: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var turning = false

    private static let count = 24

    var body: some View {
        AngularGradient(gradient: Gradient(stops: Self.stops(tint: tint)), center: .center)
            .frame(width: diameter, height: diameter)
            .mask {
                RadialGradient(
                    colors: [Color.black, Color.black.opacity(0)],
                    center: .center,
                    startRadius: diameter * 0.08,
                    endRadius: diameter * 0.46
                )
            }
            .rotationEffect(.degrees(turning ? 360 : 0))
            .onAppear {
                guard !reduceMotion else { return }
                withAnimation(.linear(duration: MotionConstants.itemCardRaysTurn).repeatForever(autoreverses: false)) {
                    turning = true
                }
            }
            .onDisappear { turning = false }
            .allowsHitTesting(false)
    }

    /// Hard-edged stops: a lit wedge, then a dark gap twice as wide, 24 times.
    private static func stops(tint: Color) -> [Gradient.Stop] {
        let lit = tint.opacity(0.2)
        let dark = tint.opacity(0)
        let step = 1 / Double(count)
        var stops: [Gradient.Stop] = []
        for i in 0..<count {
            let start = Double(i) * step
            let edge = start + step / 3
            stops.append(Gradient.Stop(color: lit, location: start))
            stops.append(Gradient.Stop(color: lit, location: edge))
            stops.append(Gradient.Stop(color: dark, location: edge))
            // The next wedge's own start: `start + step` can land a rounding
            // error past it, and SwiftUI then reports unordered stops.
            stops.append(Gradient.Stop(color: dark, location: Double(i + 1) * step))
        }
        return stops
    }
}

// MARK: - Frame

/// The painted frame. It is taller than the card: the crest rises above the
/// top edge and the bottom ornament hangs below.
struct ItemModalFrame: View {
    let rarity: ItemRarity

    var body: some View {
        GeometryReader { geo in
            let rise = ItemModalCardStyle.crestRise(rarity)
            let drop = ItemModalCardStyle.ornamentDrop(rarity)
            Image(ItemModalCardStyle.frameAsset(rarity))
                .resizable(capInsets: ItemModalCardStyle.capInsets(rarity), resizingMode: .stretch)
                .frame(width: geo.size.width, height: geo.size.height + rise + drop)
                .offset(y: -rise)
        }
        .accessibilityHidden(true)
    }
}

extension View {
    /// The shop card's painted rarity frame around a plain list of facts (a
    /// drop's card in a dungeon or after a fight): the same frame wherever an
    /// item opens (2026-12-24).
    func itemRarityFrame(_ rarity: ItemRarity) -> some View {
        padding(.horizontal, LayoutConstants.itemCardFaceInset + LayoutConstants.spaceMS)
            .padding(.top, LayoutConstants.itemCardFaceInset + LayoutConstants.spaceSM)
            .padding(.bottom, min(ItemModalCardStyle.bottomClearance(rarity), 44))
            .background {
                ItemModalCardFace(
                    tint: DarkFantasyTheme.rarityColor(for: rarity),
                    artCenterY: 0,
                    scrimTop: 0,
                    lit: false
                )
                .padding(LayoutConstants.itemCardFaceInset)
            }
            .overlay { ItemModalFrame(rarity: rarity).allowsHitTesting(false) }
            .compositingGroup()
            .shadow(color: DarkFantasyTheme.rarityColor(for: rarity).opacity(0.25), radius: 14)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 32, y: 8)
    }
}

// MARK: - Pieces drawn over the art

/// A small capsule in the art's top-left corner: EQUIPPED, BETTER, WORN…
struct ItemModalTag: View {
    let text: String
    let foreground: Color
    let fill: Color
    let stroke: Color
    var icon: String? = nil

    var body: some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            if let icon {
                Image(icon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconSM, height: LayoutConstants.iconSM)
            }
            Text(text)
                .font(DarkFantasyTheme.itemCardLabel)
                .tracking(1.5)
                .foregroundStyle(foreground)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
        }
        .padding(.horizontal, LayoutConstants.spaceSM)
        .frame(height: LayoutConstants.itemCardTagHeight)
        .background(Capsule().fill(fill))
        .overlay(Capsule().stroke(stroke, lineWidth: 1))
        .shadow(color: stroke.opacity(DarkFantasyTheme.opacityMedium), radius: 6)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 3, y: 2)
    }

    static func equipped() -> ItemModalTag {
        ItemModalTag(text: "Equipped", foreground: DarkFantasyTheme.itemCardSaved,
                     fill: DarkFantasyTheme.bgAbyss.opacity(0.85), stroke: DarkFantasyTheme.textSuccess)
    }

    static func better() -> ItemModalTag {
        ItemModalTag(text: "▲ Better", foreground: DarkFantasyTheme.itemCardSaved,
                     fill: DarkFantasyTheme.bgAbyss.opacity(0.85), stroke: DarkFantasyTheme.textSuccess)
    }

    static func worse() -> ItemModalTag {
        ItemModalTag(text: "▼ Worse", foreground: DarkFantasyTheme.itemCardLoss,
                     fill: DarkFantasyTheme.bgAbyss.opacity(0.85), stroke: DarkFantasyTheme.itemCardLoss)
    }

    /// Same stat total as the worn piece, spread differently.
    static func sidegrade() -> ItemModalTag {
        ItemModalTag(text: "Sidegrade", foreground: DarkFantasyTheme.textSecondary,
                     fill: DarkFantasyTheme.bgAbyss.opacity(0.85), stroke: DarkFantasyTheme.textSecondary)
    }

    static func worn() -> ItemModalTag {
        ItemModalTag(text: "Worn", foreground: DarkFantasyTheme.itemCardWarning,
                     fill: DarkFantasyTheme.bgAbyss.opacity(0.85), stroke: DarkFantasyTheme.itemCardWarning)
    }

    static func maxed() -> ItemModalTag {
        ItemModalTag(text: "Maxed", foreground: DarkFantasyTheme.textOnGold,
                     fill: DarkFantasyTheme.goldBright, stroke: DarkFantasyTheme.itemCardStampGoldEdge)
    }

    static func blocked(_ text: String) -> ItemModalTag {
        ItemModalTag(text: text, foreground: DarkFantasyTheme.itemCardLoss,
                     fill: DarkFantasyTheme.bgAbyss.opacity(0.85), stroke: DarkFantasyTheme.itemCardLoss,
                     icon: "icon-padlock")
    }
}

/// The badge in the art's top-right corner: upgrade level or stack count.
struct ItemModalBadge: View {
    let text: String
    var color: Color = DarkFantasyTheme.goldBright

    var body: some View {
        Text(text)
            .font(DarkFantasyTheme.itemCardBadge)
            .foregroundStyle(color)
            .monospacedDigit()
            .padding(.horizontal, LayoutConstants.spaceSM)
            .frame(minWidth: 46, minHeight: 30)
            .background(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .fill(LinearGradient(colors: [DarkFantasyTheme.itemCardBadgeTop, DarkFantasyTheme.itemCardBadgeBottom],
                                         startPoint: .top, endPoint: .bottom))
            )
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                    .stroke(color.opacity(0.8), lineWidth: 1)
            )
            .shadow(color: color.opacity(DarkFantasyTheme.opacityStrong), radius: 8)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.5), radius: 3, y: 2)
    }
}

/// A rubber stamp that lands on the art. Only BROKEN uses it now; an upgrade
/// verdict is the item's own +N tab (`ItemForgeMark`).
struct ItemModalStamp: View {
    enum Kind {
        case upgraded, failed, protected, broken

        var ink: Color {
            switch self {
            case .upgraded: DarkFantasyTheme.textOnGold
            case .failed, .broken: DarkFantasyTheme.textPrimary
            case .protected: DarkFantasyTheme.itemCardStampMintInk
            }
        }

        var top: Color {
            switch self {
            case .upgraded: DarkFantasyTheme.itemCardStampGoldTop
            case .failed, .broken: DarkFantasyTheme.itemCardStampRedTop
            case .protected: DarkFantasyTheme.itemCardStampMintTop
            }
        }

        var bottom: Color {
            switch self {
            case .upgraded: DarkFantasyTheme.itemCardStampGoldBottom
            case .failed, .broken: DarkFantasyTheme.itemCardStampRedBottom
            case .protected: DarkFantasyTheme.itemCardStampMintBottom
            }
        }

        var edge: Color {
            switch self {
            case .upgraded: DarkFantasyTheme.itemCardStampGoldEdge
            case .failed, .broken: DarkFantasyTheme.itemCardStampRedEdge
            case .protected: DarkFantasyTheme.itemCardStampMintEdge
            }
        }

        var tilt: Double {
            switch self {
            case .upgraded, .protected: -8
            case .failed, .broken: -11
            }
        }
    }

    let title: String
    var subtitle: String? = nil
    let kind: Kind

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var landed = false

    var body: some View {
        VStack(spacing: 0) {
            Text(title)
                .font(DarkFantasyTheme.itemCardStamp)
                .tracking(2)
            if let subtitle {
                Text(subtitle)
                    .font(DarkFantasyTheme.itemCardLabel)
                    .tracking(2)
            }
        }
        .foregroundStyle(kind.ink)
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceSM)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                .fill(LinearGradient(colors: [kind.top, kind.bottom], startPoint: .top, endPoint: .bottom))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusMD)
                .stroke(kind.edge, lineWidth: 2)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                .stroke(kind.edge.opacity(0.6), lineWidth: 1)
                .padding(LayoutConstants.spaceXS)
        )
        .compositingGroup()
        .shadow(color: kind.edge.opacity(DarkFantasyTheme.opacityStrong), radius: 12)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 8, y: 6)
        .rotationEffect(.degrees(kind.tilt))
        .opacity(landed ? 1 : 0)
        .offset(y: landed ? 0 : -18)
        .onAppear {
            if reduceMotion {
                landed = true
            } else {
                withAnimation(MotionConstants.spring) { landed = true }
            }
        }
        .accessibilityElement(children: .combine)
    }
}

/// A crack across the art of a broken item, or one that just lost a level.
struct ItemModalCrack: View {
    var body: some View {
        ZStack {
            ItemModalCrackShape()
                .stroke(DarkFantasyTheme.itemCardCrackShadow,
                        style: StrokeStyle(lineWidth: 5, lineCap: .round, lineJoin: .round))
            ItemModalCrackShape()
                .stroke(DarkFantasyTheme.textDanger.opacity(0.85),
                        style: StrokeStyle(lineWidth: 1.6, lineCap: .round, lineJoin: .round))
        }
        .accessibilityHidden(true)
    }
}

private struct ItemModalCrackShape: Shape {
    func path(in rect: CGRect) -> Path {
        // Drawn on a 176-unit square: one jagged trunk, four branches.
        let s = min(rect.width, rect.height) / 176
        func p(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: rect.minX + x * s, y: rect.minY + y * s)
        }
        var path = Path()
        let trunk = [p(88, 6), p(82, 36), p(96, 52), p(84, 74), p(100, 92), p(90, 118), p(98, 140), p(92, 170)]
        path.addLines(trunk)
        for (a, b) in [(p(96, 52), p(122, 42)), (p(84, 74), p(54, 80)), (p(100, 92), p(124, 106)), (p(90, 118), p(64, 130))] {
            path.move(to: a)
            path.addLine(to: b)
        }
        return path
    }
}

/// Ten pips for the upgrade level; a lost level shows red.
struct ItemModalPips: View {
    let level: Int
    var maxLevel: Int = 10
    var lost: Int? = nil

    var body: some View {
        HStack(spacing: 3) {
            ForEach(1...max(1, maxLevel), id: \.self) { index in
                RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                    .fill(pipFill(index))
                    .overlay(
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                            .stroke(pipStroke(index), lineWidth: 1)
                    )
                    .frame(height: LayoutConstants.itemCardPipHeight)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Upgrade plus \(level) of plus \(maxLevel)")
    }

    private func pipFill(_ index: Int) -> AnyShapeStyle {
        if index == lost { return AnyShapeStyle(DarkFantasyTheme.danger.opacity(DarkFantasyTheme.opacityMedium)) }
        if index <= level {
            return AnyShapeStyle(LinearGradient(colors: [DarkFantasyTheme.itemCardPipLight, DarkFantasyTheme.gold],
                                                startPoint: .top, endPoint: .bottom))
        }
        return AnyShapeStyle(DarkFantasyTheme.itemCardPipEmpty)
    }

    private func pipStroke(_ index: Int) -> Color {
        if index == lost { return DarkFantasyTheme.itemCardLoss }
        if index <= level { return DarkFantasyTheme.itemCardStampGoldEdge.opacity(0.7) }
        return DarkFantasyTheme.borderMedium
    }
}

/// Success chance as a ring, the percentage inside.
struct ItemModalChanceRing: View {
    let chance: Int
    let color: Color

    var body: some View {
        ZStack {
            Circle()
                .stroke(DarkFantasyTheme.borderMedium, lineWidth: 5)
            Circle()
                .trim(from: 0, to: CGFloat(max(0, min(100, chance))) / 100)
                .stroke(color, style: StrokeStyle(lineWidth: 5, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text("\(chance)%")
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(color)
                .monospacedDigit()
        }
        .frame(width: LayoutConstants.itemCardRing, height: LayoutConstants.itemCardRing)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(chance) percent chance")
    }
}

/// A dark panel on the card face.
struct ItemModalPanel<Content: View>: View {
    var accent: Color = DarkFantasyTheme.borderSubtle
    @ViewBuilder var content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            content()
        }
        .padding(.horizontal, LayoutConstants.spaceMS)
        .padding(.vertical, LayoutConstants.spaceSM + 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .fill(DarkFantasyTheme.itemCardPanel.opacity(0.78))
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusLG)
                .stroke(accent, lineWidth: 1)
        )
    }
}
