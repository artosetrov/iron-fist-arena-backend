import SwiftUI
import WebKit

/// A spot's own business beyond the wall: a puzzle, a throw of the dice, a
/// steady hand. Each one is still the playable prototype, run from the page
/// bundled in `Resources/Deeds` and opened at that spot, but the purse is the
/// server's: what a go costs, whether the place still pays today and how much
/// (`/api/world/deeds`, ECONOMY_RULES R20). The page sells nothing and shows
/// only what the server paid. In every build since 1.0.6 (Art, 2026-12-27).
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
    /// Where today's round stood as he set out, for the win's screen.
    var day: WorldDeedDay?

    init(spot: WorldSpot) {
        id = Self.ids[spot.art] ?? spot.art
        name = spot.name
    }

    private init(id: String, name: String) {
        self.id = id
        self.name = name
    }

    /// Your Outline (Art, 2026-12-28: "how do I interact with him, fight or talk?"): not a
    /// spot but somebody who walks the land (`WorldFolkKind.shadow`), fought once a day for
    /// pay against the hero's own copy.
    static let outline = WorldDeed(id: "shadow", name: tr("Your Outline", "Твой контур"))

    /// Two spots go by another name in the prototype.
    private static let ids = ["chest": "wreck", "dice": "cross"]

    /// The places that are fights: the Crossroads, where another player's hero
    /// waits. The server's table says the same (`WorldDeedOffer.duel`); this is
    /// what the app knows while the server keeps the deeds shut.
    private static let duels: Set<String> = ["cross", "shadow"]

    /// Fought on the arena's dice board, not played on the page.
    func isDuel(_ offer: WorldDeedOffer?) -> Bool {
        offer?.duel ?? Self.duels.contains(id)
    }

    /// The task's name, as on its page, and its rule in one line, for the card.
    var task: (name: String, rule: String) { Self.tasks[id] ?? (name, "") }

    private static let tasks: [String: (name: String, rule: String)] = [
        "stones": (tr("The Five", "Пятеро"), tr("No two in one line.", "Двоих в одну линию нельзя.")),
        "sword": (tr("Pull", "Тяни"), tr("Three pulls. Time them.", "Три рывка. Лови момент.")),
        "pines": (tr("The Trail", "Тропа"), tr("One line through the woods.", "Одна линия через лес.")),
        "lantern": (tr("Light the Torch", "Зажги факел"), tr("Take its fire with you.", "Унеси его огонь с собой.")),
        "bones": (tr("Dice by the Fire", "Кости у костра"), tr("Beat the hunter's hand.", "Перебей руку охотника.")),
        "wreck": ("The Bone Lock", tr("Open it before the tries run out.", "Открой, пока есть попытки.")),
        "rock": (tr("Check the Tide", "Сверь прилив"), tr("Find where it stands today.", "Найди, где она стоит сегодня.")),
        "shallows": (tr("Low Tide", "Отлив"), tr("Grab what shines. Run.", "Хватай, что блестит. Беги.")),
        "burrow": (tr("Keep Quiet", "Не шуми"), tr("Pull the roots. Wake nothing.", "Тяни корни. Никого не буди.")),
        "cart": (tr("Sort the Load", "Разбери груз"), tr("Gold, bones and ore apart.", "Золото, кости и руду врозь.")),
        "colossus": (tr("Rivets", "Заклёпки"), tr("Three of a kind come off.", "Три одинаковые слетают.")),
        "ice": (tr("Find Your Own", "Найди своего"), tr("Know the faces in the ice.", "Узнай лица во льду.")),
        "graves": (tr("Lay the Slabs", "Уложи плиты"), tr("A full row sinks.", "Полный ряд тонет.")),
        "cross": (tr("The One Who Waits", "Тот, кто ждёт"), tr("Another hero. One duel.", "Другой герой. Одна дуэль.")),
        "shadow": (tr("Yourself", "Сам себе"), tr("He strikes where you strike.", "Он бьёт туда же, куда и ты.")),
        "mill": (tr("Millstones", "Жернова"), tr("Grind like with like.", "Мели подобное с подобным.")),
        "camp": (tr("One Throw", "Один бросок"), tr("Past the guards. Stop in time.", "Мимо стражи. Остановись вовремя.")),
        "skull": (tr("The Dig", "Раскопки"), tr("The numbers lead to the bones.", "Числа ведут к костям.")),
        "shore": (tr("Stand and Listen", "Стой и слушай"), tr("Leave before it cracks.", "Уйди, пока не треснуло.")),
        "pool": (tr("A Sip", "Глоток"), tr("Repeat what the pool shows.", "Повтори, что покажет омут.")),
        "gallery": (tr("The Night Shift's Lock", "Замок ночной смены"), tr("One of its faces is the Hand.", "Одна из его граней: Рука.")),
        "wheel": (tr("The Pointer", "Стрелка"), tr("Line up the rings.", "Совмести кольца.")),
        "tower": (tr("Don't Blink", "Не моргай"), tr("Eyes open? Ring the bell.", "Глаза открыты? Бей в колокол.")),
        "bell": (tr("Who Lies", "Кто врёт"), tr("They speak. Somebody lies.", "Они говорят. Кто-то врёт.")),
    ]

    static var page: URL? {
        Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: "Deeds")
    }

    /// The place's own room: the page's backdrop, so the curtain melts into it.
    var room: UIImage? {
        Bundle.main.url(forResource: "bg-" + id, withExtension: "webp", subdirectory: "Deeds/a")
            .flatMap { UIImage(contentsOfFile: $0.path) }
    }

    /// The page is in the bundle. Whether the places pay is the server's word
    /// (`WorldDeedsResponse.open`).
    static let isAvailable = page != nil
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

