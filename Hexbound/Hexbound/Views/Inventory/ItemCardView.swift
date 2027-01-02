import SwiftUI

// MARK: - Item Card Context

/// Defines what additional overlays/behavior ItemCardView shows per screen.
enum ItemCardContext {
    /// Inventory grid — comparison arrows, equipped badge, quantity, durability.
    /// BUG-63: `canEquip` mirrors server equip validation (level + class).
    /// When `false`, the card is dimmed + outlined in danger-red and a small
    /// lock indicator replaces the comparison delta arrow, so players can see
    /// "can't wear this yet" at a glance without opening the detail sheet.
    /// Swift enums can't have default values on associated properties, so
    /// all callers must pass `canEquip:` explicitly — pass `true` when the
    /// caller has no character context (e.g. preview, catalog).
    /// `wearer`: whose better and worse it is, a warlock's orb is no gain for a warrior.
    case inventory(equippedItem: Item?, canEquip: Bool, wearer: CharacterClass? = nil)
    /// Shop grid — price bar at bottom, affordability/level dimming, buying spinner
    /// originalPrice + discountPct are optional (nil = no sale)
    case shop(price: Int, isGem: Bool, canAfford: Bool, meetsLevel: Bool, isBuying: Bool, originalPrice: Int? = nil, discountPct: Int? = nil)
    /// Hero equipment grid — empty slot placeholder, broken indicator.
    /// `goal`: what the shop has for the empty slot, on its shelf.
    case equipment(slotAsset: String?, goal: SlotGoal? = nil)
    /// Loot reveal in battle result — minimal (no functional overlays)
    case loot
    /// Preview in detail sheets — minimal, no button wrapping
    case preview
    /// Special offer reward tile — text label strip at bottom (e.g. "×500", "FREE").
    /// Non-interactive (wrap call-site in `.allowsHitTesting(false)`).
    case offerReward(label: String)
    /// Battle Pass reward node — unified rendering with claim/locked/claimed states.
    /// Uses the same item cell as shop/inventory for visual consistency.
    case battlePass(state: BPRewardState, track: String)
}

// MARK: - Unified Item Card View

/// **Single source of truth** for item cell rendering across the entire game.
///
/// Since 2026-12-18 a cell is a painted slot (`ItemSlotFrame.swift`): a forged
/// frame per rarity over a leather bed, the item lying over the frame's lip, and
/// painted state pieces — the gold shield of a worn item, studs for better /
/// worse / locked / broken, the +N tab, the count tab, the price shelf, the sale
/// tag, the claimed seal. Durability is a bar along the bottom of the opening.
///
/// Usage:
/// ```
/// ItemCardView(item: myItem, context: .inventory(equippedItem: equipped, canEquip: true, wearer: .warrior)) { handleTap() }
/// ItemCardView(shopItem: shopItem, context: .shop(...)) { handleBuy() }
/// ItemCardView(rarity: .epic, imageKey: "sword-01", fallbackIcon: "shippingbox", context: .loot) { }
/// ```
struct ItemCardView: View {

    // MARK: - Core visual data (always required)

    let rarity: ItemRarity
    let imageKey: String?
    let imageUrl: String?
    let fallbackIcon: String
    var systemIcon: String? = nil
    var systemIconColor: Color? = nil

    // MARK: - Optional item metadata

    var upgradeLevel: Int? = nil
    var quantity: Int? = nil
    var durability: Int? = nil
    var maxDurability: Int? = nil
    var stats: [String: Int] = [:]
    var isEquipped: Bool = false
    var isBroken: Bool = false
    var itemType: ItemType? = nil
    var isTwoHanded: Bool = false
    /// The caller knows this item beats what the hero wears (the shop does) —
    /// the slot draws the green stud. Set with `.betterMark(_:)`.
    var showsBetterMark: Bool = false
    /// The level the hero needs to wear it (the shop, when the hero is below it):
    /// "LV 24" on an iron tab across the dimmed art. Set with `.needsLevel(_:)`.
    var neededLevel: Int? = nil
    /// A piece of a Brood set: the slot is lit in its rank's colour and carries its sign.
    var setRank: SetRank? = nil

