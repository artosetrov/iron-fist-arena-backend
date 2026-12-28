import Foundation

enum AutoLoginResult {
    case noTokens
    case hasCharacter        // exactly 1 hero, auto-selected
    case multipleCharacters  // 2+ heroes, needs selection screen
    case noCharacter         // 0 heroes
}

private struct EmailAuthRequest: Encodable {
    let email: String
    let password: String
}

private struct RegisterRequest: Encodable {
    let email: String
    let password: String
    let username: String
}

private struct GuestLoginRequest: Encodable {
    let deviceId: String
}

private struct ForgotPasswordRequest: Encodable {
    let email: String
}

struct AuthUserEnvelope: Decodable {
    let id: String
    let email: String?
    let role: String?
}

struct AuthSessionEnvelope: Decodable {
    let accessToken: String
    let refreshToken: String
    let expiresIn: Int?
    let restored: Bool?
    let user: AuthUserEnvelope?
    /// Paid for binding a guest's hero, once per account.
    var bindGift: BindGift? = nil
}

private struct ForgotPasswordResponse: Decodable {
    let success: Bool
    let message: String
}

@MainActor
final class AuthService {
    private let appState: AppState
    private var cache: GameDataCache?

    init(appState: AppState, cache: GameDataCache? = nil) {
        self.appState = appState
        self.cache = cache
    }

    // MARK: - Login

    /// Only asks; `enterAccount` goes in.
    func login(email: String, password: String) async -> Result<AuthSessionEnvelope, APIError> {
        do {
            let body = EmailAuthRequest(email: email, password: password)
            let result: AuthSessionEnvelope = try await APIClient.shared.post(
                APIEndpoints.authLogin,
                body: body
            )
            return .success(result)
        } catch let error as APIError {
            return .failure(error)
        } catch {
            return .failure(.networkError(error))
        }
    }

    /// Every sign-in to a real account (email, Apple, Google) ends here, so none
    /// can forget the guest flag. Apple and Google did: the account kept the
    /// "Save your progress" banner, and the first 401 would have signed the
    /// player back in as the guest.
    /// Fresh login always goes to character selection
    /// (auto-login on app restart handles the "skip to hub" path).
    /// False: the account has no hero, and the player stays where he is to say
    /// whether it is the right one.
    func enterAccount(with session: AuthSessionEnvelope) async -> Bool {
        await adoptAccountTokens(session)

        // Nothing of the guest who was here may reach the account. The purchase
        // token most of all: the server refuses a stranger's after Apple charges.
        appState.userCharacters = []
        appState.currentUser = nil
        StoreKitService.shared.appAccountToken = nil
        StoreKitService.shared.onCredited = nil

        let found = await loadCharacters()
        if found == .noCharacter, !heroesUnknown { return false }
        appState.enterGateAfterSignIn()
        return true
    }

    private func adoptAccountTokens(_ session: AuthSessionEnvelope) async {
        KeychainManager.shared.saveAccessToken(session.accessToken)
        KeychainManager.shared.saveRefreshToken(session.refreshToken)
        KeychainManager.shared.saveIsGuest(false)
        // The next launch must not fall back to the guest. PLAY still finds the
        // guest's heroes by deviceId.
        KeychainManager.shared.setGuestOnDevice(false)
        await APIClient.shared.setAuthToken(session.accessToken)
        appState.isGuest = false
        setupUnauthorizedHandler()
    }

    /// Builds before 2026-12-25 left the guest flag on after an Apple or Google
    /// sign-in. The session knows whose it is: the server gives every guest an
    /// address on its own domain (`/api/auth/guest-login`).
    private func clearStaleGuestFlag(sessionEmail: String?) {
        guard appState.isGuest,
              let email = sessionEmail, !email.isEmpty,
              !email.lowercased().hasSuffix("@guest.ironfist.local") else { return }
        appState.isGuest = false
        KeychainManager.shared.saveIsGuest(false)
        KeychainManager.shared.setGuestOnDevice(false)
    }

    // MARK: - Register

    /// Only asks; `enterAccount` goes in.
    func register(email: String, password: String, username: String) async -> Result<AuthSessionEnvelope, APIError> {
        do {
            let body = RegisterRequest(email: email, password: password, username: username)
            let result: AuthSessionEnvelope = try await APIClient.shared.post(
                APIEndpoints.authRegister,
                body: body
            )

            return .success(result)
        } catch let error as APIError {
            return .failure(error)
        } catch {
            return .failure(.networkError(error))
        }
    }