/// Today's round beyond the wall, as the win's screen on the page tells it
/// (Art, 2026-12-28: "what you got and how far you have come, so that you want
/// to go on"). Everything in it is the server's offers, added up.
struct WorldDeedDay: Equatable {
    /// Places open to the hero, and how many of them have paid today.
    let open: Int
    let done: Int
    /// Gold still lying at the ones that have not, and this place's part of it.
    let goldLeft: Int
    let goldHere: Int
    /// The place's highest open notch, and what a clean win pays on the one after it.
    let topNotch: Int
    let nextGold: Int

    init(offers: [String: WorldDeedOffer], here: WorldDeedOffer) {
        // Places only: the outline walks, he is not one of the round.
        let unlocked = offers.values.filter { $0.unlocked && $0.id != WorldDeed.outline.id }
        let waiting = unlocked.filter { !$0.paidToday }
        func pay(_ offer: WorldDeedOffer) -> Int { offer.gold(at: offer.topNotch) }
        open = unlocked.count
        done = unlocked.count - waiting.count
        goldLeft = waiting.reduce(0) { $0 + pay($1) }
        goldHere = here.paidToday ? 0 : pay(here)
        topNotch = here.topNotch ?? 0
        nextGold = here.topNotch.flatMap { top in
            here.notchGold.flatMap { $0.indices.contains(top) ? $0[top] : nil }
        } ?? 0
    }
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
    /// The page is made a frame after the curtain: starting the web view holds
    /// the main thread, and the room has to be on screen before that.
    @State private var isPageUp = false
    /// The page has said the place stands.
    @State private var isReady = false

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            if isPageUp {
                DeedPage(deed: deed, hero: appState.currentCharacter, language: language, settle: settle, onReady: raiseCurtain, onClose: leave)
                    .accessibilityLabel(deed.name)
                    .accessibilityHidden(!isReady)
            }
            if !isReady {
                DeedCurtain(deed: deed) { leave(nil) }
                    .transition(.opacity)
            }
        }
        .task {
            try? await Task.sleep(for: .milliseconds(50))
            isPageUp = true
        }
    }

    private func raiseCurtain() {
        withAnimation(MotionConstants.smooth) { isReady = true }
    }

    private func leave(_ pay: WorldDeedPay?) {
        onOver(pay)
        dismiss()
    }

    /// The page's result goes to the server; nil when it pays nothing here.
    @MainActor
    private func settle(win: Bool, share: Double) async -> WorldDeedPay? {
        guard let go = deed.go else { return nil }
        return await DungeonService(appState: appState).finishDeed(sessionId: go.sessionId, win: win, share: share)
    }
}

/// What stands on screen while the page loads (Art, 2026-12-27: a black screen
/// on the way in): the place's own painted room, its name and the forged seal.
/// The room is framed and lit as the page frames it (`#stage .bg.scene` and
/// `.bg2` in main.css), so when the curtain fades only the seal and name go.
private struct DeedCurtain: View {
    let deed: WorldDeed
    let onLeave: () -> Void
    @State private var room: UIImage?
    /// The page is taking too long: its own way out never came, so offer one.
    @State private var isLate = false

    /// How long the page may take before the way out shows, seconds.
    private static let patience = 6.0
    /// The page's camera at rest.
    private static let roomScale = 1.03
    private static let roomAnchor = UnitPoint(x: 0.5, y: 0.22)
    /// The page's `brightness(.74)`.
    private static let roomDim = 0.26

