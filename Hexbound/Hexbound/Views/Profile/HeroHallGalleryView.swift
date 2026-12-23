import SwiftUI

// MARK: - Catalog (mirrors backend/src/lib/game/hero-halls.ts)

/// The painted room a hero stands in on his card — the hero page, his profile
/// as other players see it, his card on the arena (Art, 2026-12-19). One opens
/// every ten levels; more are bought as decoration, like portrait frames.
enum HeroHall {
    /// Level halls, lowest first: (key, level).
    static let levelHalls: [(key: String, level: Int)] = [
        ("cell", 1), ("barracks", 10), ("war-chamber", 20), ("throne", 30), ("hoard", 40),
    ]

    static func asset(_ key: String) -> String { "hall-\(key)" }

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
        let kind: String            // "level" | "shop"
        let level: Int?
        let currency: String?       // shop: "gold" | "gems"
        let price: Int?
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
    case level(Int)     // reach this level

    var spokenText: String {
        switch self {
        case .worn: "In use"
        case .owned: "Owned"
        case .gold(let p): "\(p) gold"
        case .gems(let p): "\(p) gems"
        case .level(let l): "Opens at level \(l)"
        }
    }
}

// MARK: - View model

/// The HALLS tab of the appearance editor: a try-on like FRAMES. A tap puts
/// the hall behind the hero at the top; one button wears it, buys it or says
/// at which level it opens. AUTO follows the hero's level.
@MainActor @Observable
final class HeroHallsViewModel {
    private let appState: AppState
    private static var cachedHalls: [HeroHallEntry] = []

    var halls: [HeroHallEntry] = []
    var isLoading = false
    /// The hall tried on; nil with `hasPicked` = AUTO (by level).
    private(set) var pickedKey: String?
    private(set) var hasPicked = false

    static let stageAnchor = "hero-hall-stage"

    init(appState: AppState) {
        self.appState = appState
        self.halls = Self.cachedHalls
    }

    var character: Character? { appState.currentCharacter }
    var wornKey: String? { character?.heroHall }
    var level: Int { character?.level ?? 1 }

    var visibleHalls: [HeroHallEntry] {
        halls.filter { UIImage(named: HeroHall.asset($0.key)) != nil }
    }

    func status(of entry: HeroHallEntry) -> HeroHallStatus {
        if entry.key == wornKey { return .worn }
        if entry.source.kind == "level" {
            let need = entry.source.level ?? 1
            return level >= need ? .owned : .level(need)
        }
        if entry.owned { return .owned }
        let price = entry.source.price ?? 0
        return entry.source.currency == "gems" ? .gems(price) : .gold(price)
    }

    var autoStatus: HeroHallStatus { wornKey == nil ? .worn : .owned }

    /// The hall the stage shows.
    var previewHall: String {
        if hasPicked { return pickedKey ?? HeroHall.forLevel(level) }
        return HeroHall.shown(worn: wornKey, level: level)
    }

    private var previewEntry: HeroHallEntry? {
        guard !(hasPicked && pickedKey == nil) else { return nil }
        let key = hasPicked ? pickedKey : wornKey
        return key.flatMap { k in halls.first { $0.key == k } }
    }

    var previewStatus: HeroHallStatus { previewEntry.map(status(of:)) ?? autoStatus }

    var previewName: String {
        if let e = previewEntry { return e.name }
        let auto = HeroHall.forLevel(level)
        return halls.first { $0.key == auto }?.name ?? "By level"
    }

    var previewHow: String {
        guard let entry = previewEntry else {
            return "By level: a grander hall opens every ten levels."
        }
        switch status(of: entry) {
        case .worn, .owned: return "Yours. Seen on your hero page, your profile and your arena card."
        case .gold(let p): return "Shop · \(p.formatted()) gold."
        case .gems(let p): return "Shop · \(p.formatted()) gems."
        case .level(let l): return "Opens at level \(l)."
        }
    }

    func pick(_ key: String?) {
        guard !hasPicked || pickedKey != key else { return }
        hasPicked = true
        pickedKey = key
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
    }

