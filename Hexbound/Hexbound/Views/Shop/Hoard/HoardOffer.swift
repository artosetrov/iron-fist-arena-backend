import SwiftUI

// MARK: - The Hoard: what stands on the shelves

/// One thing in the goblin's shop: what it is, where it stands, what he says
/// about it. No price here, ever: tags show StoreKit's `displayPrice`.
///
/// Positions are in the points of the canvas the shop was drawn on (393 wide),
/// `HoardLayout.u` scales them to the phone.
struct HoardOffer: Identifiable, Equatable {
    enum Kind {
        case package(CurrencyPackage)
        case gemCard
        case premium
    }

    let id: String
    let name: String
    let art: String
    let kind: Kind
    let shelf: HoardShelf
    /// Middle of the thing on its shelf.
    let x: CGFloat
    let height: CGFloat
    /// Width ÷ height of the painting (printed by scripts/hoard_assets.py).
    let aspect: CGFloat
    /// The light it throws when it is taken off the shelf.
    let light: Color
    /// The goblin's word on it.
    let pitch: String
    /// The gem pack on the shelf below that is meant to cost the same: if
    /// StoreKit agrees, he says how much more this box holds.
    var twinId: String? = nil

    static func == (lhs: HoardOffer, rhs: HoardOffer) -> Bool { lhs.id == rhs.id }

    var package: CurrencyPackage? {
        if case .package(let package) = kind { return package }
        return nil
    }

    var productId: String {
        switch kind {
        case .package(let package): return package.productId
        case .gemCard: return IAPProduct.monthlyGemCard.rawValue
        case .premium: return IAPProduct.premiumPassMonthly.rawValue
        }
    }

    /// Where the thing reports its place on screen (`FlightAnchors`).
    var anchor: String { "hoard-\(id)" }
}

/// The shelves, top to bottom. `base` is where things stand on each, measured
/// from the counter's edge (the top of `hoard-cabinet`).
enum HoardShelf: Int, CaseIterable {
    case counter, bundles, gems, bigGems, special

    var base: CGFloat {
        switch self {
        case .counter: return -3.6
        case .bundles: return 184.2
        case .gems: return 344.2
        case .bigGems: return 499.2
        case .special: return 658.2
        }
    }
}

// MARK: - The stock

extension HoardOffer {
    static let starterId = "starter_bundle"
    static let gemCardId = "monthly_gem_card"
    static let premiumId = "premium_pass"

