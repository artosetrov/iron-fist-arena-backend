import SwiftUI

// MARK: - API shapes (GET / PATCH /api/characters/:id/frame)

struct PortraitFrameEntry: Decodable, Identifiable, Equatable {
    struct Source: Decodable, Equatable {
        let kind: String            // "shop" | "dungeon" | "rank"
        let currency: String?       // shop: "gold" | "gems"
        let price: Int?
        let dungeonName: String?
        let tierName: String?
    }

    let key: String
    let name: String
    var owned: Bool
    let source: Source

    var id: String { key }
}

private struct PortraitFramesResponse: Decodable {
    let equipped: String?
    let frames: [PortraitFrameEntry]
}

private struct PortraitFrameChangeRequest: Encodable {
    let frame: String?

    // `null` must reach the server (take the frame off), so encode it explicitly.
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(["frame": frame])
    }
}

private struct PortraitFrameChangeResponse: Decodable {
    struct Wallet: Decodable { let gold: Int; let gems: Int }
    let equipped: String?
    let purchased: String?
    let wallet: Wallet
}

/// What the player can do with a frame in the picker.
enum PortraitFrameStatus: Equatable {
    case equipped
    case owned
    case gold(Int)
    case gems(Int)
    case dungeon(String)    // clear this dungeon
    case rank(String)       // reach this arena tier

    var isLocked: Bool {
        switch self {
        case .dungeon, .rank: true
        default: false
        }
    }

    var spokenText: String {
        switch self {
        case .equipped: tr("Equipped", "Надето")
        case .owned: tr("Owned", "Есть")
        case .gold(let p): tr("\(p) gold", "\(p) золота")
        case .gems(let p): tr("\(p) gems", "\(p) камней")
        case .dungeon(let name): tr("Clear \(name) to earn", "Пройди, чтобы получить: \(name)")
        case .rank(let tier): tr("Reach \(tier) in the Arena to earn", "Дойди на арене до ранга \(tier), чтобы получить")
        }
    }
}

// MARK: - View model

/// The FRAMES tab of the appearance editor (docs/06_game_systems/PORTRAIT_FRAMES.md).
/// A try-on (2026-12-19, the canvas board "Рамка героя: примерка"): a tap on a
/// frame puts it on the hero at the top; one button then wears it, buys it (the
/// coins leave the wallet) or says how it is earned.
@MainActor @Observable
final class PortraitFramesViewModel {
    private let appState: AppState

    /// Kept across visits so the tab opens instantly; refreshed on every visit.
    private static var cachedFrames: [PortraitFrameEntry] = []

    var frames: [PortraitFrameEntry] = []
    var isLoading = false
    /// The frame tried on; nil with `hasPicked` = the standard arch.
    private(set) var pickedKey: String?
    private(set) var hasPicked = false
    /// The question before the frame on the stage is bought (`AppearancePurchaseCard`).
    var isAsking = false

    /// Where a purchase's coins fly to: the hero on the stage.
    static let stageAnchor = "portrait-frame-stage"

    init(appState: AppState) {
        self.appState = appState
        self.frames = Self.cachedFrames
    }

    var character: Character? { appState.currentCharacter }
    var equippedKey: String? { appState.currentCharacter?.portraitFrame }

    /// Only frames this build can draw.
    var visibleFrames: [PortraitFrameEntry] {
        frames.filter { PortraitFrameArt.named($0.key) != nil }
    }

    func status(of entry: PortraitFrameEntry) -> PortraitFrameStatus {
        if entry.key == equippedKey { return .equipped }
        if entry.owned { return .owned }
        switch entry.source.kind {
        case "shop":
            let price = entry.source.price ?? 0
            return entry.source.currency == "gems" ? .gems(price) : .gold(price)
        case "dungeon":
            return .dungeon(entry.source.dungeonName ?? tr("the dungeon", "подземелье"))
        default:
            return .rank(entry.source.tierName ?? tr("the next tier", "следующий ранг"))
        }
    }

    // MARK: Try-on

