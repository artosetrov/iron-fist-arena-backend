import SwiftUI

/// Blocking modal shown when a 401 / session expired error occurs.
/// A forged dialog with no way out but logging in again: no backdrop tap,
/// no swipe.
struct SessionExpiredModalView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ForgedDialogView(
            title: "You were signed out",
            medal: .padlock,
            message: "Sign in again and your hero is where you left him.",
            actions: [
                ForgedDialogAction(title: "Sign in") {
                    HapticManager.medium()
                    appState.dismissSessionExpiredAndLogout()
                },
            ],
            onDismiss: {}
        )
        .accessibilityAddTraits(.isModal)
    }
}
