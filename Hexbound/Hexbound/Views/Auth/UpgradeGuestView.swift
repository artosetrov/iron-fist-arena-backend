import SwiftUI
import AuthenticationServices

/// Binding a guest's hero to an email: the second page of `BindHeroModal`, which
/// has already offered Apple and Google. It was the old Register form until
/// 2026-12-27 (Art's screenshot: system icons, blue boxes, three fields).
/// The name of the account is taken from the email; nobody sees it in the game.
struct UpgradeGuestView: View {
    @Environment(AppState.self) private var appState
    @State private var vm = UpgradeGuestViewModel()

    private var isWalled: Bool { appState.isGuestWalled }
    private var heroName: String { appState.currentCharacter?.characterName ?? tr("Your hero", "Твой герой") }

    /// How much of the picture stands above the card.
    private static let rise: CGFloat = 150

    var body: some View {
        ZStack {
            ScreenBackdrop(image: "bg-armory", scrim: .text)

            ScrollView(showsIndicators: false) {
                card
                    .padding(.top, Self.rise + LayoutConstants.spaceMD)
                    .padding(.horizontal, LayoutConstants.screenPadding)
                    .padding(.bottom, LayoutConstants.spaceLG)
            }
            .scrollDismissesKeyboard(.interactively)

            if vm.isLoading {
                LoadingOverlay()
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton()
            }
            .noGlassPlatter()
            ToolbarItem(placement: .principal) {
                Text(tr("Bind by Email", "Привязать к почте"))
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
    }

    private var card: some View {
        VStack(spacing: LayoutConstants.spaceMD) {
            BindHeroPicture(isWalled: isWalled, rise: Self.rise)

            Text(tr("\(heroName) follows your email to any device. Everything he has stays his.", "\(heroName) пойдёт за твоей почтой на любое устройство. Всё нажитое останется при нём."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            if let offer = appState.guestGift {
                BindGiftPurses(offer: offer)
            }

            StyledTextField(
                placeholder: tr("Email", "Почта"),
                text: $vm.email,
                assetIcon: "hud-inbox",
                keyboardType: .emailAddress,
                autocapitalization: .never
            )
            .accessibilityLabel("Email address")

            StyledSecureField(
                placeholder: tr("Password, 6 or more", "Пароль, от 6 знаков"),
                text: $vm.password,
                assetIcon: "icon-padlock"
            )
            .accessibilityLabel("Password, six characters or more")

            if let error = vm.errorMessage {
                Text(error)
                    .font(DarkFantasyTheme.body)
                    .foregroundStyle(DarkFantasyTheme.textDanger)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Button(tr("Bind my hero", "Привязать героя")) {
                SFXManager.shared.play(.uiConfirm)
                vm.username = vm.email.split(separator: "@").first.map(String.init) ?? "player"
                Task { await vm.upgrade(appState: appState) }
            }
            .buttonStyle(.primary(enabled: vm.isValid))
            .disabled(!vm.isValid || vm.isLoading)
        }
        .modalOverlay()
    }
}

// MARK: - ViewModel

private struct GuestUpgradeRequest: Encodable {
    let email: String
    let password: String
    let username: String
}

private struct GuestOAuthUpgradeRequest: Encodable {
    let idToken: String
    let accessToken: String?
    let provider: String
}

/// The 409 of `upgrade-guest-oauth`: the account has a hero of its own.
private struct AccountHasHero: Decodable {
    struct Hero: Decodable {
        let name: String
        let level: Int
    }

    let code: String
    let hero: Hero
}

@MainActor @Observable
final class UpgradeGuestViewModel {
    /// Two rosters can't become one: the player chooses who he plays.
    struct Conflict: Equatable {
        let way: SignInWay
        let hero: String
        let level: Int
        fileprivate let token: String
        fileprivate let accessToken: String?
    }


    var email = ""
    var username = ""
    var password = ""
    var isLoading = false
    var errorMessage: String?
    /// What happens once the account exists. Default: back out of Settings
    /// (`mainPath`). The auth screen's sign-up passes its own (pop `authPath`).
    var onSuccess: ((AppState) -> Void)?
    var conflict: Conflict?
    /// Bound without a gift: `BindHeroModal` says so itself, everywhere else it is a toast.
    private(set) var isBound = false
    var saysBoundItself = false
    /// What was tried last, for "Try again".
    private(set) var lastWay: SignInWay?
    private var appleSignInHelper: AppleSignInHelper?

    /// The bind went through: the account's session, and its gift if it paid one.
    private func adopt(_ result: AuthSessionEnvelope, appState: AppState) async {
        KeychainManager.shared.saveAccessToken(result.accessToken)
        KeychainManager.shared.saveRefreshToken(result.refreshToken)
        await APIClient.shared.setAuthToken(result.accessToken)

        appState.isGuest = false
        appState.guestBind = nil
        if let address = result.user?.email { appState.currentUser?.email = address }
        if let hero = appState.currentCharacter { LastHero.remember(hero, isGuest: false) }
        // Persist it: after a relaunch the account must not come back as a guest.
        KeychainManager.shared.saveIsGuest(false)
        // Apple and Google binds make a new account id. A purchase that still
        // carried the guest's would be refused after Apple has charged.
        if let id = result.user?.id { StoreKitService.shared.appAccountToken = UUID(uuidString: id) }

        if let gift = result.bindGift {
            if let hero = appState.currentCharacter {
                appState.applyAuthoritativeRewardState(gold: hero.gold + gift.gold, gems: (hero.gems ?? 0) + gift.gems)
            }
            appState.claimRewardConfig = ClaimRewardConfig(
                title: tr("HE KEEPS HIS WORD", "ОН ДЕРЖИТ СЛОВО"),
                subtitle: tr("Your hero is bound to your account", "Герой привязан к твоему аккаунту"),
                goldReward: gift.gold,
                gemsReward: gift.gems,
                xpReward: 0,
                lootItems: [],
                art: .object("bind-gift", fill: 0.92),
                showsBalance: appState.currentCharacter != nil
            )
        } else if saysBoundItself {
            isBound = true
            return
        } else {
            appState.showToast(tr("Your hero is bound", "Герой привязан"), subtitle: tr("Sign in the same way on any device", "Входи так же на любом устройстве"), type: .reward)
        }
        finish(appState)
    }

    /// "Go on" under the news.
    func goOn(_ appState: AppState) { finish(appState) }

    func tryAgain(_ appState: AppState) {
        errorMessage = nil
        switch lastWay {
        case .apple: triggerAppleSignIn(appState: appState)
        case .google: Task { await handleGoogleSignIn(appState: appState) }
        default: break
        }
    }

    /// Into the account that has a hero. The guest's own stays on this phone: PLAY
    /// finds him by the phone.
    func playTheOther(_ appState: AppState) async {
        guard let conflict, !isLoading else { return }
        isLoading = true
        errorMessage = nil
        do {
            let body = GuestOAuthUpgradeRequest(
                idToken: conflict.token, accessToken: conflict.accessToken,
                provider: conflict.way == .google ? "google" : "apple"
            )
            let session: AuthSessionEnvelope = try await APIClient.shared.post(
                conflict.way == .google ? APIEndpoints.authGoogle : APIEndpoints.authApple, body: body
            )
            if appState.activeModal?.kind == .bindHero { appState.dismissActiveModal() }
            appState.guestBind = nil
            _ = await AuthService(appState: appState).enterAccount(with: session)
        } catch let error as APIError {
            errorMessage = error.userMessage
        } catch {
            errorMessage = tr("Something went wrong. Please try again.", "Что-то пошло не так. Попробуй ещё раз.")
        }
        self.conflict = nil
        isLoading = false
    }

    private func finish(_ appState: AppState) {
        if let onSuccess { onSuccess(appState); return }
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
    }

    var isValid: Bool {
        // "a@" passed: a dot after the @ is the least an address has.
        let parts = email.trimmingCharacters(in: .whitespacesAndNewlines).split(separator: "@", omittingEmptySubsequences: false)
        return parts.count == 2 && !parts[0].isEmpty && parts[1].contains(".") && !parts[1].hasSuffix(".") && password.count >= 6
    }

    // MARK: - Email/Password Upgrade

    func upgrade(appState: AppState) async {
        guard isValid else { return }
        // Autofill leaves a space after the address.
        email = email.trimmingCharacters(in: .whitespacesAndNewlines)
        isLoading = true
        errorMessage = nil

        do {
            let body = GuestUpgradeRequest(
                email: email,
                password: password,
                username: username
            )
            let result: AuthSessionEnvelope = try await APIClient.shared.post(
                APIEndpoints.authUpgradeGuest,
                body: body
            )

            await adopt(result, appState: appState)
        } catch let error as APIError {
            errorMessage = error.userMessage
        } catch {
            errorMessage = tr("Something went wrong. Please try again.", "Что-то пошло не так. Попробуй ещё раз.")
        }

        isLoading = false
    }

    // MARK: - Apple Sign In

    func triggerAppleSignIn(appState: AppState) {
        lastWay = .apple
        let helper = AppleSignInHelper()
        appleSignInHelper = helper
        helper.signIn { result in
            Task { @MainActor in
                await self.handleAppleSignIn(result: result, appState: appState)
                self.appleSignInHelper = nil
            }
        }
    }

    func handleAppleSignIn(result: Result<ASAuthorization, Error>, appState: AppState) async {
        switch result {
        case .success(let auth):
            guard let credential = auth.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8) else {
                errorMessage = tr("Apple Sign In failed", "Вход через Apple не удался")
                return
            }

            await upgradeWithOAuth(
                idToken: idToken,
                accessToken: nil,
                provider: "apple",
                appState: appState
            )

        case .failure(let error):
            // User cancelled — don't show error for cancellation
            let nsError = error as NSError
            if nsError.code != ASAuthorizationError.canceled.rawValue {
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: - Google Sign In

    func handleGoogleSignIn(appState: AppState) async {
        lastWay = .google
        do {
            let googleResult = try await GoogleSignInHelper.signIn()
            await upgradeWithOAuth(
                idToken: googleResult.idToken,
                accessToken: googleResult.accessToken,
                provider: "google",
                appState: appState
            )
        } catch {
            // Don't show error if user cancelled
            let nsError = error as NSError
            if nsError.domain == "com.google.GIDSignIn" && nsError.code == -5 {
                return // user cancelled
            }
            errorMessage = tr("Google Sign In failed: \(error.localizedDescription)", "Вход через Google не удался: \(error.localizedDescription)")
        }
    }

    // MARK: - OAuth Upgrade (shared)

    private func upgradeWithOAuth(
        idToken: String,
        accessToken: String?,
        provider: String,
        appState: AppState
    ) async {
        isLoading = true
        errorMessage = nil

        do {
            let body = GuestOAuthUpgradeRequest(
                idToken: idToken,
                accessToken: accessToken,
                provider: provider
            )

            let result: AuthSessionEnvelope = try await APIClient.shared.post(
                APIEndpoints.authUpgradeGuestOAuth,
                body: body
            )

            await adopt(result, appState: appState)
        } catch let error as APIError {
            if let other = error.decodedResponseBody(AccountHasHero.self), other.code == "ACCOUNT_HAS_HERO" {
                conflict = Conflict(
                    way: provider == "google" ? .google : .apple, hero: other.hero.name, level: other.hero.level,
                    token: idToken, accessToken: accessToken
                )
            } else {
                errorMessage = error.userMessage
            }
        } catch {
            errorMessage = tr("Something went wrong. Please try again.", "Что-то пошло не так. Попробуй ещё раз.")
        }

        isLoading = false
    }
}

#if DEBUG
extension UpgradeGuestViewModel {
    /// A state of the card for the walk that takes pictures (`DuelPreviewView`).
    enum Pose { case conflict, failed, bound }

    func pose(_ pose: Pose) {
        switch pose {
        case .conflict: conflict = Conflict(way: .google, hero: "Grimna", level: 12, token: "", accessToken: nil)
        case .failed: errorMessage = tr("Google Sign In failed", "Вход через Google не удался")
        case .bound: isBound = true
        }
    }
}
#endif
