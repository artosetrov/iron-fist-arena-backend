import SwiftUI
import AuthenticationServices

struct LoginView: View {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache
    @State private var vm = LoginViewModel()

    var body: some View {
        ZStack {
            AuthBackground()

            VStack(spacing: 0) {
                // 1. Branding
                Spacer()

                Image("hexbound-logo")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 280)

                Spacer()

                // Bottom form block
                VStack(spacing: LayoutConstants.spaceLG) {
                    // 2. Form
                    VStack(spacing: LayoutConstants.spaceMD) {
                        StyledTextField(
                            placeholder: "Email",
                            text: $vm.email,
                            icon: "envelope.fill",
                            keyboardType: .emailAddress,
                            autocapitalization: .never
                        )
                        .accessibilityLabel("Email address")

                        StyledSecureField(
                            placeholder: "Password",
                            text: $vm.password,
                            icon: "lock.fill"
                        )
                        .accessibilityLabel("Password")
                    }

                    // 3. Primary action
                    Button {
                        SFXManager.shared.play(.uiConfirm)
                        Task { await vm.login(appState: appState) }
                    } label: {
                        Text("Log in")
                    }
                    .buttonStyle(.primary(enabled: !vm.isLoading))
                    .disabled(vm.isLoading)
                    .accessibilityLabel("Log in")

                    // Error
                    if !vm.errorMessage.isEmpty {
                        Text(vm.errorMessage)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textDanger)
                            .multilineTextAlignment(.center)
                            .transition(.opacity)
                    }

                    // 4. Alternative login
                    VStack(spacing: LayoutConstants.spaceMD) {
                        HStack(spacing: LayoutConstants.spaceMD) {
                            Rectangle()
                                .fill(DarkFantasyTheme.borderSubtle)
                                .frame(height: 1)
                            Text("Connect with")
                                .font(DarkFantasyTheme.body)
                                .tracking(1)
                                .foregroundStyle(DarkFantasyTheme.textTertiary)
                                .fixedSize()
                            Rectangle()
                                .fill(DarkFantasyTheme.borderSubtle)
                                .frame(height: 1)
                        }

                        SocialSignInButtons(
                            onApple: {
                                SFXManager.shared.play(.uiTap)
                                vm.triggerAppleSignIn(appState: appState)
                            },
                            onGoogle: {
                                SFXManager.shared.play(.uiTap)
                                Task { await vm.handleGoogleSignIn(appState: appState) }
                            }
                        )
                    }

                    // 5. Secondary actions
                    HStack(spacing: LayoutConstants.spaceSM) {
                        Button("Forgot Password?") {
                            SFXManager.shared.play(.uiTap)
                            vm.showForgotPassword = true
                        }
                        .buttonStyle(.ghost)
                        .accessibilityLabel("Reset your password")

                        Text("·")
                            .foregroundStyle(DarkFantasyTheme.textTertiary)

                        Button("Sign Up") {
                            SFXManager.shared.play(.uiTap)
                            appState.authPath.append(AppRoute.register)
                        }
                        .buttonStyle(.ghost)
                        .accessibilityLabel("Create new account")
                    }
                    .padding(.top, LayoutConstants.spaceXS)

                }
                .padding(.horizontal, LayoutConstants.screenPadding)
                .padding(.bottom, LayoutConstants.authBottomInset)
            }

            if vm.isLoading {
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
            vm.setup(appState: appState, cache: cache)
        }
        .forgedDialog(
            "Reset Password",
            isPresented: $vm.showForgotPassword,
            medal: .key,
            message: "Enter your email and we'll send a password reset link.",
            field: ForgedDialogField(
                placeholder: "Email",
                text: $vm.forgotEmail,
                keyboard: .emailAddress,
                autocapitalization: .never
            ),
            actions: [
                ForgedDialogAction(title: "Send Reset Link") {
                    Task { await vm.sendPasswordReset(appState: appState) }
                },
                .cancel(),
            ]
        )
    }
}

// MARK: - Styled Text Field

struct StyledTextField: View {
    let placeholder: String
    @Binding var text: String
    var icon: String = ""
    var assetIcon: String = ""
    var keyboardType: UIKeyboardType = .default
    var autocapitalization: TextInputAutocapitalization = .sentences
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if !assetIcon.isEmpty {
                Image(assetIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
            } else if !icon.isEmpty {
                Image(systemName: icon)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                    .frame(width: LayoutConstants.iconMD)
            }

            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(DarkFantasyTheme.textTertiary))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textPrimary)
                .keyboardType(keyboardType)
                .textInputAutocapitalization(autocapitalization)
                .autocorrectionDisabled()
                .focused($focused)
        }
        .forgedInput(focused: focused)
    }
}

// MARK: - Styled Secure Field

struct StyledSecureField: View {
    let placeholder: String
    @Binding var text: String
    var icon: String = ""
    var assetIcon: String = ""
    @State private var isVisible = false
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if !assetIcon.isEmpty {
                Image(assetIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: 26, height: 26)
                    .accessibilityHidden(true)
            } else if !icon.isEmpty {
                Image(systemName: icon)
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
                    .frame(width: LayoutConstants.iconMD)
            }

            Group {
                if isVisible {
                    TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(DarkFantasyTheme.textTertiary))
                } else {
                    SecureField("", text: $text, prompt: Text(placeholder).foregroundStyle(DarkFantasyTheme.textTertiary))
                }
            }
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textPrimary)
            .textInputAutocapitalization(.never)
            .autocorrectionDisabled()
            .focused($focused)

            Button {
                isVisible.toggle()
            } label: {
                Image(systemName: isVisible ? "eye.slash" : "eye")
                    .font(DarkFantasyTheme.body.weight(.semibold))
                    .foregroundStyle(isVisible ? DarkFantasyTheme.goldBright : DarkFantasyTheme.gold.opacity(0.7))
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isVisible ? "Hide password" : "Show password")
        }
        .forgedInput(focused: focused)
    }
}

// MARK: - Forged input chrome

/// The kit's input (2026-12-19, Art: "the inputs look like a template — make
/// them custom"): the smoke plate of the kit — the same outline plate as the
/// guild's scroll field — at 58 pt, the caption clear of its end caps; a
/// focused field lights its plate gold.
private struct ForgedInputChrome: ViewModifier {
    let focused: Bool

    func body(content: Content) -> some View {
        content
            .padding(.horizontal, 22)
            .frame(height: 58)
            .background(
                ZStack {
                    ForgedPlate(family: .smoke)
                    // The face inside the rim darkens so typed text reads.
                    GeometryReader { geo in
                        let h = geo.size.height
                        RoundedRectangle(cornerRadius: LayoutConstants.radiusXS)
                            .fill(DarkFantasyTheme.bgAbyss.opacity(0.55))
                            .padding(.vertical, h * ForgedKitMetrics.plateFaceTop)
                            .padding(.horizontal, h * ForgedKitMetrics.plateFaceSide)
                    }
                }
                .shadow(color: focused ? DarkFantasyTheme.goldGlow : .clear, radius: 10)
            )
            .animation(.easeInOut(duration: MotionConstants.fast), value: focused)
    }
}

extension View {
    func forgedInput(focused: Bool) -> some View {
        modifier(ForgedInputChrome(focused: focused))
    }
}
