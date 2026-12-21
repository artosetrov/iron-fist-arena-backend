import SwiftUI
import AuthenticationServices

struct RegisterDetailView: View {
    @Environment(AppState.self) private var appState
    @State private var vm = RegisterViewModel()

    var body: some View {
        ZStack {
            AuthBackground()

            ScrollView {
                VStack(spacing: LayoutConstants.spaceLG) {
                    Spacer().frame(height: LayoutConstants.space2XL)

                    // Header
                    VStack(spacing: LayoutConstants.spaceSM) {
                        Text("Create Account")
                            .font(DarkFantasyTheme.title)
                            .foregroundStyle(DarkFantasyTheme.goldBright)

                        Text("Join the Arena")
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(DarkFantasyTheme.textSecondary)
                    }
                    .padding(.bottom, LayoutConstants.spaceMD)

                    // Form
                    VStack(spacing: LayoutConstants.spaceMD) {
                        StyledTextField(
                            placeholder: "Email",
                            text: $vm.email,
                            icon: "envelope.fill",
                            keyboardType: .emailAddress,
                            autocapitalization: .never
                        )

                        StyledSecureField(
                            placeholder: "Password (6+ chars)",
                            text: $vm.password,
                            icon: "lock.fill"
                        )

                        StyledSecureField(
                            placeholder: "Confirm Password",
                            text: $vm.confirmPassword,
                            icon: "lock.fill"
                        )
                    }

                    // Register Button
                    Button {
                        SFXManager.shared.play(.uiConfirm)
                        Task { await vm.register(appState: appState) }
                    } label: {
                        Text("Create Account")
                    }
                    .buttonStyle(.primary(enabled: !vm.isLoading))
                    .disabled(vm.isLoading)
                    .accessibilityLabel("Create account")

                    // Social divider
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

                    // Sign up with Apple / Google — brand-standard (SocialSignInButtons.swift)
                    SocialSignInButtons(
                        purpose: .signUp,
                        onApple: {
                            SFXManager.shared.play(.uiTap)
                            vm.triggerAppleSignIn(appState: appState)
                        },
                        onGoogle: {
                            SFXManager.shared.play(.uiTap)
                            Task { await vm.handleGoogleSignIn(appState: appState) }
                        }
                    )

                    // Back to login
                    Button("Already have an account? LOG IN") {
                        SFXManager.shared.play(.uiTap)
                        if !appState.authPath.isEmpty { appState.authPath.removeLast() }
                    }
                    .buttonStyle(.ghost)
                    .accessibilityLabel("Go to login")

                    // Error
                    if !vm.errorMessage.isEmpty {
                        Text(vm.errorMessage)
                            .font(DarkFantasyTheme.body)
                            .foregroundStyle(
                                vm.errorMessage.contains("Check your email")
                                    ? DarkFantasyTheme.textSuccess
                                    : DarkFantasyTheme.textDanger
                            )
                            .multilineTextAlignment(.center)
                            .transition(.opacity)
                    }

                    Spacer()
                }
                .padding(.horizontal, LayoutConstants.screenPadding)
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
        .onAppear { vm.setup(appState: appState) }
    }
}
