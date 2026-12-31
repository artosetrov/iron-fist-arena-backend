import SwiftUI

@MainActor @Observable
final class SettingsManager {
    static let shared = SettingsManager()

    var rememberMe: Bool {
        didSet { UserDefaults.standard.set(rememberMe, forKey: AppConstants.udRememberMe) }
    }

    /// Where the player left the music. Silencing it keeps the level.
    var bgmLevel: Float {
        didSet { UserDefaults.standard.set(bgmLevel, forKey: AppConstants.udBGMVolume) }
    }

    var sfxLevel: Float {
        didSet { UserDefaults.standard.set(sfxLevel, forKey: AppConstants.udSFXVolume) }
    }

    var isMusicMuted: Bool {
        didSet { UserDefaults.standard.set(isMusicMuted, forKey: "is_music_muted") }
    }

    var isSFXMuted: Bool {
        didSet { UserDefaults.standard.set(isSFXMuted, forKey: "is_sfx_muted") }
    }

    /// What is heard: the level, or nothing while it is silenced.
    var bgmVolume: Float { isMusicMuted ? 0 : bgmLevel }
    var sfxVolume: Float { isSFXMuted ? 0 : sfxLevel }

    var isMuted: Bool {
        didSet { UserDefaults.standard.set(isMuted, forKey: AppConstants.udIsMuted) }
    }

    /// Volume of spoken lines (NPC voice-over, onboarding narration).
    var voiceVolume: Float {
        didSet { UserDefaults.standard.set(voiceVolume, forKey: AppConstants.udVoiceVolume) }
    }

    /// NPC voice-over on/off (independent of SFX and music).
    var npcVoiceEnabled: Bool {
        didSet { UserDefaults.standard.set(npcVoiceEnabled, forKey: AppConstants.udNPCVoiceEnabled) }
    }

    var pushNotifications: Bool {
        didSet { UserDefaults.standard.set(pushNotifications, forKey: AppConstants.udPushNotifications) }
    }

    /// Which local reminders are allowed while `pushNotifications` is on.
    var remindsOfStamina: Bool {
        didSet { UserDefaults.standard.set(remindsOfStamina, forKey: "reminder_stamina") }
    }

    var remindsOfMine: Bool {
        didSet { UserDefaults.standard.set(remindsOfMine, forKey: "reminder_mine") }
    }

    /// Settings → Graphics. The renderers read the copy in `GraphicsLoad`.
    var graphics: GraphicsLoad.Choice {
        didSet {
            let store = UserDefaults.standard
            store.set(graphics.frames, forKey: "graphics.frames")
            store.set(graphics.sharpness, forKey: "graphics.sharpness")
            store.set(graphics.weather, forKey: GraphicsLoad.weatherKey)
            store.set(graphics.shake, forKey: "graphics.shake")
            store.set(graphics.crowd, forKey: "graphics.crowd")
            store.set(graphics.easesOff, forKey: "graphics.easesOff")
            // No key: the hour picks the sky.
            if let sky = graphics.sky {
                store.set(sky.rawValue, forKey: "graphics.sky")
            } else {
                store.removeObject(forKey: "graphics.sky")
            }
            GraphicsLoad.choice = graphics
        }
    }

    /// Settings → Game: the bubbles and the wax that lead to the quests (`QuestGoal`).
    var marksQuests: Bool {
        didSet { UserDefaults.standard.set(marksQuests, forKey: "map.marksQuests") }
    }

    var hapticsEnabled: Bool {
        didSet { UserDefaults.standard.set(hapticsEnabled, forKey: "hapticsEnabled") }
    }

    private init() {
        // Load from UserDefaults with defaults of 20% for audio
        self.rememberMe = UserDefaults.standard.bool(forKey: AppConstants.udRememberMe)
        self.bgmLevel = UserDefaults.standard.object(forKey: AppConstants.udBGMVolume) as? Float ?? 0.2
        self.sfxLevel = UserDefaults.standard.object(forKey: AppConstants.udSFXVolume) as? Float ?? 0.2
        self.isMuted = UserDefaults.standard.bool(forKey: AppConstants.udIsMuted)
        // Speech must sit above ducked BGM, so it defaults much louder than music/SFX.
        self.voiceVolume = UserDefaults.standard.object(forKey: AppConstants.udVoiceVolume) as? Float ?? 0.8
        self.npcVoiceEnabled = UserDefaults.standard.object(forKey: AppConstants.udNPCVoiceEnabled) as? Bool ?? true
        self.pushNotifications = UserDefaults.standard.object(forKey: AppConstants.udPushNotifications) as? Bool ?? true
        self.hapticsEnabled = UserDefaults.standard.object(forKey: "hapticsEnabled") as? Bool ?? true
        self.marksQuests = UserDefaults.standard.object(forKey: "map.marksQuests") as? Bool ?? true
        let store = UserDefaults.standard
        self.isMusicMuted = store.bool(forKey: "is_music_muted")
        self.isSFXMuted = store.bool(forKey: "is_sfx_muted")
        self.remindsOfStamina = store.object(forKey: "reminder_stamina") as? Bool ?? true
        self.remindsOfMine = store.object(forKey: "reminder_mine") as? Bool ?? true
        let usual = GraphicsLoad.Choice()
        let kept = GraphicsLoad.Choice(
            frames: store.object(forKey: "graphics.frames") as? Int ?? usual.frames,
            sharpness: store.object(forKey: "graphics.sharpness") as? Int ?? usual.sharpness,
            weather: store.object(forKey: GraphicsLoad.weatherKey) as? Bool ?? usual.weather,
            shake: store.object(forKey: "graphics.shake") as? Bool ?? usual.shake,
            crowd: store.object(forKey: "graphics.crowd") as? Bool ?? usual.crowd,
            easesOff: store.object(forKey: "graphics.easesOff") as? Bool ?? usual.easesOff,
            sky: (store.object(forKey: "graphics.sky") as? Int).flatMap(CityWeather.init(rawValue:))
        )
        self.graphics = kept
        GraphicsLoad.choice = kept
        GraphicsLoad.watchPhone()
    }
}