    // MARK: - Guest Login

    func guestLogin() async -> Result<Void, APIError> {
        do {
            // Send stable deviceId so backend can restore existing guest progress
            // (rotates password server-side and returns a fresh session).
            let deviceId = KeychainManager.shared.deviceId
            let body = GuestLoginRequest(deviceId: deviceId)
            let result: AuthSessionEnvelope = try await APIClient.shared.post(
                APIEndpoints.authGuestLogin,
                body: body
            )

            KeychainManager.shared.saveAccessToken(result.accessToken)
            KeychainManager.shared.saveRefreshToken(result.refreshToken)
            KeychainManager.shared.saveIsGuest(true)
            KeychainManager.shared.setGuestOnDevice(true)
            await APIClient.shared.setAuthToken(result.accessToken)

            // Setup 401 handler
            setupUnauthorizedHandler()

            // Mark as guest
            appState.isGuest = true

            // Load characters and route appropriately
            let charResult = await loadCharacters()
            switch charResult {
            case .hasCharacter:
                if let cache = cache {
                    let initService = GameInitService(appState: appState, cache: cache)
                    await initService.loadGameData()
                }
                appState.currentScreen = .game
            case .multipleCharacters:
                appState.currentScreen = .characterSelect
            case .noCharacter:
                appState.currentScreen = .characterSelect
            case .noTokens:
                break
            }

            return .success(())
        } catch let error as APIError {
            return .failure(error)
        } catch {
            return .failure(.networkError(error))
        }
    }

    // MARK: - Auto Login

    /// True only when Supabase definitively refused the session.
    private static func isSessionRejected(_ error: Error) -> Bool {
        if case APIError.unauthorized = error { return true }
        return false
    }

    /// Boot-time guest restore (QA 2026-12-20, B44): the same call as PLAY,
    /// keyed by the stable deviceId, but it only reports where the session
    /// belongs and leaves the routing to the boot flow.
    func restoreGuestSession() async -> AutoLoginResult {
        guard KeychainManager.shared.hasGuestOnDevice else { return .noTokens }
        do {
            let body = GuestLoginRequest(deviceId: KeychainManager.shared.deviceId)
            let result: AuthSessionEnvelope = try await APIClient.shared.post(
                APIEndpoints.authGuestLogin,
                body: body
            )
            KeychainManager.shared.saveAccessToken(result.accessToken)
            KeychainManager.shared.saveRefreshToken(result.refreshToken)
            KeychainManager.shared.saveIsGuest(true)
            await APIClient.shared.setAuthToken(result.accessToken)
            setupUnauthorizedHandler()
            appState.isGuest = true
            return await loadCharacters()
        } catch {
            return .noTokens
        }
    }

    func tryAutoLogin() async -> AutoLoginResult {
        // Try refresh token first
        guard let refreshToken = KeychainManager.shared.refreshToken else {
            return .noTokens
        }

        // Restore guest flag from Keychain
        appState.isGuest = KeychainManager.shared.isGuest
        if appState.isGuest { KeychainManager.shared.setGuestOnDevice(true) }

        do {
            let result = try await SupabaseAuthClient.shared.refreshToken(refreshToken)

            clearStaleGuestFlag(sessionEmail: result.email)

            // Save new tokens
            KeychainManager.shared.saveAccessToken(result.accessToken)
            KeychainManager.shared.saveRefreshToken(result.refreshToken)
            await APIClient.shared.setAuthToken(result.accessToken)

            // Setup 401 handler
            setupUnauthorizedHandler()

            // Load characters (multi-hero)
            let characterResult = await loadCharacters()
            return characterResult
        } catch {
            // Offline, a timeout, a 5xx, or the boot race cancelling us is not
            // a dead session. Wiping the keychain there logged players out of
            // good sessions and stranded guests (their account lives only in
            // these tokens). Keep them; the next launch retries.
            guard Self.isSessionRejected(error) else { return .noTokens }

            // Try validating existing access token
            if let accessToken = KeychainManager.shared.accessToken {
                do {
                    let user = try await SupabaseAuthClient.shared.getUser(accessToken: accessToken)
                    clearStaleGuestFlag(sessionEmail: user.email)
                    await APIClient.shared.setAuthToken(accessToken)

                    // Setup 401 handler on fallback path too
                    setupUnauthorizedHandler()

                    let characterResult = await loadCharacters()
                    return characterResult
                } catch {
                    guard Self.isSessionRejected(error) else { return .noTokens }
                    // Token invalid
                    if !appState.isGuest { appState.signInNotice = .signedOut }
                    KeychainManager.shared.clearAll()
                    appState.isGuest = false
                    return .noTokens
                }
            }
            if !appState.isGuest { appState.signInNotice = .signedOut }
            KeychainManager.shared.clearAll()
            appState.isGuest = false
            return .noTokens
        }
    }