    /// What the stage shows: the frame tried on, else the one worn.
    var previewKey: String? { hasPicked ? pickedKey : equippedKey }

    var previewEntry: PortraitFrameEntry? {
        previewKey.flatMap { key in frames.first { $0.key == key } }
    }

    /// The standard arch reads as an owned frame (worn when nothing else is).
    var previewStatus: PortraitFrameStatus {
        if let entry = previewEntry { return status(of: entry) }
        return equippedKey == nil ? .equipped : .owned
    }

    var previewName: String { previewEntry?.name ?? tr("Standard", "Обычная") }

    /// The frame on the stage: the one tried on, else the one worn.
    var stageArt: PortraitFrameArt { PortraitFrameArt.worn(previewKey) }

    /// The strip: the standard arch first, then every frame this build can draw.
    var items: [AppearanceItem] {
        let standard = AppearanceItem(
            id: PortraitFrameArt.standardKey, name: tr("Standard", "Обычная"), art: .frame(.standard), rarity: .common,
            tag: tr("EVERY HERO HAS IT", "ЕСТЬ У КАЖДОГО ГЕРОЯ"), offer: equippedKey == nil ? .worn : .owned
        )
        let rest: [AppearanceItem] = visibleFrames.map { entry in
            let offer: AppearanceOffer = switch status(of: entry) {
            case .equipped: .worn
            case .owned: .owned
            case .gold(let p): .gold(p)
            case .gems(let p): .gems(p)
            case .dungeon(let name): .locked(tr("Clear \(name)", "Пройди: \(name)"))
            case .rank(let tier): .locked(tr("Reach \(tier) in the Arena", "Дойди на арене до ранга \(tier)"))
            }
            let rarity: ItemRarity
            let tag: String
            switch entry.source.kind {
            case "shop":
                rarity = .forPrice(entry.source.price ?? 0, gems: entry.source.currency == "gems")
                tag = tr("SHOP", "ЛАВКА")
            case "dungeon":
                rarity = .epic
                tag = tr("BOSS TROPHY", "ТРОФЕЙ С БОССА")
            default:
                rarity = .legendary
                tag = tr("ARENA TROPHY", "ТРОФЕЙ АРЕНЫ")
            }
            return AppearanceItem(
                id: entry.key, name: entry.name, art: .frame(PortraitFrameArt.worn(entry.key)),
                rarity: rarity, tag: tag, offer: offer
            )
        }
        return [standard] + rest
    }

    var selectedID: String { previewKey ?? PortraitFrameArt.standardKey }

    func pick(id: String) {
        pick(id == PortraitFrameArt.standardKey ? nil : id)
    }

    func pick(_ key: String?) {
        guard !hasPicked || pickedKey != key else { return }
        hasPicked = true
        pickedKey = key
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
    }

