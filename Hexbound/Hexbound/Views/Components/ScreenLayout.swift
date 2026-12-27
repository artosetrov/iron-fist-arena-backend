import SwiftUI

// MARK: - Hub Logo Button (Unified back navigation)

struct HubLogoButton: View {
    @Environment(AppState.self) private var appState
    @Environment(\.dismiss) private var dismiss
    /// Optional custom action. When nil, pops `mainPath` by default.
    var action: (() -> Void)?

    var body: some View {
        Button {
            SFXManager.shared.play(.uiTap)
            if let action {
                action()
            } else if !appState.mainPath.isEmpty {
                appState.mainPath.removeLast(1)
            } else {
                dismiss()
            }
        } label: {
            // the painted gold arrow, no plate under it (2026-12-19, Art)
            ForgedBackArrow()
        }
        .buttonStyle(.forgedBack)
        .accessibilityLabel("Go back")
    }
}

// MARK: - Screen Layout (uses HubLogoButton)

struct ScreenLayout<Content: View>: View {
    let title: String
    let content: Content
    @Environment(AppState.self) private var appState

    init(title: String, @ViewBuilder content: () -> Content) {
        self.title = title
        self.content = content()
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()
            content
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text(title)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
    }
}

// MARK: - Screen Backdrop (a painted room behind a whole screen)

/// The room a screen happens in, painted in the house pen-and-ink style
/// (2026-12-19, canvas "кит v2 и экраны"): the hall of champions behind the
/// leaderboard, the raven post behind a conversation, the armory behind the
/// hero, the wardrobe behind appearance. Fills the screen like the shop's
/// backdrop and stays put while the content scrolls. The scrim keeps the scene
/// open behind the title and darkens it under the lists; the vignette closes
/// the corners.
struct ScreenBackdrop: View {
    enum Scrim {
        /// Rows on painted plates: the scene shows between them.
        case standard
        /// Free text on the scene (a message thread): a darker middle.
        case text
        /// A short list over a scene worth seeing (the pigeon loft behind the
        /// mail): the middle stays open, the rows sit on their own plates.
        case open
    }

    let image: String
    var scrim: Scrim = .standard

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary
            GeometryReader { geo in
                Image(image)
                    .resizable()
                    .interpolation(.high)
                    .scaledToFill()
                    .frame(width: geo.size.width, height: geo.size.height)
                    .clipped()
            }
            LinearGradient(stops: stops, startPoint: .top, endPoint: .bottom)
            DescentVignette(strength: 0.6)
        }
        .ignoresSafeArea()
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private var stops: [Gradient.Stop] {
        let base = DarkFantasyTheme.bgPrimary
        let o: [Double] = switch scrim {
        case .standard: [0.74, 0.34, 0.40, 0.70, 0.86, 0.94]
        case .text: [0.76, 0.42, 0.56, 0.74, 0.88, 0.95]
        case .open: [0.76, 0.40, 0.30, 0.40, 0.74, 0.92]
        }
        let at: [CGFloat] = [0, 0.15, 0.36, 0.58, 0.80, 1]
        return zip(o, at).map { Gradient.Stop(color: base.opacity($0), location: $1) }
    }
}

// MARK: - Bar items without iOS 26's glass platter

extension ToolbarItem {
    /// iOS 26 sets every bar item on a shared Liquid Glass platter: the dark
    /// rounded square behind the back arrow that Art asked to remove
    /// (2026-12-19). Our bar items are painted controls with their own
    /// shapes, so they go without it. The SDK check keeps the project building
    /// with Xcode 16 (no iOS 26 SDK there, and no platter either).
    @ToolbarContentBuilder
    func noGlassPlatter() -> some ToolbarContent {
        #if compiler(>=6.2)
        if #available(iOS 26.0, *) {
            sharedBackgroundVisibility(.hidden)
        } else {
            self
        }
        #else
        self
        #endif
    }
}
