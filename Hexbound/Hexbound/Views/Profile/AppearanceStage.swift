import SwiftUI

// The pieces of the Appearance screen (2026-12-23, Art: "the hero is the main
// thing here, not a small avatar on the left"; canvas "Appearance, герой в центре").
//
// LOOKS, FRAMES and HALLS share one stage: the hero across the whole width in his
// room, his name under him, one strip of painted slots and one button. A tap in the
// strip or a swipe over the hero tries the next thing on.

// MARK: - What the strip and the button show

/// One thing to try on: a look, a frame or a hall.
struct AppearanceItem: Identifiable {
    enum Art {
        case look(AppearanceSkin)
        case frame(PortraitFrameArt)
        /// A hall's key; nil = the class's own room.
        case hall(String?)
        /// A dice nest's key.
        case nest(String)
    }

    /// Unique inside its tab.
    let id: String
    let name: String
    let art: Art
    /// The slot's frame and the light. Frames and halls have no rarity on the
    /// server: theirs is read off what they cost.
    let rarity: ItemRarity
    /// The word on the tag over the name: "EPIC", "SHOP", "ARENA TROPHY".
    let tag: String
    let offer: AppearanceOffer
}

/// What it takes to wear the thing on the stage.
enum AppearanceOffer: Equatable {
    case worn
    case owned
    case gold(Int)
    case gems(Int)
    /// Real money: the App Store's price; nil until StoreKit answers.
    case money(String?)
    /// Earned, not bought: how, short enough for the button.
    case locked(String)
    /// Kept by a boss: whom to kill.
    case hunt(String)

    var isLocked: Bool {
        switch self {
        case .locked, .hunt: true
        case .worn, .owned, .gold, .gems, .money: false
        }
    }

    var spokenText: String {
        switch self {
        case .worn: "equipped"
        case .owned: "owned"
        case .gold(let price): tr("\(price) gold", "\(price) золота")
        case .gems(let price): tr("\(price) gems", "\(price) камней")
        case .money(let price): price ?? tr("for sale", "в продаже")
        case .locked(let how): how
        case .hunt(let boss): tr("drops from \(boss)", "падает с: \(boss)")
        }
    }
}

extension ItemRarity {
    /// The slot a priced cosmetic sits in: the skins' price ladder
    /// (2,500 gold · 8,000 gold · 400 gems · 800 gems).
    static func forPrice(_ price: Int, gems: Bool) -> ItemRarity {
        if gems { return price >= 500 ? .legendary : .epic }
        return price >= 5000 ? .rare : .uncommon
    }
}

// MARK: - Room

/// The hero's room behind the whole screen, sinking into the dark under him.
struct AppearanceRoom: View {
    let characterClass: CharacterClass
    let hall: String?
    /// The look's light on the wall; nil on HALLS, where the room itself is judged.
    let light: Color?

    var body: some View {
        GeometryReader { geo in
            let height = min(geo.size.height, geo.size.width * LayoutConstants.appearanceRoomAspect)
            ZStack(alignment: .top) {
                DarkFantasyTheme.bgPrimary
                HeroClassScene(
                    characterClass: characterClass,
                    size: CGSize(width: geo.size.width, height: height),
                    hall: hall
                )
                .id(hall ?? "class")
                .transition(.opacity)

                if let light {
                    RadialGradient(
                        colors: [light.opacity(0.32), light.opacity(0)],
                        center: UnitPoint(x: 0.5, y: 0.41),
                        startRadius: 0,
                        endRadius: geo.size.width * 0.65
                    )
                }

                // The header and the tabs read over the ceiling.
                LinearGradient(
                    stops: [
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0.88), location: 0),
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0.55), location: 0.55),
                        .init(color: DarkFantasyTheme.bgPrimary.opacity(0), location: 1),
                    ],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: geo.size.height * 0.22)

                LinearGradient(
                    colors: [DarkFantasyTheme.bgPrimary.opacity(0), DarkFantasyTheme.bgPrimary],
                    startPoint: .top, endPoint: .bottom
                )
                .frame(height: height * 0.35)
                .frame(height: height, alignment: .bottom)
            }
            .animation(.easeInOut(duration: MotionConstants.fast), value: hall)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

