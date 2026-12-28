import SwiftUI
import AuthenticationServices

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
    /// Set true to put the cursor here: "Next" on the field above.
    var takesFocus: Binding<Bool> = .constant(false)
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
        .onChange(of: takesFocus.wrappedValue) { _, isAsked in
            guard isAsked else { return }
            focused = true
            takesFocus.wrappedValue = false
        }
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