    // MARK: - Context & action

    let context: ItemCardContext
    let onTap: () -> Void

    // MARK: - Convenience initializers

    /// Initialize from an `Item` model (inventory, equipment, loot)
    init(item: Item, context: ItemCardContext, onTap: @escaping () -> Void) {
        self.rarity = item.rarity
        self.imageKey = item.resolvedImageKey
        self.imageUrl = item.imageUrl
        self.fallbackIcon = item.itemType.icon
        self.systemIcon = item.consumableIcon
        self.systemIconColor = item.consumableIconColor
        self.upgradeLevel = item.upgradeLevel
        self.quantity = item.quantity
        self.durability = item.durability
        self.maxDurability = item.maxDurability
        self.stats = item.effectiveStats
        self.isEquipped = item.isEquipped == true
        self.isBroken = (item.durability ?? 1) <= 0
        self.itemType = item.itemType
        self.isTwoHanded = item.isTwoHanded == true
        self.setRank = SetRank(catalogId: item.catalogId)
        self.context = context
        self.onTap = onTap
    }

    /// Initialize from a `ShopItem` model
    init(shopItem: ShopItem, context: ItemCardContext, onTap: @escaping () -> Void) {
        self.rarity = shopItem.rarity
        self.imageKey = shopItem.resolvedImageKey
        self.imageUrl = shopItem.imageUrl
        self.fallbackIcon = shopItem.typeIcon
        self.systemIcon = shopItem.consumableIcon
        self.systemIconColor = shopItem.consumableIconColor
        self.isTwoHanded = shopItem.isTwoHanded == true
        self.context = context
        self.onTap = onTap
    }

    /// Initialize from a `LootPreview` model
    init(loot: LootPreview, context: ItemCardContext = .preview, onTap: @escaping () -> Void) {
        self.rarity = loot.rarity
        // resolvedImageKey: uses specific imageKey if present, falls back to type-based asset
        self.imageKey = loot.resolvedImageKey
        self.imageUrl = loot.imageUrl
        self.fallbackIcon = loot.icon
        self.context = context
        self.onTap = onTap
    }

    /// Initialize from a `BPReward` model (battle pass track)
    init(bpReward: BPReward, state: BPRewardState, onTap: @escaping () -> Void) {
        self.rarity = bpReward.rewardRarity
        self.imageKey = bpReward.assetIcon
        self.imageUrl = nil
        self.fallbackIcon = bpReward.icon
        self.quantity = bpReward.amount > 1 ? bpReward.amount : nil
        self.context = .battlePass(state: state, track: bpReward.track)
        self.onTap = onTap
    }

    /// Initialize from raw visual data (for LootItemDisplay, generic use)
    init(
        rarity: ItemRarity,
        imageKey: String?,
        imageUrl: String?,
        fallbackIcon: String,
        systemIcon: String? = nil,
        systemIconColor: Color? = nil,
        upgradeLevel: Int? = nil,
        context: ItemCardContext = .loot,
        onTap: @escaping () -> Void
    ) {
        self.rarity = rarity
        self.imageKey = imageKey
        self.imageUrl = imageUrl
        self.fallbackIcon = fallbackIcon
        self.systemIcon = systemIcon
        self.systemIconColor = systemIconColor
        self.upgradeLevel = upgradeLevel
        self.context = context
        self.onTap = onTap
    }

    // MARK: - Computed properties

    private var rarityColor: Color {
        DarkFantasyTheme.rarityColor(for: rarity)
    }

    private var hasDurability: Bool {
        maxDurability != nil && (maxDurability ?? 0) > 0
    }

    private var durabilityFraction: Double {
        guard let max = maxDurability, max > 0 else { return 1.0 }
        return Double(durability ?? 0) / Double(max)
    }

    /// Better or worse than the worn one for whoever wears it (inventory context only)
    private var comparisonDelta: Double? {
        guard case .inventory(let equippedItem, _, let wearer) = context,
              !isEquipped,
              itemType != .consumable,
              let equipped = equippedItem else { return nil }
        let diff = GearWorth.power(stats, for: wearer) - equipped.power(for: wearer)
        return abs(diff) > 0.01 ? diff : nil
    }

