import SwiftUI

/// Every item opens here: the hero's bag and equipment, the shop, the shared
/// chest. Since 2026-12-18 the item is a painted card (`ItemModalCard`) — a
/// frame per rarity, the art large and without a tile — with the actions under
/// it. Since 2026-12-27 it needs no scroll: every fact on its own plate, the tale's
/// book beside the art, the level in a seal, and nothing outside the card to press.
/// The card's content: `ItemDetailSections.swift`, its plates: `ItemCardWidgets.swift`,
/// a set's: `SetCardPlate.swift`; the actions: `ItemDetailActions.swift`.
struct ItemDetailSheet: View {
    let item: Item
    let comparedItem: Item?
    let playerGems: Int
    let upgradeChances: [Int]
    let onEquip: () -> Void
    let onUnequip: () -> Void
    let onSell: () -> Void
    let onUse: () -> Void
    let onUpgrade: (Bool) -> Void
    let onRepair: () -> Void
    let onClose: () -> Void

    // Shop mode (optional)
    var shopMode: ShopContext? = nil
    /// Player's current level — used for both shop level gating and inventory
    /// equip eligibility (BUG-63: shows required level in red + disables EQUIP
    /// when `playerLevel < item.itemLevel`).
    var playerLevel: Int = 1
    /// Player's class — used to check `item.classRestriction` client-side
    /// so the EQUIP button disables BEFORE we hit the server's CLASS_RESTRICTED.
    var playerClass: CharacterClass? = nil
    /// View-only mode — hides economy, upgrade, and action buttons (used for opponent item inspection)
    var viewMode: Bool = false
    /// Optional deposit-to-stash action — shown when item is unequipped and in regular inventory context
    var onDeposit: (() -> Void)? = nil
    /// The wearer's Max HP now — lets the compare block show "176 → 202".
    var currentMaxHp: Int? = nil
    /// Shared chest: the one action is taking the item back to the bag. It
    /// used to float over the card and cover its close button.
    var onWithdraw: (() -> Void)? = nil
    /// The hero's stamina and its cap — a stamina potion shows what it restores.
    var heroStamina: (current: Int, max: Int)? = nil
    /// Stamina potions the hero has drunk today; nil when not known.
    var staminaPotionsToday: Int? = nil
    /// The hero's health and its cap — a health potion shows what it restores.
    var heroHealth: (current: Int, max: Int)? = nil
    /// The blacksmith's verdict, shown on the card. The card stays open while
    /// the anvil works (`isUpgrading`) and shows the result as a stamp.
    var upgradeOutcome: ItemUpgradeOutcome? = nil
    var isUpgrading: Bool = false
    /// The player has read the verdict: clear it.
    var onUpgradeOutcomeSeen: (() -> Void)? = nil
    /// The smith moves the worn piece's upgrade onto this one (bag only).
    var onMoveUpgrade: (() -> Void)? = nil

    /// A thing nobody holds yet, or has just won: a boss's drop, the spoils of a
    /// fight. The shop's card with its facts and one button, Close.
    var dropMode: DropContext? = nil

    @Environment(AppState.self) var appState
    /// What the text takes, so the art can have the rest.
    @State private var contentHeight: CGFloat = 0
    /// A phone too short for the pictures on the small plates.
    @State var isShort = false
    @State var openSet: BroodSet?

    struct DropContext {
        struct Fact: Identifiable {
            let label: String
            let value: String
            var isGold = false
            var id: String { label }
        }

        /// Not a thing from the catalog (gold, a shard, "any gear"): its own words
        /// instead of the type, the name and the level.
        struct Headline {
            let kind: String
            let name: String
            let line: String
        }

        var facts: [Fact] = []
        var fit: LootFit? = nil
        var headline: Headline? = nil
        var note: String? = nil
    }

    struct ShopContext {
        let price: Int
        /// What each one after the first costs, where that differs.
        var nextPrice: Int? = nil
        /// What a new day starts with, where the price climbs within the day.
        var dayFirstPrice: Int? = nil
        let isGemPurchase: Bool
        let canAfford: Bool
        let meetsLevel: Bool
        let isBuying: Bool
        let requiredLevel: Int
        /// Bug #20: set to true for stackable consumables so the buy panel
        /// shows a quantity stepper. Gem packs are excluded (single-purchase).
        let isConsumable: Bool
        /// Bug #20: player's current gold — used to clamp the stepper to what
        /// the player can actually afford (for gold-priced consumables).
        let playerGold: Int
        let onBuy: (Int) -> Void
        /// Set for equippable gear: buys and puts the piece on in one tap.
        var onBuyAndEquip: (() -> Void)? = nil

        func total(_ quantity: Int) -> Int { price + (nextPrice ?? price) * (quantity - 1) }

        /// The day's price rule, said before the gold is paid.
        var dayPriceNote: String? {
            guard let nextPrice, let dayFirstPrice else { return nil }
            return price < nextPrice
                ? tr("Each one after it today costs \(nextPrice.formatted()) gold", "Каждое следующее сегодня стоит \(nextPrice.formatted()) золота")
                : tr("Tomorrow the first costs \(dayFirstPrice.formatted()) gold again", "Завтра первое снова стоит \(dayFirstPrice.formatted()) золота")
        }
    }

