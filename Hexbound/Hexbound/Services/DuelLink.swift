import SwiftUI
import UIKit

// MARK: - Duel link
//
// "Fight me" by link (2026-12-24). A hero's duel link is
// https://www.hexboundapp.com/duel/<code>, where <code> is the hero's invite
// code. The page opens the app through hexbound://duel/<code>; a friend without
// the game installs it and taps the link again, or types the code in
// Arena → Friends (or Guild Hall → Duels, open from level 12).
//
// The duel itself is /pvp/match/start with `friend_code`: even sides, no
// rating, no gold (backend/src/lib/game/friendly-duel.ts).

enum DuelLink {
    static let scheme = "hexbound"
    private static let host = "duel"
    /// Same alphabet as `generateReferralCode` on the server.
    private static let alphabet = Set("ABCDEFGHJKLMNPQRSTUVWXYZ23456789")

    static func url(code: String) -> URL? {
        URL(string: "https://www.hexboundapp.com/duel/\(code)")
    }

    /// A code typed by hand, or nil when it can't be one.
    static func normalize(_ raw: String) -> String? {
        let code = raw.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        guard code.count == 8, code.allSatisfy({ alphabet.contains($0) }) else { return nil }
        return code
    }

    /// The code in hexbound://duel/<code>; nil for any other URL.
    static func code(from url: URL) -> String? {
        guard url.scheme?.lowercased() == scheme, url.host()?.lowercased() == host else { return nil }
        return normalize(url.lastPathComponent)
    }
}

// MARK: - Service

struct DuelLinkHero: Decodable, Equatable, Sendable {
    let id: String?
    let characterName: String
    let characterClass: String
    let level: Int
    let avatar: String?
    let maxHp: Int?
    let isOwn: Bool?
    /// He is in the game right now: the duel can be fought live. Nil from an older server.
    let online: Bool?

    // `class` is a Swift keyword; the other names follow convertFromSnakeCase.
    enum CodingKeys: String, CodingKey {
        case id, characterName
        case characterClass = "class"
        case level, avatar, maxHp, isOwn, online
    }

    var classEnum: CharacterClass { CharacterClass(rawValue: characterClass) ?? .warrior }
}

@MainActor
enum DuelLinkService {
    private struct HeroResponse: Decodable { let hero: DuelLinkHero }
    private struct CodeResponse: Decodable { let referralCode: String }

    static func hero(code: String) async throws -> DuelLinkHero {
        let response: HeroResponse = try await APIClient.shared.get(APIEndpoints.socialDuelLink, params: ["code": code])
        return response.hero
    }

    static func myCode(characterId: String) async throws -> String {
        let response: CodeResponse = try await APIClient.shared.get(
            "/api/tutorial/referral", params: ["character_id": characterId])
        return response.referralCode
    }

    /// The system share sheet with the link and the code to type by hand.
    static func share(code: String) {
        guard let url = DuelLink.url(code: code),
              let scene = UIApplication.shared.connectedScenes.compactMap({ $0 as? UIWindowScene }).first,
              var top = scene.keyWindow?.rootViewController else { return }
        while let next = top.presentedViewController { top = next }
        let text = tr("I challenge you to a duel in Skargath! Duel code: \(code)", "Вызываю тебя на дуэль в Skargath! Код дуэли: \(code)")
        let sheet = UIActivityViewController(activityItems: [text, url], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = top.view
        sheet.popoverPresentationController?.sourceRect = CGRect(
            x: top.view.bounds.midX, y: top.view.bounds.maxY, width: 0, height: 0)
        top.present(sheet, animated: true)
    }
}

// MARK: - Prompt over the hub

/// Asks "X calls you out" when a duel link was opened. It waits for the city:
/// a link opened mid-fight, on the login screen or during the first-fight
/// guide is answered once the player is back in the hub.
private struct DuelLinkPrompt: ViewModifier {
    @Environment(AppState.self) private var appState
    @Environment(GameDataCache.self) private var cache

    @State private var rival: DuelLinkHero?
    @State private var rivalCode = ""

    private var readyCode: String? {
        guard appState.currentScreen == .game, appState.mainPath.isEmpty,
              appState.currentCharacter != nil, !GuideManager.shared.isRunning else { return nil }
        return appState.pendingDuelCode
    }