    func actOnPreview() {
        let key = hasPicked ? pickedKey : wornKey
        switch previewStatus {
        case .worn, .level:
            return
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
            wear(key, price: (currency, p))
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

// MARK: - View

/// HALLS tab: the hero standing in the hall tried on, its name, how it is got,
/// one button and the wallet; below, every hall as a tile (AUTO first).
struct HeroHallGalleryView: View {
    @Bindable var vm: HeroHallsViewModel

    private static let stageSize = CGSize(width: 150, height: 250)
    private static let thumbWidth: CGFloat = 84

    private let columns = Array(
        repeating: GridItem(.flexible(), spacing: LayoutConstants.spaceSM),
        count: 3
    )

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: LayoutConstants.sectionGap) {
                HStack(alignment: .top, spacing: LayoutConstants.spaceMD) {
                    stage
                    info
                }

                if vm.isLoading && vm.visibleHalls.isEmpty {
                    HexPulseLoader(.compact)
                        .tint(DarkFantasyTheme.gold)
                        .frame(maxWidth: .infinity)
                        .padding(.top, LayoutConstants.spaceLG)
                } else {
                    LazyVGrid(columns: columns, spacing: LayoutConstants.spaceMS) {
                        tile(key: nil, hall: HeroHall.forLevel(vm.level), name: "By level", status: vm.autoStatus)
                        ForEach(vm.visibleHalls) { entry in
                            tile(key: entry.key, hall: entry.key, name: entry.name, status: vm.status(of: entry))
                        }
                    }
                }

                Text("Cosmetic only — stats don't change. Other players see your hall on your profile and your arena card. Bought halls stay on the account.")
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
            .padding(.top, LayoutConstants.spaceSM)
            .padding(.bottom, LayoutConstants.spaceMD)
        }
        .task { await vm.load() }
    }

    // MARK: Stage

    @ViewBuilder
    private var stage: some View {
        ZStack(alignment: .bottom) {
            Image(HeroHall.asset(vm.previewHall))
                .resizable()
                .scaledToFill()
                .frame(width: Self.stageSize.width, height: Self.stageSize.height)
                .clipped()
            LinearGradient(colors: [.clear, DarkFantasyTheme.bgAbyss.opacity(0.7)], startPoint: .center, endPoint: .bottom)
            if let char = vm.character {
                // The hero as the card shows him in this hall: in his own frame,
                // on his class backdrop. Skins are painted on a backdrop, not cut
                // out, so set bare on the room they read as a dark slab
                // (Art, 2026-12-21: "не вытравлена аватарка").
                let windowW: CGFloat = 96
                let tile = CGSize(width: windowW, height: (windowW * LayoutConstants.heroFrameWindowAspect).rounded())
                AvatarImageView(skinKey: char.avatar, characterClass: char.characterClass, size: windowW, standsInFrame: true)
                    .frame(width: tile.width, height: tile.height)
                    .background(HeroCardMat(characterClass: char.characterClass, size: tile))
                    .clipped()
                    .portraitFrame(PortraitFrameArt.worn(char.portraitFrame), tile: tile)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: 8, y: 4)
                    .padding(.bottom, LayoutConstants.spaceLG)
            }
        }
        .frame(width: Self.stageSize.width, height: Self.stageSize.height)
        .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
        .overlay(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD).stroke(DarkFantasyTheme.borderOrnament, lineWidth: 2))
        .animation(.easeInOut(duration: MotionConstants.fast), value: vm.previewHall)
        .flightAnchor(HeroHallsViewModel.stageAnchor)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Your hero in the \(vm.previewName)")
    }

    // MARK: Info

    private var info: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceSM) {
            Text("Hall of the Hero")
                .font(DarkFantasyTheme.body.weight(.semibold))
                .foregroundStyle(DarkFantasyTheme.textTertiary)
            Text(vm.previewName)
                .font(DarkFantasyTheme.title)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .lineLimit(2)
                .minimumScaleFactor(0.7)
            Text(vm.previewHow)
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .fixedSize(horizontal: false, vertical: true)

            actionButton
                .padding(.top, LayoutConstants.space2XS)

            if let char = vm.character {
                CurrencyDisplay(gold: char.gold, gems: char.gems ?? 0, size: .compact)
                    .wallet()
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private var actionButton: some View {
        switch vm.previewStatus {
        case .worn:
            Button("In Use") {}
                .buttonStyle(.primary)
                .disabled(true)
        case .owned:
            Button("Use") { vm.actOnPreview() }
                .buttonStyle(.primary)
        case .gold(let price):
            Button { vm.actOnPreview() } label: { buyLabel(price: price, gems: false) }
                .buttonStyle(.primary)
                .accessibilityLabel("Buy for \(price) gold")
        case .gems(let price):
            Button { vm.actOnPreview() } label: { buyLabel(price: price, gems: true) }
                .buttonStyle(.primary)
                .accessibilityLabel("Buy for \(price) gems")
        case .level(let l):
            Button("LEVEL \(l)") {}
                .buttonStyle(.ghost)
                .disabled(true)
        }
    }

    private func buyLabel(price: Int, gems: Bool) -> some View {
        HStack(spacing: LayoutConstants.spaceXS) {
            Text("Buy")
            Image(gems ? "icon-gems" : "icon-gold")
                .resizable()
                .scaledToFit()
                .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                .accessibilityHidden(true)
            Text(price.formatted())
        }
    }

    // MARK: Tiles

    private func tile(key: String?, hall: String, name: String, status: HeroHallStatus) -> some View {
        let tried = vm.hasPickedKey(key)
        let locked: Bool = { if case .level = status { return true } else { return false } }()
        return Button {
            vm.pick(key)
        } label: {
            VStack(spacing: LayoutConstants.spaceXS) {
                Image(HeroHall.asset(hall))
                    .resizable()
                    .scaledToFill()
                    .frame(width: Self.thumbWidth, height: Self.thumbWidth * 1.3)
                    .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                    .overlay {
                        if locked {
                            ZStack {
                                DarkFantasyTheme.bgAbyss.opacity(0.55)
                                Image("icon-padlock")
                                    .resizable()
                                    .frame(width: 28, height: 28)
                            }
                            .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusSM))
                        }
                    }
                Text(name)
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(DarkFantasyTheme.textPrimary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                statusLabel(status)
                    .frame(height: LayoutConstants.iconMD)
            }
            .padding(.vertical, LayoutConstants.spaceMS)
            .padding(.horizontal, LayoutConstants.spaceSM + 2)
            .frame(maxWidth: .infinity)
            .background(ForgedPanel(small: true))
            .overlay {
                if tried {
                    GeometryReader { geo in
                        ItemSlotCorners(side: geo.size.width, height: geo.size.height)
                    }
                }
            }
        }
        .buttonStyle(ItemSlotPressStyle())
        .accessibilityLabel("\(name), \(status.spokenText)")
        .accessibilityAddTraits(tried ? .isSelected : [])
    }

    @ViewBuilder
    private func statusLabel(_ status: HeroHallStatus) -> some View {
        switch status {
        case .worn:
            Text("In Use").font(DarkFantasyTheme.body.weight(.semibold)).foregroundStyle(DarkFantasyTheme.goldBright)
        case .owned:
            Text("Owned").font(DarkFantasyTheme.body.weight(.semibold)).foregroundStyle(DarkFantasyTheme.success)
        case .gold(let p):
            CurrencyDisplay(gold: p, size: .mini, currencyType: .gold, animated: false)
        case .gems(let p):
            CurrencyDisplay(gold: 0, gems: p, size: .mini, currencyType: .gems, animated: false)
        case .level(let l):
            Text("LV \(l)").font(DarkFantasyTheme.body.weight(.semibold)).foregroundStyle(DarkFantasyTheme.textSecondary)
        }
    }
}

extension HeroHallsViewModel {
    /// Whether the tile for `key` (nil = AUTO) is the one on the stage.
    func hasPickedKey(_ key: String?) -> Bool {
        if hasPicked { return pickedKey == key }
        return wornKey == key
    }
}
