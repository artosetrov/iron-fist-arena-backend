import SwiftUI
import AuthenticationServices

/// Full registration screen for upgrading a guest account.
/// Supports email/password, Google, and Apple sign-in.
/// Preserves all progress — character data is transferred to the new identity.
struct UpgradeGuestView: View {
    @Environment(AppState.self) private var appState
    @State private var vm = UpgradeGuestViewModel()

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgPrimary.ignoresSafeArea()

            ScrollView {
                VStack(spacing: LayoutConstants.spaceLG) {
                    // Header
                    VStack(spacing: LayoutConstants.spaceSM) {
                        Image(decorative: "bind-gift")
                            .resizable()
                            .scaledToFit()
                            .frame(height: 150)

                        Text("Save Your Progress")
                            .font(DarkFantasyTheme.title)
                            .foregroundStyle(DarkFantasyTheme.goldBright)

                        Text(appState.guestGift.map { "Bind your hero to an account and take \($0.giftWords)." }
                             ?? "Bind your hero to an account and he follows you to any device.")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                            .multilineTextAlignment(.center)
                    }
                    .padding(.top, LayoutConstants.spaceLG)

                    // Apple & Google — brand-standard (SocialSignInButtons.swift)
                    SocialSignInButtons(
                        purpose: .continue,
                        onApple: {
                            SFXManager.shared.play(.uiTap)
                            vm.triggerAppleSignIn(appState: appState)
                        },
                        onGoogle: {
                            SFXManager.shared.play(.uiTap)
                            Task { await vm.handleGoogleSignIn(appState: appState) }
                        }
                    )
                    .disabled(vm.isLoading)
                    .padding(.horizontal, LayoutConstants.screenPadding)

                    // Divider — "OR"
                    HStack(spacing: LayoutConstants.spaceMD) {
                        Rectangle()
                            .fill(DarkFantasyTheme.borderSubtle)
                            .frame(height: 1)
                        Text("OR")
                            .font(DarkFantasyTheme.body)
                            .tracking(1)
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                            .fixedSize()
                        Rectangle()
                            .fill(DarkFantasyTheme.borderSubtle)
                            .frame(height: 1)
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)

                    // Email/Password Form
                    VStack(spacing: LayoutConstants.spaceMD) {
                        // Email
                        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                            Text("Email")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textSecondary)

                            TextField("", text: $vm.email)
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                                .keyboardType(.emailAddress)
                                .textContentType(.emailAddress)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                                .padding(.horizontal, LayoutConstants.spaceSM)
                                .frame(height: LayoutConstants.buttonHeightMD)
                                .background(
                                    RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                                        .fill(DarkFantasyTheme.bgTertiary)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                                        .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
                                )
                        }

                        // Username
                        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                            Text("Username")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textSecondary)

                            TextField("", text: $vm.username)
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                                .textContentType(.username)
                                .autocapitalization(.none)
                                .disableAutocorrection(true)
                                .padding(.horizontal, LayoutConstants.spaceSM)
                                .frame(height: LayoutConstants.buttonHeightMD)
                                .background(
                                    RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                                        .fill(DarkFantasyTheme.bgTertiary)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                                        .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
                                )
                        }

                        // Password
                        VStack(alignment: .leading, spacing: LayoutConstants.spaceXS) {
                            Text("Password")
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textSecondary)

                            SecureField("", text: $vm.password)
                                .font(DarkFantasyTheme.body)
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                                .textContentType(.newPassword)
                                .padding(.horizontal, LayoutConstants.spaceSM)
                                .frame(height: LayoutConstants.buttonHeightMD)
                                .background(
                                    RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                                        .fill(DarkFantasyTheme.bgTertiary)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                                        .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
                                )

                            if vm.password.count > 0 && vm.password.count < 6 {
                                Text("Minimum 6 characters")
                                    .font(DarkFantasyTheme.body)
                                    .foregroundStyle(DarkFantasyTheme.danger)
                            }
                        }
                    }
                    .padding(.horizontal, LayoutConstants.screenPadding)

                    // Error message
                    if let error = vm.errorMessage {
                        Text(error)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.danger)
                            .padding(.horizontal, LayoutConstants.screenPadding)
                    }

                    // Register button (email/password)
                    Button {
                        SFXManager.shared.play(.uiConfirm)
                        Task { await vm.upgrade(appState: appState) }
                    } label: {
                        Text("Create Account")
                    }
                    .buttonStyle(.primary(enabled: vm.isValid))
                    .buttonLoading(vm.isLoading)
                    .disabled(!vm.isValid || vm.isLoading)
                    .padding(.horizontal, LayoutConstants.screenPadding)

                    // Reassurance
                    HStack(spacing: LayoutConstants.spaceXS) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(DarkFantasyTheme.iconSmall)
                            .foregroundStyle(DarkFantasyTheme.textSuccess)
                        Text("All your progress will be kept")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSuccess)
                    }
                }
                .padding(.bottom, LayoutConstants.spaceLG)
            }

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
                Text("Register")
                    .font(DarkFantasyTheme.title)
                    .foregroundStyle(DarkFantasyTheme.goldBright)
            }
        }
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

@MainActor @Observable
final class UpgradeGuestViewModel {
    var email = ""
    var username = ""
    var password = ""
    var isLoading = false
    var errorMessage: String?
    /// What happens once the account exists. Default: back out of Settings
    /// (`mainPath`). The auth screen's sign-up passes its own (pop `authPath`).
    var onSuccess: ((AppState) -> Void)?
    private var appleSignInHelper: AppleSignInHelper?

    /// The bind went through: the account's session, and its gift if it paid one.
    private func adopt(_ result: AuthSessionEnvelope, appState: AppState) async {
        KeychainManager.shared.saveAccessToken(result.accessToken)
        KeychainManager.shared.saveRefreshToken(result.refreshToken)
        await APIClient.shared.setAuthToken(result.accessToken)

        appState.isGuest = false
        appState.guestBind = nil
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
                title: "HE KEEPS HIS WORD",
                subtitle: "Your hero is bound to your account",
                goldReward: gift.gold,
                gemsReward: gift.gems,
                xpReward: 0,
                lootItems: [],
                art: .object("bind-gift", fill: 0.92),
                showsBalance: appState.currentCharacter != nil
            )
        } else {
            appState.showToast("Your hero is bound", subtitle: "Sign in the same way on any device", type: .reward)
        }
        finish(appState)
    }

    private func finish(_ appState: AppState) {
        if let onSuccess { onSuccess(appState); return }
        if !appState.mainPath.isEmpty { appState.mainPath.removeLast() }
    }

    var isValid: Bool {
        !email.isEmpty && email.contains("@") && password.count >= 6 && !username.isEmpty
    }

    // MARK: - Email/Password Upgrade

    func upgrade(appState: AppState) async {
        guard isValid else { return }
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
            errorMessage = "Something went wrong. Please try again."
        }

        isLoading = false
    }

    // MARK: - Apple Sign In

    func triggerAppleSignIn(appState: AppState) {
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
                errorMessage = "Apple Sign In failed"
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
            errorMessage = "Google Sign In failed: \(error.localizedDescription)"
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
            errorMessage = error.userMessage
        } catch {
            errorMessage = "Something went wrong. Please try again."
        }

        isLoading = false
    }
}
