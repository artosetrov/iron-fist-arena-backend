import SwiftUI

// MARK: - Catalog (mirrors backend/src/lib/game/hero-halls.ts)

/// The painted room a hero stands in on his card — the hero page, his profile
/// as other players see it, his card on the arena (Art, 2026-12-19) — and the hall
/// behind his side of the dice table with its nests for the dice (`DuelHalls`,
/// 2026-12-27). One opens every ten levels, a dungeon gives its own, some are earned,
/// the rest are bought: for gold, gems or money.
enum HeroHall {
    /// Level halls, lowest first: (key, level).
    static let levelHalls: [(key: String, level: Int)] = [
        ("cell", 1), ("barracks", 10), ("war-chamber", 20), ("throne", 30), ("hoard", 40),
    ]

    /// A dungeon's hall: his room is the boss's pit.
    private static let lairs: Set = [
        "training-camp", "desecrated-catacombs", "volcanic-forge", "fungal-grotto", "frozen-abyss", "scorched-mines",
        "realm-of-light", "shadow-realm", "clockwork-citadel", "abyssal-depths", "infernal-throne",
    ]

    static func asset(_ key: String) -> String {
        lairs.contains(key) ? "bg-pit-\(key)" : "hall-\(key)"
    }

    /// The highest level hall this level has reached.
    static func forLevel(_ level: Int) -> String {
        levelHalls.last(where: { level >= $0.level })?.key ?? "cell"
    }

    /// The hall he chose to wear, when it is still valid at his level; nil when he
    /// wears none (then his card shows his class's room, `HeroClassScene`).
    static func worn(_ worn: String?, level: Int) -> String? {
        guard let worn else { return nil }
        return shown(worn: worn, level: level) == worn ? worn : nil
    }

    /// What the card shows: the worn hall when it is still valid, else by level.
    /// Shop halls are checked when worn; an unknown key falls back to the level.
    static func shown(worn: String?, level: Int) -> String {
        guard let worn, UIImage(named: asset(worn)) != nil else { return forLevel(level) }
        if let need = levelHalls.first(where: { $0.key == worn })?.level, level < need {
            return forLevel(level)
        }
        return worn
    }
}

// MARK: - API shapes (GET / PATCH /api/characters/:id/hall)

struct HeroHallEntry: Decodable, Identifiable, Equatable {
    struct Source: Decodable, Equatable {
        let kind: String            // "level" | "shop" | "iap" | "dungeon" | "feat"
        let level: Int?
        let currency: String?       // shop: "gold" | "gems"
        let price: Int?
        var productId: String?      // iap: the backend's product key
        var how: String?            // dungeon, feat: what opens it
    }

    let key: String
    let name: String
    var owned: Bool
    let source: Source

    var id: String { key }
}

private struct HeroHallsResponse: Decodable {
    let equipped: String?
    let halls: [HeroHallEntry]
}

private struct HeroHallChangeRequest: Encodable {
    let hall: String?

    // `null` must reach the server (back to the level hall), so encode it explicitly.
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(["hall": hall])
    }
}

private struct HeroHallChangeResponse: Decodable {
    struct Wallet: Decodable { let gold: Int; let gems: Int }
    let equipped: String?
    let wallet: Wallet
}

enum HeroHallStatus: Equatable {
    case worn
    case owned
    case gold(Int)
    case gems(Int)
    /// Real money: the App Store's price; nil until StoreKit answers.
    case money(String?)
    case level(Int)     // reach this level
    case earned(String) // what opens it

    var spokenText: String {
        switch self {
        case .worn: "In use"
        case .owned: "Owned"
        case .gold(let p): "\(p) gold"
        case .gems(let p): "\(p) gems"
        case .money(let p): p ?? "For sale"
        case .level(let l): "Opens at level \(l)"
        case .earned(let how): how
        }
    }
}

/// The border this hall lays round a die on the duel board, beside its name.
struct HallNestPreview: View {
    let key: String
    @State private var nest: UIImage?

