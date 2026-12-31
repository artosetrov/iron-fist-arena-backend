//
//  SocialSignInButtons.swift
//  Hexbound
//
//  Sign in with Apple and Sign in with Google, drawn the way the two brands
//  require (Art, 2026-12-19: "the Google and Apple buttons didn't change" —
//  they stayed out of the painted kit, and they have to):
//  • Apple reviews custom Sign in with Apple buttons: black, white or white
//    with an outline, Apple's own logo and title only — and the black style is
//    for light backgrounds. Our auth screens are dark, so it is Apple's own
//    button (`ASAuthorizationAppleIDButton`) in white.
//  • Google requires its full-colour "G" (never one colour) on a light, dark or
//    neutral face. Beside Apple's white it is the light theme: white face,
//    #747775 hairline, #1F1F1F title, the "G" taken from the GoogleSignIn SDK.
//  Both are full width and stacked: Apple's button may not be smaller than any
//  other way in, and "Sign in with Google" doesn't fit half a phone at 16 pt.
//

import AuthenticationServices
import SwiftUI

/// The two brand buttons, Apple's on top.
struct SocialSignInButtons: View {
    enum Purpose {
        case signIn, signUp, `continue`

        var appleType: ASAuthorizationAppleIDButton.ButtonType {
            switch self {
            case .signIn: .signIn
            case .signUp: .signUp
            case .continue: .continue
            }
        }

        var googleTitle: String {
            switch self {
            case .signIn: tr("Sign in with Google", "Войти через Google")
            case .signUp: tr("Sign up with Google", "Регистрация через Google")
            case .continue: tr("Continue with Google", "Продолжить с Google")
            }
        }
    }

    var purpose: Purpose = .signIn
    let onApple: () -> Void
    let onGoogle: () -> Void

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            AppleIDButton(type: purpose.appleType, action: onApple)
                // Apple's button can't change its title once made: without a new
                // identity the Log in tab kept saying "Sign up with Apple".
                .id(purpose)
                .frame(maxWidth: .infinity)
                .frame(height: LayoutConstants.touchMin)
            GoogleBrandButton(title: purpose.googleTitle, action: onGoogle)
        }
    }
}

/// Apple's own button: the look is Apple's, the tap runs our flow
/// (`AuthViewModel.triggerAppleSignIn`).
private struct AppleIDButton: UIViewRepresentable {
    let type: ASAuthorizationAppleIDButton.ButtonType
    let action: () -> Void

    func makeCoordinator() -> Coordinator { Coordinator(action: action) }

    func makeUIView(context: Context) -> ASAuthorizationAppleIDButton {
        let button = ASAuthorizationAppleIDButton(authorizationButtonType: type, authorizationButtonStyle: .white)
        button.cornerRadius = LayoutConstants.buttonRadius
        button.addTarget(context.coordinator, action: #selector(Coordinator.tapped), for: .touchUpInside)
        return button
    }

    func updateUIView(_ uiView: ASAuthorizationAppleIDButton, context: Context) {
        context.coordinator.action = action
        uiView.isEnabled = context.environment.isEnabled   // `.disabled(...)` reaches the UIKit button too
    }

    final class Coordinator: NSObject {
        var action: () -> Void

        init(action: @escaping () -> Void) {
            self.action = action
        }

        @objc func tapped() {
            action()
        }
    }
}

/// Google's light button: the guidelines' colours and iOS padding (16 before
/// the "G", 12 after it, 16 after the title).
private struct GoogleBrandButton: View {
    let title: String
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: LayoutConstants.spaceMS) {
                Image("google-g-logo")
                    .resizable()
                    .interpolation(.high)
                    .frame(width: LayoutConstants.iconMD, height: LayoutConstants.iconMD)
                Text(title)
                    .font(DarkFantasyTheme.brandButtonTitle)
                    .foregroundStyle(DarkFantasyTheme.googleButtonText)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.horizontal, LayoutConstants.spaceMD)
            .frame(maxWidth: .infinity)
            .frame(height: LayoutConstants.touchMin)
            .background(
                RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius)
                    .fill(DarkFantasyTheme.googleButtonFill)
            )
            .overlay(
                RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius)
                    .strokeBorder(DarkFantasyTheme.googleButtonStroke, lineWidth: 1)
            )
            .contentShape(RoundedRectangle(cornerRadius: LayoutConstants.buttonRadius))
        }
        .buttonStyle(BrandButtonPressStyle())
        .accessibilityLabel(title)
    }
}

/// The house press state (a touch darker), nothing that changes the brand's look.
private struct BrandButtonPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .brightness(configuration.isPressed ? -0.06 : 0)
    }
}
