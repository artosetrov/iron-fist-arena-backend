import SafariServices
import SwiftUI

/// The sheet over the title scene: every page of `TitleSignIn.Face`.
struct SignInPanel: View {
    @Bindable var model: TitleSignIn
    /// The first page's cross; nil when the page has its own way back.
    var onClose: (() -> Void)?
    /// A guest making an account keeps his heroes: the words and the buttons say so.
    var binds = false
    var onApple: () -> Void
    var onGoogle: () -> Void
    var onEmail: () -> Void

    /// "Next" on the email's keyboard.
    @State private var wantsPassword = false

    var body: some View {
        page
            .modalOverlay()
            .frame(maxWidth: 380)
            .padding(.horizontal, LayoutConstants.spaceMS)
            .accessibilityElement(children: .contain)
            .accessibilityAddTraits(.isModal)
            .onChange(of: model.face) { _, _ in Self.putKeyboardAway() }
    }

    private static func putKeyboardAway() {
        UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
    }

    /// What the picture of the open page needs above the card.
    var room: CGFloat {
        switch model.face {
        case .notice(let notice): NoticePicture.room(for: notice.art)
        case .sent, .lost: NoticePicture.room(for: .medal(""))
        default: 0
        }
    }

    @ViewBuilder
    private var page: some View {
        switch model.face {
        case .ways: ways
        case .email: emailPage
        case .lost: lost
        case .sent: sent
        case .notice(let notice): card(notice)
        case nil: EmptyView()
        }
    }

    // MARK: Apple, Google, email

