import AuthenticationServices
import SwiftUI

private struct OAuthSignInRequest: Encodable {
    let idToken: String
    let accessToken: String?
    let provider: String
}

/// The way in: what the sheet over the title scene shows, and what is being waited for.
/// One for the title screen and for the page the gate opens for a guest.
@MainActor @Observable
final class TitleSignIn {
    enum Face: Equatable {
        /// Apple, Google, or an email.
        case ways
        /// Email and password, to log in or (`isNew`) to make an account.
        case email
        /// "Can't get in?": a link to set a new password.
        case lost
        /// The link is on its way.
        case sent
        case notice(SignInNotice)
    }

    enum Wait: Equatable {
        case play, link
        case way(SignInWay)
    }

    /// The open sheet; nil: the title screen alone.
    var face: Face?
    private(set) var wait: Wait?
    /// Under the fields: what to correct.
    var correction: String?
    var email = ""
    var password = ""
    /// Making an account, not logging in to one.
    var isNew = false

    @ObservationIgnored private weak var appState: AppState?
    @ObservationIgnored private var service: AuthService?
    @ObservationIgnored private var apple: AppleSignInHelper?
    @ObservationIgnored private var again: (() async -> Void)?

    var isWaiting: Bool { wait != nil }

    /// The cache matters: a guest with one hero goes from PLAY straight to the
    /// Hub, and only an `AuthService` holding the cache runs `/game/init` on
    /// the way (QA 2026-12-17 — without it every fight fell back to classic).
    func setup(appState: AppState, cache: GameDataCache) {
        self.appState = appState
        service = AuthService(appState: appState, cache: cache)
    }

    // MARK: Pages

    func open(_ face: Face, isNew: Bool? = nil) {
        guard !isWaiting else { return }
        correction = nil
        if let isNew { self.isNew = isNew }
        self.face = face
    }

    func close() {
        guard !isWaiting else { return }
        correction = nil
        face = nil
    }

    /// "Try again": whatever failed, once more.
    func tryAgain() {
        guard !isWaiting else { return }
        guard let again else { return close() }
        self.again = nil
        // It opens its own page: `AuthView` leaves when there is none.
        Task { await again() }
    }

    /// Something the launch found out before anything was pressed.
    func tell(_ notice: SignInNotice, again: (() async -> Void)? = nil) {
        if let again {
            self.again = { [weak self] in
                self?.face = nil
                await again()
            }
        } else {
            self.again = nil
        }
        face = .notice(notice)
    }

    // MARK: PLAY

    /// A guest: the phone's own, if it has one, or a new one.
    func play() async {
        guard !isWaiting, let service else { return }
        wait = .play
        // Where to go next is decided inside.
        let result = await service.guestLogin()
        wait = nil
        if case .failure(let error) = result {
            show(error, way: nil) { [weak self] in
                self?.face = nil
                await self?.play()
            }
        }
    }

    // MARK: Apple and Google

    func withApple() {
        guard !isWaiting else { return }
        wait = .way(.apple)
        let helper = AppleSignInHelper()
        apple = helper // kept until it answers
        helper.signIn { [weak self] result in
            Task { @MainActor in
                self?.apple = nil
                await self?.finishApple(result)
            }
        }
    }

    private func finishApple(_ result: Result<ASAuthorization, Error>) async {
        switch result {
        case .success(let answer):
            guard let credential = answer.credential as? ASAuthorizationAppleIDCredential,
                  let token = credential.identityToken.flatMap({ String(data: $0, encoding: .utf8) }) else {
                return refuse(.apple)
            }
            await enter(APIEndpoints.authApple, OAuthSignInRequest(idToken: token, accessToken: nil, provider: "apple"), way: .apple)
        case .failure(let error):
            // Closed the window himself: nothing to tell him.
            if (error as? ASAuthorizationError)?.code == .canceled { wait = nil } else { refuse(.apple) }
        }
    }

    func withGoogle() async {
        guard !isWaiting else { return }
        wait = .way(.google)
        do {
            let google = try await GoogleSignInHelper.signIn()
            let request = OAuthSignInRequest(idToken: google.idToken, accessToken: google.accessToken, provider: "google")
            await enter(APIEndpoints.authGoogle, request, way: .google)
        } catch {
            let code = error as NSError
            // Closed the window himself.
            if code.domain == "com.google.GIDSignIn", code.code == -5 { wait = nil } else { refuse(.google) }
        }
    }

    private func refuse(_ way: SignInWay) {
        wait = nil
        again = { [weak self] in await self?.retry(way) }
        face = .notice(.refused(way))
    }

    private func retry(_ way: SignInWay) async {
        face = .ways
        switch way {
        case .apple: withApple()
        case .google: await withGoogle()
        case .email: open(.email)
        }
    }

