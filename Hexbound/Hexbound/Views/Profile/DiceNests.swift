import SwiftUI

// MARK: - What a nest is (mirrors backend/src/lib/game/dice-nests.ts)

/// The border round each of a hero's two dice on the duel board (Art, 2026-12-27: "it
/// can be sold too, and some drop from bosses by the lore … and the other player sees
/// it"). None worn: the nest of the hall he stands in, or of his class's room. The
/// server owns the names, the prices and the lore; the app draws `duel-nest-<key>`.
enum DiceNest {
    /// The nest he chose, if this build can draw it; nil = his hall's.
    static func worn(_ key: String?) -> String? {
        guard let key, canDraw(key) else { return nil }
        return key
    }

    static func canDraw(_ key: String) -> Bool { NSDataAsset(name: "duel-nest-\(key)") != nil }
}

/// A nest's picture, read off the main thread and kept.
struct DiceNestImage: View {
    let key: String
    let side: CGFloat

    @MainActor private static let cache = NSCache<NSString, UIImage>()
    @State private var image: UIImage?

    var body: some View {
        ZStack {
            if let image {
                Image(uiImage: image)
                    .resizable()
                    .interpolation(.high)
            }
        }
        .frame(width: side, height: side)
        .task(id: key) {
            if let kept = Self.cache.object(forKey: key as NSString) {
                image = kept
                return
            }
            let key = key
            let read = await Task.detached { DuelHallArt.nest(key) }.value
            guard !Task.isCancelled else { return }
            if let read { Self.cache.setObject(read, forKey: key as NSString) }
            image = read
        }
        .accessibilityHidden(true)
    }
}

// MARK: - The board it lies on

/// Your half of the duel board: the mat on its wood, two nests and your two dice in
/// them. A tap throws the dice.
struct DiceNestBoard: View {
    let nest: String
    let characterClass: CharacterClass
    let width: CGFloat
    /// Off until the nests lie (`NestDropView`).
    var showsNests = true
    var showsDice = true
    var isLive = true

    @State private var faces = (0, 3)
    @State private var isInAir = false
    @State private var throwTask: Task<Void, Never>?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let aspect: CGFloat = 0.58
    /// A nest's side and the die in it, as shares of the board's width.
    private static let nestShare: CGFloat = 0.36
    private static let dieShare: CGFloat = 0.21

    private var mat: DiceTableMat {
        .resolve(serverKey: nil, opponentType: .pvp, defenderClass: characterClass)
    }

    var body: some View {
        let height = width * Self.aspect
        ZStack {
            Image(mat.asset)
                .resizable()
                .scaledToFill()
                .frame(width: width - 24, height: height - 28)
                .brightness(-0.08)
                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.radiusMD))
            HStack(spacing: width * 0.1) {
                place(.attack, face: faces.0, tilt: -3)
                place(.guardDie, face: faces.1, tilt: 2)
            }
        }
        // The board shows more of itself in front than behind.
        .offset(y: -4)
        .frame(width: width, height: height)
        .background(wood)
        .rotation3DEffect(.degrees(reduceMotion ? 0 : 16), axis: (x: 1, y: 0, z: 0), perspective: 0.45)
        .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.85), radius: 16, y: 12)
        .contentShape(Rectangle())
        .onTapGesture { if isLive { roll() } }
        .onDisappear { throwTask?.cancel() }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Your two dice in their nests")
        .accessibilityAction(named: "Roll") { if isLive { roll() } }
    }

    /// The board itself: the duel's dark wood, its front edge in the light.
    private var wood: some View {
        let shape = RoundedRectangle(cornerRadius: LayoutConstants.cardRadius)
        return shape
            .fill(LinearGradient(stops: [
                .init(color: DarkFantasyTheme.duelBoard, location: 0.88),
                .init(color: DarkFantasyTheme.duelBoardEdge, location: 0.92),
                .init(color: DarkFantasyTheme.bgAbyss, location: 1),
            ], startPoint: .top, endPoint: .bottom))
            .overlay(shape.strokeBorder(DarkFantasyTheme.duelBoardEdge, lineWidth: 2))
    }

    private func place(_ kind: DiceKind, face: Int, tilt: Double) -> some View {
        let side = width * Self.nestShare, die = width * Self.dieShare
        return ZStack {
            RoundedRectangle(cornerRadius: side * 0.1)
                .fill(DarkFantasyTheme.bgAbyss.opacity(0.62))
                .frame(width: side * 0.72, height: side * 0.72)
            if showsNests {
                DiceNestImage(key: nest, side: side)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.75), radius: 3, y: 3)
                    .id(nest)
                    .transition(reduceMotion ? .opacity : .scale(scale: 1.7).combined(with: .opacity))
            }
            if showsDice {
                DiceDieView(kind: kind, face: face, runeAsset: nil, size: die, tumbling: isInAir, look: .standard(characterClass))
                    .rotationEffect(.degrees(isInAir ? tilt * 12 : tilt))
                    .scaleEffect(isInAir ? 1.35 : 1)
                    .offset(y: isInAir ? -side * 0.55 : 0)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.8), radius: isInAir ? 12 : 4, y: isInAir ? side * 0.5 : 4)
                    .transition(reduceMotion ? .opacity : .offset(y: -side * 1.4).combined(with: .opacity))
            }
        }
        .frame(width: side, height: side)
    }

    private func roll() {
        guard !isInAir, showsDice else { return }
        SFXManager.shared.play(.diceShake)
        HapticManager.selection()
        throwTask = Task {
            withAnimation(.easeOut(duration: 0.28)) { isInAir = true }
            try? await Task.sleep(for: .milliseconds(reduceMotion ? 150 : 430))
            guard !Task.isCancelled else { return }
            faces = (Int.random(in: 0..<6), Int.random(in: 0..<6))
            withAnimation(.easeIn(duration: 0.18)) { isInAir = false }
            try? await Task.sleep(for: .milliseconds(170))
            guard !Task.isCancelled else { return }
            SFXManager.shared.play(.diceHit)
        }
    }
}