    @State var showUpgradeConfirm = false
    @State var useProtection = false
    @State var showSellConfirm = false
    @State var showTale = false
    /// Bug #20: selected purchase quantity for stackable consumables in shop mode.
    @State var purchaseQuantity: Int = 1

    var rarityColor: Color {
        DarkFantasyTheme.rarityColor(for: item.rarity)
    }

    var isEquipped: Bool {
        item.isEquipped ?? false
    }

    // MARK: - Equip eligibility (BUG-63)
    //
    // Mirrors the server-side checks in `backend/src/app/api/inventory/equip/route.ts`:
    //   - effectiveGearLevel(level, prestige) < item.itemLevel → LEVEL_TOO_LOW
    //     (callers pass `Character.gearLevel`, which is prestige-aware)
    //   - !canClassWear(class, classRestriction) → CLASS_RESTRICTED
    //     (Character.canWear mirrors class-compat.ts: warrior ↔ tank share)
    //   - broken (durability == 0) → cannot equip
    //
    // Doing the check client-side lets us paint the item level red and disable
    // the EQUIP button BEFORE the user taps it, instead of surfacing an error
    // toast after a round-trip to the server.

    /// Whether we should show equip-eligibility hints at all. Shop mode has
    /// its own level gate; view mode (opponent inspection) is read-only;
    /// consumables don't "equip" and already-equipped items obviously passed
    /// the check at some point so we don't want to paint them red.
    var shouldCheckEquipEligibility: Bool {
        !viewMode && shopMode == nil && dropMode == nil && onWithdraw == nil && item.itemType != .consumable && !isEquipped
    }

    var levelMet: Bool {
        guard shouldCheckEquipEligibility else { return true }
        return playerLevel >= item.itemLevel
    }

    var classMet: Bool {
        guard shouldCheckEquipEligibility else { return true }
        guard let playerClass else { return true }
        return Character.canWear(characterClass: playerClass.rawValue, restriction: item.classRestriction)
    }

    /// Overall: can this item be equipped right now?
    var canEquipNow: Bool {
        levelMet && classMet && !isBroken
    }

    /// Contextual equip SFX based on item type — metal clank vs cloth rustle vs magic shimmer.
    var equipSFX: SFX {
        switch item.itemType {
        case .weapon, .helmet, .chest, .gloves, .legs, .boots, .belt:
            return .armorClink
        case .accessory, .amulet, .necklace, .ring, .relic:
            return .magicShimmer
        case .consumable:
            return .uiEquip  // fallback
        }
    }

    var currentUpgradeLevel: Int { item.upgradeLevel ?? 0 }
    var canUpgrade: Bool { item.itemType != .consumable && currentUpgradeLevel < 10 && !isBroken }
    /// What /shop/upgrade charges (from /game/init). It used to show
    /// (level+1)×100 — 500 on the button, 1 428 charged at +5.
    var upgradeCost: Int { Item.upgradeCost(atLevel: currentUpgradeLevel) ?? 0 }
    /// The worn piece in this one's place is upgraded further: what moving its
    /// levels here would cost. Nil when there is nothing to move or the server
    /// does not do it.
    var upgradeMove: (level: Int, cost: Int)? {
        guard onMoveUpgrade != nil, !isEquipped, !isBroken, item.itemType != .consumable,
              let wornLevel = comparedItem?.upgradeLevel,
              let cost = Item.upgradeMoveCost(from: wornLevel, to: currentUpgradeLevel) else { return nil }
        return (wornLevel, cost)
    }

    /// The smith's first lesson is on this very piece.
    var isAnvilLesson: Bool { GuideManager.shared.upgradeTarget == item.id }

    var upgradeChance: Int {
        guard currentUpgradeLevel < upgradeChances.count else { return 0 }
        return upgradeChances[currentUpgradeLevel]
    }

    var hasDurability: Bool {
        item.durability != nil && item.maxDurability != nil && item.itemType != .consumable
    }
    var isBroken: Bool {
        item.durability == 0 && item.maxDurability != nil
    }
    var isDamaged: Bool {
        guard let dur = item.durability, let maxDur = item.maxDurability else { return false }
        return dur < maxDur
    }
    /// Worn far enough that repairing is the next thing to do.
    static let wornFraction = 0.3
    var isWorn: Bool {
        hasDurability && !isBroken && durabilityFraction <= Self.wornFraction
    }
    var repairCost: Int { item.repairCost ?? 0 }
    var durabilityFraction: Double {
        guard let dur = item.durability, let maxDur = item.maxDurability, maxDur > 0 else { return 0 }
        return Double(dur) / Double(maxDur)
    }
    var durabilityColor: Color {
        DarkFantasyTheme.durabilityColor(fraction: durabilityFraction)
    }