    var body: some View {
        ZStack {
            backdrop
            VStack(spacing: LayoutConstants.spaceLG) {
                HexPulseLoader(.large, message: deed.name)
                    .multilineTextAlignment(.center)
                if isLate {
                    Button(tr("Leave", "Уйти"), action: onLeave)
                        .buttonStyle(.secondary)
                        .frame(maxWidth: 220)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
        .onAppear { room = deed.room }
        .task {
            try? await Task.sleep(for: .seconds(Self.patience))
            guard !Task.isCancelled else { return }
            withAnimation(MotionConstants.smooth) { isLate = true }
        }
    }

    private var backdrop: some View {
        GeometryReader { geo in
            ZStack {
                DarkFantasyTheme.bgAbyss
                if let room {
                    Image(uiImage: room)
                        .resizable()
                        .scaledToFill()
                        .frame(width: geo.size.width, height: geo.size.height, alignment: .top)
                        .scaleEffect(Self.roomScale, anchor: Self.roomAnchor)
                        .contrast(1.1)
                        .saturation(0.88)
                    DarkFantasyTheme.bgAbyss.opacity(Self.roomDim)
                }
                LinearGradient(stops: [
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.8), location: 0),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.2), location: 0.19),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.52), location: 0.5),
                    .init(color: DarkFantasyTheme.bgAbyss.opacity(0.92), location: 0.88)
                ], startPoint: .top, endPoint: .bottom)
            }
            .frame(width: geo.size.width, height: geo.size.height)
            .clipped()
        }
        .ignoresSafeArea()
        .accessibilityHidden(true)
    }
}

private struct DeedPage: UIViewRepresentable {
    let deed: WorldDeed
    /// The hero as he set out: the win's screen fills his level from here.
    let hero: Character?
    let language: GameLanguage
    let settle: @MainActor (Bool, Double) async -> WorldDeedPay?
    /// The place stands: painting and lettering are in.
    let onReady: () -> Void
    let onClose: (WorldDeedPay?) -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(isAwaited: deed.go?.pays == true || deed.go?.climbs == true, hero: hero, settle: settle, onReady: onReady, onClose: onClose)
    }

    /// Today's round and the place's ladder, for the win's screen (js/win.js).
    private var round: String {
        guard let day = deed.day else { return "" }
        return ", top: \(day.topNotch), next: \(day.nextGold), "
            + "day: { open: \(day.open), done: \(day.done), left: \(day.goldLeft), here: \(day.goldHere) }"
    }

    /// What the page is told before anything else: the spot to open at, the
    /// language, and the server's word on this go.
    private var boot: String {
        let server: String
        if let go = deed.go {
            server = "{ pays: \(go.pays), cost: \(go.staminaCost), gold: \(go.gold), xp: \(go.xp), "
                + "notch: \(go.notch ?? 0), climbs: \(go.climbs ?? false)\(round) }"
        } else {
            server = "{ pays: false, closed: true }"
        }
        // The page has no sound switch of its own here: it goes by the game's.
        let settings = SettingsManager.shared
        let isSilent = settings.isMuted || settings.sfxVolume <= 0
        return "window.HX_EMBED = { spot: '\(deed.id)', lang: '\(language.rawValue)', silent: \(isSilent), server: \(server) };"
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
        private let hero: Character?
        private let settle: @MainActor (Bool, Double) async -> WorldDeedPay?
        private let onReady: () -> Void
        private let onClose: (WorldDeedPay?) -> Void
        /// The go's result is with the server, and whether it has answered.
        private var isSettling = false
        private var isSettled = false
        /// What the server paid; the hero takes it with him when the page closes.
        private var pay: WorldDeedPay?
        private var isClosed = false

        /// How long a closing screen waits for the server's answer, seconds.
        private static let patience = 4.0

        init(isAwaited: Bool, hero: Character?, settle: @escaping @MainActor (Bool, Double) async -> WorldDeedPay?,
             onReady: @escaping () -> Void, onClose: @escaping (WorldDeedPay?) -> Void) {
            self.isAwaited = isAwaited
            self.hero = hero
            self.settle = settle
            self.onReady = onReady
            self.onClose = onClose
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            switch body["type"] as? String {
            case "ready":
                onReady()
            case "haptic":
                thump(body["kind"] as? String)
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

        /// The hero's level before and after, for the XP bar. Nothing at the level cap: there is no bar to fill.
        private func climb(_ paid: WorldDeedPay) -> String {
            guard let hero, hero.earnsXp, paid.deedXp > 0 else { return "" }
            let level = paid.leveledUp ? paid.newLevel ?? hero.level : hero.level
            return ", hero: { level: \(hero.level), had: \(hero.experience ?? 0), need: \(hero.xpNeeded), "
                + "to: \(level), have: \(paid.xp), toNeed: \(Character.xpToNextLevel(level)) }"
        }

        /// The win's blows are felt in the hand, like the arena's emblem.
        private func thump(_ kind: String?) {
            switch kind {
            case "light": HapticManager.light()
            case "medium": HapticManager.medium()
            case "heavy": HapticManager.heavy()
            case "stamp": HapticManager.stamp()
            default: break
            }
        }

        /// The page's win card waits for this: what the server paid, or that no word came back.
        private func tellPage(_ paid: WorldDeedPay?) {
            let word = paid.map {
                "{ gold: \($0.deedGold), xp: \($0.deedXp), notch: \($0.notchOpened ?? 0), purse: \($0.gold)\(climb($0)) }"
            } ?? "{ failed: true }"
            page?.evaluateJavaScript("window.HX && HX.reward(\(word));")
        }
    }
}