/// The NESTS stage: the board, and behind its far edge the boss who keeps this one.
struct DiceNestStage: View {
    let nest: String
    /// The portrait of the boss who drops it; nil = it is sold, or a hall's.
    let boss: String?
    /// He is dead and it is yours.
    let isTaken: Bool
    let characterClass: CharacterClass
    let plateHeight: CGFloat

    var body: some View {
        // The later dungeons' bosses come from the App Store on demand: asked for, he
        // rises when his picture lands.
        let portrait = boss.flatMap { EnemyPortraitResolver.bossAsset(named: $0) }
        GeometryReader { geo in
            let room = geo.size.height - plateHeight
            // On a short phone the board takes more of the room, the boss less.
            let share: CGFloat = room < 220 ? 0.7 : 0.62
            let width = min(geo.size.width - 2 * LayoutConstants.screenPadding, room * share / DiceNestBoard.aspect, 400)
            let height = width * DiceNestBoard.aspect
            let head = min(width * 0.66, room - height * 0.72)
            ZStack(alignment: .bottom) {
                if let portrait, head > 40 {
                    Image(portrait)
                        .resizable()
                        .scaledToFit()
                        .frame(width: head, height: head)
                        .grayscale(isTaken ? 0.9 : 0)
                        .brightness(isTaken ? -0.3 : 0)
                        .shadow(color: DarkFantasyTheme.bgAbyss, radius: 14)
                        .offset(y: -height * 0.72)
                        .id(portrait)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                DiceNestBoard(nest: nest, characterClass: characterClass, width: width)
            }
            .animation(MotionConstants.snappy, value: nest)
            .frame(width: geo.size.width, height: room, alignment: .bottom)
        }
    }
}

// MARK: - API shapes (GET / PATCH /api/characters/:id/nest)

struct DiceNestEntry: Decodable, Identifiable, Equatable {
    struct Source: Decodable, Equatable {
        let kind: String            // "shop" | "boss" | "hall"
        var currency: String?
        var price: Int?
        var boss: String?
        var dungeonId: String?
        var dungeonName: String?
        var hallName: String?
    }

    let key: String
    let name: String
    let rarity: String
    let lore: String
    var owned: Bool
    let source: Source

    var id: String { key }
    var itemRarity: ItemRarity { ItemRarity(rawValue: rarity) ?? .common }
    /// "Tomb Rat King" → `boss-tomb-rat-king-portrait`.
    var bossPortrait: String? {
        source.boss.map { "boss-\($0.lowercased().replacingOccurrences(of: " ", with: "-"))-portrait" }
    }
}

private struct DiceNestsResponse: Decodable {
    let equipped: String?
    let nests: [DiceNestEntry]
}

struct DiceNestChangeRequest: Encodable {
    let nest: String?

    // `null` must reach the server (back to the hall's), so encode it explicitly.
    func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        try c.encode(["nest": nest])
    }
}

struct DiceNestChangeResponse: Decodable {
    struct Wallet: Decodable { let gold: Int; let gems: Int }
    let equipped: String?
    let wallet: Wallet
}

/// The nest that fell out of a boss (`nest_won` of `/pvp/match/complete`).
struct DiceNestWon: Codable, Equatable, Sendable {
    let key: String
    let name: String
    let rarity: String
    let lore: String
    let boss: String
    /// Which win over him this was, and the chance it had.
    let kill: Int
    let chance: Int
}

// MARK: - View model

