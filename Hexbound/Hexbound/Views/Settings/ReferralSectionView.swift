import SwiftUI

private struct ReferralRewardInfo: Codable {
    let gold: Int
    let gems: Int
}

private struct ReferralStatusResponse: Codable {
    let referralCode: String
    let referredBy: String?
    let referredByCode: String?
    let referredByCharacterId: String?
    let referralCount: Int
    let qualifiedCount: Int
    let maxReferrals: Int
    let referrerReward: ReferralRewardInfo
}

private struct ReferralApplyResponse: Codable {
    let success: Bool
    let bonusGold: Int
    let referredBy: String?
    let referredByCode: String?
    let referredByCharacterId: String?
}

private struct ReferralApplyErrorPayload: Decodable {
    let alreadyReferred: Bool?
    let invalidCode: Bool?
}

private struct ReferralApplyRequest: Encodable {
    let characterId: String
    let referralCode: String
}

// MARK: - Invite friends (Settings → Profile)

/// The player's invite code to copy or send, and the field for a friend's code.
struct ReferralSectionView: View {
    @Environment(AppState.self) private var appState
    @AppStorage(GameLanguage.storageKey) private var language: GameLanguage = .ofPhone

    @State private var referralCode: String?
    @State private var referralCount: Int = 0
    @State private var qualifiedCount: Int = 0
    @State private var maxReferrals: Int = 20
    @State private var reward = ReferralRewardInfo(gold: 500, gems: 10)
    @State private var alreadyReferred: Bool = false
    @State private var loadFailed: Bool = false

    @State private var friendCode: String = ""
    @State private var isApplying: Bool = false
    @State private var applyResult: ApplyResult?
    @FocusState private var friendCodeFocused: Bool

    enum ApplyResult {
        case success(bonusGold: Int)
        case alreadyReferred
        case invalidCode
        case error(String)
    }

    var body: some View {
        VStack(spacing: LayoutConstants.spaceMS) {
            words(language("Your friend reaches level 5, you get \(reward.gold) gold and \(reward.gems) gems.",
                           "Друг дойдёт до 5 уровня, и ты получишь \(reward.gold) золота и \(reward.gems) камней."))
            myCode
            SettingsHeading(language("Got a code?", "Есть код?"))
                .padding(.top, LayoutConstants.spaceSM)
            if alreadyReferred {
                words(appliedLine, ink: DarkFantasyTheme.machineGood)
            } else {
                friendCodeInput
            }
        }
        .task { await loadReferralData() }
    }

