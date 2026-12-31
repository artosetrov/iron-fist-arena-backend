import SwiftUI

// MARK: - Auth Mode

enum AuthMode: Hashable {
    case signin
    case signup
}

// MARK: - The way in as a page

/// The title's sheet as a page of its own, over the same scene: the gate opens it for
/// a guest who wants an account (`GuestGateCTA`, Settings). His sign-up goes through
/// the guest upgrade, so the heroes and the progress come along.
struct AuthView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    @State private var model: TitleSignIn
    @State private var bind = UpgradeGuestViewModel()
    @State private var stage = TitleStage()

    private let mode: AuthMode

    @MainActor
    init(initialMode: AuthMode) {
        mode = initialMode
        let model = TitleSignIn()
        model.isNew = initialMode == .signup
        model.face = .ways
        _model = State(initialValue: model)
    }

    /// A guest making an account keeps the heroes he has: the account is the guest
    /// upgraded, not a new one.
    private var binds: Bool { appState.isGuest && mode == .signup }

    var body: some View {
        ZStack(alignment: .bottom) {
            TitleBackdrop(stage: stage, isDimmed: true)
                .ignoresSafeArea(.keyboard)
            if let conflict = bind.conflict {
                BindConflictCard(vm: bind, conflict: conflict, heroName: guestName)
                    .modalOverlay()
                    .frame(maxWidth: 380)
                    .padding(LayoutConstants.spaceMS)
            } else {
                panel
            }

            if bind.isLoading, bind.conflict == nil { LoadingOverlay() }
        }
        .opensSiteInside()
        .navigationBarHidden(true)
        .onAppear {
            stage.shot = .face
            model.setup(appState: appState, cache: cache)
            bind.onSuccess = { state in
                if !state.authPath.isEmpty { state.authPath.removeLast() }
            }
        }
        // A notice's "Back" closes the sheet; here the sheet is the page.
        .onChange(of: model.face) { _, face in
            if face == nil, !model.isWaiting { leave() }
        }
        .onChange(of: bind.errorMessage) { _, message in
            if let message { model.correction = message }
        }
    }

    private var guestName: String {
        appState.userCharacters.max { $0.level < $1.level }?.characterName ?? tr("your hero", "твой герой")
    }

    private var panel: some View {
        SignInSheet(panel: SignInPanel(
            model: model,
            onClose: leave,
            binds: binds,
            onApple: {
                SFXManager.shared.play(.uiTap)
                if binds { bind.triggerAppleSignIn(appState: appState) } else { model.withApple() }
            },
            onGoogle: {
                SFXManager.shared.play(.uiTap)
                Task {
                    if binds { await bind.handleGoogleSignIn(appState: appState) } else { await model.withGoogle() }
                }
            },
            onEmail: sendEmail
        ))
        .disabled(bind.isLoading)
        .animation(MotionConstants.smooth, value: model.face)
    }

    private func leave() {
        if !appState.authPath.isEmpty { appState.authPath.removeLast() }
    }

    private func sendEmail() {
        // "I have an account" on the same page: a log in, guest or not.
        guard binds, model.isNew else {
            Task { await model.sendEmail() }
            return
        }
        let email = model.email.trimmingCharacters(in: .whitespaces)
        guard TitleSignIn.looksLikeEmail(email), model.password.count >= 6 else {
            model.correction = tr("Enter an email and a password of 6 or more characters.", "Введи почту и пароль от 6 знаков.")
            return
        }
        model.correction = nil
        bind.errorMessage = nil
        bind.email = email
        bind.password = model.password
        bind.username = TitleSignIn.name(from: email)
        Task { await bind.upgrade(appState: appState) }
    }
}
