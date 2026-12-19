import SwiftUI

// The painted item slot (2026-12-18, Art: "custom frames for items in the
// inventory and the shop, all states for all items").
//
// A slot is one forged frame per rarity over a leather bed. The frame's body is
// the slot itself; horns (epic) and wings (legendary) spill past it. The item
// lies OVER the frame's inner lip, and the state pieces (tabs, tags, studs) are
// painted too — code only writes the letters and numbers on them.
//
// Art and geometry: masters → `python3 scripts/item_slot_assets.py <masters>`
// writes `Assets.xcassets/ItemSlots` and `Theme/ItemSlotMetrics.swift`.
// `ItemCardView` puts the pieces together; nothing else should draw a slot.

// MARK: - Layout

/// Where things sit in a slot, as fractions of its side.
enum ItemSlotLayout {
    /// The leather bed is a little larger than the opening, so no gap shows under the lip.
    static let bedScale: CGFloat = 1.07
    /// The item art's box.
    static let art: CGFloat = 0.74
    /// Round studs (better, worse, locked, broken): their size, and how far they hang out of the corner.
    static let mark: CGFloat = 0.31
    static let markOut: CGFloat = 0.055
    /// The gold shield of a worn item.
    static let wornWidth: CGFloat = 0.27
    static let wornOutX: CGFloat = 0.035
    static let wornOutY: CGFloat = 0.05
    /// The sale tag.
    static let saleWidth: CGFloat = 0.56
    static let saleOutX: CGFloat = 0.07
    static let saleTop: CGFloat = 0.02
    /// How far the level tab hangs below the slot, and the count tab out of its corner.
    /// Kept small: a tab under one cell and the crest of the cell below it (horns
    /// and wings rise 9 % of a side) share the row gap — `LayoutConstants.inventoryRowGap`,
    /// `heroSlotGap` — and must not meet.
    static let levelDrop: CGFloat = 0.04
    static let countOutX: CGFloat = 0.04
    static let countOutY: CGFloat = 0.04
    /// Gold corner brackets.
    static let corner: CGFloat = 0.30
    static let cornerOut: CGFloat = 0.075
    /// The price shelf: one line, two lines (a struck old price above the new one).
    static let shelfLine: CGFloat = 0.25
    static let shelfTwoLines: CGFloat = 0.41
    /// Tabs keep one height at every slot size, so their 16 pt lettering always fits.
    static let tabHeight: CGFloat = 22
    static let smallTabHeight: CGFloat = 20

    /// How strong the rarity light on the bed is.
    static func glow(_ rarity: ItemRarity) -> Double {
        switch rarity {
        case .common: return 0.16
        case .uncommon: return 0.26
        case .rare: return 0.32
        case .epic: return 0.38
        case .legendary: return 0.46
        }
    }

    /// The frame for a rarity; `nil` is the empty socket.
    static func frame(_ rarity: ItemRarity?) -> (name: String, metrics: ItemSlotMetrics.Frame) {
        guard let rarity else { return ("slot-frame-empty", ItemSlotMetrics.empty) }
        switch rarity {
        case .common: return ("slot-frame-common", ItemSlotMetrics.common)
        case .uncommon: return ("slot-frame-uncommon", ItemSlotMetrics.uncommon)
        case .rare: return ("slot-frame-rare", ItemSlotMetrics.rare)
        case .epic: return ("slot-frame-epic", ItemSlotMetrics.epic)
        case .legendary: return ("slot-frame-legendary", ItemSlotMetrics.legendary)
        }
    }
}

// MARK: - Bed and frame

/// The leather under the opening, lit in the rarity's colour.
struct ItemSlotBed: View {
    let side: CGFloat
    /// `nil` = no light (the empty socket).
    var glow: Color? = nil
    var glowOpacity: Double = 0

    var body: some View {
        let bed = side * ItemSlotMetrics.opening * ItemSlotLayout.bedScale
        ZStack {
            Image(decorative: "slot-bed")
                .resizable()
                .interpolation(.high)
                .frame(width: bed, height: bed)
            if let glow {
                Circle()
                    .fill(RadialGradient(
                        colors: [glow.opacity(glowOpacity), glow.opacity(0)],
                        center: .center, startRadius: 0, endRadius: side * 0.38
                    ))
                    .frame(width: side * 0.76, height: side * 0.76)
            }
        }
        .frame(width: side, height: side)
        .allowsHitTesting(false)
    }
}