    private var ways: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            head(binds ? tr("Bind your hero", "Привяжи героя") : tr("He remembers everyone", "Он помнит всех")) {
                if let onClose { Button(tr("Close", "Закрыть"), action: onClose).buttonStyle(.closeButton) }
            }
            words(waysWords)
            SocialSignInButtons(purpose: binds ? .continue : .signIn, onApple: onApple, onGoogle: onGoogle)
                .opacity(model.isWaiting ? 0.45 : 1)
            Button(tr("Use my email", "Через почту")) { model.open(.email, isNew: binds) }
                .buttonStyle(.secondary)
            if let correction = model.correction { correctionLine(correction) }
            if !binds {
                link(tr("Can't get in?", "Не выходит войти?")) { model.open(.lost) }
                    .frame(maxWidth: .infinity)
            }
        }
        .disabled(model.isWaiting)
    }

    private var waysWords: String {
        if case .way(let way) = model.wait { return tr("Waiting for \(way.name)…", "Ждём \(way.name)…") }
        return binds
            ? tr("He lives only in this phone. Bind him, and he follows you to any device.", "Он живёт только в этом телефоне. Привяжи его, и он будет с тобой на любом устройстве.")
            : tr("Remind him who you are. Sign in the way you saved your hero.", "Напомни ему, кто ты. Войди так, как сохранял героя.")
    }

    // MARK: Email and password

    private var emailPage: some View {
        VStack(alignment: .leading, spacing: LayoutConstants.spaceMS) {
            head(model.isNew ? tr("Sign the book", "Вписаться в книгу") : tr("Log in by email", "Войти по почте")) {
                Button(tr("Back", "Назад")) { model.open(.ways) }.buttonStyle(.signInBack)
            }
            words(model.isNew
                ? tr("An email and a password. Your hero follows them to any device.", "Почта и пароль. Герой пойдёт за ними на любое устройство.")
                : tr("The email and the password you saved your hero with.", "Почта и пароль, с которыми ты сохранял героя."))
            StyledTextField(
                placeholder: tr("Email", "Почта"), text: $model.email, assetIcon: "hud-inbox",
                keyboardType: .emailAddress, autocapitalization: .never
            )
            .textContentType(.username)
            .submitLabel(.next)
            .onSubmit { wantsPassword = true }
            .accessibilityLabel("Email address")
            StyledSecureField(
                placeholder: model.isNew ? tr("Password, 6 or more", "Пароль, от 6 знаков") : tr("Password", "Пароль"),
                text: $model.password, assetIcon: "icon-padlock", takesFocus: $wantsPassword
            )
            .textContentType(model.isNew ? .newPassword : .password)
            .submitLabel(.go)
            .onSubmit(send)
            .accessibilityLabel(model.isNew ? "Password, six characters or more" : "Password")
            if let correction = model.correction { correctionLine(correction) }
            Button(model.isNew ? tr("Make an account", "Создать аккаунт") : tr("Log in", "Войти"), action: send)
                .buttonStyle(.primary)
                .buttonLoading(model.isWaiting)
            HStack(spacing: LayoutConstants.spaceSM) {
                link(model.isNew ? tr("I have an account", "У меня есть аккаунт") : tr("I'm new here", "Я тут впервые")) { model.open(.email, isNew: !model.isNew) }
                Spacer(minLength: 0)
                if !model.isNew { link(tr("Forgot password?", "Забыл пароль?")) { model.open(.lost) } }
            }
        }
        .disabled(model.isWaiting)
    }

    private func send() {
        Self.putKeyboardAway()
        onEmail()
    }

    // MARK: Can't get in

    private var lost: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            NoticePicture(art: .medal("dialog-medal-key"))
            title(tr("Can't get in?", "Не выходит войти?"))
            words(tr("Type your email, and we'll send a link to set a new password.", "Введи почту, и мы пришлём ссылку для нового пароля."), centred: true)
            StyledTextField(
                placeholder: tr("Email", "Почта"), text: $model.email, assetIcon: "hud-inbox",
                keyboardType: .emailAddress, autocapitalization: .never
            )
            .textContentType(.username)
            .submitLabel(.send)
            .onSubmit(sendLink)
            .accessibilityLabel("Email address")
            if let correction = model.correction { correctionLine(correction) }
            Button(tr("Send the link", "Прислать ссылку"), action: sendLink)
                .buttonStyle(.primary)
                .buttonLoading(model.wait == .link)
            Button(tr("Try Apple or Google", "Попробуй Apple или Google")) { model.open(.ways) }
                .buttonStyle(.ghost)
            support(tr("Lost the email too?", "Почту тоже потерял?"))
        }
        .disabled(model.isWaiting)
    }

    private func sendLink() {
        Self.putKeyboardAway()
        Task { await model.sendLink() }
    }

    private var sent: some View {
        NoticeCard(
            art: .medal("dialog-medal-scroll"), title: tr("Look in your mail", "Загляни в почту"),
            words: tr("If \(model.email.trimmingCharacters(in: .whitespaces)) has a hero, the link is on its way. Set a new password there and come back. Nothing came? Look in spam.", "Если на \(model.email.trimmingCharacters(in: .whitespaces)) есть герой, ссылка уже в пути. Задай там новый пароль и возвращайся. Ничего не пришло? Посмотри в спаме.")
        ) {
            Button(tr("Log in", "Войти")) { model.open(.email, isNew: false) }
                .buttonStyle(.primary)
            support(tr("Still nothing?", "Всё ещё ничего?"))
        }
    }

    // MARK: What went wrong

    private func card(_ notice: SignInNotice) -> some View {
        NoticeCard(art: notice.art, title: notice.title, words: notice.words) {
            switch notice {
            case .offline, .server:
                Button(tr("Try again", "Ещё раз")) { model.tryAgain() }.buttonStyle(.primary)
                Button(tr("Back", "Назад")) { model.close() }.buttonStyle(.ghost)
            case .limit(let until):
                TryAgainLater(until: until) { model.tryAgain() }
                Button(tr("Back", "Назад")) { model.close() }.buttonStyle(.ghost)
            case .signedOut:
                Button(tr("Sign in", "Войти")) { model.open(.ways) }.buttonStyle(.primary)
                Button(tr("Back", "Назад")) { model.close() }.buttonStyle(.ghost)
            case .banned:
                SupportPlate()
                Button(tr("Back", "Назад")) { model.close() }.buttonStyle(.ghost)
            case .refused:
                Button(tr("Try again", "Ещё раз")) { model.tryAgain() }.buttonStyle(.primary)
                Button(tr("Sign in another way", "Войти иначе")) { model.open(.ways) }.buttonStyle(.ghost)
            case .taken:
                Button(tr("Log in", "Войти")) { model.open(.email, isNew: false) }.buttonStyle(.primary)
                Button(tr("Sign in another way", "Войти иначе")) { model.open(.ways) }.buttonStyle(.ghost)
            case .noHero:
                Button(tr("Forge a hero", "Выковать героя")) { model.forgeHero() }.buttonStyle(.primary)
                Button(tr("Sign in another way", "Войти иначе")) { model.leaveEmptyAccount() }.buttonStyle(.ghost)
            }
            if notice.offersSupport { support(tr("Still stuck?", "Всё ещё никак?")) }
        }
    }

    // MARK: Pieces

    private func head(_ text: String, @ViewBuilder corner: () -> some View) -> some View {
        HStack(alignment: .top, spacing: LayoutConstants.spaceSM) {
            title(text)
                .frame(maxWidth: .infinity, alignment: .leading)
            corner()
                .frame(width: LayoutConstants.touchMin, height: LayoutConstants.touchMin)
                .contentShape(Rectangle())
                // The plate is 32 in a 48 touch: the row stays as low as its title.
                .padding(.vertical, -LayoutConstants.spaceSM)
                .padding(.trailing, -LayoutConstants.spaceSM)
        }
    }

    private func title(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.section)
            .foregroundStyle(DarkFantasyTheme.goldBright)
            .fixedSize(horizontal: false, vertical: true)
            .accessibilityAddTraits(.isHeader)
    }

    private func words(_ text: String, centred: Bool = false) -> some View {
        Text(text)
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textSecondary)
            .multilineTextAlignment(centred ? .center : .leading)
            .fixedSize(horizontal: false, vertical: true)
    }

    private func correctionLine(_ text: String) -> some View {
        Text(text)
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textDanger)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func link(_ text: String, action: @escaping () -> Void) -> some View {
        Button {
            SFXManager.shared.play(.uiTap)
            action()
        } label: {
            Text(text)
                .font(DarkFantasyTheme.body)
                .underline()
                .foregroundStyle(DarkFantasyTheme.gold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(minHeight: LayoutConstants.touchMin)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private func support(_ question: String) -> some View {
        SupportLine(question: question)
    }
}

// MARK: - Support

/// "Still stuck? Write to support"
struct SupportLine: View {
    let question: String
    @State private var isWriting = false

    var body: some View {
        Text(LocalizedStringKey(tr("\(question) [Write to support](\(AppConstants.supportURL))", "\(question) [Написать в поддержку](\(AppConstants.supportURL))")))
            .font(DarkFantasyTheme.body)
            .foregroundStyle(DarkFantasyTheme.textTertiaryAA)
            .tint(DarkFantasyTheme.gold)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
            .padding(.top, LayoutConstants.spaceXS)
            // The link opens the letter, not the site.
            .environment(\.openURL, OpenURLAction { _ in
                isWriting = true
                return .handled
            })
            .fullScreenCover(isPresented: $isWriting) { SupportLetterScreen() }
    }
}

private struct SupportPlate: View {
    @State private var isWriting = false

    var body: some View {
        Button(tr("Write to support", "Написать в поддержку")) { isWriting = true }
            .buttonStyle(.primary)
            .fullScreenCover(isPresented: $isWriting) { SupportLetterScreen() }
    }
}

/// Counts down to when the server listens again.
private struct TryAgainLater: View {
    let until: Date
    let action: () -> Void

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { timeline in
            let left = max(0, Int(until.timeIntervalSince(timeline.date).rounded(.up)))
            Button(left > 0 ? tr("Try again in \(left / 60):\(String(format: "%02d", left % 60))", "Ещё раз через \(left / 60):\(String(format: "%02d", left % 60))") : tr("Try again", "Ещё раз"), action: action)
                .buttonStyle(.primary(enabled: left == 0))
                .disabled(left > 0)
        }
    }
}

// MARK: - The way back

/// The round plate of the kit with a chevron: one page back inside a sheet.
struct SignInBackButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        let pressed = configuration.isPressed
        configuration.label
            .opacity(0)
            .frame(width: 32, height: 32)
            .background(
                ForgedIconPlate(kind: .round, state: pressed ? .pressed : .normal)
                    .shadow(color: DarkFantasyTheme.bgAbyss.opacity(0.55), radius: 2, y: 1)
            )
            .overlay(
                GameGlyph("chevron.left")
                    .font(.system(size: 14, weight: .black))
                    .foregroundStyle(DarkFantasyTheme.gold)
                    .offset(y: pressed ? 1 : 0)
                    .accessibilityHidden(true)
            )
            .onChange(of: configuration.isPressed) { _, isPressed in
                if isPressed { SFXManager.shared.play(.uiBack) }
            }
    }
}