/// The NESTS tab of the appearance editor: a try-on like HALLS. The first slot is the
/// nest of the hall he stands in.
@MainActor @Observable
final class DiceNestsViewModel {
    private let appState: AppState
    private let cache: GameDataCache
    private static var cachedNests: [DiceNestEntry] = []

    /// Only those this build can draw.
    var nests: [DiceNestEntry] = []
    /// The nest tried on; nil with `hasPicked` = the hall's own.
    private(set) var pickedKey: String?
    private(set) var hasPicked = false
    /// The question before the nest on the stage is bought (`AppearancePurchaseCard`).
    var isAsking = false

    static let stageAnchor = "dice-nest-stage"
    static let ownID = "hall-nest"

    init(appState: AppState, cache: GameDataCache) {
        self.appState = appState
        self.cache = cache
        self.nests = Self.cachedNests
    }

    private var character: Character? { appState.currentCharacter }
    private var wornKey: String? { DiceNest.worn(character?.diceNest) }

    /// The nest that comes with where he stands.
    private var hallNest: String {
        HeroHall.worn(character?.heroHall, level: character?.level ?? 1) ?? DuelHall.room(of: character?.characterClass)
    }

    private var stageKey: String? { hasPicked ? pickedKey : wornKey }
    private var stageEntry: DiceNestEntry? { stageKey.flatMap { key in nests.first { $0.key == key } } }

    var stageNest: String { stageKey ?? hallNest }
    var stageBoss: String? { stageEntry?.bossPortrait }
    var isStageTaken: Bool { stageEntry?.owned == true }
    var lore: String { stageEntry?.lore ?? tr("The nest of the hall you stand in. It changes with the hall.", "Гнездо зала, в котором ты стоишь. Меняется вместе с залом.") }

    /// The room behind the board: the boss's dungeon, the nest's own hall, else his.
    var stageRoom: String? {
        if let dungeon = stageEntry?.source.dungeonId { return dungeon.replacingOccurrences(of: "_", with: "-") }
        if let key = stageKey, UIImage(named: HeroHall.asset(key)) != nil { return key }
        return HeroHall.worn(character?.heroHall, level: character?.level ?? 1)
    }

    var selectedID: String { stageKey ?? Self.ownID }

    var items: [AppearanceItem] {
        let worn = wornKey
        let own = AppearanceItem(id: Self.ownID, name: tr("Your Hall's Nest", "Гнездо твоего зала"), art: .nest(hallNest), rarity: .common,
                                 tag: tr("WITH YOUR HALL", "С ТВОИМ ЗАЛОМ"), offer: worn == nil ? .worn : .owned)
        return [own] + nests.map { nest -> AppearanceItem in
            let tag: String = switch nest.source.kind {
            case "boss": (nest.owned ? tr("TAKEN FROM ", "ВЗЯТО У: ") : tr("DROPS FROM ", "ПАДАЕТ С: ")) + (nest.source.boss ?? tr("A BOSS", "БОСС")).uppercased()
            case "hall": tr("WITH A HALL", "С ЗАЛОМ")
            default: tr("SHOP", "ЛАВКА")
            }
            return AppearanceItem(id: nest.key, name: nest.name, art: .nest(nest.key), rarity: nest.itemRarity, tag: tag, offer: offer(of: nest, worn: worn))
        }
    }

    private func offer(of nest: DiceNestEntry, worn: String?) -> AppearanceOffer {
        if nest.key == worn { return .worn }
        if nest.owned { return .owned }
        switch nest.source.kind {
        case "boss": return .hunt(nest.source.boss ?? tr("its boss", "его босс"))
        case "shop": return nest.source.currency == "gems" ? .gems(nest.source.price ?? 0) : .gold(nest.source.price ?? 0)
        default: return .locked(tr("Comes with \(nest.source.hallName ?? "its hall")", "Идёт вместе с: \(nest.source.hallName ?? "свой зал")"))
        }
    }

    func pick(id: String) {
        let key = id == Self.ownID ? nil : id
        guard !hasPicked || pickedKey != key else { return }
        hasPicked = true
        pickedKey = key
        SFXManager.shared.play(.uiTap)
        HapticManager.selection()
    }

    func actOnPreview() {
        guard let nest = stageEntry else {
            if wornKey != nil { wear(nil, price: nil) }
            return
        }
        switch offer(of: nest, worn: wornKey) {
        case .owned:
            wear(nest.key, price: nil)
        case .hunt:
            hunt(nest)
        case .gold(let price):
            ask(.gold, price: price, balance: character?.gold ?? 0, name: nest.name)
        case .gems(let price):
            ask(.gems, price: price, balance: character?.gems ?? 0, name: nest.name)
        case .worn, .money, .locked:
            break
        }
    }

