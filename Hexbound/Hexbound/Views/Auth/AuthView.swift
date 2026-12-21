import SwiftUI

// MARK: - Auth Mode

enum AuthMode: Hashable {
    case signin
    case signup

    var headerTitle: String {
        switch self {
        case .signin: return "LOG IN"
        case .signup: return "CREATE ACCOUNT"
        }
    }

    var headerSubtitle: String {
        switch self {
        case .signin: return "Welcome back, warrior"
        case .signup: return "Join the Arena"
        }
    }

    var ctaLabel: String {
        switch self {
        case .signin: return "LOG IN"
        case .signup: return "CREATE ACCOUNT"
        }
    }

    var passwordPlaceholder: String {
        switch self {
        case .signin: return "Password"
        case .signup: return "Password (6+ chars)"
        }
    }
}

// MARK: - Unified Auth View

/// Unified Log in / Sign up screen. Replaces the old LoginView + RegisterDetailView
/// split. Driven by a tab toggle at the top so the user can switch modes without
/// leaving the screen. Apple and Google sit on top (2026-12-19, Art: "can I make
/// an account straight with Google and Apple?"). A guest's sign-up goes through
/// the guest upgrade, so the heroes and progress come along.
struct AuthView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    @State private var mode: AuthMode
    @State private var email = ""
    @State private var password = ""
    @State private var confirmPassword = ""

    @State private var loginVM = LoginViewModel()
    @State private var registerVM = RegisterViewModel()
    @State private var upgradeVM = UpgradeGuestViewModel()

    init(initialMode: AuthMode) {
        _mode = State(initialValue: initialMode)
    }

    var body: some View {
        ZStack {
            AuthBackground()

            // The title screen's storm, without the lightning: a form wants a
            // calm sky.
            AmbientStormView(layers: [.fog, .embers, .ash])
                .ignoresSafeArea()

            ScrollView {
                VStack(spacing: LayoutConstants.spaceLG) {
                    Spacer().frame(height: LayoutConstants.space2XL)

                    // Header
                    VStack(spacing: LayoutConstants.spaceSM) {
                        Text(mode.headerTitle)
                            .font(DarkFantasyTheme.title)
                            .foregroundStyle(DarkFantasyTheme.goldBright)

                        Text(mode.headerSubtitle)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                    }
                    .padding(.bottom, LayoutConstants.spaceXS)

                    // Mode toggle — two ghost labels with gold underline on active
                    HStack(spacing: LayoutConstants.spaceLG) {
                        modeToggleButton(label: "Log in", target: .signin)
                        modeToggleButton(label: "Sign Up", target: .signup)
                    }

                    // Apple & Google — brand-standard (SocialSignInButtons.swift)
                    SocialSignInButtons(
                        purpose: mode == .signup ? .signUp : .signIn,
                        onApple: {
                            SFXManager.shared.play(.uiTap)
                            if upgradesGuest { upgradeVM.triggerAppleSignIn(appState: appState) }
                            else { loginVM.triggerAppleSignIn(appState: appState) }
                        },
                        onGoogle: {
                            SFXManager.shared.play(.uiTap)
                            Task {
                                if upgradesGuest { await upgradeVM.handleGoogleSignIn(appState: appState) }
                                else { await loginVM.handleGoogleSignIn(appState: appState) }
                            }
                        }
                    )
                    .disabled(isLoading)

                    HStack(spacing: LayoutConstants.spaceMD) {
                        ForgedDivider(showsBoss: false, railHeight: 6)
                        Text("Or with Email")
                            .font(DarkFantasyTheme.body.weight(.semibold))
                            .tracking(1.5)
                            .foregroundStyle(DarkFantasyTheme.textTertiary)
                            .fixedSize()
                        ForgedDivider(showsBoss: false, railHeight: 6)
                    }
                    .accessibilityHidden(true)

                    // Form
                    VStack(spacing: LayoutConstants.spaceMD) {
                        StyledTextField(
                            placeholder: "Email",
                            text: $email,
                            assetIcon: "hud-inbox",
                            keyboardType: .emailAddress,
                            autocapitalization: .never
                        )
                        .accessibilityLabel("Email address")

                        StyledSecureField(
                            placeholder: mode.passwordPlaceholder,
                            text: $password,
                            assetIcon: "icon-padlock"
                        )
                        .accessibilityLabel("Password")

                        if mode == .signup {
                            StyledSecureField(
                                placeholder: "Confirm Password",
                                text: $confirmPassword,
                                assetIcon: "icon-padlock"
                            )
                            .accessibilityLabel("Confirm password")
                            .transition(.opacity)
                        }
                    }

                    // Primary CTA
                    Button {
                        SFXManager.shared.play(.uiConfirm)
                        submit()
                    } label: {
                        Text(mode.ctaLabel)
                    }
                    .buttonStyle(.primary(enabled: !isLoading))
                    .disabled(isLoading)
                    .accessibilityLabel(mode.ctaLabel)

                    // Error / status message
                    if !currentMessage.isEmpty {
                        Text(currentMessage)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(
                                currentMessage.contains("Check your email")
                                    ? DarkFantasyTheme.textSuccess
                                    : DarkFantasyTheme.textDanger
                            )
                            .multilineTextAlignment(.center)
                            .transition(.opacity)
                    }

                    // Forgot password link — sign in only
                    if mode == .signin {
                        Button("Forgot Password?") {
                            SFXManager.shared.play(.uiTap)
                            loginVM.forgotEmail = email
                            loginVM.showForgotPassword = true
                        }
                        .buttonStyle(.ghost)
                        .accessibilityLabel("Reset your password")
                        .padding(.top, LayoutConstants.spaceXS)
                    }

                    Spacer()
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.authBottomInset)
            }

            if isLoading {
                LoadingOverlay()
            }
        }
        .navigationBarBackButtonHidden(true)
        .toolbarBackground(.hidden, for: .navigationBar)
        .toolbar {
            ToolbarItem(placement: .navigationBarLeading) {
                HubLogoButton {
                    if !appState.authPath.isEmpty {
                        appState.authPath.removeLast()
                    }
                }
            }
            .noGlassPlatter()
        }
        .onAppear {
            loginVM.setup(appState: appState, cache: cache)
            registerVM.setup(appState: appState)
            upgradeVM.onSuccess = { state in
                if !state.authPath.isEmpty { state.authPath.removeLast() }
            }
        }
        .forgedDialog(
            "Reset Password",
            isPresented: $loginVM.showForgotPassword,
            medal: .key,
            message: "Enter your email and we'll send a password reset link.",
            field: ForgedDialogField(
                placeholder: "Email",
                text: $loginVM.forgotEmail,
                keyboard: .emailAddress,
                autocapitalization: .never
            ),
            actions: [
                ForgedDialogAction(title: "Send Reset Link") {
                    Task { await loginVM.sendPasswordReset(appState: appState) }
                },
                .cancel(),
            ]
        )
    }

    // MARK: - Derived State

    private var isLoading: Bool {
        loginVM.isLoading || registerVM.isLoading || upgradeVM.isLoading
    }

    /// A guest signing up keeps the heroes they already made: the account is
    /// the guest upgraded, not a new one.
    private var upgradesGuest: Bool { appState.isGuest && mode == .signup }

    private var currentMessage: String {
        if upgradesGuest, let message = upgradeVM.errorMessage, !message.isEmpty { return message }
        return mode == .signin ? loginVM.errorMessage : registerVM.errorMessage
    }

    // MARK: - Actions

    private func submit() {
        switch mode {
        case .signin:
            loginVM.email = email
            loginVM.password = password
            Task { await loginVM.login(appState: appState) }
        case .signup where upgradesGuest:
            guard password == confirmPassword else {
                upgradeVM.errorMessage = "Passwords don't match"
                return
            }
            upgradeVM.email = email
            upgradeVM.password = password
            upgradeVM.username = email.split(separator: "@").first.map(String.init) ?? "player"
            guard upgradeVM.isValid else {
                upgradeVM.errorMessage = "Enter an email and a password of 6+ characters"
                return
            }
            Task { await upgradeVM.upgrade(appState: appState) }
        case .signup:
            registerVM.email = email
            registerVM.password = password
            registerVM.confirmPassword = confirmPassword
            Task { await registerVM.register(appState: appState) }
        }
    }

    // MARK: - Mode Toggle

    @ViewBuilder
    private func modeToggleButton(label: String, target: AuthMode) -> some View {
        let isActive = mode == target
        Button {
            guard mode != target else { return }
            SFXManager.shared.play(.uiTap)
            // Clear errors and confirm field when switching modes so the form feels fresh.
            loginVM.errorMessage = ""
            registerVM.errorMessage = ""
            upgradeVM.errorMessage = nil
            if target == .signin {
                confirmPassword = ""
            }
            withAnimation(.easeInOut(duration: 0.2)) {
                mode = target
            }
        } label: {
            VStack(spacing: LayoutConstants.spaceXS) {
                Text(label)
                    .font(DarkFantasyTheme.buttonLabelCompact)
                    .foregroundStyle(isActive ? DarkFantasyTheme.goldBright : DarkFantasyTheme.textTertiary)

                Rectangle()
                    .fill(isActive ? DarkFantasyTheme.gold : Color.clear)
                    .frame(height: 2)
            }
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("Switch to \(label.lowercased())")
        .accessibilityAddTraits(isActive ? .isSelected : [])
    }
}
