import SwiftUI

// The bag as a grid (2026-12-31, Art: "чтобы вещи занимали разное количество
// слотов, как в Дьябло"; server flag `bag_grid`).
//
// A thing takes as many cells as it is big, the hero owns rows of six and buys
// the next one for gold. Where a thing stands, how big it is and what a row
// costs is the server's word (`InventoryViewModel.bag`); this file draws it.
//
// A tap opens the thing's card, as in the plain bag. A held finger lifts the
// thing: it follows the finger, the cells under it light green or red, and it
// is dropped where the finger lets go. A thing dropped where it does not fit
// goes back.
//
// The cells stand two points apart, so a crest or a +N tab lies over the
// neighbour's rail: that is the look of this bag (the prototype Art approved),
// and the one place where slots are not `inventoryRowGap` apart.
//
// Frames of the bigger things: Assets.xcassets/BagGrid, cut from the one-cell
// slot frames by `scripts/bag_grid_assets.py`, with `Theme/BagGridMetrics.swift`.

/// The board's sizes for the width it was given.
struct BagGridGeometry {
    let cell: CGFloat
    let gap: CGFloat

    init(width: CGFloat, cols: Int) {
        let share = BagGridMetrics.gap
        cell = width / (CGFloat(max(1, cols)) + CGFloat(max(0, cols - 1)) * share)
        gap = cell * share
    }

    var pitch: CGFloat { cell + gap }

    /// The length of this many cells with the grooves between them.
    func span(_ cells: Int) -> CGFloat {
        CGFloat(cells) * cell + CGFloat(max(0, cells - 1)) * gap
    }

    /// Where the cell with this index begins.
    func origin(_ index: Int) -> CGFloat { CGFloat(index) * pitch }

    /// Width ÷ height of a board this many cells across and down.
    static func aspect(cols: Int, rows: Int) -> CGFloat {
        let share = BagGridMetrics.gap
        let across = CGFloat(max(1, cols)) + CGFloat(max(0, cols - 1)) * share
        let down = CGFloat(max(1, rows)) + CGFloat(max(0, rows - 1)) * share
        return across / down
    }
}

struct BagGridView: View {
    @Bindable var vm: InventoryViewModel
    /// What the hero wears, by slot: a thing's stud says whether it beats it.
    let equipped: [String: Item]
    let wearer: CharacterClass?

    /// The thing a finger holds, and how far it was carried.
    private struct Lift: Equatable {
        let id: String
        var moved: CGSize
    }

    // No animation on the way back: a thing that was dropped well is already
    // in its new cell when the finger lets go, and would be seen sliding past it.
    @GestureState private var lift: Lift? = nil

    private static let feetSide: CGFloat = 60