    var body: some View {
        ZStack {
            if let nest {
                Image(uiImage: nest)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 60, height: 60)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.9), radius: 6, y: 3)
                    .transition(.opacity)
            }
        }
        .task(id: key) {
            let key = key
            nest = await Task.detached { DuelHallArt.nest(key) }.value
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

/// A hall a fight opened, as the server names it.
struct HallWon: Codable, Equatable, Sendable {
    let key: String
    let name: String
}

extension AppState {
    /// "New hall" for each one won.
    func announceHalls(_ halls: [HallWon]?) {
        for hall in halls ?? [] {
            showToast("New hall: \(hall.name)", subtitle: "Hang it in Appearance, Halls", type: .reward)
        }
    }
}

// MARK: - View model

/// The HALLS tab of the appearance editor: a try-on like FRAMES. A tap puts
/// the hall behind the hero; one button wears it, buys it or says at which
/// level it opens. Wearing none (the first slot) leaves him in his class's room
/// on cards and in his level's hall on the hero page.
@MainActor @Observable
final class HeroHallsViewModel {
    private let appState: AppState
    private static var cachedHalls: [HeroHallEntry] = []

    var halls: [HeroHallEntry] = []
    var isLoading = false
    /// The hall tried on; nil with `hasPicked` = no hall (the class's room).
    private(set) var pickedKey: String?
    private(set) var hasPicked = false
    /// The question before the hall on the stage is bought (`AppearancePurchaseCard`).
    var isAsking = false
    /// The App Store has the word.
    private(set) var isBuying = false
    /// StoreKit has answered: the money halls can say what they cost.
    private var hasPrices = !StoreKitService.shared.products.isEmpty

    static let stageAnchor = "hero-hall-stage"

    init(appState: AppState) {
        self.appState = appState
        self.halls = Self.cachedHalls
    }

    var character: Character? { appState.currentCharacter }
    var wornKey: String? { character?.heroHall }
    var level: Int { character?.level ?? 1 }

    /// Every hall this build can draw. One for money is shown once the App Store sells
    /// it (or it is his): with no product there is nothing behind its button.
    var visibleHalls: [HeroHallEntry] {
        halls.filter { UIImage(named: HeroHall.asset($0.key)) != nil && ($0.source.kind != "iap" || $0.owned || isSold($0)) }
    }

    /// The dev pictures have no App Store.
    var showsUnsoldHalls = false

    private func isSold(_ entry: HeroHallEntry) -> Bool {
        showsUnsoldHalls || hasPrices && Self.product(of: entry).flatMap { StoreKitService.shared.product(for: $0) } != nil
    }

    func status(of entry: HeroHallEntry) -> HeroHallStatus {
        if entry.key == wornKey { return .worn }
        if entry.source.kind == "level" {
            let need = entry.source.level ?? 1
            return level >= need ? .owned : .level(need)
        }
        if entry.owned { return .owned }
        switch entry.source.kind {
        case "iap": return .money(!hasPrices ? nil : Self.product(of: entry).flatMap { StoreKitService.shared.product(for: $0)?.displayPrice })
        case "dungeon", "feat": return .earned(entry.source.how ?? "Not found yet")
        default: break
        }
        let price = entry.source.price ?? 0
        return entry.source.currency == "gems" ? .gems(price) : .gold(price)
    }

    private static func product(of entry: HeroHallEntry) -> IAPProduct? {
        entry.source.productId.flatMap { IAPProduct(rawValue: "com.hexbound.\($0)") }
    }

    var autoStatus: HeroHallStatus { wornKey == nil ? .worn : .owned }

    /// The hall on the stage: the one tried on, else the one worn; nil = the
    /// class's own room, which every card shows while no hall is worn.
    var stageHall: String? {
        hasPicked ? pickedKey : HeroHall.worn(wornKey, level: level)
    }

    private var previewEntry: HeroHallEntry? {
        guard !(hasPicked && pickedKey == nil) else { return nil }
        let key = hasPicked ? pickedKey : wornKey
        return key.flatMap { k in halls.first { $0.key == k } }
    }

    var previewStatus: HeroHallStatus { previewEntry.map(status(of:)) ?? autoStatus }

    var previewName: String { previewEntry?.name ?? classRoomName }

    /// The class's own room (`HeroClassScene`).
    private var classRoomName: String {
        switch character?.characterClass ?? .warrior {
        case .warrior: "War Forge"
        case .rogue: "Night Alley"
        case .mage: "Arcane Study"
        case .tank: "Gatehouse"
        }
    }

    /// The strip: the class's room first, then every hall this build can draw.
    var items: [AppearanceItem] {
        let classRoom = AppearanceItem(
            id: Self.classRoomID, name: classRoomName, art: .hall(nil), rarity: .common,
            tag: "YOUR CLASS", offer: autoStatus == .worn ? .worn : .owned
        )
        let rest: [AppearanceItem] = visibleHalls.map { entry in
            let price = entry.source.price ?? 0
            let offer: AppearanceOffer = switch status(of: entry) {
            case .worn: .worn
            case .owned: .owned
            case .gold(let p): .gold(p)
            case .gems(let p): .gems(p)
            case .money(let p): .money(p)
            case .level(let l): .locked("Opens at Level \(l)")
            case .earned(let how): .locked(how)
            }
            let rarity: ItemRarity = switch entry.source.kind {
            case "level": .common
            case "iap": .legendary
            case "dungeon": .rare
            case "feat": .epic
            default: .forPrice(price, gems: entry.source.currency == "gems")
            }
            let tag: String = switch entry.source.kind {
            case "level": "LEVEL \(entry.source.level ?? 1)"
            case "dungeon": "DUNGEON"
            case "feat": "TROPHY"
            default: "SHOP"
            }
            return AppearanceItem(id: entry.key, name: entry.name, art: .hall(entry.key), rarity: rarity, tag: tag, offer: offer)
        }
        return [classRoom] + rest
    }

    static let classRoomID = "class-room"

    var selectedID: String { (hasPicked ? pickedKey : wornKey) ?? Self.classRoomID }

    func pick(id: String) {
        pick(id == Self.classRoomID ? nil : id)
    }

    func pick(_ key: String?) {
        guard !hasPicked || pickedKey != key else { return }
        hasPicked = true
        pickedKey = key
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
    }

    func actOnPreview() {
        guard !isBuying else { return }
        let key = hasPicked ? pickedKey : wornKey
        switch previewStatus {
        case .worn, .level, .earned:
            return
        case .money:
            isAsking = true
        case .owned:
            wear(key, price: nil)
        case .gold(let p), .gems(let p):
            let currency: FlightCurrency = previewStatus == .gems(p) ? .gems : .gold
            let balance = currency == .gems ? (character?.gems ?? 0) : (character?.gold ?? 0)
            guard balance >= p else {
                if !appState.currencyFlights.refuse(currency, missing: p - balance) {
                    appState.showToast("Not enough \(currency == .gems ? "gems" : "gold")",
                                       subtitle: "\((p - balance).formatted()) more to buy \(previewName)",
                                       type: .error, actionLabel: "Shop") { [weak self] in
                        self?.appState.mainPath.append(AppRoute.shop)
                    }
                }
                return
            }
            isAsking = true
        }
    }

    /// The question's "Buy & Equip".
    func confirmPurchase() {
        guard isAsking else { return }
        isAsking = false
        let key = hasPicked ? pickedKey : wornKey
        switch previewStatus {
        case .gold(let p): wear(key, price: (.gold, p))
        case .gems(let p): wear(key, price: (.gems, p))
        case .money: if let entry = previewEntry { buy(entry) }
        case .owned: wear(key, price: nil)
        case .worn, .level, .earned: break
        }
    }

    // MARK: For money

    private func buy(_ entry: HeroHallEntry) {
        guard !isBuying, let product = Self.product(of: entry) else { return }
        isBuying = true
        Task {
            defer { isBuying = false }
            do {
                _ = try await StoreKitService.shared.purchase(productId: product.rawValue)
                delivered(entry)
            } catch {
                purchaseFailed(error, entry)
            }
        }
    }

    private func delivered(_ entry: HeroHallEntry) {
        markOwned(entry.key, true)
        SFXManager.shared.play(.uiPurchase)
        HapticManager.success()
        appState.showToast("\(entry.name) unlocked", subtitle: "Your hero stands and fights in it now", type: .reward)
        wear(entry.key, price: nil)
    }

    /// Once Apple has charged, "Retry" must never start a new purchase
    /// (`CurrencyPurchaseView.handlePurchaseFailure`).
    private func purchaseFailed(_ error: Error, _ entry: HeroHallEntry) {
        switch error as? StoreKitError {
        case .purchaseCancelled?:
            return
        case .pending?:
            appState.showToast("Waiting for approval", subtitle: "The hall arrives as soon as it's approved.", type: .info)
        case .deliveryDeferred?:
            appState.showToast("Payment received — delivery delayed",
                               subtitle: "It will arrive automatically. Retry to deliver it now.",
                               type: .error, actionLabel: "Retry") { [weak self] in
                self?.redeliver(entry)
            }
        case .unknownProduct?, .verificationFailed?:
            // Charged but undeliverable. No Retry on purpose: buying again would charge again.
            appState.showToast("Purchase couldn't be delivered",
                               subtitle: "Your receipt is saved. Please contact support.", type: .error)
        case .productNotFound?, .purchaseFailed?, nil:
            appState.showToast("Purchase failed", subtitle: "Check your connection and try again.",
                               type: .error, actionLabel: "Retry") { [weak self] in
                self?.buy(entry)
            }
        }
    }

    private func redeliver(_ entry: HeroHallEntry) {
        guard !isBuying else { return }
        isBuying = true
        Task {
            defer { isBuying = false }
            _ = await StoreKitService.shared.redeemUnfinished()
            await load()
            if halls.first(where: { $0.key == entry.key })?.owned == true {
                delivered(entry)
            } else {
                purchaseFailed(StoreKitError.deliveryDeferred, entry)
            }
        }
    }

    func load() async {
        guard let id = character?.id else { return }
        isLoading = halls.isEmpty
        defer { isLoading = false }
        do {
            let res: HeroHallsResponse = try await APIClient.shared.get(APIEndpoints.characterHall(id))
            halls = res.halls
            Self.cachedHalls = res.halls
            appState.currentCharacter?.heroHall = res.equipped
            if !hasPrices, halls.contains(where: { $0.source.kind == "iap" && !$0.owned }) {
                if StoreKitService.shared.products.isEmpty { await StoreKitService.shared.loadProducts() }
                hasPrices = !StoreKitService.shared.products.isEmpty
            }
        } catch {
            if halls.isEmpty {
                appState.showToast("Halls didn't load", subtitle: "Check your connection", type: .error,
                                   actionLabel: "Retry") { Task { await self.load() } }
            }
        }
    }

    // MARK: Wear (optimistic)

    private func wear(_ key: String?, price: (FlightCurrency, Int)?) {
        guard let char = character else { return }
        let prevHall = char.heroHall
        let prevGold = char.gold
        let prevGems = char.gems
        appState.currentCharacter?.heroHall = key
        var flown: FlightCurrency?
        if let (currency, p) = price {
            if currency == .gold { appState.currentCharacter?.gold = prevGold - p }
            else { appState.currentCharacter?.gems = (prevGems ?? 0) - p }
            if let key { markOwned(key, true) }
            flown = appState.currencyFlights.spend(currency, amount: p, to: Self.stageAnchor) ? currency : nil
            SFXManager.shared.play(.uiPurchase)
            HapticManager.success()
            if flown == nil {
                appState.showToast("\(previewName) unlocked", subtitle: "Your hero stands in it now", type: .reward)
            }
        } else {
            SFXManager.shared.play(.uiConfirm)
            HapticManager.selection()
        }

        Task { [weak self] in
            guard let self else { return }
            do {
                let res: HeroHallChangeResponse = try await APIClient.shared.patch(
                    APIEndpoints.characterHall(char.id),
                    body: HeroHallChangeRequest(hall: key)
                )
                appState.currentCharacter?.heroHall = res.equipped
                appState.currentCharacter?.gold = res.wallet.gold
                appState.currentCharacter?.gems = res.wallet.gems
            } catch {
                appState.currentCharacter?.heroHall = prevHall
                appState.currentCharacter?.gold = prevGold
                appState.currentCharacter?.gems = prevGems
                if price != nil, let key { markOwned(key, false) }
                if let flown { appState.currencyFlights.settle(flown) }
                let message = (error as? APIError)?.localizedDescription ?? "Couldn't change the hall"
                appState.showToast("Hall not changed", subtitle: message, type: .error, actionLabel: "Retry") {
                    self.wear(key, price: price)
                }
            }
        }
    }

    private func markOwned(_ key: String, _ owned: Bool) {
        guard let i = halls.firstIndex(where: { $0.key == key }) else { return }
        halls[i].owned = owned
        Self.cachedHalls = halls
    }
}