    func body(content: Content) -> some View {
        content
            .task(id: readyCode) {
                guard let code = readyCode else { return }
                await load(code)
            }
            .forgedDialog(
                tr("\(rival?.characterName ?? "A Rival") Calls You Out", "\(rival?.characterName ?? "Соперник") вызывает тебя"),
                isPresented: Binding(get: { rival != nil }, set: { if !$0 { rival = nil } }),
                medal: .flag,
                message: tr("Lv.\(rival?.level ?? 1) \(rival?.classEnum.displayName ?? ""). You both fight on even stats. No rating or gold at stake.", "Ур. \(rival?.level ?? 1), \(rival?.classEnum.displayName ?? ""). Силы уравнены. Рейтинг и золото не на кону.")
                    + (rival?.online == true ? tr(" They are in the city right now: you will call them to the table and fight live.", " Соперник сейчас в городе: позовёшь к столу и сразитесь вживую.") : ""),
                actions: [
                    ForgedDialogAction(title: tr("Fight", "В бой")) { fight() },
                    .cancel(tr("Not Now", "Не сейчас")),
                ]
            )
    }

    private func load(_ code: String) async {
        do {
            let hero = try await DuelLinkService.hero(code: code)
            // Cancelled: the player left the hub, the code stays for next time.
            guard !Task.isCancelled else { return }
            appState.pendingDuelCode = nil
            if hero.isOwn == true {
                appState.showToast(tr("That's your own link", "Это твоя же ссылка"), subtitle: tr("Send it to a friend", "Отправь её другу"), type: .info)
                return
            }
            guard hero.id != nil else { return }
            rivalCode = code
            rival = hero
        } catch {
            guard !Task.isCancelled else { return }
            appState.pendingDuelCode = nil
            appState.showToast(tr("Couldn't open the duel", "Дуэль не открылась"),
                               subtitle: (error as? APIError)?.userMessage ?? tr("Check your connection", "Проверь связь"),
                               type: .error, actionLabel: tr("Retry", "Ещё раз")) {
                appState.pendingDuelCode = code
            }
        }
    }

    private func fight() {
        guard let rival, let rivalId = rival.id, let hero = appState.currentCharacter else { return }
        guard cache.interactiveCombatEnabled, !appState.interactiveCombatLocallyDisabled else {
            appState.showToast(tr("Duels are closed right now", "Дуэли сейчас закрыты"), subtitle: tr("Try again later", "Попробуй позже"), type: .info)
            return
        }
        HapticManager.heavy()
        appState.mainPath.append(AppRoute.interactiveBattle(
            characterId: hero.id,
            opponentId: rivalId,
            attackerMaxHp: hero.maxHp,
            defenderMaxHp: hero.maxHp,
            opponentType: .pvp,
            friendCode: rivalCode,
            rival: DuelRivalHint(name: rival.characterName, level: rival.level,
                                 characterClass: rival.classEnum, avatar: rival.avatar)
        ))
    }
}

extension View {
    /// Answers an opened duel link. Belongs on the hub only.
    func duelLinkPrompt() -> some View { modifier(DuelLinkPrompt()) }
}

// MARK: - Guild Hall card

/// Arena → Friends and the top of Guild Hall → Duels: my code to copy, my link to send,
/// or a friend's code to type.
struct DuelFriendCard: View {
    @Environment(AppState.self) private var appState

    let onEnterCode: () -> Void

    @State private var isLoadingCode = false
    /// My code and whose it is: the card outlives a hero switch.
    @State private var myCode: (heroId: String, code: String)?

