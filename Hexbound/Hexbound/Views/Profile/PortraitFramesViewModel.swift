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
        case .equipped: "Equipped"
        case .owned: "Owned"
        case .gold(let p): "\(p) gold"
        case .gems(let p): "\(p) gems"
        case .dungeon(let name): "Clear \(name) to earn"
        case .rank(let tier): "Reach \(tier) in the Arena to earn"
        }
    }
}

// MARK: - View model

/// The FRAMES tab of the appearance editor (docs/06_game_systems/PORTRAIT_FRAMES.md).
/// Owned frames equip on tap; shop frames go through a confirmation sheet and
/// are bought + worn in one call; dungeon and rank frames say how to earn them.
@MainActor @Observable
final class PortraitFramesViewModel {
    private let appState: AppState

    /// Kept across visits so the tab opens instantly; refreshed on every visit.
    private static var cachedFrames: [PortraitFrameEntry] = []

    var frames: [PortraitFrameEntry] = []
    var isLoading = false
    /// A shop frame waiting for the purchase sheet's confirmation.
    var pendingPurchase: PortraitFrameEntry?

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
            return .dungeon(entry.source.dungeonName ?? "the dungeon")
        default:
            return .rank(entry.source.tierName ?? "the next tier")
        }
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
                appState.showToast("Frames didn't load", subtitle: "Check your connection", type: .error, actionLabel: "Retry") {
                    Task { await self.load() }
                }
            }
        }
    }

    // MARK: Taps

    func tap(_ entry: PortraitFrameEntry) {
        let status = status(of: entry)
        switch status {
        case .equipped:
            return
        case .owned:
            wear(entry.key)
        case .gold, .gems:
            HapticManager.light()
            SFXManager.shared.play(.uiTap)
            pendingPurchase = entry
        case .dungeon(let name):
            HapticManager.light()
            appState.showToast("\(entry.name) is a dungeon trophy", subtitle: "Clear \(name) to earn it", type: .info)
        case .rank(let tier):
            HapticManager.light()
            appState.showToast("\(entry.name) is an arena trophy", subtitle: "Reach \(tier) in the Arena to earn it", type: .info)
        }
    }

    func openShop() {
        appState.mainPath.append(AppRoute.shop)
    }

    func takeOff() {
        guard equippedKey != nil else { return }
        wear(nil)
    }

    func confirmPurchase() {
        guard let entry = pendingPurchase else { return }
        pendingPurchase = nil
        wear(entry.key)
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
        if bought, let entry {
            markOwned(entry.key, true)
            SFXManager.shared.play(.uiPurchase)
            HapticManager.success()
            appState.showToast("\(entry.name) unlocked", subtitle: "Your hero wears it into battle", type: .reward)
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
                let message = (error as? APIError)?.localizedDescription ?? "Couldn't change the frame"
                appState.showToast("Frame not changed", subtitle: message, type: .error, actionLabel: "Retry") {
                    self.wear(key)
                }
            }
        }
    }

    private func markOwned(_ key: String, _ owned: Bool) {
        guard let i = frames.firstIndex(where: { $0.key == key }) else { return }
        frames[i].owned = owned
        Self.cachedFrames = frames
    }
}
