import SwiftUI

/// Blocking modal shown when a 401 / session expired error occurs.
/// A forged dialog with no way out but logging in again: no backdrop tap,
/// no swipe.
struct SessionExpiredModalView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ForgedDialogView(
            title: "Session Expired",
            medal: .padlock,
            message: "Your session has ended. Log in again to continue.",
            actions: [
                ForgedDialogAction(title: "Log In") {
                    HapticManager.medium()
                    appState.dismissSessionExpiredAndLogout()
                },
            ],
            onDismiss: {}
        )
        .accessibilityAddTraits(.isModal)
    }
}