    /// BUG-63: inventory-specific — can the player equip this item right now?
    /// Mirrors server validation; used by the cell modifier to dim + red-outline
    /// cards for items the player can't yet wear (wrong level / wrong class).
    /// Always `true` for non-inventory contexts so shop / equipment / loot tiles
    /// are unaffected.
    private var inventoryCanEquip: Bool {
        if case .inventory(_, let canEquip, _) = context {
            return canEquip
        }
        return true
    }

    /// Whether this is an empty equipment slot
    private var isEmptySlot: Bool {
        if case .equipment = context, imageKey == nil, imageUrl == nil, systemIcon == nil {
            return true
        }
        return false
    }

    /// Shop-specific: whether item is affordable & meets level
    private var shopCanInteract: Bool {
        if case .shop(_, _, let canAfford, let meetsLevel, _, _, _) = context {
            return canAfford && meetsLevel
        }
        return true
    }

    /// Shop-specific: currently buying
    private var shopIsBuying: Bool {
        if case .shop(_, _, _, _, let isBuying, _, _) = context {
            return isBuying
        }
        return false
    }

    /// Battle Pass specific: current reward state
    private var bpState: BPRewardState? {
        if case .battlePass(let state, _) = context {
            return state
        }
        return nil
    }

    /// Battle Pass specific: is locked
    private var bpIsLocked: Bool {
        bpState == .locked
    }

    /// Battle Pass specific: is claimed
    private var bpIsClaimed: Bool {
        bpState == .claimed
    }

    // MARK: - Slot state

    /// The doll and a profile's equipment grid: everything there is worn, so the
    /// gold shield would only repeat itself.
    private var isDollSlot: Bool {
        if case .equipment = context { return true }
        return false
    }

    private var showsWornTag: Bool {
        isEquipped && !isDollSlot && !isEmptySlot
    }

    /// Wrong level or class, or a shop item out of reach: red veil, dim art.
    private var looksLocked: Bool {
        if isEmptySlot { return false }
        return !inventoryCanEquip || !shopCanInteract
    }

    private var dimsArt: Bool {
        looksLocked || bpIsLocked || bpIsClaimed
    }

    /// 0…1 while the item is worn down but not broken; `nil` hides the bar.
    private var shownDurability: Double? {
        guard hasDurability, !isEmptySlot, !isBroken else { return nil }
        let fraction = durabilityFraction
        return fraction < 1.0 ? max(0, fraction) : nil
    }

    /// The stud in the top-left corner.
    private var cornerMark: ItemSlotMark.Kind? {
        if isEmptySlot { return nil }
        switch context {
        case .inventory:
            if !inventoryCanEquip && !isEquipped { return .locked }
            if let delta = comparisonDelta { return delta > 0 ? .better : .worse }
            return showsBetterMark ? .better : nil
        case .shop(_, _, _, let meetsLevel, _, _, _):
            if !meetsLevel { return .locked }
            return showsBetterMark ? .better : nil
        default:
            return showsBetterMark ? .better : nil
        }
    }

    /// What stands on the shelf across the bottom of the opening.
    private enum Strip {
        case price(amount: Int, isGem: Bool, original: Int?, canAfford: Bool)
        case label(String)

        var hasTwoLines: Bool {
            if case .price(_, _, let original, _) = self { return original != nil }
            return false
        }
    }

    private var strip: Strip? {
        if isEmptySlot {
            guard case .equipment(_, let goal?) = context else { return nil }
            return goal.missing > 0
                ? .label(tr("\(goal.missing.formatted()) to go", "ещё \(goal.missing.formatted())"))
                : .price(amount: goal.price, isGem: false, original: nil, canAfford: true)
        }
        switch context {
        case .shop(let price, let isGem, let canAfford, _, _, let originalPrice, let discountPct):
            var original: Int? = nil
            if let was = originalPrice, discountPct != nil, was > price { original = was }
            return .price(amount: price, isGem: isGem, original: original, canAfford: canAfford)
        case .offerReward(let label):
            // An empty label = a bare slot (the caller prints the name under it).
            return label.isEmpty ? nil : .label(label)
        default:
            return nil
        }
    }

