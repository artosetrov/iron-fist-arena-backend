import SwiftUI
import WebKit

/// A spot's own business beyond the wall: a puzzle, a throw of the dice, a
/// steady hand. For now each one is the playable prototype, run from the page
/// bundled in `Resources/Deeds` and opened at that spot. Nothing here pays or
/// spends: rewards and stamina are the server's to give, and come with the
/// native rebuild. What the page says was won only flies to the hero's header
/// (`WorldDeedHaul`), no counter moves. Debug builds only.
struct WorldDeed: Identifiable, Equatable {
    /// The spot's id in the prototype.
    let id: String
    let name: String

    init(spot: WorldSpot) {
        id = Self.ids[spot.art] ?? spot.art
        name = spot.name
    }

    /// Two spots go by another name in the prototype.
    private static let ids = ["chest": "wreck", "dice": "cross"]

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

    /// A prize's picture by the page's name for it: the app's own where it has
    /// one, else the page's.
    static func picture(_ name: String) -> Image? {
        if UIImage(named: name) != nil { return Image(decorative: name) }
        guard let file = Bundle.main.url(forResource: name, withExtension: "webp", subdirectory: "Deeds/a"),
              let image = UIImage(contentsOfFile: file.path) else { return nil }
        return Image(uiImage: image)
    }
}

/// What the page says the hero won at a deed: its own numbers, for show. Nothing
/// of it is paid (see `WorldDeed`).
struct WorldDeedHaul: Equatable {
    struct Prize: Equatable {
        /// The page's name of the prize's picture: `icon-gold`, `icon-xp`, `t-scrap`.
        let picture: String
        let amount: Int
    }

    let prizes: [Prize]

    var gold: Int { amount(of: "icon-gold") }
    var gems: Int { amount(of: "icon-gems") }

    /// Everything that is not money, as it flies: a handful of XP, the things one by one.
    var spoils: [FlightSpoil] {
        prizes.compactMap { prize -> FlightSpoil? in
            guard prize.picture != "icon-gold", prize.picture != "icon-gems",
                  let picture = WorldDeed.picture(prize.picture) else { return nil }
            let pieces = prize.picture == "icon-xp" ? max(2, prize.amount / 10) : prize.amount
            return FlightSpoil(picture: picture, pieces: pieces)
        }
    }

    private func amount(of picture: String) -> Int {
        prizes.filter { $0.picture == picture }.reduce(0) { $0 + $1.amount }
    }

    /// The `loot` of the page's `result` message: `[{ img, n }]`.
    init?(loot: Any?) {
        guard let rows = loot as? [[String: Any]] else { return nil }
        prizes = rows.compactMap { row -> Prize? in
            guard let picture = row["img"] as? String, let amount = row["n"] as? Int, amount > 0 else { return nil }
            return Prize(picture: picture, amount: amount)
        }
        if prizes.isEmpty { return nil }
    }
}

/// The deed, full screen. Its own header carries the way out; the page says
/// when it is over, and what the hero carries off. It speaks the game's language.
struct WorldDeedView: View {
    let deed: WorldDeed
    /// Called as the screen goes: what was won, nil for nothing.
    let onOver: (WorldDeedHaul?) -> Void
    @Environment(\.dismiss) private var dismiss
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            DeedPage(deed: deed, language: language) { haul in
                onOver(haul)
                dismiss()
            }
        }
        .accessibilityLabel(deed.name)
    }
}

private struct DeedPage: UIViewRepresentable {
    let deed: WorldDeed
    let language: GameLanguage
    let onClose: (WorldDeedHaul?) -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onClose: onClose) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // The page reads this before anything else and opens straight at the spot.
        let boot = WKUserScript(source: "window.HX_EMBED = { spot: '\(deed.id)', lang: '\(language.rawValue)' };",
                                injectionTime: .atDocumentStart, forMainFrameOnly: true)
        config.userContentController.addUserScript(boot)
        config.userContentController.add(context.coordinator, name: Coordinator.channel)

        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.bounces = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.allowsLinkPreview = false
        if let page = WorldDeed.page {
            view.loadFileURL(page, allowingReadAccessTo: page.deletingLastPathComponent())
        }
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.channel)
    }

    final class Coordinator: NSObject, WKScriptMessageHandler {
        static let channel = "deed"
        private let onClose: (WorldDeedHaul?) -> Void
        /// What the last win gave; the hero takes it with him when the page closes.
        private var haul: WorldDeedHaul?

        init(onClose: @escaping (WorldDeedHaul?) -> Void) {
            self.onClose = onClose
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any] else { return }
            switch body["type"] as? String {
            case "result":
                if body["win"] as? Bool == true { haul = WorldDeedHaul(loot: body["loot"]) }
            case "close":
                onClose(haul)
            default:
                break
            }
        }
    }
}