    var body: some View {
        GeometryReader { geo in
            let width = min(geo.size.width - 2 * LayoutConstants.spaceMS, LayoutConstants.itemCardMaxWidth)
            ZStack {
                // Swallows every tap: the card closes by its own cross.
                DarkFantasyTheme.bgBackdrop
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture {}
                    .accessibilityHidden(true)

                RadialGradient(
                    colors: [rarityColor.opacity(DarkFantasyTheme.opacityMedium), rarityColor.opacity(0)],
                    center: UnitPoint(x: 0.5, y: 0.4),
                    startRadius: 0,
                    endRadius: max(geo.size.height, 1) * 0.5
                )
                .ignoresSafeArea()
                .allowsHitTesting(false)

                VStack(spacing: LayoutConstants.spaceMS) {
                    itemCard
                        .frame(width: width)
                        .frame(maxHeight: cardMaxHeight)
                        // Room for the crest, which rises up to 23 pt above the card.
                        .padding(.top, LayoutConstants.spaceLG)

                    actionButtons
                        .frame(width: width)
                }
                .padding(.bottom, LayoutConstants.spaceSM)
                .frame(width: geo.size.width, height: geo.size.height)
                .guideAnchor(isAnvilLesson ? GuideAnchorID.itemCard : nil)
            }
            .onChange(of: geo.size.height, initial: true) { _, height in isShort = height < 700 }
        }
        .accessibilityAddTraits(.isModal)
        .fullScreenCover(isPresented: $showTale) {
            ItemTaleView(catalogId: item.catalogId ?? "")
        }
        .fullScreenCover(item: $openSet) { set in
            SetPageView(set: set) { onClose() }.environment(appState)
        }
        .task {
            // The set's numbers are the server's: once a hero, or when they never came.
            let needsBook = setRank != nil || SetRank(catalogId: comparedItem?.catalogId) != nil
            if needsBook, SetBookStore.shared.sets.isEmpty { await SetBookStore.shared.load(appState) }
        }
        // Opacity only — the project does not scale modals in.
        .transition(.opacity)
    }

    // MARK: - Card

    private var itemCard: some View {
        GeometryReader { geo in
            ItemModalCard(
                item: item,
                artSize: artSize(in: geo.size.height),
                treatment: artTreatment,
                forge: forgePhase,
                backdrop: setRank?.backdrop,
                light: setRank?.ink.opacity(0.7)
            ) {
                cardStage
            } content: {
                cardScroll
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .overlay(alignment: .topLeading) {
            if showsLevel {
                ItemLevelSeal(level: item.itemLevel, tooHigh: isTooEarly)
                    .offset(x: -LayoutConstants.spaceSM, y: -LayoutConstants.spaceSM)
            }
        }
        .overlay(alignment: .topTrailing) {
            ItemCardClose(label: tr("Close item detail", "Закрыть карточку вещи"), action: onClose)
                .offset(x: LayoutConstants.spaceSM, y: -LayoutConstants.spaceSM)
        }
    }

    /// A potion has little to say: its card ends where its words end, no empty half
    /// under the bottle (Art, 2026-12-27).
    private var hugsContent: Bool { item.itemType == .consumable }

    private var artMax: CGFloat {
        hugsContent ? LayoutConstants.itemCardPotionArtMax : LayoutConstants.itemCardStageArtMax
    }

    private var cardMaxHeight: CGFloat {
        guard hugsContent, contentHeight > 0 else { return LayoutConstants.itemCardMaxHeight }
        let hug = LayoutConstants.itemCardArtTop + artMax + contentHeight + ItemModalCardStyle.bottomClearance(item.rarity)
        return min(LayoutConstants.itemCardMaxHeight, hug.rounded(.up))
    }

    /// The art takes what the text leaves, between its two bounds.
    private func artSize(in height: CGFloat) -> CGFloat {
        let free = height - LayoutConstants.itemCardArtTop - contentHeight
            - ItemModalCardStyle.bottomClearance(item.rarity)
        return min(artMax, max(LayoutConstants.itemCardStageArtMin, free))
    }

    /// Fits without a scroll on a phone of today; on the smallest one it still scrolls.
    private var cardScroll: some View {
        ScrollView {
            VStack(spacing: LayoutConstants.spaceSM) { cardContent }
                .frame(maxWidth: .infinity)
                .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .scrollIndicators(.hidden)
    }

    private var forgePhase: ItemForgePhase {
        if isUpgrading { return .striking }
        if let upgradeOutcome { return .landed(upgradeOutcome) }
        return .idle
    }

    private var artTreatment: ItemModalArtTreatment {
        if isBroken { return .drained }
        if let outcome = upgradeOutcome, case .dropped = outcome { return .drained }
        if isTooEarly { return .dimmed }
        return .normal
    }

    // MARK: - Level

    /// Gold, a shard and a potion have no level worth a seal.
    private var showsLevel: Bool {
        item.itemType != .consumable && dropMode?.headline == nil && item.itemLevel > 0
    }

    /// The hero is below its level, wherever he looks at it from.
    var isTooEarly: Bool {
        if let shop = shopMode { return !shop.meetsLevel }
        if case .later = dropMode?.fit { return true }
        return shouldCheckEquipEligibility && !levelMet
    }
}
