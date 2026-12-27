import SwiftUI
import WebKit

/// A spot's own business beyond the wall: a puzzle, a throw of the dice, a
/// steady hand. Each one is still the playable prototype, run from the page
/// bundled in `Resources/Deeds` and opened at that spot, but the purse is the
/// server's: what a go costs, whether the place still pays today and how much
/// (`/api/world/deeds`, ECONOMY_RULES R20). The page sells nothing and shows
/// only what the server paid. Debug builds only.
///
/// A place that is a fight is not played on the page (Art, 2026-12-26: "a dice
/// fight, as in the arena; everywhere in the game the fights are only that
/// fight"): its go names who waits there and the arena's dice duel is pushed
/// (`OpenWorldView.fight`, `WorldDeedGo.rival`).
struct WorldDeed: Identifiable, Equatable {
    /// The spot's id in the prototype and on the server.
    let id: String
    let name: String
    /// The go the server has opened. nil while the server pays nobody for
    /// deeds: then it is played for nothing.
    var go: WorldDeedGo?

    init(spot: WorldSpot) {
        id = Self.ids[spot.art] ?? spot.art
        name = spot.name
    }

    /// Two spots go by another name in the prototype.
    private static let ids = ["chest": "wreck", "dice": "cross"]

    /// The places that are fights: the Crossroads, where another player's hero
    /// waits. The server's table says the same (`WorldDeedOffer.duel`); this is
    /// what the app knows while the server keeps the deeds shut.
    private static let duels: Set<String> = ["cross"]

    /// Fought on the arena's dice board, not played on the page.
    func isDuel(_ offer: WorldDeedOffer?) -> Bool {
        offer?.duel ?? Self.duels.contains(id)
    }

    /// The task's name, as on its page, and its rule in one line, for the card.
    var task: (name: String, rule: String) { Self.tasks[id] ?? (name, "") }

    private static let tasks: [String: (name: String, rule: String)] = [
        "stones": ("The Five", "No two in one line."),
        "sword": ("Pull", "Three pulls. Time them."),
        "pines": ("The Trail", "One line through the woods."),
        "lantern": ("Light the Torch", "Take its fire with you."),
        "bones": ("Dice by the Fire", "Beat the hunter's hand."),
        "wreck": ("The Bone Lock", "Open it before the tries run out."),
        "rock": ("Check the Tide", "Find where it stands today."),
        "shallows": ("Low Tide", "Grab what shines. Run."),
        "burrow": ("Keep Quiet", "Pull the roots. Wake nothing."),
        "cart": ("Sort the Load", "Gold, bones and ore apart."),
        "colossus": ("Rivets", "Three of a kind come off."),
        "ice": ("Find Your Own", "Know the faces in the ice."),
        "graves": ("Lay the Slabs", "A full row sinks."),
        "cross": ("The One Who Waits", "Another hero. One duel."),
        "mill": ("Millstones", "Grind like with like."),
        "camp": ("One Throw", "Past the guards. Stop in time."),
        "skull": ("The Dig", "The numbers lead to the bones."),
        "shore": ("Stand and Listen", "Leave before it cracks."),
        "pool": ("A Sip", "Repeat what the pool shows."),
        "gallery": ("The Night Shift's Lock", "One of its faces is the Hand."),
        "wheel": ("The Pointer", "Line up the rings."),
        "tower": ("Don't Blink", "Eyes open? Ring the bell."),
        "bell": ("Who Lies", "They speak. Somebody lies."),
    ]

    static var page: URL? {
        Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Deeds")
    }

    static var isAvailable: Bool {
        #if DEBUG
        return page != nil
        #else
        return false
        #endif
    }
}