    private var shownCode: String? {
        guard let myCode, myCode.heroId == appState.currentCharacter?.id else { return nil }
        return myCode.code
    }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceSM) {
            Text(tr("Duel a Friend", "Дуэль с другом"))
                .font(DarkFantasyTheme.cardTitle)
                .foregroundStyle(DarkFantasyTheme.goldBright)
                .accessibilityAddTraits(.isHeader)
            Text(tr("Send a link and they fight your hero on even stats. No rating or gold at stake.", "Отправь ссылку, и друг сразится с твоим героем на равных. Рейтинг и золото не на кону."))
                .font(DarkFantasyTheme.body)
                .foregroundStyle(DarkFantasyTheme.textSecondary)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            codeRow

            Button { shareLink() } label: { Text(tr("Send Duel Link", "Отправить ссылку")) }
                .buttonStyle(.primary)
                .disabled(isLoadingCode)
            Button { onEnterCode() } label: { Text(tr("Enter a Duel Code", "Ввести код дуэли")) }
                .buttonStyle(.secondary)
        }
        .padding(LayoutConstants.spaceMD)
        .frame(maxWidth: .infinity)
        .forgedPanel()
        .task(id: appState.currentCharacter?.id) { await loadCode() }
    }

    private var codeRow: some View {
        HStack(spacing: LayoutConstants.spaceSM) {
            VStack(alignment: .leading, spacing: LayoutConstants.space2XS) {
                Text(tr("Your duel code", "Твой код дуэли"))
                    .font(DarkFantasyTheme.uiLabel)
                    .foregroundStyle(DarkFantasyTheme.textSecondary)
                Text(shownCode ?? "········")
                    .font(DarkFantasyTheme.numeralLarge)
                    .tracking(2)
                    .foregroundStyle(shownCode == nil ? DarkFantasyTheme.textTertiary : DarkFantasyTheme.goldBright)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("Your duel code")
            .accessibilityValue(shownCode.map { $0.map(String.init).joined(separator: " ") } ?? "Loading")

            Spacer(minLength: LayoutConstants.spaceXS)

            Button { copyCode() } label: { Text(tr("Copy", "Скопировать")) }
                .buttonStyle(.compactPrimary)
                .disabled(shownCode == nil)
                .accessibilityLabel("Copy duel code")
        }
        .padding(.horizontal, LayoutConstants.spaceMD)
        .padding(.vertical, LayoutConstants.spaceMS)
        .forgedWell()
    }

    private func loadCode() async {
        guard shownCode == nil, let hero = appState.currentCharacter else { return }
        // Offline the row stays empty; Send Duel Link says what is wrong.
        guard let code = try? await DuelLinkService.myCode(characterId: hero.id) else { return }
        myCode = (hero.id, code)
    }

    private func copyCode() {
        guard let code = shownCode else { return }
        UIPasteboard.general.string = code
        HapticManager.success()
        appState.showToast(tr("Code copied", "Код скопирован"), subtitle: tr("Send it to your friend", "Отправь его другу"), type: .success)
    }

    private func shareLink() {
        guard !isLoadingCode, let hero = appState.currentCharacter else { return }
        isLoadingCode = true
        HapticManager.light()
        Task {
            defer { isLoadingCode = false }
            do {
                let code: String
                if let shownCode {
                    code = shownCode
                } else {
                    code = try await DuelLinkService.myCode(characterId: hero.id)
                }
                myCode = (hero.id, code)
                DuelLinkService.share(code: code)
            } catch {
                appState.showToast(tr("Couldn't make the link", "Ссылка не получилась"), subtitle: tr("Check your connection", "Проверь связь"), type: .error)
            }
        }
    }
}

// MARK: - Code dialog

/// "Enter a Duel Code" over the whole screen that shows the card. The hub asks the question
/// afterwards (DuelLinkPrompt), the same way as for an opened link.
private struct DuelCodeEntry: ViewModifier {
    @Environment(AppState.self) private var appState
    @Binding var isPresented: Bool
    @State private var typedCode = ""

    func body(content: Content) -> some View {
        content.forgedDialog(
            tr("Duel Code", "Код дуэли"),
            isPresented: $isPresented,
            medal: .key,
            message: tr("The 8-character code from your friend's message.", "Код из 8 знаков из сообщения друга."),
            field: ForgedDialogField(
                placeholder: tr("Duel code", "Код дуэли"),
                text: $typedCode,
                autocapitalization: .characters
            ),
            actions: [
                ForgedDialogAction(title: tr("Find Rival", "Найти соперника")) { open() },
                .cancel { typedCode = "" },
            ]
        )
    }

    private func open() {
        let code = DuelLink.normalize(typedCode)
        typedCode = ""
        guard let code else {
            appState.showToast(tr("That's not a duel code", "Это не код дуэли"), subtitle: tr("It has 8 letters and numbers", "В нём 8 букв и цифр"), type: .error)
            return
        }
        appState.pendingDuelCode = code
        appState.mainPath = NavigationPath()
    }
}

extension View {
    func duelCodeEntry(isPresented: Binding<Bool>) -> some View {
        modifier(DuelCodeEntry(isPresented: isPresented))
    }
}