/// The painted frame. Its body is exactly the slot; the crest hangs past it and
/// takes no room in the layout.
struct ItemSlotFrameImage: View {
    /// `nil` = the empty socket.
    let rarity: ItemRarity?
    let side: CGFloat

    var body: some View {
        let art = ItemSlotLayout.frame(rarity)
        let m = art.metrics
        Image(decorative: art.name)
            .resizable()
            .interpolation(.high)
            .frame(width: m.width * side, height: m.height * side)
            // the image's centre, measured from the slot's centre
            .offset(x: (m.width / 2 - m.x - 0.5) * side, y: (m.height / 2 - m.y - 0.5) * side)
            .frame(width: side, height: side)
            .allowsHitTesting(false)
    }
}

/// An empty cell of the bag or the stash: the empty socket on its bed.
struct ItemSlotEmptyView: View {
    var body: some View {
        Color.clear
            .aspectRatio(1, contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let side = min(geo.size.width, geo.size.height)
                    ZStack {
                        ItemSlotBed(side: side)
                        ItemSlotFrameImage(rarity: nil, side: side)
                    }
                    .frame(width: geo.size.width, height: geo.size.height)
                }
            }
            .accessibilityHidden(true)
    }
}

// MARK: - Tabs and tags

/// A small forged tab with a few characters on it: +N, x10, 2H.
struct ItemSlotTab: View {
    enum Kind {
        /// +1…+5: iron with a gold rim.
        case level
        /// +6…+10: ember enamel — the tiers where an upgrade can fail.
        case levelHot
        /// A stack count or 2H: plain iron.
        case count

        var asset: String {
            switch self {
            case .level: return "slot-tab-level"
            case .levelHot: return "slot-tab-level-hot"
            case .count: return "slot-tab-count"
            }
        }

        var aspect: CGFloat {
            switch self {
            case .level, .levelHot: return ItemSlotMetrics.tabAspect
            case .count: return ItemSlotMetrics.countTabAspect
            }
        }
    }

    let kind: Kind
    let text: String
    let ink: Color
    var height: CGFloat = ItemSlotLayout.tabHeight
    /// +10: a light runs over the tab.
    var glints: Bool = false
    /// A longer word ("LV 24"): the tab grows past its painted width instead of
    /// shrinking the letters below 16 pt.
    var grows: Bool = false

    var body: some View {
        let width = height * kind.aspect
        Text(text)
            .font(DarkFantasyTheme.itemSlotTab)
            .foregroundStyle(ink)
            .lineLimit(1)
            .minimumScaleFactor(0.75)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
            .padding(.horizontal, height * 0.26)
            .offset(y: -1)
            .fixedSize(horizontal: grows, vertical: false)
            .frame(minWidth: grows ? width : nil)
            .frame(width: grows ? nil : width, height: height)
            .background {
                Image(decorative: kind.asset)
                    .resizable()
                    .interpolation(.high)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.65), radius: 1.5, y: 1)
            }
            .overlay {
                if glints {
                    ItemSlotGlint()
                        .mask { Image(decorative: kind.asset).resizable() }
                }
            }
            .allowsHitTesting(false)
    }
}

/// The light that runs over a +10 tab. Stops when off screen and with Reduce Motion.
private struct ItemSlotGlint: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var phase: CGFloat = -0.8

    var body: some View {
        GeometryReader { geo in
            LinearGradient(
                colors: [.clear, DarkFantasyTheme.forgedGlowCore.opacity(0.85), .clear],
                startPoint: .leading, endPoint: .trailing
            )
            .frame(width: geo.size.width * 0.5)
            .offset(x: phase * geo.size.width)
            .blendMode(.screen)
        }
        .clipped()
        .onAppear {
            guard !reduceMotion else { return }
            withAnimation(.easeInOut(duration: 1.8).repeatForever(autoreverses: true)) {
                phase = 1.3
            }
        }
        .onDisappear { phase = -0.8 }
        .accessibilityHidden(true)
    }
}

