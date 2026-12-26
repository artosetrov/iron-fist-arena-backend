import SwiftUI

/// Every item opens here: the hero's bag and equipment, the shop, the shared
/// chest. Since 2026-12-18 the item is a painted card (`ItemModalCard`) — a
/// frame per rarity, the art large and without a tile — with the actions under
/// it. The card's content: `ItemDetailSections.swift`; the actions:
/// `ItemDetailActions.swift`.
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
    /// The blacksmith's verdict, shown on the card. The card stays open while
    /// the anvil works (`isUpgrading`) and shows the result as a stamp.
    var upgradeOutcome: ItemUpgradeOutcome? = nil
    var isUpgrading: Bool = false
    /// The player has read the verdict: clear it.
    var onUpgradeOutcomeSeen: (() -> Void)? = nil

    /// A thing nobody holds yet, or has just won: a boss's drop, the spoils of a
    /// fight. The shop's card with its facts and one button, Close.
    var dropMode: DropContext? = nil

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
        !viewMode && shopMode == nil && onWithdraw == nil && item.itemType != .consumable && !isEquipped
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
    var isWorn: Bool {
        hasDurability && !isBroken && durabilityFraction <= 0.3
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
                DarkFantasyTheme.bgBackdrop
                    .ignoresSafeArea()
                    .contentShape(Rectangle())
                    .onTapGesture { onClose() }
                    // VoiceOver reaches the card directly; the backdrop is a
                    // pointer affordance, not content.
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
                        .frame(maxHeight: LayoutConstants.itemCardMaxHeight)
                        // Room for the crest, which rises up to 23 pt above the card.
                        .padding(.top, LayoutConstants.spaceLG)

                    actionButtons
                        .frame(width: width)
                }
                .padding(.bottom, LayoutConstants.spaceSM)
                .frame(width: geo.size.width, height: geo.size.height)
            }
        }
        .fullScreenCover(isPresented: $showTale) {
            ItemTaleView(catalogId: item.catalogId ?? "")
        }
        // Opacity only — the project does not scale modals in.
        .transition(.opacity)
    }

    // MARK: - Card

    private var itemCard: some View {
        GeometryReader { geo in
            ItemModalCard(
                item: item,
                artSize: ItemModalCardStyle.artSize(forCardHeight: geo.size.height),
                treatment: artTreatment,
                forge: forgePhase
            ) {
                cardStage
            } content: {
                cardScroll
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
        .overlay(alignment: .topTrailing) {
            Button { onClose() } label: {
                Image(systemName: "xmark")
            }
            .buttonStyle(.closeButton)
            .accessibilityLabel("Close item detail")
            .offset(x: LayoutConstants.spaceSM, y: -LayoutConstants.spaceSM)
        }
    }

    /// The content under the art scrolls when the screen is short; the flavor
    /// line sits at the bottom of the card when there is room.
    private var cardScroll: some View {
        GeometryReader { geo in
            ScrollView {
                VStack(spacing: LayoutConstants.spaceMS) {
                    cardContent
                    Spacer(minLength: 0)
                    flavorSection
                }
                .frame(maxWidth: .infinity)
                .frame(minHeight: geo.size.height, alignment: .top)
            }
            .scrollBounceBehavior(.basedOnSize)
            .scrollIndicators(.hidden)
        }
    }

    private var forgePhase: ItemForgePhase {
        if isUpgrading { return .striking }
        if let upgradeOutcome { return .landed(upgradeOutcome) }
        return .idle
    }

    private var artTreatment: ItemModalArtTreatment {
        if isBroken { return .drained }
        if let outcome = upgradeOutcome, case .dropped = outcome { return .drained }
        if shouldCheckEquipEligibility && !levelMet { return .dimmed }
        return .normal
    }
}