    private var salePercent: Int? {
        if case .shop(_, _, _, _, _, _, let discountPct) = context, let pct = discountPct, pct > 0 {
            return pct
        }
        return nil
    }

    /// +N, when nothing else stands at the bottom of the slot.
    private var shownLevel: Int? {
        guard strip == nil, !isEmptySlot, let level = upgradeLevel, level > 0 else { return nil }
        return level
    }

    private func shelfHeight(_ strip: Strip, side: CGFloat) -> CGFloat {
        strip.hasTwoLines
            ? max(side * ItemSlotLayout.shelfTwoLines, 40)
            : max(side * ItemSlotLayout.shelfLine, 20)
    }

    private var accessibilityText: String {
        if isEmptySlot { return tr("Empty slot", "Пустой слот") }
        var parts = [tr("\(rarity.rawValue.capitalized) item", "\(rarity.rawValue.capitalized.tr) вещь")]
        if isEquipped { parts.append("equipped") }
        if let setRank { parts.append(setRank.setWord) }
        if isBroken { parts.append("broken") }
        if !inventoryCanEquip { parts.append(tr("cannot be equipped", "нельзя надеть")) }
        if let level = upgradeLevel, level > 0 { parts.append(tr("upgrade \(level)", "улучшение \(level)")) }
        if let qty = quantity, qty > 1 { parts.append(tr("\(qty) in the stack", "в стопке: \(qty)")) }
        if let fraction = shownDurability { parts.append(tr("durability \(Int((fraction * 100).rounded())) percent", "прочность \(Int((fraction * 100).rounded())) процентов")) }
        if let delta = comparisonDelta { parts.append(delta > 0 ? tr("better than equipped", "лучше надетого") : tr("worse than equipped", "хуже надетого")) }
        switch context {
        case .shop(let price, let isGem, let canAfford, let meetsLevel, _, _, let discountPct):
            parts.append("\(price) \(isGem ? "gems" : "gold")")
            if let pct = discountPct, pct > 0 { parts.append(tr("\(pct) percent off", "скидка \(pct) процентов")) }
            if !meetsLevel {
                parts.append(neededLevel.map { tr("needs level \($0)", "нужен уровень \($0)") } ?? tr("level too low", "уровень мал"))
            } else if !canAfford { parts.append(tr("not enough to buy", "не хватает на покупку")) }
        case .offerReward(let label):
            parts.append(label)
        case .battlePass(let state, _):
            switch state {
            case .locked: parts.append("locked")
            case .claimable: parts.append(tr("ready to claim", "можно забрать"))
            case .claimed: parts.append("claimed")
            }
        default:
            break
        }
        return parts.joined(separator: ", ")
    }

    // MARK: - Body

    var body: some View {
        Button(action: onTap) {
            // A square that takes what the grid gives it; the painted pieces are
            // sized from its side and may hang past it (crests, tabs, studs).
            Color.clear
                .aspectRatio(1, contentMode: .fit)
                .overlay {
                    GeometryReader { geo in
                        slot(side: min(geo.size.width, geo.size.height))
                            .frame(width: geo.size.width, height: geo.size.height)
                    }
                }
                .contentShape(Rectangle())
        }
        .buttonStyle(ItemSlotPressStyle())
        .disabled(isEmptySlot || bpIsLocked || bpIsClaimed)
        .accessibilityLabel(Text(accessibilityText))
    }

    // MARK: - For the bag's grid

    /// What a tile bigger than one cell draws on itself (`BagItemTile`). Decided
    /// here, by the same rules as a square slot, so the two never disagree.
    struct TileState {
        let cornerMark: ItemSlotMark.Kind?
        let level: Int?
        let isBroken: Bool
        let looksLocked: Bool
        /// 0…1 while worn down but not broken; nil hides the bar.
        let durability: Double?
    }

    var tileState: TileState {
        TileState(
            cornerMark: cornerMark,
            level: shownLevel,
            isBroken: isBroken && !isEmptySlot,
            looksLocked: looksLocked,
            durability: shownDurability
        )
    }

