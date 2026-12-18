import SwiftUI

/// Holds the notification ribbon at the app's root: it drops from under the
/// header and leaves the same way. One at a time (`AppState` keeps the queue).
struct ToastOverlayView: View {
    @Environment(AppState.self) private var appState

    var body: some View {
        VStack(spacing: 0) {
            ForEach(appState.toasts.prefix(1)) { toast in
                HeraldRibbonView(toast: toast, onDismiss: {
                    appState.dismissToast(toast.id)
                })
                .transition(.move(edge: .top).combined(with: .opacity))
            }
        }
        .frame(maxWidth: LayoutConstants.heraldRibbonMaxWidth)
        .padding(.horizontal, LayoutConstants.spaceSM)
        .padding(.top, LayoutConstants.heraldRibbonTop)
        .animation(MotionConstants.ribbonDrop, value: appState.toasts.first?.id)
    }
}