    var body: some View {
        if let bag = vm.bag {
            let layout = vm.bagLayout
            VStack(spacing: LayoutConstants.spaceSM) {
                if !layout.feet.isEmpty {
                    feetStrip(layout.feet)
                }
                header(bag, taken: layout.board.takenCount)
                board(bag, tiles: layout.tiles)
                nextRow(bag)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .onChange(of: lift?.id) { _, held in
                vm.isBagLifting = held != nil
                if held != nil {
                    HapticManager.medium()
                    SFXManager.shared.play(.uiTap)
                }
            }
            .onDisappear { vm.isBagLifting = false }
        }
    }

    // MARK: - Header

    private func header(_ bag: BagGrid, taken: Int) -> some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            Text("\(taken) of \(bag.cols * bag.rows) cells")
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .monospacedDigit()
                .lineLimit(1)
                .minimumScaleFactor(0.8)
            Spacer(minLength: LayoutConstants.spaceXS)
            Button {
                Task { await vm.sortBag() }
            } label: {
                Text("Sort")
            }
            .buttonStyle(CompactOutlineButtonStyle())
            .disabled(vm.isBagBusy)
            .accessibilityLabel("Sort the bag")
            .accessibilityHint("Packs everything tight. Free.")
        }
    }

    // MARK: - The board

    private func board(_ bag: BagGrid, tiles: [BagTile]) -> some View {
        Color.clear
            .aspectRatio(BagGridGeometry.aspect(cols: bag.cols, rows: bag.rows), contentMode: .fit)
            .overlay {
                GeometryReader { geo in
                    let geometry = BagGridGeometry(width: geo.size.width, cols: bag.cols)
                    ZStack(alignment: .topLeading) {
                        BagCells(cols: bag.cols, rows: bag.rows, geometry: geometry)
                        if let lift, let held = tiles.first(where: { $0.id == lift.id }) {
                            aim(held, moved: lift.moved, bag: bag, tiles: tiles, geometry: geometry)
                        }
                        ForEach(tiles) { tile in
                            tileView(tile, bag: bag, tiles: tiles, geometry: geometry)
                        }
                    }
                    .frame(width: geo.size.width, height: geo.size.height, alignment: .topLeading)
                }
            }
    }

    private func tileView(_ tile: BagTile, bag: BagGrid, tiles: [BagTile], geometry: BagGridGeometry) -> some View {
        let isHeld = lift?.id == tile.id
        let moved = isHeld ? (lift?.moved ?? .zero) : .zero
        return BagItemTile(
            item: tile.item,
            w: tile.w,
            h: tile.h,
            geometry: geometry,
            context: .inventory(
                equippedItem: InventoryViewModel.rival(of: tile.item, in: equipped),
                canEquip: vm.canEquip(tile.item),
                wearer: wearer
            )
        )
        .frame(width: geometry.span(tile.w), height: geometry.span(tile.h))
        .contentShape(Rectangle())
        // Held: lit and lifted off the board by its shadow. No scale.
        .brightness(isHeld ? 0.08 : 0)
        .shadow(color: DarkFantasyTheme.goldGlow.opacity(isHeld ? 0.5 : 0), radius: isHeld ? 6 : 0)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(isHeld ? 0.8 : 0), radius: isHeld ? 8 : 0, y: isHeld ? 6 : 0)
        // where a sale's coins fly from
        .flightAnchor(FlightAnchors.inventoryCell(tile.item.id))
        .offset(x: geometry.origin(tile.x) + moved.width, y: geometry.origin(tile.y) + moved.height)
        // A lower row's crest lies over the row above it; the held thing over all.
        .zIndex(isHeld ? 1000 : Double(tile.y))
        // Sort, a new row, junk sold: things slide to their new cells. A drop does not.
        .animation(.easeInOut(duration: MotionConstants.normal), value: vm.bagShuffles)
        .onTapGesture {
            SFXManager.shared.play(.uiTap)
            vm.selectItem(tile.item)
        }
        .gesture(liftGesture(tile, bag: bag, tiles: tiles, geometry: geometry))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(Text(label(for: tile)))
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { vm.selectItem(tile.item) }
    }

    private func label(for tile: BagTile) -> String {
        let size = tile.w * tile.h == 1 ? "one cell" : "\(tile.w) by \(tile.h) cells"
        return "\(tile.item.displayName), \(tile.item.rarity.rawValue), \(size), row \(tile.y + 1), column \(tile.x + 1)"
    }

    // MARK: - Lifting and dropping

    /// The cell the thing's top-left corner is over, kept inside the bag.
    private func target(of tile: BagTile, moved: CGSize, bag: BagGrid, geometry: BagGridGeometry) -> (x: Int, y: Int) {
        let x = Int(((geometry.origin(tile.x) + moved.width) / geometry.pitch).rounded())
        let y = Int(((geometry.origin(tile.y) + moved.height) / geometry.pitch).rounded())
        return (min(max(0, x), max(0, bag.cols - tile.w)), min(max(0, y), max(0, bag.rows - tile.h)))
    }

    private func liftGesture(_ tile: BagTile, bag: BagGrid, tiles: [BagTile], geometry: BagGridGeometry) -> some Gesture {
        LongPressGesture(minimumDuration: 0.2)
            .sequenced(before: DragGesture(minimumDistance: 0, coordinateSpace: .global))
            .updating($lift) { value, state, _ in
                if case .second(true, let drag) = value {
                    state = Lift(id: tile.id, moved: drag?.translation ?? .zero)
                }
            }
            .onEnded { value in
                guard case .second(true, let drag?) = value else { return }
                let cell = target(of: tile, moved: drag.translation, bag: bag, geometry: geometry)
                guard cell.x != tile.x || cell.y != tile.y else { return }
                guard vm.bagFits(tile, x: cell.x, y: cell.y, among: tiles) else {
                    HapticManager.error()
                    SFXManager.shared.play(.uiError)
                    return
                }
                vm.dropInBag(tile, x: cell.x, y: cell.y)
            }
    }

    /// The cells under the held thing: green where it may stand, red where not.
    private func aim(_ tile: BagTile, moved: CGSize, bag: BagGrid, tiles: [BagTile], geometry: BagGridGeometry) -> some View {
        let cell = target(of: tile, moved: moved, bag: bag, geometry: geometry)
        let fits = vm.bagFits(tile, x: cell.x, y: cell.y, among: tiles)
        let ink = fits ? DarkFantasyTheme.success : DarkFantasyTheme.danger
        return RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
            .fill(ink.opacity(0.26))
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.radiusSM)
                    .stroke(ink.opacity(0.9), lineWidth: 2)
            )
            .frame(width: geometry.span(tile.w), height: geometry.span(tile.h))
            .offset(x: geometry.origin(cell.x), y: geometry.origin(cell.y))
            .zIndex(900)
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }

    // MARK: - At the hero's feet

    /// Things that found no room. Gear asks what to do with it; a potion is used as ever.
    private func feetStrip(_ feet: [Item]) -> some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
            Text("At your feet: no room in the bag")
                .font(DarkFantasyTheme.itemCardLabel)
                .foregroundStyle(DarkFantasyTheme.textDanger)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: LayoutConstants.spaceMS) {
                    ForEach(feet) { item in
                        ItemCardView(
                            item: item,
                            context: .inventory(
                                equippedItem: InventoryViewModel.rival(of: item, in: equipped),
                                canEquip: vm.canEquip(item),
                                wearer: wearer
                            )
                        ) {
                            if item.itemType == .consumable {
                                vm.selectItem(item)
                            } else {
                                vm.openNoRoom(item)
                            }
                        }
                        .frame(width: Self.feetSide, height: Self.feetSide)
                    }
                }
                // crests, studs and tabs hang past a slot
                .padding(.vertical, LayoutConstants.spaceSM)
                .padding(.horizontal, LayoutConstants.spaceSM)
            }
        }
        .padding(LayoutConstants.spaceMS)
        .frame(maxWidth: .infinity, alignment: .leading)
        .forgedWell(tint: DarkFantasyTheme.danger)
    }

    // MARK: - The next row

    /// The row that can be bought: dim cells under the board with its price on them.
    @ViewBuilder
    private func nextRow(_ bag: BagGrid) -> some View {
        if let price = bag.nextRowPrice {
            Color.clear
                .aspectRatio(BagGridGeometry.aspect(cols: bag.cols, rows: 1), contentMode: .fit)
                .overlay {
                    GeometryReader { geo in
                        BagCells(cols: bag.cols, rows: 1, geometry: BagGridGeometry(width: geo.size.width, cols: bag.cols), dim: 0.4)
                    }
                }
                .overlay {
                    Button {
                        Task { await vm.buyBagRow() }
                    } label: {
                        if vm.isBagBusy {
                            ForgedCogLoader(height: 20).tint(DarkFantasyTheme.textOnGold)
                        } else {
                            PlatePrice(word: "New Row", amount: price)
                        }
                    }
                    .buttonStyle(CompactPrimaryButtonStyle())
                    .disabled(vm.isBagBusy)
                    // where the price flies to from the wallet
                    .flightAnchor(FlightAnchors.inventoryExpand)
                    .accessibilityLabel("Buy a new row of \(bag.cols) cells for \(price) gold")
                }
        }
    }
}