/// The gold shield of a worn item, with its E.
struct ItemSlotWornTag: View {
    let width: CGFloat

    var body: some View {
        let height = width / ItemSlotMetrics.wornTagAspect
        Text("E")
            .font(DarkFantasyTheme.itemSlotTab)
            .foregroundStyle(DarkFantasyTheme.itemSlotWornInk)
            .shadow(color: DarkFantasyTheme.forgedInkEngrave.opacity(0.5), radius: 0, y: 1)
            .offset(y: -height * 0.06)
            .frame(width: width, height: height)
            .background {
                Image(decorative: "slot-tag-worn")
                    .resizable()
                    .interpolation(.high)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 1.5, y: 1)
            }
            .allowsHitTesting(false)
    }
}

/// The crimson swallowtail of a sale: "−30%".
struct ItemSlotSaleTag: View {
    let percent: Int
    let width: CGFloat

    var body: some View {
        let height = width / ItemSlotMetrics.saleTagAspect
        Text("−\(percent)%")
            .font(DarkFantasyTheme.itemSlotTab)
            .foregroundStyle(DarkFantasyTheme.itemSlotSaleInk)
            .lineLimit(1)
            .minimumScaleFactor(0.7)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 0, y: 1)
            // the tail's notch takes the left fifth of the tag
            .padding(.leading, width * 0.24)
            .padding(.trailing, width * 0.10)
            .frame(width: width, height: height)
            .background {
                Image(decorative: "slot-tag-sale")
                    .resizable()
                    .interpolation(.high)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 1.5, y: 1)
            }
            .allowsHitTesting(false)
    }
}

// MARK: - Studs, seal, corners

/// A round stud in a slot's corner.
struct ItemSlotMark: View {
    enum Kind: String {
        /// Beats what the hero wears.
        case better
        /// Weaker than what the hero wears.
        case worse
        /// Wrong level or class.
        case locked
        /// Durability is gone.
        case broken
    }

    let kind: Kind
    let size: CGFloat

    var body: some View {
        Image(decorative: "slot-mark-\(kind.rawValue)")
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 1.5, y: 1)
            .allowsHitTesting(false)
    }
}

/// Four gold brackets round a slot: a reward that can be taken.
struct ItemSlotCorners: View {
    let side: CGFloat
    /// A taller box (a frame tile): the corners go to its own corners.
    var height: CGFloat? = nil
    /// Ready to claim: the light round the corners breathes. Stops off screen
    /// and holds still with Reduce Motion.
    var breathes: Bool = false

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var lit = false

    var body: some View {
        let tall = height ?? side
        let short = min(side, tall)
        let size = short * ItemSlotLayout.corner * (height == nil ? 1 : 0.7)
        let out = short * ItemSlotLayout.cornerOut
        let reach = side / 2 + out - size / 2
        let reachY = tall / 2 + out - size / 2
        let glow: Double = breathes ? (lit ? 1.0 : 0.35) : 0.8
        let radius: CGFloat = breathes && lit ? 6 : 3
        ZStack {
            corner("slot-corner-tl", size: size).offset(x: -reach, y: -reachY)
            corner("slot-corner-tr", size: size).offset(x: reach, y: -reachY)
            corner("slot-corner-bl", size: size).offset(x: -reach, y: reachY)
            corner("slot-corner-br", size: size).offset(x: reach, y: reachY)
        }
        .frame(width: side, height: tall)
        .shadow(color: DarkFantasyTheme.itemSlotCornerGlow.opacity(glow), radius: radius)
        .allowsHitTesting(false)
        .onAppear {
            guard breathes, !reduceMotion else { return }
            withAnimation(MotionConstants.breathing) { lit = true }
        }
        .onDisappear { lit = false }
    }

    private func corner(_ name: String, size: CGFloat) -> some View {
        Image(decorative: name)
            .resizable()
            .interpolation(.high)
            .frame(width: size, height: size)
    }
}

// MARK: - Press

/// A slot under the finger: it darkens and sinks a point. No scale.
struct ItemSlotPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.12 : 0)
            .offset(y: configuration.isPressed ? 1 : 0)
            .onChange(of: configuration.isPressed) { _, pressed in
                if pressed { SFXManager.shared.play(.uiTap) }
            }
    }
}
