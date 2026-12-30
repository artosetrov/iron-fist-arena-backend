import SwiftUI

/// A letter to support, read and answered in the admin panel (`POST /api/support`).
/// Whoever is not signed in, a guest too, leaves an address; a player with an
/// account chooses: an answer by email or in his hero's Messages.
struct SupportLetterForm: View {
    /// What the last button does once the letter is gone.
    let onDone: () -> Void

    private enum ReplyVia: String { case email, game }

    private struct Request: Encodable {
        let message: String
        let replyVia: String
        let email: String?
        let characterId: String?
        let language: String
        let appVersion: String
        let device: String
    }

    private struct Response: Decodable { let sent: Bool }

    @Environment(AppState.self) private var appState
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone
    @State private var chosen = ReplyVia.game
    @State private var email = ""
    @State private var message = ""
    @State private var trouble: String?
    @State private var isSending = false
    @State private var isSent = false
    @FocusState private var emailFocused: Bool
    @FocusState private var messageFocused: Bool

    private static let longest = 2000

    private var hero: Character? { appState.currentCharacter ?? appState.userCharacters.first }
    private var canAnswerInGame: Bool { appState.currentUser != nil && !appState.isGuest && hero != nil }
    private var via: ReplyVia { canAnswerInGame ? chosen : .email }
    private var words: String { message.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var address: String { email.trimmingCharacters(in: .whitespacesAndNewlines) }
    private var looksLikeAddress: Bool {
        address.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]{2,}$"#, options: .regularExpression) != nil
    }
    private var isReady: Bool { words.count >= 5 && (via == .game || looksLikeAddress) && !isSending }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            if isSent { sent } else { letter }
        }
        .onAppear(perform: fillAddress)
    }

    @ViewBuilder
    private var letter: some View {
        if canAnswerInGame {
            SettingsNote(language("Where should we answer?", "Куда тебе ответить?"))
            HStack(spacing: LayoutConstants.spaceSM) {
                SettingsOptionKey(title: language("In the game", "В игре"), size: .half, font: language.machineText,
                                  sinks: false, isOn: via == .game) { chosen = .game }
                SettingsOptionKey(title: language("By email", "На почту"), size: .half, font: language.machineText,
                                  sinks: false, isOn: via == .email) { chosen = .email }
            }
        }
        if via == .email {
            SettingsField(prompt: language("Your email for the answer", "Твоя почта для ответа"), text: $email,
                          isFocused: $emailFocused, isEmail: true)
        } else if let hero {
            SettingsNote(language("The answer will come to \(hero.characterName)'s Messages.",
                                  "Ответ придёт в письма героя \(hero.characterName)."))
        }
        paper
        if let trouble {
            Text(trouble)
                .font(language.machineNote)
                .foregroundStyle(DarkFantasyTheme.machineWarn)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        SettingsPlateButton(title: isSending ? language("Sending", "Отправляем") : language("Send", "Отправить")) {
            emailFocused = false
            messageFocused = false
            Task { await send() }
        }
        .disabled(!isReady)
    }

    private var paper: some View {
        let prompt = language("What happened?", "Что случилось?")
        return TextField("", text: $message, prompt: Text(prompt).foregroundStyle(DarkFantasyTheme.machineNote), axis: .vertical)
            .font(language.machineNote)
            .foregroundStyle(DarkFantasyTheme.machineIvory)
            .lineLimit(5...10)
            .focused($messageFocused)
            .onChange(of: message) { _, new in
                if new.count > Self.longest { message = String(new.prefix(Self.longest)) }
            }
            .padding(LayoutConstants.spaceMD)
            .background {
                Image(decorative: "settings-key-tall")
                    .resizable(capInsets: EdgeInsets(top: 20, leading: 20, bottom: 20, trailing: 20), resizingMode: .stretch)
            }
            .contentShape(Rectangle())
            .onTapGesture { messageFocused = true }
            .accessibilityLabel(prompt)
    }

    @ViewBuilder
    private var sent: some View {
        SettingsPorthole(icon: "settings-icon-raven")
            .padding(.top, LayoutConstants.spaceSM)
        SettingsHeading(language("The raven is off", "Ворон улетел"))
        Text(via == .game
            ? language("We will read it and answer in the game, in Messages.", "Прочитаем и ответим в игре, в письмах.")
            : language("We will read it and answer to \(address).", "Прочитаем и ответим на \(address)."))
            .font(language.machineText)
            .foregroundStyle(DarkFantasyTheme.machineIvory)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
        SettingsPlateButton(title: language("Done", "Готово"), action: onDone)
    }

    /// The account's own address, unless the server made it up for a guest or
    /// Apple hides it: a relay takes no letters from an address it does not know.
    private func fillAddress() {
        guard email.isEmpty, !appState.isGuest, let own = appState.currentUser?.email, own.contains("@") else { return }
        let hidden = ["@guest.ironfist.local", "@privaterelay.appleid.com"]
        if !hidden.contains(where: { own.lowercased().hasSuffix($0) }) { email = own }
    }

    private func send() async {
        guard isReady else { return }
        isSending = true
        trouble = nil
        defer { isSending = false }
        do {
            let _: Response = try await APIClient.shared.post(APIEndpoints.support, body: Request(
                message: words,
                replyVia: via.rawValue,
                email: via == .email ? address : nil,
                characterId: hero?.id,
                language: language.rawValue,
                appVersion: "\(AppConstants.appVersion) (\(AppConstants.buildNumber))",
                device: Self.device
            ))
            isSent = true
        } catch APIError.rateLimited {
            trouble = language("Too many letters at once. Try again in an hour.", "Слишком много писем подряд. Попробуй через час.")
        } catch {
            trouble = language("The letter did not go. Check the connection and try again.",
                               "Письмо не ушло. Проверь связь и попробуй ещё раз.")
        }
    }

    /// "iPhone18,2, iOS 26.1"
    private static var device: String {
        var info = utsname()
        uname(&info)
        let model = withUnsafeBytes(of: &info.machine) { String(decoding: $0.prefix { $0 != 0 }, as: UTF8.self) }
        return "\(model), iOS \(UIDevice.current.systemVersion)"
    }
}

/// The same letter over the sign-in pages, where there are no Settings to open.
struct SupportLetterScreen: View {
    @Environment(\.dismiss) private var dismiss
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    var body: some View {
        ScrollView {
            VStack(spacing: LayoutConstants.spaceMS) {
                SettingsInnerHeading(title: SettingsPage.support.title(language)) { dismiss() }
                SupportLetterForm { dismiss() }
            }
            .padding(.horizontal, LayoutConstants.spaceLG)
            .padding(.vertical, LayoutConstants.spaceXL)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.interactively)
        .background {
            Image(decorative: "settings-panel")
                .resizable(capInsets: EdgeInsets(top: 120, leading: 60, bottom: 60, trailing: 60))
                .background(DarkFantasyTheme.loreNight)
                .ignoresSafeArea()
        }
    }
}