    private func enter(_ endpoint: String, _ request: OAuthSignInRequest, way: SignInWay) async {
        do {
            let session: AuthSessionEnvelope = try await APIClient.shared.post(endpoint, body: request)
            await arrive(with: session)
        } catch {
            wait = nil
            show(error, way: way) { [weak self] in await self?.retry(way) }
        }
    }

    // MARK: Email

    func sendEmail() async {
        guard !isWaiting, let service else { return }
        let address = email.trimmingCharacters(in: .whitespaces)
        guard Self.looksLikeEmail(address) else {
            correction = tr("That's not a full email. Check for a typo.", "Это не вся почта. Проверь, нет ли опечатки.")
            return
        }
        guard password.count >= (isNew ? 6 : 1) else {
            correction = isNew ? tr("The password needs 6 or more characters.", "В пароле должно быть от 6 знаков.") : tr("Type the password too.", "Введи и пароль тоже.")
            return
        }
        correction = nil
        wait = .way(.email)
        let result = isNew
            ? await service.register(email: address, password: password, username: Self.name(from: address))
            : await service.login(email: address, password: password)
        switch result {
        case .success(let session):
            password = ""
            await arrive(with: session)
        case .failure(let error):
            wait = nil
            show(error, way: .email) { [weak self] in
                self?.open(.email)
                await self?.sendEmail()
            }
        }
    }

    func sendLink() async {
        guard !isWaiting, let service else { return }
        let address = email.trimmingCharacters(in: .whitespaces)
        guard Self.looksLikeEmail(address) else {
            correction = tr("That's not a full email. Check for a typo.", "Это не вся почта. Проверь, нет ли опечатки.")
            return
        }
        correction = nil
        wait = .link
        let result = await service.forgotPassword(email: address)
        wait = nil
        switch result {
        case .success:
            face = .sent
        case .failure(let error):
            show(error, way: nil) { [weak self] in
                self?.open(.lost)
                await self?.sendLink()
            }
        }
    }

    static func looksLikeEmail(_ text: String) -> Bool {
        text.range(of: #"^[^\s@]+@[^\s@]+\.[^\s@]+$"#, options: .regularExpression) != nil
    }

    /// The account's own name; nobody sees it in the game.
    static func name(from email: String) -> String {
        email.split(separator: "@").first.map(String.init) ?? "player"
    }

    // MARK: Inside

    private func arrive(with session: AuthSessionEnvelope) async {
        guard let service else { return }
        let hasHero = await service.enterAccount(with: session)
        wait = nil
        guard !hasHero else { return }
        // An account just made has nobody by rights; one that was signed in to may
        // be the wrong one.
        if isNew { forgeHero() } else { face = .notice(.noHero) }
    }

    func forgeHero() {
        guard let appState else { return }
        appState.enterGateAfterSignIn()
        appState.authPath.append(AppRoute.onboarding)
    }

    /// "Sign in another way" from an account without heroes: leave it first.
    func leaveEmptyAccount() {
        appState?.logout()
        open(.ways)
    }

    // MARK: What went wrong

    private func show(_ error: Error, way: SignInWay?, again: @escaping () async -> Void) {
        self.again = again
        guard let failure = error as? APIError else {
            // `URLSession`'s own errors come as they are.
            face = .notice(.offline)
            return
        }
        switch failure {
        case .networkError:
            face = .notice(.offline)
        case .rateLimited:
            // The server counts by the minute.
            face = .notice(.limit(until: Date().addingTimeInterval(60)))
        case .clientError(_, _, let body) where body?["code"] as? String == "ACCOUNT_BANNED":
            face = .notice(.banned)
        case .clientError(409, _, _):
            face = .notice(.taken)
        case .unauthorized where way == .email:
            face = .email
            correction = tr("Wrong email or password. If you came with Apple or Google the first time, use that button.", "Неверная почта или пароль. Если в первый раз входил через Apple или Google, жми ту кнопку.")
        case .clientError(_, let message, _) where way == .email:
            face = .email
            correction = message
        case .unauthorized, .clientError:
            face = .notice(way.map(SignInNotice.refused) ?? .server)
        default:
            face = .notice(.server)
        }
    }
}

#if DEBUG
extension TitleSignIn {
    /// A screen of the walk for pictures (`DuelPreviewView`): nothing is asked of a server.
    static func posed(_ face: Face?, wait: Wait? = nil, isNew: Bool = false, email: String = "",
                      password: String = "", correction: String? = nil) -> TitleSignIn {
        let model = TitleSignIn()
        model.face = face
        model.wait = wait
        model.isNew = isNew
        model.email = email
        model.password = password
        model.correction = correction
        return model
    }
}
#endif
