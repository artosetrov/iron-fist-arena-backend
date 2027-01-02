import SwiftUI

/// Everything Settings can change. The volumes and switches live in
/// `SettingsManager`; this knows what else has to hear about a change.
@MainActor @Observable
final class SettingsViewModel {
    private struct DeleteAccountResponse: Decodable {
        let success: Bool
        let message: String?
    }

    enum Channel: CaseIterable, Identifiable {
        case effects, music, voices
        var id: Self { self }
        /// What a channel comes back to when it was left at nothing.
        fileprivate var usualLevel: Float { self == .voices ? 0.8 : 0.2 }
    }

    private let settings = SettingsManager.shared
    private(set) var isDeleting = false

    // MARK: - Sound

    /// 0…1, kept while the channel is silent.
    func level(_ channel: Channel) -> Double {
        switch channel {
        case .effects: Double(settings.sfxLevel)
        case .music: Double(settings.bgmLevel)
        case .voices: Double(settings.voiceVolume)
        }
    }

    func isHeard(_ channel: Channel) -> Bool {
        !settings.isMuted && !isSilenced(channel) && level(channel) > 0
    }

    var isAnythingHeard: Bool { Channel.allCases.contains { isHeard($0) } }

    func setLevel(_ level: Double, of channel: Channel) {
        keep(Float(min(max(level, 0), 1)), of: channel)
        open(channel)
        spread()
    }

    func toggle(_ channel: Channel) {
        if isHeard(channel) {
            silence(channel, true)
        } else {
            if level(channel) == 0 { keep(channel.usualLevel, of: channel) }
            open(channel)
        }
        spread()
    }

    func toggleAllSound() {
        if isAnythingHeard {
            settings.isMuted = true
        } else {
            settings.isMuted = false
            // Each was silenced by hand: the big lever still has to do something.
            if Channel.allCases.allSatisfy({ isSilenced($0) }) {
                Channel.allCases.forEach { silence($0, false) }
            }
            for channel in Channel.allCases where level(channel) == 0 {
                keep(channel.usualLevel, of: channel)
            }
        }
        spread()
    }

    /// One channel asked for while everything is off wakes that one alone.
    private func open(_ channel: Channel) {
        if settings.isMuted {
            settings.isMuted = false
            Channel.allCases.forEach { silence($0, true) }
        }
        silence(channel, false)
    }

    private func isSilenced(_ channel: Channel) -> Bool {
        switch channel {
        case .effects: settings.isSFXMuted
        case .music: settings.isMusicMuted
        case .voices: !settings.npcVoiceEnabled
        }
    }

    private func silence(_ channel: Channel, _ isSilent: Bool) {
        switch channel {
        case .effects: settings.isSFXMuted = isSilent
        case .music: settings.isMusicMuted = isSilent
        case .voices: settings.npcVoiceEnabled = !isSilent
        }
    }

    private func keep(_ level: Float, of channel: Channel) {
        switch channel {
        case .effects: settings.sfxLevel = level
        case .music: settings.bgmLevel = level
        case .voices: settings.voiceVolume = level
        }
    }

    private func spread() {
        AudioManager.shared.syncVolume()
        AmbientManager.shared.syncVolume()
        if isHeard(.effects) { AmbientManager.shared.wakeSilentZone() }
        if !isHeard(.voices) { NPCVoice.shared.stop() }
    }

    // MARK: - Game

    var vibrates: Bool {
        get { settings.hapticsEnabled }
        set {
            settings.hapticsEnabled = newValue
            if newValue { HapticManager.medium() }
        }
    }

    var reminds: Bool { settings.pushNotifications }

    var remindsOfStamina: Bool {
        get { settings.remindsOfStamina }
        set { settings.remindsOfStamina = newValue }
    }

    var remindsOfMine: Bool {
        get { settings.remindsOfMine }
        set { settings.remindsOfMine = newValue }
    }

    /// The guided tutorial from its first step, in the city; skipped trials come back too.
    func replayTutorial(_ appState: AppState) {
        guard appState.currentScreen == .game, let hero = appState.currentCharacter else { return }
        TutorialManager.shared.restoreTrials()
        GuideManager.shared.replay(heroId: hero.id)
        appState.mainPath = NavigationPath()
    }

    // MARK: - Graphics

    enum Preset: CaseIterable, Identifiable {
        case battery, balance, beauty
        var id: Self { self }

        fileprivate func applied(to choice: GraphicsLoad.Choice) -> GraphicsLoad.Choice {
            var new = choice
            switch self {
            case .battery: (new.frames, new.sharpness, new.weather) = (30, 0, false)
            case .balance: (new.frames, new.sharpness, new.weather) = (60, 1, true)
            case .beauty: (new.frames, new.sharpness, new.weather) = (60, 2, true)
            }
            return new
        }
    }

    var graphics: GraphicsLoad.Choice {
        get { settings.graphics }
        set { settings.graphics = newValue }
    }

    /// `nil`: the player's own mix.
    var preset: Preset? { Preset.allCases.first { $0.applied(to: graphics) == graphics } }

    func choose(_ preset: Preset) { graphics = preset.applied(to: graphics) }

    // MARK: - Account

    /// Settings opens from the hero's screen and from the gate; the gate has
    /// its own path and its own sign-up.
    func saveProgress(_ appState: AppState) {
        if appState.currentScreen == .game {
            appState.enqueueModal(.bindHero)
        } else {
            appState.authPath.append(AppRoute.register)
        }
    }

    func switchHero(_ appState: AppState) {
        if appState.currentScreen == .game {
            appState.switchToCharacterSelect()
        } else if !appState.authPath.isEmpty {
            appState.authPath.removeLast()
        }
    }

    /// Straight to the forge; back from it is the gate.
    func newHero(_ appState: AppState) {
        if appState.currentScreen == .game { appState.switchToCharacterSelect() }
        appState.authPath.append(AppRoute.onboarding)
    }

    func deleteAccount(_ appState: AppState) async {
        guard !isDeleting else { return }
        isDeleting = true
        defer { isDeleting = false }
        do {
            let _: DeleteAccountResponse = try await APIClient.shared.post("/api/user/delete")
            appState.logout()
            LastHero.forget()
        } catch {
            appState.showToast(tr("Failed to delete account", "Аккаунт удалить не удалось"), subtitle: error.localizedDescription, type: .error)
        }
    }
}