// MARK: - Empty cells

/// The board under the things: a leather bed in a dark groove for every cell.
struct BagCells: View {
    let cols: Int
    let rows: Int
    let geometry: BagGridGeometry
    /// A row that is not the hero's yet is darker: how much of the leather's light is taken away.
    var dim: Double = 0

    var body: some View {
        ZStack(alignment: .topLeading) {
            ForEach(0..<(cols * rows), id: \.self) { index in
                cell
                    .offset(x: geometry.origin(index % max(1, cols)), y: geometry.origin(index / max(1, cols)))
            }
        }
        .frame(width: geometry.span(cols), height: geometry.span(rows), alignment: .topLeading)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var cell: some View {
        ZStack {
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .fill(DarkFantasyTheme.bgAbyss)
            Image(decorative: "slot-bed")
                .resizable()
                .interpolation(.medium)
                .padding(geometry.cell * 0.035)
                // The leather is dark already (about a sixth of white): it is let
                // through the groove's black, not darkened by an amount.
                .opacity(0.78 - dim)
        }
        .frame(width: geometry.cell, height: geometry.cell)
    }
}

// MARK: - A thing on the board

/// One thing of the bag at its size. One cell: the slot every other screen
/// draws. Bigger: the same pieces round a longer frame.
struct BagItemTile: View {
    let item: Item
    let w: Int
    let h: Int
    let geometry: BagGridGeometry
    let context: ItemCardContext

