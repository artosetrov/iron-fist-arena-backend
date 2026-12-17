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
                        Text("LOG IN")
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
                            Text("CONNECT WITH")
                                .font(DarkFantasyTheme.body)
                                .tracking(1)
                                .foregroundStyle(DarkFantasyTheme.textTertiary)
                                .fixedSize()
                            Rectangle()
                                .fill(DarkFantasyTheme.borderSubtle)
                                .frame(height: 1)
                        }

                        HStack(spacing: LayoutConstants.spaceMD) {
                            // Apple — programmatic sign in via regular Button
                            Button {
                                SFXManager.shared.play(.uiTap)
                                vm.triggerAppleSignIn(appState: appState)
                            } label: {
                                HStack(spacing: LayoutConstants.spaceSM) {
                                    Image(systemName: "apple.logo")
                                        .font(DarkFantasyTheme.section.weight(.medium))
                                    Text("Sign in with Apple")
                                        .font(DarkFantasyTheme.cardTitle.weight(.semibold))
                                }
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: LayoutConstants.buttonHeightLG)
                                .background(
                                    RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius)
                                        .fill(DarkFantasyTheme.bgSecondary)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius)
                                        .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Sign in with Apple")

                            // Google — same bgSecondary background
                            Button {
                                SFXManager.shared.play(.uiTap)
                                Task { await vm.handleGoogleSignIn(appState: appState) }
                            } label: {
                                HStack(spacing: LayoutConstants.spaceSM) {
                                    Text("G")
                                        .font(DarkFantasyTheme.googleLogo)
                                    Text("Sign in with Google")
                                        .font(DarkFantasyTheme.cardTitle.weight(.semibold))
                                }
                                .foregroundStyle(DarkFantasyTheme.textPrimary)
                                .frame(maxWidth: .infinity)
                                .frame(height: LayoutConstants.buttonHeightLG)
                                .background(
                                    RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius)
                                        .fill(DarkFantasyTheme.bgSecondary)
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius)
                                        .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
                                )
                                .clipShape(RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius))
                            }
                            .buttonStyle(.plain)
                            .accessibilityLabel("Sign in with Google")
                        }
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
        }
        .onAppear {
            vm.setup(appState: appState, cache: cache)
        }
        .alert("Reset Password", isPresented: $vm.showForgotPassword) {
            TextField("Email", text: $vm.forgotEmail)
                .textInputAutocapitalization(.never)
                .keyboardType(.emailAddress)
            Button("Cancel", role: .cancel) { }
            Button("Send Reset Link") {
                Task { await vm.sendPasswordReset(appState: appState) }
            }
        } message: {
            Text("Enter your email and we'll send a password reset link.")
        }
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

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if !assetIcon.isEmpty {
                Image(assetIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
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
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .frame(height: LayoutConstants.inputHeight)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                .fill(DarkFantasyTheme.bgTertiary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
    }
}

// MARK: - Styled Secure Field

struct StyledSecureField: View {
    let placeholder: String
    @Binding var text: String
    var icon: String = ""
    var assetIcon: String = ""
    @State private var isVisible = false

    var body: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            if !assetIcon.isEmpty {
                Image(assetIcon)
                    .resizable()
                    .scaledToFit()
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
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

            Button {
                isVisible.toggle()
            } label: {
                Image(systemName: isVisible ? "eye.slash" : "eye")
                    .foregroundStyle(DarkFantasyTheme.textTertiary)
            }
            .buttonStyle(.plain)
            .accessibilityLabel(isVisible ? "Hide password" : "Show password")
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .frame(height: LayoutConstants.inputHeight)
        .background(
            RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                .fill(DarkFantasyTheme.bgTertiary)
        )
        .overlay(
            RoundedRectangle(cornerRadius: LayoutConstants.inputRadius)
                .stroke(DarkFantasyTheme.borderSubtle, lineWidth: 1)
        )
    }
}