/// What a place costs and pays this hero today (`GET /api/world/deeds`).
struct WorldDeedOffer: Decodable, Equatable {
    let id: String
    let unlockLevel: Int
    let unlocked: Bool
    /// The place has paid this account today: a go is free and pays nothing.
    let paidToday: Bool
    let staminaCost: Int
    /// A clean win's pay.
    let gold: Int
    let xp: Int
    /// A fight on the dice board, not a game on the page. nil on an older server.
    var duel: Bool?
    /// Ten notches of difficulty (Art, 2026-12-27): how many of them are open to
    /// this account. 0 where a place has none, nil on an older server.
    var notchOpen: Int?
    /// A win on the highest open one opens the next: once a day.
    var notchToday: Bool?
    /// A clean win's gold on each of the ten; zeros once the place has paid.
    var notchGold: [Int]?

    /// The highest open notch, nil where there are none.
    var topNotch: Int? {
        guard let notchOpen, notchOpen > 0 else { return nil }
        return notchOpen
    }

    /// A clean win's gold on this notch.
    func gold(at notch: Int?) -> Int {
        guard let notch, let notchGold, notchGold.indices.contains(notch - 1) else { return gold }
        return notchGold[notch - 1]
    }

    /// Whether a win on this notch opens the next one now.
    func climbs(at notch: Int?) -> Bool {
        notchToday == true && notch != nil && notch == topNotch
    }
}

struct WorldDeedsResponse: Decodable {
    /// false while the server keeps the deeds shut.
    let open: Bool
    let deeds: [WorldDeedOffer]
}

/// A go the server has opened (`POST /api/world/deeds/start`).
struct WorldDeedGo: Decodable, Equatable {
    struct Stamina: Decodable, Equatable {
        let current: Int
        let max: Int
    }

    let sessionId: String
    /// false: the place has paid today, this go is for nothing.
    let pays: Bool
    /// What the go took.
    let staminaCost: Int
    /// A clean win's pay.
    let gold: Int
    let xp: Int
    /// What the hero has left after the go's price.
    let stamina: Stamina
    /// The notch it is played on, and whether a win opens the next. nil on an older server.
    var notch: Int?
    var climbs: Bool?
    /// A place that is a fight: who waits there. nil at every other place, and
    /// on a server that still leaves the fight to the page.
    var rival: WorldDeedRival?
}

/// The hero who waits at a place that is a fight: somebody else's, as he is.
struct WorldDeedRival: Decodable, Equatable {
    let id: String
    let characterName: String
    let characterClass: String
    let origin: String?
    let level: Int
    let avatar: String?
    let maxHp: Int

    enum CodingKeys: String, CodingKey {
        case id
        case characterName
        case characterClass = "class"
        case origin, level, avatar
        case maxHp
    }

    /// The duel's header before `/pvp/match/start` answers.
    var hint: DuelRivalHint {
        DuelRivalHint(name: characterName, level: level,
                      characterClass: CharacterClass(rawValue: characterClass.lowercased()) ?? .warrior,
                      avatar: avatar)
    }
}

/// What the server paid for a go (`POST /api/world/deeds/finish`), and what the
/// hero has now.
struct WorldDeedPay: Decodable, Equatable {
    let deedGold: Int
    let deedXp: Int
    let gold: Int
    let xp: Int
    let leveledUp: Bool
    let newLevel: Int?
    let statPointsAwarded: Int?
    let passivePointsAwarded: Int?
    /// The notch this win has opened, if it did.
    var notchOpened: Int?

    var isEmpty: Bool { deedGold <= 0 && deedXp <= 0 }

    /// The XP as it flies to the hero: a handful, not a coin per point.
    var spoils: [FlightSpoil] {
        guard deedXp > 0 else { return [] }
        return [FlightSpoil(picture: Image(decorative: "icon-xp"), pieces: max(2, deedXp / 10))]
    }
}

/// The deed, full screen. Its own header carries the way out; the page says
/// how it went, the server says what it paid, and the hero carries that off
/// when the screen goes. It speaks the game's language.
struct WorldDeedView: View {
    let deed: WorldDeed
    /// Called as the screen goes: what the server paid, nil for nothing.
    let onOver: (WorldDeedPay?) -> Void
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            DeedPage(deed: deed, language: language, settle: settle) { pay in
                onOver(pay)
                dismiss()
            }
        }
        .accessibilityLabel(deed.name)
    }

    /// The page's result goes to the server; nil when it pays nothing here.
    @MainActor
    private func settle(win: Bool, share: Double) async -> WorldDeedPay? {
        guard let go = deed.go else { return nil }
        return await DungeonService(appState: appState).finishDeed(sessionId: go.sessionId, win: win, share: share)
    }
}