    var body: some View {
        let card = ItemCardView(item: item, context: context, onTap: {})
        Group {
            if w == 1 && h == 1 {
                card
            } else {
                big(card.tileState)
            }
        }
        // The board takes the touches: a tap, and a held finger that lifts the thing.
        .allowsHitTesting(false)
    }

    private var width: CGFloat { geometry.span(w) }
    private var height: CGFloat { geometry.span(h) }
    /// How thick a frame's rail is: the same on a tile of any size.
    private var rim: CGFloat { geometry.cell * (1 - ItemSlotMetrics.opening) / 2 }

    private func big(_ state: ItemCardView.TileState) -> some View {
        let cell = geometry.cell
        let openWidth = width - rim * 2
        let openHeight = height - rim * 2
        // the bed is a little larger than the opening, so no gap shows under the lip
        let under = cell * ItemSlotMetrics.opening * (ItemSlotLayout.bedScale - 1)
        let tint = DarkFantasyTheme.rarityColor(for: item.rarity)
        return ZStack {
            Image(decorative: "slot-bed")
                .resizable()
                .interpolation(.high)
                .frame(width: openWidth + under, height: openHeight + under)
            Ellipse()
                .fill(EllipticalGradient(
                    colors: [tint.opacity(ItemSlotLayout.glow(item.rarity)), tint.opacity(0)],
                    center: .center, startRadiusFraction: 0, endRadiusFraction: 0.5
                ))
                .frame(width: openWidth * 1.12, height: openHeight * 1.12)
            rimArt
            art(state)
            if state.looksLocked {
                RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                    .fill(DarkFantasyTheme.itemSlotVeil.opacity(0.22))
                    .frame(width: openWidth, height: openHeight)
            }
            if state.isBroken {
                Image(decorative: "slot-crack")
                    .resizable()
                    .scaledToFit()
                    .frame(width: cell * 0.66, height: cell * 0.66)
                    .opacity(0.9)
            }
            if let fraction = state.durability {
                durabilityBar(fraction, openWidth: openWidth, openHeight: openHeight, lifted: state.level != nil)
            }
            marks(state)
        }
        .frame(width: width, height: height)
    }

    /// The painted frame for this rarity and size. Its body is exactly the tile; crests hang past it.
    @ViewBuilder
    private var rimArt: some View {
        let key = "\(item.rarity.rawValue)-\(w)x\(h)"
        if let metrics = BagGridMetrics.frames[key] {
            let cell = geometry.cell
            Image(decorative: "bag-frame-\(key)")
                .resizable()
                .interpolation(.high)
                .frame(width: metrics.width * cell, height: metrics.height * cell)
                // the image's centre, measured from the tile's centre
                .offset(x: (metrics.width / 2 - metrics.x) * cell - width / 2,
                        y: (metrics.height / 2 - metrics.y) * cell - height / 2)
        }
    }

