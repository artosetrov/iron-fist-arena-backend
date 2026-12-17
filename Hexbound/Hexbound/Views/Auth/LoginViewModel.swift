import SwiftUI
import AuthenticationServices

private struct OAuthSignInRequest: Encodable {
    let idToken: String
    let accessToken: String?
    let provider: String
}

@MainActor @Observable
final class LoginViewModel {
    var email = ""
    var password = ""
    var errorMessage = ""
    var isLoading = false
    var showEmailConfirmation = false
    var showForgotPassword = false
    var forgotEmail = ""

    private var authService: AuthService?
    private var appleSignInHelper: AppleSignInHelper?

    /// The cache matters: a guest with one hero goes from PLAY straight to the
    /// Hub, and only an `AuthService` holding the cache runs `/game/init` on
    /// the way (QA 2026-12-17 — without it every fight fell back to classic).
    func setup(appState: AppState, cache: GameDataCache) {
        authService = AuthService(appState: appState, cache: cache)
    }

    func login(appState: AppState) async {
        guard !isLoading else { return } // prevent double-tap
        guard validate() else { return }
        isLoading = true
        errorMessage = ""

        let result = await authService?.login(email: email, password: password)
        isLoading = false
        if case .failure(let error) = result {
            errorMessage = error.localizedDescription
        }
    }

    func guestLogin(appState: AppState) async {
        guard !isLoading else { return } // prevent double-tap
        isLoading = true
        errorMessage = ""

        let result = await authService?.guestLogin()
        isLoading = false
        if case .failure(let error) = result {
            errorMessage = error.localizedDescription
        }
        // Navigation is handled inside AuthService.guestLogin()
    }

    func handleAppleSignIn(result: Result<ASAuthorization, Error>, appState: AppState) async {
        switch result {
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                errorMessage = "Apple Sign In failed"
                return
            }

            isLoading = true; errorMessage = ""

            do {
                let body = OAuthSignInRequest(idToken: idToken, accessToken: nil, provider: "apple")
                let data: AuthSessionEnvelope = try await APIClient.shared.post(
                    APIEndpoints.authApple,
                    body: body
                )

                KeychainManager.shared.saveAccessToken(data.accessToken)
                KeychainManager.shared.saveRefreshToken(data.refreshToken)
                await APIClient.shared.setAuthToken(data.accessToken)

                let charResult = await authService?.loadCharactersPublic() ?? .noCharacter

                isLoading = false
                // Fresh login always goes to character selection
            // (auto-login on app restart handles the "skip to hub" path)
            switch charResult {
                case .hasCharacter, .multipleCharacters, .noCharacter:
                    appState.currentScreen = .characterSelect
                case .noTokens:
                    break
                }
            } catch {
                isLoading = false
                errorMessage = "Apple Sign In failed: \(error.localizedDescription)"
            }

        case .failure(let error):
            // User cancelled — don't show error for cancellation
            let nsError = error as NSError
            if nsError.code != ASAuthorizationError.canceled.rawValue {
                errorMessage = error.localizedDescription
            }
        }
    }

    func handleGoogleSignIn(appState: AppState) async {
        guard !isLoading else { return } // prevent double-tap
        isLoading = true; errorMessage = ""

        do {
            let googleResult = try await GoogleSignInHelper.signIn()

            let body = OAuthSignInRequest(
                idToken: googleResult.idToken,
                accessToken: googleResult.accessToken,
                provider: "google"
            )
            let data: AuthSessionEnvelope = try await APIClient.shared.post(
                APIEndpoints.authGoogle,
                body: body
            )

            KeychainManager.shared.saveAccessToken(data.accessToken)
            KeychainManager.shared.saveRefreshToken(data.refreshToken)
            await APIClient.shared.setAuthToken(data.accessToken)

            let charResult = await authService?.loadCharactersPublic() ?? .noCharacter

            isLoading = false
            // Fresh login always goes to character selection
            // (auto-login on app restart handles the "skip to hub" path)
            switch charResult {
            case .hasCharacter, .multipleCharacters, .noCharacter:
                appState.currentScreen = .characterSelect
            case .noTokens:
                break
            }
        } catch {
            isLoading = false
            // Don't show error if user cancelled
            let nsError = error as NSError
            if nsError.domain == "com.google.GIDSignIn" && nsError.code == -5 {
                return // user cancelled
            }
            errorMessage = "Google Sign In failed: \(error.localizedDescription)"
        }
    }

    var isResettingPassword = false

    func sendPasswordReset(appState: AppState) async {
        let trimmed = forgotEmail.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty, trimmed.contains("@") else {
            errorMessage = "Please enter a valid email"
            return
        }
        guard !isResettingPassword else { return }
        isResettingPassword = true

        let result = await authService?.forgotPassword(email: trimmed)
        isResettingPassword = false
        switch result {
        case .success:
            appState.showToast("Password reset email sent", type: .info)
            forgotEmail = ""
        case .failure(let error):
            errorMessage = error.localizedDescription
        case .none:
            errorMessage = "Failed to send reset email"
        }
    }

    #if DEBUG
    func devLogin(appState: AppState) async {
        // Try Xcode scheme environment variables first, then fall back to text fields
        let devEmail = ProcessInfo.processInfo.environment["DEV_EMAIL"] ?? email
        let devPassword = ProcessInfo.processInfo.environment["DEV_PASSWORD"] ?? password

        guard !devEmail.isEmpty, !devPassword.isEmpty else {
            errorMessage = "Set DEV_EMAIL / DEV_PASSWORD in Xcode Scheme, or type credentials above"
            return
        }

        email = devEmail
        password = devPassword
        isLoading = true
        errorMessage = ""

        let result = await authService?.login(email: devEmail, password: devPassword)
        isLoading = false
        if case .failure(let error) = result {
            errorMessage = error.localizedDescription
        }
    }
    #endif

    /// Programmatically trigger Apple Sign In from a regular SwiftUI Button
    func triggerAppleSignIn(appState: AppState) {
        let helper = AppleSignInHelper()
        appleSignInHelper = helper // retain until callback
        helper.signIn { [weak self] result in
            Task { @MainActor in
                await self?.handleAppleSignIn(result: result, appState: appState)
                self?.appleSignInHelper = nil
            }
        }
    }

    private func validate() -> Bool {
        if email.trimmingCharacters(in: .whitespaces).isEmpty {
            errorMessage = "Please enter your email"
            return false
        }
        if password.isEmpty {
            errorMessage = "Please enter your password"
            return false
        }
        return true
    }
}

// MARK: - Programmatic Apple Sign In

final class AppleSignInHelper: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    private var completion: ((Result<ASAuthorization, Error>) -> Void)?

    func signIn(completion: @escaping (Result<ASAuthorization, Error>) -> Void) {
        self.completion = completion
        let provider = ASAuthorizationAppleIDProvider()
        let request = provider.createRequest()
        request.requestedScopes = [.email, .fullName]

        let controller = ASAuthorizationController(authorizationRequests: [request])
        controller.delegate = self
        controller.presentationContextProvider = self
        controller.performRequests()
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        completion?(.success(authorization))
        completion = nil
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        completion?(.failure(error))
        completion = nil
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        guard let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
              let window = scene.windows.first else {
            return ASPresentationAnchor()
        }
        return window
    }
}