extension ButtonStyle where Self == SignInBackButtonStyle {
    static var signInBack: SignInBackButtonStyle { SignInBackButtonStyle() }
}

// MARK: - Pages of the site, inside the game

/// Terms, privacy and support open over the game: the player is not thrown out to Safari.
private struct SitePage: Identifiable {
    let url: URL
    var id: String { url.absoluteString }
}

private struct SafariPage: UIViewControllerRepresentable {
    let url: URL

    func makeUIViewController(context: Context) -> SFSafariViewController {
        let page = SFSafariViewController(url: url)
        page.preferredControlTintColor = UIColor(DarkFantasyTheme.gold)
        page.preferredBarTintColor = UIColor(DarkFantasyTheme.bgPrimary)
        return page
    }

    func updateUIViewController(_ page: SFSafariViewController, context: Context) {}
}

private struct OpensSiteInside: ViewModifier {
    @State private var page: SitePage?

    func body(content: Content) -> some View {
        content
            .environment(\.openURL, OpenURLAction { url in
                guard url.scheme == "https" else { return .systemAction }
                page = SitePage(url: url)
                return .handled
            })
            .sheet(item: $page) { SafariPage(url: $0.url).ignoresSafeArea() }
    }
}

extension View {
    /// Links under this view open over the game.
    func opensSiteInside() -> some View { modifier(OpensSiteInside()) }
}