    // MARK: - Forgot Password

    func forgotPassword(email: String) async -> Result<Void, APIError> {
        do {
            let body = ForgotPasswordRequest(email: email)
            let _: ForgotPasswordResponse = try await APIClient.shared.post(
                APIEndpoints.authForgotPassword,
                body: body
            )
            return .success(())
        } catch let error as APIError {
            return .failure(error)
        } catch {
            return .failure(.networkError(error))
        }
    }

    // MARK: - Load Characters

    // MARK: - Logout

    func logout() async {
        await APIClient.shared.clearAuthToken()
        appState.logout()
    }

    // MARK: - Private

    private func setupUnauthorizedHandler() {
        Task {
            await APIClient.shared.setOnGuestWall { [weak appState] in
                Task { @MainActor in appState?.meetGuestWall() }
            }
            await APIClient.shared.setOnUnauthorized { [weak self, weak appState] in
                Task { @MainActor in
                    // Guests: attempt silent re-auth via stable deviceId.
                    // Only if that fails do we show the session expired modal.
                    if KeychainManager.shared.isGuest, let self = self {
                        // Re-entrancy guard: don't stack reauth attempts if one is already running
                        if Self.guestReauthInFlight { return }
                        Self.guestReauthInFlight = true
                        defer { Self.guestReauthInFlight = false }

                        let reauth = await self.guestLogin()
                        switch reauth {
                        case .success:
                            // Tokens rotated, appState.currentScreen switched back to .game.
                            // Silent success — no modal, progress preserved.
                            return
                        case .failure:
                            // Silent re-auth failed — fall through to modal.
                            appState?.triggerSessionExpired()
                        }
                        return
                    }

                    // Regular users: show blocking modal
                    appState?.triggerSessionExpired()
                }
            }
        }
    }

    /// Re-entrancy guard for guest silent re-auth so concurrent 401s don't
    /// stack multiple reauth attempts.
    @MainActor private static var guestReauthInFlight = false

    /// The last list of heroes did not come: "none" means nothing then.
    private var heroesUnknown = false

    /// Load all characters for the user and determine navigation result.
    /// If exactly 1 character, auto-selects it on appState.
    /// If 2+, stores them on appState.userCharacters for selection screen.
    private func loadCharacters() async -> AutoLoginResult {
        heroesUnknown = false
        do {
            let result: CharactersListResponse = try await APIClient.shared.get(APIEndpoints.characters)
            let decoded = result.characters.sorted { $0.level > $1.level }

            appState.userCharacters = decoded
            if let first = decoded.first { LastHero.remember(first, isGuest: appState.isGuest) }

            switch decoded.count {
            case 0:
                return .noCharacter
            case 1:
                // Auto-select the single hero
                appState.currentCharacter = decoded[0]
                return .hasCharacter
            default:
                // 2+ heroes — need selection screen
                return .multipleCharacters
            }
        } catch {
            #if DEBUG
            print("[AuthService] loadCharacters failed: \(error)")
            #endif
            heroesUnknown = true
            return .noCharacter
        }
    }

    /// Legacy single-character loader (used by loadCharacterPublic)
    @discardableResult
    private func loadCharacter() async -> Bool {
        let result = await loadCharacters()
        return result == .hasCharacter
    }
}

extension APIClient {
    func setOnGuestWall(_ handler: @escaping @Sendable () -> Void) {
        onGuestWall = handler
    }

    func setOnUnauthorized(_ handler: @escaping @Sendable () -> Void) {
        onUnauthorized = handler
    }
}
