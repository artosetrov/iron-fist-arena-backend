import SwiftUI

/// Blocking modal shown when a 401 / session expired error occurs.
/// A forged dialog with no way out but logging in again: no backdrop tap,
/// no swipe.
struct SessionExpiredModalView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        ForgedDialogView(
            title: tr("You were signed out", "Вход сброшен"),
            medal: .padlock,
            message: tr("Sign in again and your hero is where you left him.", "Войди заново, и герой будет там, где ты его оставил."),
            actions: [
                ForgedDialogAction(title: tr("Sign in", "Войти")) {
                    HapticManager.medium()
                    appState.dismissSessionExpiredAndLogout()
                },
            ],
            onDismiss: {}
        )
        .accessibilityAddTraits(.isModal)
    }
}
