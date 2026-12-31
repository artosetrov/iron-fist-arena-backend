import SwiftUI
import WebKit

/// The raid on Skargath (Art, 2026-12-26: "in turn everybody throws the dice
/// and strikes, then the dragon strikes"): the lair behind its grate, the lock
/// that takes the five bones, the table of four and the burning hand. The page
/// is in `Resources/SkargathRaid`. Debug builds only; the store build shows
/// `DragonLairView` with its Coming Soon sign.
///
/// The server throws every die, decides the fight and gives the piece
/// (`/api/world/skargath`, `backend/src/lib/game/skargath`). While it keeps the
/// lair shut the page plays by itself: all five bones, any seat, no loot kept.
enum SkargathRaid {
    static let folder = "SkargathRaid"

    static var isAvailable: Bool {
        #if DEBUG
        return Bundle.main.url(forResource: "index", withExtension: "html", subdirectory: folder) != nil
        #else
        return false
        #endif
    }
}

/// His cave: the raid where it can be played, else the picture of him.
struct SkargathLairView: View {
    var body: some View {
        if SkargathRaid.isAvailable {
            SkargathRaidView()
        } else {
            DragonLairView()
        }
    }
}

/// What the lock shows this hero (`GET /api/world/skargath`).
struct SkargathLair: Decodable {
    /// false while the server keeps the lair shut; the rest is missing then.
    let open: Bool
    let level: Int?
    let unlocked: Bool?
    /// Little finger, ring, middle, forefinger, thumb.
    let bones: [Int]?
    let winsLeft: Int?
    /// Catalog ids of the Hide he has.
    let owned: [String]?
    /// false while Nyxul keeps the thumb for Malachar.
    let throneOpen: Bool?
}

/// Every answer of the raid's routes: each fills its own part.
struct SkargathAnswer: Decodable {
    let raidId: String?
    let step: Int?
    let throwsList: [Int]?
    let over: String?
    let winsLeft: Int?
    let piece: String?
    let bones: [Int]?

    enum CodingKeys: String, CodingKey {
        case raidId, step
        case throwsList = "throws"
        case over, winsLeft, piece, bones
    }

    /// As the page reads it: the server's own names.
    var forPage: [String: Any] {
        var out: [String: Any] = [:]
        out["raid_id"] = raidId
        out["step"] = step
        out["throws"] = throwsList
        out["over"] = over
        out["wins_left"] = winsLeft
        out["piece"] = piece
        out["bones"] = bones
        return out
    }
}

struct SkargathAction: Encodable {
    let type: String
    var bone: Bool?
    var die: String?
    var face: Int?
}

// MARK: - Screen

struct SkargathRaidView: View {
    @Environment(AppState.self) private var appState
    /// nil until the server has said what this hero has.
    @State private var lair: SkargathLair?
    @State private var isAsked = false
    @State private var isReady = false
    /// The page is taking too long: offer a way out of the dark.
    @State private var isLate = false

    private static let patience = 6.0