// MARK: - Hero

/// The hero on the stage: bare and as wide as the screen, or whole in the frame
/// tried on. He stands on the bottom of the space he is given.
struct AppearanceHero: View {
    let skin: AppearanceSkin?
    let characterClass: CharacterClass
    /// The room in the frame's window; nil = the class's own.
    let hall: String?
    /// The frame tried on; nil = no frame (LOOKS and HALLS).
    let frame: PortraitFrameArt?
    /// The name plate lies over the bare hero's chest; a frame stands above it.
    let plateHeight: CGFloat
    /// Which side the next look comes in from: 1 = right, -1 = left.
    let direction: CGFloat

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .bottom) {
                if let frame {
                    let room = max(0, geo.size.height - plateHeight - LayoutConstants.spaceSM)
                    let width = min(geo.size.width * LayoutConstants.appearanceFrameShare, room / frame.aspect)
                    PortraitFrameThumb(art: frame, width: width) {
                        AvatarImageView(
                            skinKey: skin?.skinKey,
                            characterClass: characterClass,
                            size: width,
                            standsInFrame: true
                        )
                        .id(skin?.skinKey)
                        .background(HeroClassScene(
                            characterClass: characterClass,
                            size: CGSize(width: width * frame.window.width,
                                         height: width * frame.aspect * frame.window.height),
                            hall: hall
                        ))
                    }
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 18, y: 12)
                    .padding(.bottom, plateHeight + LayoutConstants.spaceSM)
                    .id(frame.key)
                    .transition(entrance)
                } else if let skin {
                    let side = min(geo.size.width * LayoutConstants.appearanceHeroScale, geo.size.height)
                    CachedAssetImage(
                        key: skin.resolvedImageKey,
                        url: skin.imageUrl,
                        systemIcon: "person.fill",
                        usesLargePortrait: true
                    )
                    .frame(width: side, height: side)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 18, y: 8)
                    .id(skin.skinKey)
                    .transition(entrance)
                }
            }
            .frame(width: geo.size.width, height: geo.size.height, alignment: .bottom)
            .animation(MotionConstants.snappy, value: skin?.skinKey)
            .animation(MotionConstants.snappy, value: frame?.key)
        }
    }

    private var entrance: AnyTransition {
        guard !reduceMotion else { return .opacity }
        return .asymmetric(
            insertion: .offset(x: LayoutConstants.appearanceSlide * direction).combined(with: .opacity),
            removal: .opacity
        )
    }
}

// MARK: - Strip