    /// The caller knows this item beats what the hero wears: draw the green stud.
    func betterMark(_ shows: Bool) -> ItemCardView {
        var copy = self
        copy.showsBetterMark = shows
        return copy
    }

    /// The shop: pass `item.requiredLevel` when the hero is below it, else nil.
    func needsLevel(_ level: Int?) -> ItemCardView {
        var copy = self
        copy.neededLevel = level
        return copy
    }

    // MARK: - The slot, bottom layer to top

    private func slot(side: CGFloat) -> some View {
        let opening = side * ItemSlotMetrics.opening
        let strip = self.strip
        let shelf: CGFloat? = strip.map { shelfHeight($0, side: side) }
        return ZStack {
            if let setRank, !isEmptySlot {
                RoundedRectangle(cornerRadius: side * 0.1)
                    .fill(setRank.ink)
                    .padding(side * 0.05)
                    .blur(radius: side * 0.06)
                    .opacity(0.85)
                    .allowsHitTesting(false)
            }
            ItemSlotBed(
                side: side,
                glow: isEmptySlot ? nil : rarityColor,
                glowOpacity: ItemSlotLayout.glow(rarity)
            )
            if let shelf {
                shelfPlate(height: shelf, side: side, opening: opening)
            }
            ItemSlotFrameImage(rarity: isEmptySlot ? nil : rarity, side: side)
            centre(side: side, shelf: shelf, twoLines: strip?.hasTwoLines ?? false)
            stateOverlays(side: side, opening: opening)
            if let strip, let shelf {
                stripLabel(strip)
                    .frame(width: opening, height: shelf)
                    .offset(y: shelfCentreY(height: shelf, side: side, opening: opening))
            }
            marks(side: side)
            if let setRank, !isEmptySlot { setSign(setRank, side: side) }
        }
        .frame(width: side, height: side)
        .opacity(bpIsLocked ? 0.5 : (shopCanInteract ? 1 : 0.8))
    }