    // Contents mirror IAP_PRODUCTS in backend/src/lib/game/balance.ts.
    //
    // The old flat gold packs (gold_500 … gold_20000) are retired: the backend
    // returns 410 for them, so listing them charged the player and delivered
    // nothing.
    static let all: [HoardOffer] = [
        // Once per account: gone after the first purchase (IAPOffersService).
        .init(id: starterId, name: tr("Starter Bundle", "Стартовый набор"), art: "hoard-starter",
              kind: .package(.init(id: starterId, currencyType: .gold, amount: 3000,
                                   productId: IAPProduct.starterBundle.rawValue, title: tr("Starter Bundle", "Стартовый набор"),
                                   extras: [.gems(200)])),
              shelf: .counter, x: 322, height: 132, aspect: 0.9033, light: DarkFantasyTheme.hoardAmber,
              pitch: "Packed it for new blood like you. I only sell it to you once."),

        .init(id: "adventurer_bundle_I", name: tr("Adventurer's Bundle I", "Набор искателя I"), art: "hoard-bundle-1",
              kind: .package(.init(id: "adventurer_bundle_I", currencyType: .gold, amount: 3000,
                                   productId: IAPProduct.adventurerBundleI.rawValue, title: tr("Adventurer's Bundle I", "Набор искателя I"),
                                   extras: [.gems(600), .protectionScrolls(1)])),
              shelf: .bundles, x: 72, height: 103, aspect: 0.8645, light: DarkFantasyTheme.hoardAmber,
              pitch: "Gems, gold, and a scroll for when the anvil turns on you.", twinId: "gems_medium"),
        .init(id: "adventurer_bundle_II", name: tr("Adventurer's Bundle II", "Набор искателя II"), art: "hoard-bundle-2",
              kind: .package(.init(id: "adventurer_bundle_II", currencyType: .gold, amount: 10000,
                                   productId: IAPProduct.adventurerBundleII.rawValue, title: tr("Adventurer's Bundle II", "Набор искателя II"),
                                   extras: [.gems(1400), .protectionScrolls(3), .legendaryShards(1)])),
              shelf: .bundles, x: 177, height: 108, aspect: 0.9774, light: DarkFantasyTheme.hoardEmber,
              pitch: "The lid stopped closing a while ago. Your problem now.", twinId: "gems_large"),
        .init(id: "adventurer_bundle_III", name: tr("Adventurer's Bundle III", "Набор искателя III"), art: "hoard-bundle-3",
              kind: .package(.init(id: "adventurer_bundle_III", currencyType: .gold, amount: 20000,
                                   productId: IAPProduct.adventurerBundleIII.rawValue, title: tr("Adventurer's Bundle III", "Набор искателя III"),
                                   extras: [.gems(3200), .protectionScrolls(5), .legendaryShards(5)])),
              shelf: .bundles, x: 300, height: 128, aspect: 0.9989, light: DarkFantasyTheme.hoardFire,
              pitch: "The big one. It bit a customer once.", twinId: "gems_huge"),

        // Gem packs — docs/02_product_and_features/ECONOMY.md.
        .init(id: "gems_small", name: tr("Lone Shard", "Одинокий осколок"), art: "hoard-gems-1",
              kind: .package(.init(id: "gems_small", currencyType: .gems, amount: 100,
                                   productId: IAPProduct.gemsSmall.rawValue)),
              shelf: .gems, x: 76, height: 86, aspect: 0.6875, light: DarkFantasyTheme.hoardViolet,
              pitch: "One shard. Small, sharp, honest. Unlike me."),
        .init(id: "gems_medium", name: tr("Crystal Nest", "Хрустальное гнездо"), art: "hoard-gems-2",
              kind: .package(.init(id: "gems_medium", currencyType: .gems, amount: 500, bonusAmount: 50,
                                   productId: IAPProduct.gemsMedium.rawValue)),
              shelf: .gems, x: 187, height: 98, aspect: 0.9082, light: DarkFantasyTheme.hoardViolet,
              pitch: "Whatever laid these is not coming back for them. I checked."),
        .init(id: "gems_large", name: tr("Skull Chalice", "Чаша-череп"), art: "hoard-gems-3",
              kind: .package(.init(id: "gems_large", currencyType: .gems, amount: 1000, bonusAmount: 200,
                                   productId: IAPProduct.gemsLarge.rawValue)),
              shelf: .gems, x: 306, height: 108, aspect: 0.9344, light: DarkFantasyTheme.hoardAmethyst,
              pitch: "The skulls are decorative. Mostly."),
        .init(id: "gems_huge", name: tr("Weeping Chest", "Плачущий сундук"), art: "hoard-gems-4",
              kind: .package(.init(id: "gems_huge", currencyType: .gems, amount: 2000, bonusAmount: 500,
                                   productId: IAPProduct.gemsHuge.rawValue)),
              shelf: .bigGems, x: 110, height: 112, aspect: 0.9774, light: DarkFantasyTheme.hoardAmethyst,
              pitch: "It weeps gems. I never asked why."),
        .init(id: "gems_mega", name: tr("Drowned King's Cauldron", "Котёл утопшего короля"), art: "hoard-gems-5",
              kind: .package(.init(id: "gems_mega", currencyType: .gems, amount: 5000, bonusAmount: 1500,
                                   productId: IAPProduct.gemsMega.rawValue)),
              shelf: .bigGems, x: 274, height: 122, aspect: 1.04, light: DarkFantasyTheme.hoardAmethyst,
              pitch: "The biggest pile of gems I have. Mind the crown, he may want it back."),

        .init(id: gemCardId, name: tr("Monthly Gem Card", "Месячная карта камней"), art: "hoard-gem-card", kind: .gemCard,
              shelf: .special, x: 108, height: 122, aspect: 0.649, light: DarkFantasyTheme.hoardViolet,
              pitch: ""), // the terms are the server's: see CurrencyPurchaseView.pitch(for:)
        .init(id: premiumId, name: tr("Premium Pass", "Премиум"), art: "hoard-crown", kind: .premium,
              shelf: .special, x: 274, height: 110, aspect: 1.15, light: DarkFantasyTheme.hoardAmethyst,
              pitch: "Fight as you always do. The purse fills faster."),
    ]
}

// MARK: - Layout

/// Everything in the shop is measured in the canvas's points and scaled from
/// the phone's width.
struct HoardLayout: Equatable {
    let size: CGSize
    let topInset: CGFloat
    let bottomInset: CGFloat

    /// One point of the 393-wide canvas on this phone.
    var u: CGFloat { size.width / 393 }

    static let headerHeight: CGFloat = 52
    var headerBottom: CGFloat { topInset + Self.headerHeight }
    /// The merchant's corner, from the top of the screen to the counter's edge.
    var stageHeight: CGFloat { 352 * u + topInset }
    /// `hoard-cabinet`, height ÷ width 1.7451.
    var cabinetHeight: CGFloat { size.width * 1.7451 }
}
