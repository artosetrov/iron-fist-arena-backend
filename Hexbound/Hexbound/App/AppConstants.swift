import Foundation

enum AppConstants {

    private enum ConfigKey {
        static let environment = "HexboundEnvironment"
        static let apiBaseURL = "HexboundAPIBaseURL"
        static let supabaseProjectURL = "HexboundSupabaseProjectURL"
        static let supabaseAnonKey = "HexboundSupabaseAnonKey"
        static let googleClientID = "HexboundGoogleClientID"
        static let googleReversedClientID = "HexboundGoogleReversedClientID"
        static let sentryDSN = "HexboundSentryDSN"
    }

    // MARK: - Environment
    // Runtime environment now comes from build-time xcconfig + Info.plist.
    // Debug and Release can be wired to different backends without changing Swift code.

    enum Environment: String {
        case production
        case staging

        static var current: Environment {
            let configuredValue = AppConstants.requiredConfigValue(for: ConfigKey.environment)
            guard let parsed = Environment(rawValue: configuredValue) else {
                fatalError("Invalid HexboundEnvironment value: \(configuredValue)")
            }
            return parsed
        }
    }

    // MARK: - Backend API
    static var apiBaseURL: URL {
        let configuredValue = requiredConfigValue(for: ConfigKey.apiBaseURL)
        guard let url = URL(string: configuredValue) else {
            fatalError("Invalid HexboundAPIBaseURL: \(configuredValue)")
        }
        return url
    }

    // MARK: - Supabase
    static let supabaseProjectURL = requiredConfigValue(for: ConfigKey.supabaseProjectURL)
    static let supabaseAnonKey = requiredConfigValue(for: ConfigKey.supabaseAnonKey)
    static let supabaseAuthURL = "\(supabaseProjectURL)/auth/v1"
    static let supabaseRealtimeURL: String = {
        guard var components = URLComponents(string: supabaseProjectURL) else {
            fatalError("Invalid HexboundSupabaseProjectURL: \(supabaseProjectURL)")
        }
        components.scheme = components.scheme == "https" ? "wss" : "ws"
        components.path = "/realtime/v1/websocket"
        guard let value = components.string else {
            fatalError("Failed to build Supabase realtime URL")
        }
        return value
    }()

    // MARK: - Google Sign-In
    static let googleClientID = requiredConfigValue(for: ConfigKey.googleClientID)
    static let googleReversedClientID = requiredConfigValue(for: ConfigKey.googleReversedClientID)

    // MARK: - Networking
    static let requestTimeout: TimeInterval = 30
    static let maxRetries = 0

    // MARK: - Keychain Keys
    static let keychainAccessToken = "hexbound_access_token"
    static let keychainRefreshToken = "hexbound_refresh_token"
    static let keychainIsGuest = "hexbound_is_guest"
    static let keychainDeviceId = "hexbound_device_id"
    /// "1" while this device's guest hero may be restored silently on launch.
    /// Set by guest login, cleared only by an explicit sign-out (B44).
    static let keychainGuestOnDevice = "hexbound_guest_on_device"

    // MARK: - UserDefaults Keys
    static let udRememberMe = "remember_me"
    static let udBGMVolume = "bgm_volume"
    static let udSFXVolume = "sfx_volume"
    static let udIsMuted = "is_muted"
    static let udVoiceVolume = "voice_volume"
    static let udNPCVoiceEnabled = "npc_voice_enabled"
    static let udLanguage = "language"
    static let udPushNotifications = "push_notifications"
    static let udTutorialCompleted = "tutorial_completed_steps"
    static let udFTUECompleted = "ftue_completed_objectives"
    static let udFTUEDismissed = "ftue_dismissed"
    static let udNPCMerchantDismissed = "npc_merchant_dismissed"
    static let udNPCArenaGuideDismissed = "npc_arena_guide_dismissed"

    // MARK: - Game (DEPRECATED fallbacks)
    //
    // ⚠️ These constants are DEPRECATED fallbacks only. The real values come from
    // `/api/game/init` → `cache.gameConfig.*` and must be read cache-first with these
    // as last-resort fallbacks (see `CityMapView`, `ArenaViewModel` for pattern).
    //
    // Do NOT add new hardcoded game constants here. The `check_ios_backend_drift.sh`
    // preflight guard will block any new `static let` additions matching the forbidden
    // name pattern. New game constants belong in `backend/src/lib/game/balance.ts` and
    // must be exposed via `GameConfig` → `/api/game/init`.
    //
    // W4 Polish will remove these entirely once the SSoT migration is disk-persisted
    // and version-gated.