    private func words(_ text: String, ink: Color = DarkFantasyTheme.machineIvory) -> some View {
        Text(text)
            .font(language.machineText)
            .foregroundStyle(ink)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity)
    }

    // MARK: - My code

    @ViewBuilder
    private var myCode: some View {
        if let code = referralCode {
            Button {
                UIPasteboard.general.string = code
                SFXManager.shared.play(.uiTap)
                HapticManager.selection()
                appState.showToast(language("Code copied", "Код скопирован"), type: .success)
            } label: {
                Text(code)
                    .font(DarkFantasyTheme.machineCode)
                    .tracking(4)
                    .foregroundStyle(DarkFantasyTheme.machineInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.6)
                    .padding(.horizontal, LayoutConstants.spaceMS)
                    .frame(maxWidth: .infinity)
                    .frame(height: 66)
                    .background { Image(decorative: "settings-brass-wide").resizable() }
                    .contentShape(Rectangle())
            }
            .buttonStyle(.settingsKey)
            .accessibilityLabel(language("Copy code \(code)", "Скопировать код \(code)"))
            SettingsPlateButton(title: language("Share the code", "Отправить код"), plate: .enamel) {
                HapticManager.selection()
                shareReferralCode(code)
            }
            SettingsNote(tally)
        } else if loadFailed {
            SettingsNote(language("The code did not load. Check the connection.", "Код не загрузился. Проверь связь."))
            SettingsPlateButton(title: language("Try again", "Ещё раз")) {
                loadFailed = false
                Task { await loadReferralData() }
            }
        } else {
            HexPulseLoader(.compact)
                .frame(height: 66)
        }
    }

    private var tally: String {
        qualifiedCount > 0
            ? language("Invited: \(referralCount) of \(maxReferrals), at level 5: \(qualifiedCount)",
                       "Приглашено: \(referralCount) из \(maxReferrals), с 5 уровнем: \(qualifiedCount)")
            : language("Invited: \(referralCount) of \(maxReferrals)", "Приглашено: \(referralCount) из \(maxReferrals)")
    }

    // MARK: - A friend's code

    @ViewBuilder
    private var friendCodeInput: some View {
        let prompt = language("Friend's code", "Код друга")
        // Over the field: under it a refusal was below the fold and the button seemed dead.
        if let trouble {
            words(trouble, ink: DarkFantasyTheme.machineDanger)
        } else {
            words(language("Enter your friend's code and get bonus gold.", "Введи код друга и получи золото."))
        }
        HStack(spacing: LayoutConstants.spaceSM) {
            SettingsField(prompt: prompt, text: $friendCode, isFocused: $friendCodeFocused)
                .onChange(of: friendCode) { _, code in if !code.isEmpty { applyResult = nil } }
            SettingsPlateButton(title: language("Apply", "Ввести"), plate: .brassSmall) {
                friendCodeFocused = false
                Task { await applyFriendCode() }
            }
            .frame(width: 116)
            .disabled(friendCode.trimmingCharacters(in: .whitespaces).count < 4 || isApplying)
        }
    }

    private var appliedLine: String {
        if case .success(let gold) = applyResult {
            return language("Code accepted. +\(gold) gold", "Код принят. +\(gold) золота")
        }
        return language("A friend's code is already in.", "Код друга уже введён.")
    }

    private var trouble: String? {
        switch applyResult {
        case .invalidCode: language("No such code. Check it and try again.", "Такого кода нет. Проверь и введи ещё раз.")
        case .error(let message): message
        case .success, .alreadyReferred, nil: nil
        }
    }

    // MARK: - Actions

    private func loadReferralData() async {
        guard let charId = appState.currentCharacter?.id else { return }
        do {
            let response: ReferralStatusResponse = try await APIClient.shared.get(
                "/api/tutorial/referral",
                params: ["character_id": charId]
            )
            self.referralCode = response.referralCode
            self.referralCount = response.referralCount
            self.qualifiedCount = response.qualifiedCount
            self.maxReferrals = response.maxReferrals
            self.reward = response.referrerReward
            self.alreadyReferred = response.referredByCode != nil || response.referredBy != nil
            self.loadFailed = false
        } catch {
            self.loadFailed = true
        }
    }

    private func applyFriendCode() async {
        guard let charId = appState.currentCharacter?.id else { return }
        let code = friendCode.uppercased().trimmingCharacters(in: .whitespaces)
        guard code.count >= 4 else { return }

        isApplying = true
        defer { isApplying = false }

        do {
            let response: ReferralApplyResponse = try await APIClient.shared.post(
                "/api/tutorial/referral",
                body: ReferralApplyRequest(characterId: charId, referralCode: code)
            )
            applyResult = .success(bonusGold: response.bonusGold)
            alreadyReferred = true
            friendCode = ""
            appState.claimRewardConfig = buildReferralRewardConfig(bonusGold: response.bonusGold)
            await appState.reloadCharacter()
        } catch let error as APIError {
            switch error {
            case .clientError(_, let message, _):
                let payload = error.decodedResponseBody(ReferralApplyErrorPayload.self)
                if payload?.alreadyReferred == true {
                    applyResult = .alreadyReferred
                    alreadyReferred = true
                } else if payload?.invalidCode == true {
                    applyResult = .invalidCode
                } else if message.lowercased().contains("own referral") {
                    applyResult = .error(language("That is your own code.", "Это твой собственный код."))
                } else {
                    applyResult = .error(message)
                }
            default:
                applyResult = .error(error.userMessage)
            }
        } catch {
            applyResult = .error(language("No connection. Try again.", "Нет связи. Попробуй ещё раз."))
        }
    }

    private func buildReferralRewardConfig(bonusGold: Int) -> ClaimRewardConfig {
        ClaimRewardConfig(
            title: tr("Claimed!", "Забрано!"),
            subtitle: tr("Referral bonus", "Бонус за приглашение"),
            goldReward: bonusGold,
            gemsReward: 0,
            xpReward: 0,
            lootItems: []
        )
    }

    private func shareReferralCode(_ code: String) {
        let message = tr("Join me in Skargath! Use my invite code \(code) for bonus gold. Download: https://www.skargath.com", "Заходи ко мне в Skargath! Введи мой код \(code) и получи золото сверху. Скачать: https://www.skargath.com")
        let activityVC = UIActivityViewController(
            activityItems: [message],
            applicationActivities: nil
        )
        if let windowScene = UIApplication.shared.connectedScenes.first as? UIWindowScene,
           let rootVC = windowScene.windows.first?.rootViewController {
            rootVC.present(activityVC, animated: true)
        }
    }
}