    /// The thing's picture. A long thing (a sword is painted from corner to
    /// corner) stands upright in a column one cell wide and lies along the
    /// diagonal of a wider tile, so it fills the tile it takes.
    private func art(_ state: ItemCardView.TileState) -> some View {
        let cell = geometry.cell
        let boxWidth = max(1, width - cell * 0.26)
        let boxHeight = max(1, height - cell * 0.26)
        let lie = h > w ? item.resolvedImageKey.flatMap { BagGridMetrics.lies[$0] } : nil
        let wanted: CGFloat = w == 1 ? 0 : atan2(boxWidth, boxHeight) * 180 / .pi
        let turn: CGFloat = lie.map { wanted - $0.lean } ?? 0
        let turned = lie != nil
        // The picture's box before it is turned: as long as the tile lets the thing be.
        let side: CGFloat = {
            guard let lie else { return 0 }
            let reach = w == 1 ? boxHeight : hypot(boxWidth, boxHeight) * 0.92
            let length = min(reach, min(boxWidth, boxHeight) * lie.long)
            let radians = lie.lean * .pi / 180
            return length * max(abs(sin(radians)), abs(cos(radians)))
        }()
        return ItemImageView(
            imageKey: item.resolvedImageKey,
            imageUrl: item.imageUrl,
            systemIcon: item.consumableIcon,
            systemIconColor: item.consumableIconColor,
            placeholderIcon: item.itemType.icon
        )
        .autoLoad()
        .frame(width: turned ? side : boxWidth, height: turned ? side : boxHeight)
        .rotationEffect(.degrees(Double(turn)))
        .saturation(state.isBroken ? 0 : (state.looksLocked ? 0.5 : 1))
        .brightness(state.isBroken ? -0.22 : (state.looksLocked ? -0.25 : 0))
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 1.5, y: 2)
        .frame(width: width, height: height)
        .clipped()
    }

    private func durabilityBar(_ fraction: Double, openWidth: CGFloat, openHeight: CGFloat, lifted: Bool) -> some View {
        let cell = geometry.cell
        let barWidth = openWidth - cell * 0.07
        let barHeight = max(4, cell * 0.058)
        var centreY = openHeight / 2 - cell * 0.025 - barHeight / 2
        if lifted {
            // a +N tab hangs on the lower rail: the bar stays clear of it
            let tabTop = height / 2 + cell * ItemSlotLayout.levelDrop - ItemSlotLayout.tabHeight
            centreY = min(centreY, tabTop - 2 - barHeight / 2)
        }
        let clamped = CGFloat(max(0, min(1, fraction)))
        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .fill(DarkFantasyTheme.itemSlotBarBed)
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .fill(DarkFantasyTheme.durabilityColor(fraction: fraction))
                .frame(width: max(barHeight, barWidth * clamped))
        }
        .frame(width: barWidth, height: barHeight)
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .stroke(DarkFantasyTheme.bgAbyss, lineWidth: 1)
        )
        .offset(y: centreY)
    }

    /// Studs and tabs, where a square slot hangs them: sized by a cell, set at the tile's own corners.
    @ViewBuilder
    private func marks(_ state: ItemCardView.TileState) -> some View {
        let cell = geometry.cell
        let stud = cell * ItemSlotLayout.mark
        let reachX = width / 2 + cell * ItemSlotLayout.markOut - stud / 2
        let reachY = height / 2 + cell * ItemSlotLayout.markOut - stud / 2

        // top-left: locked / better / worse, else 2H
        if let mark = state.cornerMark {
            ItemSlotMark(kind: mark, size: stud)
                .offset(x: -reachX, y: -reachY)
        } else if item.isTwoHanded == true {
            let tabHeight = ItemSlotLayout.smallTabHeight
            let tabWidth = tabHeight * ItemSlotMetrics.countTabAspect
            ItemSlotTab(kind: .count, text: "2H", ink: DarkFantasyTheme.itemSlotTwoHandInk, height: tabHeight)
                .offset(x: -width / 2 - cell * 0.03 + tabWidth / 2, y: -height / 2 - cell * 0.03 + tabHeight / 2)
        }

        // top-right: broken
        if state.isBroken {
            ItemSlotMark(kind: .broken, size: stud)
                .offset(x: reachX, y: -reachY)
        }

        // bottom: +N in the middle
        if let level = state.level {
            ItemSlotTab(
                kind: level >= 6 ? .levelHot : .level,
                text: "+\(level)",
                ink: level >= 6 ? DarkFantasyTheme.itemSlotLevelInkHot : DarkFantasyTheme.itemSlotLevelInk,
                glints: level >= 10
            )
            .offset(y: height / 2 + cell * ItemSlotLayout.levelDrop - ItemSlotLayout.tabHeight / 2)
        }
    }
}