    /// The rank's sign on a round plate in the bottom-left corner.
    private func setSign(_ rank: SetRank, side: CGFloat) -> some View {
        let plate = side * ItemSlotLayout.mark
        let reach = side / 2 + side * ItemSlotLayout.markOut - plate / 2
        return Image(decorative: rank.sign)
            .resizable()
            .interpolation(.high)
            .scaledToFit()
            .clipShape(Circle())
            .padding(plate * 0.17)
            .frame(width: plate, height: plate)
            .background {
                Image(decorative: "fk-icon-round")
                    .resizable()
                    .interpolation(.high)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.6), radius: 1.5, y: 1)
            }
            .offset(x: -reach, y: reach)
            .allowsHitTesting(false)
    }

    /// The shelf sits on the opening's bottom edge, a hair under the frame's lip.
    private func shelfCentreY(height: CGFloat, side: CGFloat, opening: CGFloat) -> CGFloat {
        opening / 2 + side * 0.01 - height / 2
    }

    private func shelfPlate(height: CGFloat, side: CGFloat, opening: CGFloat) -> some View {
        Image(decorative: "slot-shelf")
            .resizable(capInsets: EdgeInsets(top: 6, leading: 8, bottom: 4, trailing: 8), resizingMode: .stretch)
            .frame(width: opening + side * 0.04, height: height)
            .offset(y: shelfCentreY(height: height, side: side, opening: opening))
            .allowsHitTesting(false)
    }

    /// The item, the empty socket's icon, or the cogs of a purchase in flight.
    @ViewBuilder
    private func centre(side: CGFloat, shelf: CGFloat?, twoLines: Bool) -> some View {
        if shopIsBuying {
            ForgedCogLoader(height: side * 0.30)
                .offset(y: -side * 0.06)
        } else if isEmptySlot {
            emptySlotIcon(side: side)
                .offset(y: -(shelf ?? 0) * 0.46)
        } else {
            // With a shelf under it the art is smaller and moves up to stay clear of the price.
            let fit: CGFloat = shelf == nil ? 1 : (twoLines ? 0.70 : 0.84)
            let box = side * ItemSlotLayout.art * fit
            let lift = (shelf ?? 0) * 0.46 + side * 0.01
            // ItemImageView trims transparent padding and fits, so every item
            // ends up the same visual size in its box.
            ItemImageView(
                imageKey: imageKey,
                imageUrl: imageUrl,
                systemIcon: systemIcon,
                systemIconColor: systemIconColor,
                placeholderIcon: fallbackIcon
            )
            .autoLoad()
            .frame(width: box, height: box)
            .saturation(isBroken ? 0 : (dimsArt ? 0.5 : 1))
            .brightness(isBroken ? -0.22 : (dimsArt ? -0.25 : 0))
            .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 1.5, y: 2)
            .offset(y: -lift)
        }
    }

    @ViewBuilder
    private func emptySlotIcon(side: CGFloat) -> some View {
        if case .equipment(let slotAsset, _) = context, let assetName = slotAsset {
            Image(decorative: assetName)
                .renderingMode(.template)
                .resizable()
                .scaledToFit()
                .frame(width: side * 0.42, height: side * 0.42)
                .foregroundStyle(DarkFantasyTheme.textTertiary.opacity(0.5))
        }
    }

    /// Veil, crack and the durability bar: everything that lies on the item.
    @ViewBuilder
    private func stateOverlays(side: CGFloat, opening: CGFloat) -> some View {
        if looksLocked {
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .fill(DarkFantasyTheme.itemSlotVeil.opacity(0.22))
                .frame(width: opening, height: opening)
                .allowsHitTesting(false)
        }
        if isBroken && !isEmptySlot {
            Image(decorative: "slot-crack")
                .resizable()
                .scaledToFit()
                .frame(width: side * 0.66, height: side * 0.66)
                .opacity(0.9)
                .allowsHitTesting(false)
        }
        if let fraction = shownDurability {
            durabilityBar(fraction: fraction, side: side, opening: opening)
        }
    }

    /// Durability: a bar along the bottom of the opening, green → orange → red.
    /// (It used to be a line round the cell's contour.)
    private func durabilityBar(fraction: Double, side: CGFloat, opening: CGFloat) -> some View {
        let width = opening - side * 0.07
        let height = max(4, side * 0.058)
        let color = DarkFantasyTheme.durabilityColor(fraction: fraction)
        // Its bottom edge sits a little above the opening's; a +N tab pushes it up.
        var centreY = opening / 2 - side * 0.025 - height / 2
        if shownLevel != nil {
            let tabTop = side / 2 + side * ItemSlotLayout.levelDrop - ItemSlotLayout.tabHeight
            centreY = min(centreY, tabTop - 2 - height / 2)
        }
        let clamped = CGFloat(max(0, min(1, fraction)))
        return ZStack(alignment: .leading) {
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .fill(DarkFantasyTheme.itemSlotBarBed)
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .fill(color)
                .frame(width: max(height, width * clamped))
        }
        .frame(width: width, height: height)
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                .stroke(DarkFantasyTheme.bgAbyss, lineWidth: 1)
        )
        .offset(y: centreY)
        .allowsHitTesting(false)
    }

    /// The price (with the struck old price above it on sale) or an offer's label.
    @ViewBuilder
    private func stripLabel(_ strip: Strip) -> some View {
        switch strip {
        case .price(let amount, let isGem, let original, let canAfford):
            VStack(spacing: 0) {
                if let original {
                    CurrencyDisplay(
                        gold: isGem ? 0 : original,
                        gems: isGem ? original : nil,
                        size: .mini,
                        currencyType: isGem ? .gems : .gold,
                        animated: false
                    )
                    .strikethrough(color: DarkFantasyTheme.danger.opacity(0.8))
                    .opacity(0.6)
                }
                CurrencyDisplay(
                    gold: isGem ? 0 : amount,
                    gems: isGem ? amount : nil,
                    size: .mini,
                    currencyType: isGem ? .gems : .gold,
                    animated: false,
                    textColorOverride: canAfford ? nil : DarkFantasyTheme.itemSlotPriceShort
                )
            }
            .lineLimit(1)
            .minimumScaleFactor(0.7)
        case .label(let text):
            Text(text)
                .font(DarkFantasyTheme.itemSlotTab)
                .foregroundStyle(DarkFantasyTheme.itemSlotPriceGold)
                .lineLimit(1)
                .minimumScaleFactor(0.6)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 0, y: 1)
                .padding(.horizontal, LayoutConstants.space2XS)
        }
    }

    /// Studs, tags and tabs: the painted pieces that hang on the frame.
    @ViewBuilder
    private func marks(side: CGFloat) -> some View {
        let half = side / 2
        let stud = side * ItemSlotLayout.mark
        let studReach = half + side * ItemSlotLayout.markOut - stud / 2

        // top-left: locked / better / worse, else 2H
        if let mark = cornerMark {
            ItemSlotMark(kind: mark, size: stud)
                .offset(x: -studReach, y: -studReach)
        } else if isTwoHanded && !isEmptySlot {
            let height = ItemSlotLayout.smallTabHeight
            let width = height * ItemSlotMetrics.countTabAspect
            ItemSlotTab(kind: .count, text: "2H", ink: DarkFantasyTheme.itemSlotTwoHandInk, height: height)
                .offset(x: -half - side * 0.03 + width / 2, y: -half - side * 0.03 + height / 2)
        }

        // top-right: worn, else broken; in the shop, the sale tag
        if showsWornTag {
            let width = max(22, side * ItemSlotLayout.wornWidth)
            let height = width / ItemSlotMetrics.wornTagAspect
            ItemSlotWornTag(width: width)
                .offset(x: half + side * ItemSlotLayout.wornOutX - width / 2,
                        y: -half - side * ItemSlotLayout.wornOutY + height / 2)
        } else if isBroken && !isEmptySlot {
            ItemSlotMark(kind: .broken, size: stud)
                .offset(x: studReach, y: -studReach)
        }
        if let percent = salePercent {
            let width = max(54, side * ItemSlotLayout.saleWidth)
            let height = width / ItemSlotMetrics.saleTagAspect
            ItemSlotSaleTag(percent: percent, width: width)
                .offset(x: half + side * ItemSlotLayout.saleOutX - width / 2,
                        y: -half + side * ItemSlotLayout.saleTop + height / 2)
        }

        // across the art: the level the hero still needs (the shop)
        if let need = neededLevel, !isEmptySlot {
            let height = max(ItemSlotLayout.tabHeight, side * 0.62 / ItemSlotMetrics.countTabAspect)
            ItemSlotTab(kind: .count, text: tr("LV \(need)", "УР \(need)"), ink: DarkFantasyTheme.itemSlotNeedInk,
                        height: height, grows: true)
                .offset(y: -side * 0.06)
        }

        // bottom: +N in the middle, the stack count in the corner
        if let level = shownLevel {
            ItemSlotTab(
                kind: level >= 6 ? .levelHot : .level,
                text: "+\(level)",
                ink: level >= 6 ? DarkFantasyTheme.itemSlotLevelInkHot : DarkFantasyTheme.itemSlotLevelInk,
                glints: level >= 10
            )
            .offset(y: half + side * ItemSlotLayout.levelDrop - ItemSlotLayout.tabHeight / 2)
        }
        if let qty = quantity, qty > 1, !isEmptySlot {
            let height = ItemSlotLayout.tabHeight
            let width = height * ItemSlotMetrics.countTabAspect
            ItemSlotTab(kind: .count, text: "x\(qty)", ink: DarkFantasyTheme.itemSlotCountInk)
                .offset(x: half + side * ItemSlotLayout.countOutX - width / 2,
                        y: half + side * ItemSlotLayout.countOutY - height / 2)
        }

        // battle pass: taken / ready to take
        if bpIsClaimed {
            Image(decorative: "slot-seal-claimed")
                .resizable()
                .interpolation(.high)
                .frame(width: side * 0.56, height: side * 0.56)
                .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.7), radius: 2, y: 2)
                .offset(y: -side * 0.02)
                .allowsHitTesting(false)
        }
        if bpState == .claimable {
            ItemSlotCorners(side: side, breathes: true)
        }
    }
}

// MARK: - Corner Accents Overlay (metallic L-bracket decorations)