    // DEPRECATED: use cache.gameConfig.maxStamina — unused fallback, pending W4 removal
    static let maxStamina = 180
    /// Stamina potions of any size a hero may drink per UTC day (`STAMINA_POTION_DR.DAILY_CAP`).
    /// Set from `/api/game/init`; the figure here is for a server that does not send it.
    static var staminaPotionsPerDay = 2
    // DEPRECATED: use cache.gameConfig.freePvpPerDay — migrated 2026-04-09 (W1.D3), kept as fallback
    static let freePvpPerDay = 3
    // DEPRECATED: use cache.gameConfig.pvpStaminaCost — pending full migration in W4
    static let pvpStaminaCost = 10
    // Fallback for cache.gameConfig.firstWinGoldMult / firstWinXpMult — mirrors FIRST_WIN_BONUS
    // (used before the first /game/init, and with a server that does not send them yet)
    static let firstWinMultiplier: Double = 2
    // Fallback for cache.gameConfig.winStreakBonuses — mirrors WIN_STREAK_BONUSES
    static let winStreakBonuses: [Double] = [0, 0, 0, 0.15, 0.15, 0.3, 0.3, 0.3, 0.5, 0.5, 0.5]
    // Fallback for cache.gameConfig.staminaRegenMinutes — mirrors STAMINA.REGEN_INTERVAL_MINUTES
    static let staminaRegenMinutes = 8

    // MARK: - Public links (Settings → Legal, Premium Pass screen). Must be
    // live before App Store review: privacy, terms, and a support/contact page.
    static let privacyURL = "https://www.skargath.com/privacy"
    /// Our Terms of Service (conduct, virtual currency). The site only serves
    /// it as terms.html — /terms answered 404 on 2026-10-16.
    static let termsURL = "https://www.skargath.com/terms.html"
    /// Terms of Use (EULA) for the Premium Pass purchase screen: Apple's
    /// Standard EULA, the license agreement the app uses in App Store Connect
    /// and the one the App Store description links. Guideline 3.1.2 wants a
    /// working EULA link at the point of sale. A custom EULA would replace
    /// both this link and the ASC agreement.
    static let eulaURL = "https://www.apple.com/legal/internet-services/itunes/dev/stdeula/"
    /// The support page for the store. In the game support is a letter: `SupportLetterForm`.
    static let supportURL = "https://www.skargath.com/support"

    // MARK: - Store compliance

    /// Wagering minigames: the Shell Game, the Fortune Wheel and Fortune's
    /// Table (gold bets, a 5% table tithe).
    ///
    /// App Review refused 1.0.2 (2026-11-16, guideline 2.3.6): an app rated
    /// for simulated gambling must come from an organization account, and
    /// ours is an individual one. Until the account is an organization the
    /// store build ships WITHOUT these games and the age rating says
    /// Simulated Gambling: None.
    ///
    /// This is a compile-time constant on purpose, never a server flag:
    /// switching reviewed content back on remotely is a hidden feature
    /// (guideline 2.3.1). Re-enabling takes a new build with `true` here,
    /// `GAMBLING_MINIGAMES_ENABLED=true` on the backend, and an honest
    /// rating, submitted from the organization account.
    static let gamblingMinigamesEnabled = false

    /// Routes that open a wagering game.
    static let gamblingRoutes: Set<AppRoute> = [.shellGame, .fortuneWheel, .fortuneTable]

    // MARK: - Observability

    /// Sentry project DSN, or nil when crash reporting is intentionally off.
    ///
    /// Unlike the keys above this one is OPTIONAL: a missing or placeholder
    /// value disables Sentry instead of refusing to launch. Losing crash
    /// reports is bad; refusing to start the app over it would be worse.
    static var sentryDSN: String? {
        optionalConfigValue(for: ConfigKey.sentryDSN)
    }

    // MARK: - Bundle metadata

    static var appVersion: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "0.0.0"
    }

    static var buildNumber: String {
        Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "0"
    }

    static var bundleIdentifier: String {
        Bundle.main.bundleIdentifier ?? "com.hexbound.app"
    }

    static var isDebugBuild: Bool {
        #if DEBUG
        return true
        #else
        return false
        #endif
    }

    /// Like `requiredConfigValue`, but returns nil instead of aborting when the
    /// key is absent, blank, or still holding an `__MISSING_` placeholder.
    private static func optionalConfigValue(for key: String) -> String? {
        guard let rawValue = Bundle.main.object(forInfoDictionaryKey: key) as? String else {
            return nil
        }

        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty || value.hasPrefix("__MISSING_") {
            return nil
        }

        return value
    }

    private static func requiredConfigValue(for key: String) -> String {
        guard let rawValue = Bundle.main.object(forInfoDictionaryKey: key) as? String else {
            fatalError("Missing Info.plist value for \(key)")
        }

        let value = rawValue.trimmingCharacters(in: .whitespacesAndNewlines)
        if value.isEmpty || value.hasPrefix("__MISSING_") {
            fatalError("Unconfigured Info.plist value for \(key)")
        }

        return value
    }
}

/// Shared ISO-8601 parsers. Creating an `ISO8601DateFormatter` is expensive,
/// and these are hit from list rows and sort comparators.
enum ISODates {
    static let fractional: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()

    static let plain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    /// Server timestamps come with or without fractional seconds.
    static func parse(_ string: String) -> Date? {
        fractional.date(from: string) ?? plain.date(from: string)
    }
}