/// Everything there is to try on, in one row of painted slots.
struct AppearanceStrip: View {
    let items: [AppearanceItem]
    let selectedID: String?
    let characterClass: CharacterClass
    let onPick: (AppearanceItem) -> Void

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(spacing: LayoutConstants.inventoryRowGap) {
                    ForEach(items) { item in
                        slot(item)
                            .id(item.id)
                    }
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
            }
            // Crests and the chosen slot's light reach past the row.
            .scrollClipDisabled()
            .frame(height: LayoutConstants.appearanceSlot)
            .onAppear { center(selectedID, proxy) }
            .onChange(of: items.map(\.id)) { _, _ in center(selectedID, proxy) }
            .onChange(of: selectedID) { _, id in
                withAnimation(reduceMotion ? nil : MotionConstants.smooth) { center(id, proxy) }
            }
        }
    }

    private func center(_ id: String?, _ proxy: ScrollViewProxy) {
        guard let id else { return }
        proxy.scrollTo(id, anchor: .center)
    }

    private func slot(_ item: AppearanceItem) -> some View {
        let isSelected = item.id == selectedID
        return Button {
            onPick(item)
        } label: {
            AppearanceSlot(item: item, characterClass: characterClass, side: LayoutConstants.appearanceSlot)
                // One silhouette: else the frame throws its light inside, over the picture.
                .compositingGroup()
                .dualShadow(
                    glowColor: isSelected ? DarkFantasyTheme.goldBright.opacity(0.85) : .clear,
                    glowRadius: 10,
                    depth: .panel
                )
        }
        .buttonStyle(ItemSlotPressStyle())
        .accessibilityLabel("\(item.name), \(item.offer.spokenText)")
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

/// A look, a frame or a hall on a painted item slot: the frame of its rarity over
/// the lit bed, the gold shield while worn, the price on the shelf, a padlock on
/// what has to be earned.
private struct AppearanceSlot: View {
    let item: AppearanceItem
    let characterClass: CharacterClass
    let side: CGFloat

    var body: some View {
        let opening = side * ItemSlotMetrics.opening
        let shelf = side * ItemSlotLayout.shelfLine
        let shelfY = opening / 2 + side * 0.01 - shelf / 2

        ZStack {
            ItemSlotBed(
                side: side,
                glow: DarkFantasyTheme.rarityColor(for: item.rarity),
                glowOpacity: ItemSlotLayout.glow(item.rarity)
            )
            art(opening)
                .frame(width: opening, height: opening)
                .clipped()
                .opacity(item.offer.isLocked ? 0.6 : 1)

            if hasPrice {
                Image(decorative: "slot-shelf")
                    .resizable(capInsets: EdgeInsets(top: 6, leading: 8, bottom: 4, trailing: 8), resizingMode: .stretch)
                    .frame(width: opening + side * 0.04, height: shelf)
                    .offset(y: shelfY)
                price
                    .frame(width: opening, height: shelf)
                    .offset(y: shelfY)
            }

            ItemSlotFrameImage(rarity: item.rarity, side: side)

            if item.offer == .worn {
                ItemSlotWornTag(width: side * ItemSlotLayout.wornWidth)
                    .frame(width: side, height: side, alignment: .topLeading)
                    .offset(x: -side * ItemSlotLayout.wornOutX, y: -side * ItemSlotLayout.wornOutY)
            }
            if item.offer.isLocked {
                ItemSlotMark(kind: .locked, size: side * ItemSlotLayout.mark)
                    .frame(width: side, height: side, alignment: .topTrailing)
                    .offset(x: side * ItemSlotLayout.markOut, y: -side * ItemSlotLayout.markOut)
            }
        }
        .frame(width: side, height: side)
    }

    @ViewBuilder
    private func art(_ opening: CGFloat) -> some View {
        switch item.art {
        case .look(let skin):
            CachedAssetImage(key: skin.resolvedImageKey, url: skin.imageUrl, systemIcon: "person.fill")
        case .frame(let frame):
            Image(decorative: frame.imageName)
                .resizable()
                .interpolation(.high)
                .scaledToFit()
                .padding(LayoutConstants.spaceXS)
        case .hall(let key):
            HeroClassScene(
                characterClass: characterClass,
                size: CGSize(width: opening, height: opening * LayoutConstants.appearanceRoomAspect),
                hall: key
            )
        case .nest(let key):
            DiceNestImage(key: key, side: opening * 0.9)
        }
    }

    private var hasPrice: Bool {
        switch item.offer {
        case .gold, .gems, .money: true
        case .worn, .owned, .locked, .hunt: false
        }
    }

    @ViewBuilder
    private var price: some View {
        switch item.offer {
        case .gold(let price):
            CurrencyDisplay(gold: price, size: .mini, currencyType: .gold, animated: false)
        case .gems(let price):
            CurrencyDisplay(gold: 0, gems: price, size: .mini, currencyType: .gems, animated: false)
        case .money(let price):
            Text(price ?? tr("Buy", "Купить"))
                .font(DarkFantasyTheme.numeral)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
        case .worn, .owned, .locked, .hunt:
            EmptyView()
        }
    }
}
