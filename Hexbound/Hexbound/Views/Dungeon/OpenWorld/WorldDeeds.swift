import SwiftUI
import WebKit

/// A spot's own business beyond the wall: a puzzle, a throw of the dice, a
/// steady hand. For now each one is the playable prototype, run from the page
/// bundled in `Resources/Deeds` and opened at that spot. Nothing here pays or
/// spends: rewards and stamina are the server's to give, and come with the
/// native rebuild. Debug builds only.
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
}

/// The deed, full screen. Its own header carries the way out; the page says
/// when it is over.
struct WorldDeedView: View {
    let deed: WorldDeed
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgAbyss.ignoresSafeArea()
            DeedPage(deed: deed) { dismiss() }
        }
        .accessibilityLabel(deed.name)
    }
}

private struct DeedPage: UIViewRepresentable {
    let deed: WorldDeed
    let onClose: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(onClose: onClose) }

    func makeUIView(context: Context) -> WKWebView {
        let config = WKWebViewConfiguration()
        config.allowsInlineMediaPlayback = true
        config.mediaTypesRequiringUserActionForPlayback = []
        // The page reads this before anything else and opens straight at the spot.
        let boot = WKUserScript(source: "window.HX_EMBED = { spot: '\(deed.id)' };",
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
        private let onClose: () -> Void

        init(onClose: @escaping () -> Void) {
            self.onClose = onClose
        }

        func userContentController(_ userContentController: WKUserContentController,
                                   didReceive message: WKScriptMessage) {
            guard let body = message.body as? [String: Any], body["type"] as? String == "close" else { return }
            onClose()
        }
    }
}