    private func ask(_ currency: FlightCurrency, price: Int, balance: Int, name: String) {
        guard balance < price else {
            isAsking = true
            return
        }
        let missing = price - balance
        if !appState.currencyFlights.refuse(currency, missing: missing) {
            appState.showToast(tr("Not enough \(currency == .gems ? "gems" : "gold")", "Не хватает \(currency == .gems ? "камней" : "золота")"),
                               subtitle: tr("\(missing.formatted()) more to buy \(name)", "Ещё \(missing.formatted()), чтобы купить: \(name)"),
                               type: .error, actionLabel: "Shop") { [weak self] in
                self?.appState.mainPath.append(AppRoute.shop)
            }
        }
    }

    /// To his dungeon if the hero has been there, else to the map that says how to get in.
    private func hunt(_ nest: DiceNestEntry) {
        SFXManager.shared.play(.uiConfirm)
        guard let dungeon = nest.source.dungeonId, (cache.dungeonProgress[dungeon] ?? 0) > 0 else {
            appState.mainPath.append(AppRoute.dungeonMap)
            return
        }
        appState.selectedDungeonId = dungeon
        appState.mainPath.append(LivingWorlds.isReady(dungeon) ? AppRoute.dungeonTrail : AppRoute.dungeonRoom)
    }

    /// The question's "Buy & Equip".
    func confirmPurchase() {
        guard isAsking else { return }
        isAsking = false
        guard let nest = stageEntry else { return }
        switch offer(of: nest, worn: wornKey) {
        case .gold(let price): wear(nest.key, price: (.gold, price))
        case .gems(let price): wear(nest.key, price: (.gems, price))
        case .owned: wear(nest.key, price: nil)
        case .worn, .money, .locked, .hunt: break
        }
    }

    func load() async {
        guard let id = character?.id else { return }
        do {
            let res: DiceNestsResponse = try await APIClient.shared.get(APIEndpoints.characterNest(id))
            nests = res.nests.filter { DiceNest.canDraw($0.key) }
            Self.cachedNests = nests
            appState.currentCharacter?.diceNest = res.equipped
        } catch {
            if nests.isEmpty {
                appState.showToast(tr("Nests didn't load", "Гнёзда не загрузились"), subtitle: tr("Check your connection", "Проверь связь"), type: .error,
                                   actionLabel: tr("Retry", "Ещё раз")) { Task { await self.load() } }
            }
        }
    }

    // MARK: Wear (optimistic)

    private func wear(_ key: String?, price: (FlightCurrency, Int)?) {
        guard let char = character else { return }
        let name = nests.first { $0.key == key }?.name ?? tr("Nest", "Гнездо")
        appState.currentCharacter?.diceNest = key
        var flown: FlightCurrency?
        if let (currency, cost) = price {
            if currency == .gold { appState.currentCharacter?.gold = char.gold - cost }
            else { appState.currentCharacter?.gems = (char.gems ?? 0) - cost }
            if let key { markOwned(key, true) }
            flown = appState.currencyFlights.spend(currency, amount: cost, to: Self.stageAnchor) ? currency : nil
            SFXManager.shared.play(.uiPurchase)
            HapticManager.success()
            if flown == nil {
                appState.showToast(tr("\(name) unlocked", "\(name): открыто"), subtitle: tr("Your dice lie in it now", "Теперь твои кости лежат в нём"), type: .reward)
            }
        } else {
            SFXManager.shared.play(.diceHit)
            HapticManager.selection()
        }

        Task { [weak self] in
            guard let self else { return }
            do {
                let res: DiceNestChangeResponse = try await APIClient.shared.patch(
                    APIEndpoints.characterNest(char.id), body: DiceNestChangeRequest(nest: key)
                )
                appState.currentCharacter?.diceNest = res.equipped
                appState.currentCharacter?.gold = res.wallet.gold
                appState.currentCharacter?.gems = res.wallet.gems
            } catch {
                appState.currentCharacter?.diceNest = char.diceNest
                appState.currentCharacter?.gold = char.gold
                appState.currentCharacter?.gems = char.gems
                if price != nil, let key { markOwned(key, false) }
                if let flown { appState.currencyFlights.settle(flown) }
                let message = (error as? APIError)?.localizedDescription ?? tr("Couldn't change the nest", "Гнездо сменить не удалось")
                appState.showToast(tr("Nest not changed", "Гнездо не сменилось"), subtitle: message, type: .error, actionLabel: tr("Retry", "Ещё раз")) {
                    self.wear(key, price: price)
                }
            }
        }
    }

    private func markOwned(_ key: String, _ owned: Bool) {
        guard let i = nests.firstIndex(where: { $0.key == key }) else { return }
        nests[i].owned = owned
        Self.cachedNests = nests
    }
}
