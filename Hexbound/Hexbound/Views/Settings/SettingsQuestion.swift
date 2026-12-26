import SwiftUI

/// The two questions Settings asks, on an iron card. Staying is always the
/// first and the brighter answer; deleting needs the word typed.
struct SettingsQuestion: View {
    enum Kind { case logout, delete }

    let kind: Kind
    let isGuest: Bool
    let onStay: () -> Void
    let onGo: () -> Void

    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var typed = ""
    @FocusState private var isTyping: Bool

    private var isArmed: Bool {
        kind == .logout || typed.trimmingCharacters(in: .whitespaces).uppercased() == "DELETE"
    }

    var body: some View {
        ZStack {
            DarkFantasyTheme.bgBackdrop
                .ignoresSafeArea()
                .contentShape(Rectangle())
                // A stray tap may close the light question, never the heavy one.
                .onTapGesture { if kind == .logout { stay() } else { isTyping = false } }
                .accessibilityHidden(true)
            card
                .frame(maxWidth: 380)
                .padding(.horizontal, LayoutConstants.spaceMS)
        }
        .accessibilityElement(children: .contain)
        .accessibilityAddTraits(.isModal)
        .accessibilityAction(.escape) { stay() }
    }

    private var card: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            // The keyboard needs the room.
            if !isTyping {
                Image(kind == .delete ? "settings-icon-tomb" : "settings-icon-door")
                    .resizable()
                    .scaledToFit()
                    .frame(width: 100, height: 100)
                    .accessibilityHidden(true)
            }
            SettingsHeading(title)
                .multilineTextAlignment(.center)
            Text(words)
                .font(language.machineText)
                .foregroundStyle(DarkFantasyTheme.machineIvory)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
            if kind == .delete {
                SettingsField(prompt: language("Type DELETE", "Напиши DELETE"), text: $typed, isFocused: $isTyping)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: 240)
            }
            SettingsPlateButton(title: kind == .delete ? language("Keep my account", "Оставить аккаунт")
                                                       : language("Stay", "Остаться"), action: stay)
            SettingsPlateButton(title: kind == .delete ? language("Delete forever", "Удалить навсегда")
                                                       : language("Log out", "Выйти"), plate: .enamel) {
                isTyping = false
                onGo()
            }
            .disabled(!isArmed)
        }
        .padding(.horizontal, 34)
        .padding(.vertical, 38)
        .background {
            Image("settings-card")
                .resizable(capInsets: EdgeInsets(top: 60, leading: 60, bottom: 60, trailing: 60))
                .accessibilityHidden(true)
        }
    }

    private func stay() {
        isTyping = false
        onStay()
    }

    private var title: String {
        switch kind {
        case .logout: language("Leave the realm?", "Уходишь?")
        case .delete: language("Delete account", "Удалить аккаунт")
        }
    }

    private var words: String {
        switch kind {
        case .logout where isGuest:
            language("You play as a guest. Your heroes stay on this iPhone: press PLAY to return to them.",
                     "Ты играешь гостем. Герои останутся на этом айфоне: нажми PLAY, чтобы вернуться.")
        case .logout:
            language("You will need to sign in again to return to your heroes.",
                     "Чтобы вернуться к героям, придётся войти снова.")
        case .delete:
            language("Every hero, item and coin is destroyed forever. This cannot be undone.",
                     "Все герои, вещи и монеты исчезнут навсегда. Вернуть будет нельзя.")
        }
    }
}
