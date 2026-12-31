import SwiftUI

// MARK: - Currency Package

/// One App Store SKU on the GET CURRENCY screen. Display data only: contents
/// mirror `IAP_PRODUCTS` in backend/src/lib/game/balance.ts, and the server
/// decides what is actually granted.
///
/// There is deliberately no price here. Price tags show StoreKit's localized
/// `displayPrice` — a hardcoded US figure is a false price in every other
/// storefront (same reasoning as `PremiumPurchaseView`).
struct CurrencyPackage: Identifiable {
    let id: String
    let currencyType: CurrencyType
    /// Headline figure: gems for a gem pack, gold for a bundle.
    let amount: Int
    let bonusAmount: Int
    let productId: String // StoreKit product ID
    /// Card title for named offers ("STARTER BUNDLE"). Gem packs have none —
    /// their amount is the title.
    let title: String?
    /// Everything else in the box — the gems and consumables of a bundle whose
    /// headline figure is gold. Listed on the card so it never understates
    /// what the player is paying for.
    let extras: [PackageReward]

    init(id: String, currencyType: CurrencyType, amount: Int, bonusAmount: Int = 0,
         productId: String, title: String? = nil,
         extras: [PackageReward] = []) {
        self.id = id
        self.currencyType = currencyType
        self.amount = amount
        self.bonusAmount = bonusAmount
        self.productId = productId
        self.title = title
        self.extras = extras
    }

    var totalAmount: Int { amount + bonusAmount }

    /// Bonus as a share of the base amount — 50 on 500 is 10. Nil when none.
    var bonusPercent: Int? {
        guard bonusAmount > 0, amount > 0 else { return nil }
        return Int((Double(bonusAmount) / Double(amount) * 100).rounded())
    }

    /// Everything the purchase grants, headline first.
    var rewards: [PackageReward] {
        [PackageReward(kind: currencyType == .gold ? .gold : .gems, quantity: totalAmount)] + extras
    }

    enum CurrencyType: String {
        case gold, gems
    }
}

// MARK: - Package Reward

/// One line of what a purchase grants — "3,000 Gold", "1 Protection Scroll".
struct PackageReward: Identifiable, Hashable {
    enum Kind: Hashable {
        case gold, gems, protectionScroll, legendaryShard
    }

    let kind: Kind
    let quantity: Int

    var id: Kind { kind }

    static func gems(_ quantity: Int) -> PackageReward { .init(kind: .gems, quantity: quantity) }
    static func protectionScrolls(_ quantity: Int) -> PackageReward { .init(kind: .protectionScroll, quantity: quantity) }
    static func legendaryShards(_ quantity: Int) -> PackageReward { .init(kind: .legendaryShard, quantity: quantity) }

    var noun: String {
        switch kind {
        case .gold: tr("Gold", "Золото")
        case .gems: quantity == 1 ? tr("Gem", "Камень") : tr("Gems", "Камни")
        case .protectionScroll: quantity == 1 ? tr("Protection Scroll", "Свиток защиты") : tr("Protection Scrolls", "Свитки защиты")
        case .legendaryShard: quantity == 1 ? tr("Legendary Shard", "Легендарный осколок") : tr("Legendary Shards", "Легендарные осколки")
        }
    }

    /// "3,000 Gold", "5 Legendary Shards".
    var label: String { "\(quantity.formatted()) \(noun)" }

    var assetIcon: String {
        switch kind {
        case .gold: "icon-gold"
        case .gems: "icon-gems"
        case .protectionScroll: "icon-protection-scroll"
        case .legendaryShard: "icon-legendary-shard"
        }
    }

    var accent: Color {
        switch kind {
        case .gold: DarkFantasyTheme.goldBright
        case .gems: DarkFantasyTheme.cyan
        case .protectionScroll: DarkFantasyTheme.textPrimary
        case .legendaryShard: DarkFantasyTheme.rarityLegendary
        }
    }
}

// MARK: - Purchase State

enum PurchaseState: Equatable {
    case idle
    case purchasing(packageId: String)
    case success(packageId: String)
    case failed(message: String)
}