    var body: some View {
        ZStack {
            DarkFantasyTheme.lairShade.ignoresSafeArea()
            if isAsked {
                SkargathPage(seat: appState.currentCharacter?.characterClass ?? .warrior, lair: lair,
                             answer: answer, onReady: raiseCurtain, onClose: leave)
                    .ignoresSafeArea()
                    .accessibilityHidden(!isReady)
            }
            if !isReady {
                curtain.transition(.opacity)
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { AmbientManager.shared.setZone(.dungeon) }
        .task {
            guard !isAsked else { return }
            lair = await DungeonService(appState: appState).skargathLair()
            isAsked = true
        }
    }

    private var curtain: some View {
        ZStack {
            DarkFantasyTheme.lairShade.ignoresSafeArea()
            VStack(spacing: LayoutConstants.spaceLG) {
                HexPulseLoader(.large, message: tr("The Dragon's Lair", "Логово дракона"))
                if isLate {
                    Button(tr("Leave", "Уйти"), action: leave)
                        .buttonStyle(.secondary)
                        .frame(maxWidth: 220)
                        .transition(.opacity)
                }
            }
            .padding(.horizontal, LayoutConstants.screenPadding)
        }
        .task {
            try? await Task.sleep(for: .seconds(Self.patience))
            guard !Task.isCancelled else { return }
            withAnimation(MotionConstants.smooth) { isLate = true }
        }
    }

    private func raiseCurtain() {
        withAnimation(MotionConstants.smooth) { isReady = true }
    }

    private func leave() {
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
    }

    /// The page's question goes to the server. nil: no word came back, ask again.
    private func answer(_ question: SkargathQuestion) async -> [String: Any]? {
        let reply = await DungeonService(appState: appState).askSkargath(question)
        switch reply {
        case .word(let word):
            // The piece is in the bag now: whoever opens it next loads it afresh.
            if word.piece != nil { appState.cachedInventory = nil }
            return word.forPage
        case .refused(let why):
            return ["error": why]
        case .silence:
            return nil
        }
    }
}

// MARK: - Page

enum SkargathQuestion {
    /// The five bones go into the lock.
    case hand
    /// Four sit down.
    case start
    case act(raid: String, step: Int, action: SkargathAction)

    init?(_ body: [String: Any]) {
        switch body["type"] as? String {
        case "hand":
            self = .hand
        case "start":
            self = .start
        case "act":
            guard let raid = body["raid"] as? String, let step = body["step"] as? Int,
                  let action = body["action"] as? [String: Any], let type = action["type"] as? String
            else { return nil }
            self = .act(raid: raid, step: step, action: SkargathAction(
                type: type, bone: action["bone"] as? Bool, die: action["die"] as? String, face: action["face"] as? Int
            ))
        default:
            return nil
        }
    }
}

private struct SkargathPage: UIViewRepresentable {
    let seat: CharacterClass
    let lair: SkargathLair?
    let answer: @MainActor (SkargathQuestion) async -> [String: Any]?
    let onReady: () -> Void
    let onClose: () -> Void

    func makeCoordinator() -> Coordinator {
        Coordinator(answer: answer, onReady: onReady, onClose: onClose)
    }

    /// What the page knows before anything else: his seat, and what the server
    /// says of him. No server: it plays for nothing.
    private var boot: String {
        var hero: [String: Any] = ["seat": seat.rawValue, "server": NSNull()]
        if let lair, lair.open {
            hero["server"] = [
                "unlocked": lair.unlocked ?? false,
                "level": lair.level ?? 0,
                "bones": lair.bones ?? [0, 0, 0, 0, 0],
                "wins": lair.winsLeft ?? 0,
                "owned": lair.owned ?? [],
                "throne": lair.throneOpen ?? false,
            ] as [String: Any]
        }
        let json = (try? JSONSerialization.data(withJSONObject: hero)).flatMap { String(data: $0, encoding: .utf8) }
        return "window.HX_RAID = \(json ?? "null");"
    }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.setURLSchemeHandler(SkargathFiles(), forURLScheme: SkargathFiles.scheme)
        config.userContentController.addUserScript(
            WKUserScript(source: boot, injectionTime: .atDocumentStart, forMainFrameOnly: true)
        )
        config.userContentController.addScriptMessageHandler(context.coordinator, contentWorld: .page, name: Coordinator.channel)

        let view = WKWebView(frame: .zero, configuration: config)
        view.isOpaque = false
        view.backgroundColor = .clear
        view.scrollView.backgroundColor = .clear
        view.scrollView.isScrollEnabled = false
        view.scrollView.bounces = false
        view.scrollView.contentInsetAdjustmentBehavior = .never
        view.allowsLinkPreview = false
        if let page = SkargathFiles.page { view.load(URLRequest(url: page)) }
        return view
    }

    func updateUIView(_ view: WKWebView, context: Context) {}

    static func dismantleUIView(_ view: WKWebView, coordinator: Coordinator) {
        view.configuration.userContentController.removeScriptMessageHandler(forName: Coordinator.channel, contentWorld: .page)
    }

    @MainActor
    final class Coordinator: NSObject, WKScriptMessageHandlerWithReply {
        static let channel = "raid"
        private let answer: @MainActor (SkargathQuestion) async -> [String: Any]?
        private let onReady: () -> Void
        private let onClose: () -> Void
        private var isClosed = false

        init(answer: @escaping @MainActor (SkargathQuestion) async -> [String: Any]?,
             onReady: @escaping () -> Void, onClose: @escaping () -> Void) {
            self.answer = answer
            self.onReady = onReady
            self.onClose = onClose
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage,
                                   replyHandler: @escaping @MainActor @Sendable (Any?, String?) -> Void) {
            guard let body = message.body as? [String: Any] else { return replyHandler(NSNull(), nil) }
            switch body["type"] as? String {
            case "ready":
                onReady()
                replyHandler(NSNull(), nil)
            case "sfx":
                if let name = body["name"] as? String, let sound = SFX(rawValue: name) {
                    SFXManager.shared.play(sound, level: (body["level"] as? NSNumber)?.floatValue ?? 1)
                }
                replyHandler(NSNull(), nil)
            case "close":
                replyHandler(NSNull(), nil)
                guard !isClosed else { return }
                isClosed = true
                onClose()
            default:
                guard let question = SkargathQuestion(body) else { return replyHandler(NSNull(), nil) }
                Task {
                    let word = await answer(question)
                    replyHandler(word ?? NSNull(), nil)
                }
            }
        }
    }
}

/// The page's files under an address of their own. From `file://` WebKit lets
/// no picture into WebGL, and the dragon is drawn there.
private final class SkargathFiles: NSObject, WKURLSchemeHandler {
    static let scheme = "hexbound-raid"
    static let page = URL(string: scheme + "://lair/index.html")

    private static let types = [
        "html": "text/html", "js": "text/javascript", "webp": "image/webp", "jpg": "image/jpeg", "woff2": "font/woff2",
    ]

    func webView(_ webView: WKWebView, start urlSchemeTask: WKURLSchemeTask) {
        guard let url = urlSchemeTask.request.url,
              let type = Self.types[url.pathExtension],
              !url.pathComponents.contains(".."),
              let root = Bundle.main.resourceURL?.appendingPathComponent(SkargathRaid.folder),
              let data = try? Data(contentsOf: root.appendingPathComponent(url.path))
        else { return urlSchemeTask.didFailWithError(URLError(.fileDoesNotExist)) }
        urlSchemeTask.didReceive(URLResponse(
            url: url, mimeType: type, expectedContentLength: data.count,
            textEncodingName: type.hasPrefix("text/") ? "utf-8" : nil
        ))
        urlSchemeTask.didReceive(data)
        urlSchemeTask.didFinish()
    }

    /// Everything is answered at once: there is nothing to stop.
    func webView(_ webView: WKWebView, stop urlSchemeTask: WKURLSchemeTask) {}
}
