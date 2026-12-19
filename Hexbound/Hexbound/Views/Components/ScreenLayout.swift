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
            // the arrow on the kit's iron plate (2026-12-19, the Hero board)
            Image("ui-arrow-left")
                .resizable()
                .scaledToFit()
                .frame(width: 22, height: 22)
        }
        .buttonStyle(.forgedIcon(.iron))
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
            ToolbarItem(placement: .principal) {
                Text(title)
                    .font(DarkFantasyTheme.cardTitle)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
    }
}