private struct DeedPage: UIViewRepresentable {
    let deed: WorldDeed
    let language: GameLanguage
    let settle: @MainActor (Bool, Double) async -> WorldDeedPay?
    let onClose: (WorldDeedPay?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isAwaited: deed.go?.pays == true || deed.go?.climbs == true, settle: settle, onClose: onClose)
    }

    /// What the page is told before anything else: the spot to open at, the
    /// language, and the server's word on this go.
    private var boot: String {
        let server: String
        if let go = deed.go {
            server = "{ pays: \(go.pays), cost: \(go.staminaCost), gold: \(go.gold), xp: \(go.xp), "
                + "notch: \(go.notch ?? 0), climbs: \(go.climbs ?? false) }"
        } else {
            server = "{ pays: false, closed: true }"
        }
        return "window.HX_EMBED = { spot: '\(deed.id)', lang: '\(language.rawValue)', server: \(server) };"
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // The page reads this before anything else and opens straight at the spot.
        let script = WKUserScript(source: boot, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        config.userContentController.addUserScript(script)
        config.userContentController.add(context.coordinator, name: Coordinator.channel)

        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.bounces = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.allowsLinkPreview = false
        context.coordinator.page = view
        if let page = WorldDeed.page {
            view.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        }
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.channel)
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandler {
        static let channel = "deed"
        weak var page: WKWebView?
        /// The server pays for this go, or a win opens a notch: the page waits for its word after a win.
        private let isAwaited: Bool
        private let settle: @MainActor (Bool, Double) async -> WorldDeedPay?
        private let onClose: (WorldDeedPay?) -> Void
        /// The go's result is with the server, and whether it has answered.
        private var isSettling = false
        private var isSettled = false
        /// What the server paid; the hero takes it with him when the page closes.
        private var pay: WorldDeedPay?
        private var isClosed = false

        /// How long a closing screen waits for the server's answer, seconds.
        private static let patience = 4.0

        init(isAwaited: Bool, settle: @escaping @MainActor (Bool, Double) async -> WorldDeedPay?,
             onClose: @escaping (WorldDeedPay?) -> Void) {
            self.isAwaited = isAwaited
            self.settle = settle
            self.onClose = onClose
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            switch body["type"] as? String {
            case "result":
                // The first result is the go's; a second round at a place that pays nothing has none to settle.
                guard !isSettling else { return }
                isSettling = true
                let win = body["win"] as? Bool == true
                let share = (body["mult"] as? NSNumber)?.doubleValue ?? 1
                Task { [weak self] in
                    guard let self else { return }
                    let paid = await self.settle(win, share)
                    if let paid, !paid.isEmpty { self.pay = paid }
                    self.isSettled = true
                    if win, self.isAwaited { self.tellPage(paid) }
                }
            case "close":
                guard !isClosed else { return }
                isClosed = true
                Task { [weak self] in
                    // A result still on its way to the server: give it a moment, the pay flies as the screen goes.
                    let deadline = ContinuousClock.now + .seconds(Self.patience)
                    while let self, self.isSettling, !self.isSettled, ContinuousClock.now < deadline {
                        try? await Task.sleep(for: .milliseconds(100))
                    }
                    guard let self else { return }
                    self.onClose(self.pay)
                }
            default:
                break
            }
        }

        /// The page's win card waits for this: what the server paid, or that no word came back.
        private func tellPage(_ paid: WorldDeedPay?) {
            let word = paid.map { "{ gold: \($0.deedGold), xp: \($0.deedXp), notch: \($0.notchOpened ?? 0) }" } ?? "{ failed: true }"
            page?.evaluateJavaScript("window.HX && HX.reward(\(word));")
        }
    }
}