    /// The stage's button: wear, buy, or nothing (a trophy not earned yet).
    func actOnPreview() {
        switch previewStatus {
        case .equipped, .dungeon, .rank:
            return
        case .owned:
            wear(previewKey)
        case .gold(let p), .gems(let p):
            let currency: FlightCurrency = previewStatus == .gems(p) ? .gems : .gold
            let balance = currency == .gems ? (character?.gems ?? 0) : (character?.gold ?? 0)
            guard balance >= p else {
                // No dead end: the wallet answers, else a ribbon that leads to the shop.
                if !appState.currencyFlights.refuse(currency, missing: p - balance) {
                    appState.showToast(tr("Not enough \(currency == .gems ? "gems" : "gold")", "Не хватает \(currency == .gems ? "камней" : "золота")"),
                                       subtitle: tr("\((p - balance).formatted()) more to buy \(previewName)", "Ещё \((p - balance).formatted()), чтобы купить: \(previewName)"),
                                       type: .error, actionLabel: "Shop") { [weak self] in self?.openShop() }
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
        wear(previewKey)
    }

    func canAfford(_ status: PortraitFrameStatus) -> Bool {
        switch status {
        case .gold(let p): (character?.gold ?? 0) >= p
        case .gems(let p): (character?.gems ?? 0) >= p
        default: true
        }
    }

    func load() async {
        guard let id = character?.id else { return }
        isLoading = frames.isEmpty
        defer { isLoading = false }
        do {
            let res: PortraitFramesResponse = try await APIClient.shared.get(APIEndpoints.characterFrame(id))
            frames = res.frames
            Self.cachedFrames = res.frames
            appState.currentCharacter?.portraitFrame = res.equipped
        } catch {
            if frames.isEmpty {
                appState.showToast(tr("Frames didn't load", "Рамки не загрузились"), subtitle: tr("Check your connection", "Проверь связь"), type: .error, actionLabel: tr("Retry", "Ещё раз")) {
                    Task { await self.load() }
                }
            }
        }
    }

    func openShop() {
        appState.mainPath.append(AppRoute.shop)
    }

    // MARK: Wear (optimistic)

    private func wear(_ key: String?) {
        guard let char = character else { return }
        let entry = key.flatMap { k in frames.first { $0.key == k } }
        // Taking the frame off costs nothing: read it as an owned frame.
        let status: PortraitFrameStatus = entry.map { self.status(of: $0) } ?? .owned
        let prevFrame = char.portraitFrame
        let prevGold = char.gold
        let prevGems = char.gems

        appState.currentCharacter?.portraitFrame = key
        switch status {
        case .gold(let p): appState.currentCharacter?.gold = prevGold - p
        case .gems(let p): appState.currentCharacter?.gems = (prevGems ?? 0) - p
        default: break
        }
        let bought: Bool
        switch status {
        case .gold, .gems: bought = true
        default: bought = false
        }
        // The price leaves the wallet for the hero; with nowhere to fly, a ribbon.
        let flown: FlightCurrency? = bought ? flyPrice(status) : nil
        if bought, let entry {
            markOwned(entry.key, true)
            SFXManager.shared.play(.uiPurchase)
            HapticManager.success()
            if flown == nil {
                appState.showToast(tr("\(entry.name) unlocked", "\(entry.name.tr): открыто"), subtitle: tr("Your hero wears it into battle", "Твой герой идёт с ней в бой"), type: .reward)
            }
        } else {
            SFXManager.shared.play(.uiConfirm)
            HapticManager.selection()
        }

        Task { [weak self] in
            guard let self else { return }
            do {
                let res: PortraitFrameChangeResponse = try await APIClient.shared.patch(
                    APIEndpoints.characterFrame(char.id),
                    body: PortraitFrameChangeRequest(frame: key)
                )
                appState.currentCharacter?.portraitFrame = res.equipped
                appState.currentCharacter?.gold = res.wallet.gold
                appState.currentCharacter?.gems = res.wallet.gems
            } catch {
                appState.currentCharacter?.portraitFrame = prevFrame
                appState.currentCharacter?.gold = prevGold
                appState.currentCharacter?.gems = prevGems
                if bought, let entry { markOwned(entry.key, false) }
                if let flown { appState.currencyFlights.settle(flown) }
                let message = (error as? APIError)?.localizedDescription ?? tr("Couldn't change the frame", "Рамку сменить не удалось")
                appState.showToast(tr("Frame not changed", "Рамка не сменилась"), subtitle: message, type: .error, actionLabel: tr("Retry", "Ещё раз")) {
                    self.wear(key)
                }
            }
        }
    }

    private func flyPrice(_ status: PortraitFrameStatus) -> FlightCurrency? {
        switch status {
        case .gold(let p): return appState.currencyFlights.spend(.gold, amount: p, to: Self.stageAnchor) ? .gold : nil
        case .gems(let p): return appState.currencyFlights.spend(.gems, amount: p, to: Self.stageAnchor) ? .gems : nil
        default: return nil
        }
    }

    private func markOwned(_ key: String, _ owned: Bool) {
        guard let i = frames.firstIndex(where: { $0.key == key }) else { return }
        frames[i].owned = owned
        Self.cachedFrames = frames
    }
}
