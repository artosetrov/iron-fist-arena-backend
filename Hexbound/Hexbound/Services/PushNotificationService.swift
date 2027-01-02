import Foundation
import UserNotifications
import UIKit

/// Manages push notification permission requests, token registration with backend,
/// and notification handling.
@MainActor @Observable
final class PushNotificationService {

    private(set) var isRegistered = false
    private(set) var permissionStatus: UNAuthorizationStatus = .notDetermined

    /// Entering the game. Registers silently when the player already answered;
    /// a brand-new hero is NOT asked yet — the iOS alert used to land on top of
    /// the Daily Tribute before the player had seen the Hub (QA 2026-12-16).
    /// The first ask happens after the first Arena win (`askAfterFirstWinIfNeeded`).
    func registerOnGameEntry(pvpWins: Int) async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permissionStatus = settings.authorizationStatus
        guard SettingsManager.shared.pushNotifications else {
            // Turned off in Settings while the server could not be reached.
            if isKnownToServer { await unregisterToken() }
            return
        }
        if settings.authorizationStatus == .notDetermined {
            // Never asked yet: the in-game question goes first, and only for
            // a player who has already won a fight.
            if pvpWins > 0 { await offerSoftPromptIfDue() }
            return
        }
        await requestPermissionAndRegister()
    }

    /// Ask once the player has felt a win — they now have a reason to come back.
    func askAfterFirstWinIfNeeded() async {
        guard SettingsManager.shared.pushNotifications else { return }
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        // Let the victory card land before the system alert.
        try? await Task.sleep(for: .seconds(2.5))
        await offerSoftPromptIfDue()
    }

    /// Request push notification permission and register with APNS.
    /// Should be called after user logs in and has a valid auth token.
    func requestPermissionAndRegister() async {
        let center = UNUserNotificationCenter.current()
        // Only the first answer is an event: later calls return the stored
        // answer without showing anything.
        let firstAnswer = await center.notificationSettings().authorizationStatus == .notDetermined

        do {
            let granted = try await center.requestAuthorization(options: [.alert, .badge, .sound])
            if firstAnswer {
                AnalyticsService.shared.track(.pushPrompt, ["stage": .string(granted ? "granted" : "denied")])
            }
            if granted {
                // Register with APNS — this triggers AppDelegate.didRegisterForRemoteNotificationsWithDeviceToken
                UIApplication.shared.registerForRemoteNotifications()
            }
        } catch {
            #if DEBUG
            print("[Push] Permission request failed: \(error)")
            #endif
        }

        // Update status
        let settings = await center.notificationSettings()
        permissionStatus = settings.authorizationStatus
    }

    /// Register the device token with our backend.
    /// Called from AppDelegate when APNS token is received.
    func registerToken(_ deviceToken: Data) async {
        guard SettingsManager.shared.pushNotifications else { return }
        let tokenString = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()

        #if DEBUG
        print("[Push] Device token: \(tokenString)")
        #endif

        do {
            let _: SuccessResponse = try await APIClient.shared.post(
                APIEndpoints.pushRegister,
                body: ["platform": "ios", "token": tokenString]
            )
            isRegistered = true
            isKnownToServer = true
        } catch {
            #if DEBUG
            print("[Push] Token registration failed: \(error)")
            #endif
        }
    }

    /// Unregister token when user logs out.
    func unregisterToken() async {
        guard let tokenString = lastKnownToken else { return }
        do {
            let _: SuccessResponse = try await APIClient.shared.post(
                APIEndpoints.pushUnregister,
                body: ["token": tokenString]
            )
            isRegistered = false
            isKnownToServer = false
        } catch {
            #if DEBUG
            print("[Push] Token unregistration failed: \(error)")
            #endif
        }
    }

    /// Check current notification permission status.
    func checkPermissionStatus() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permissionStatus = settings.authorizationStatus
    }

    // MARK: - Token Storage

    private var lastKnownToken: String? {
        get { UserDefaults.standard.string(forKey: "push_device_token") }
        set { UserDefaults.standard.set(newValue, forKey: "push_device_token") }
    }

    /// Store token for later unregister use.
    func storeToken(_ deviceToken: Data) {
        lastKnownToken = deviceToken.map { String(format: "%02.2hhx", $0) }.joined()
    }

    /// The server may still hold this phone's token. Installs from before
    /// this flag had no way to turn notifications off, so a token means yes.
    private var isKnownToServer: Bool {
        get { UserDefaults.standard.object(forKey: "push_token_at_server") as? Bool ?? (lastKnownToken != nil) }
        set { UserDefaults.standard.set(newValue, forKey: "push_token_at_server") }
    }

    // MARK: - The switch in Settings

    /// Off: nothing comes, neither from the phone nor from the server.
    /// On: asks iOS if it was never asked, then registers again.
    func setNotifications(on isOn: Bool) async {
        SettingsManager.shared.pushNotifications = isOn
        if isOn {
            await requestPermissionAndRegister()
        } else {
            cancelReminders()
            await unregisterToken()
            // Turned back on while the server was answering.
            if SettingsManager.shared.pushNotifications { await requestPermissionAndRegister() }
        }
    }

    // MARK: - Asking in the game first

    /// True while the in-game "want reminders?" question is on screen.
    var isSoftPromptPresented = false

    private static let softPromptLastAskedKey = "push_soft_prompt_last_asked"
    private static let softPromptAskCountKey = "push_soft_prompt_ask_count"
    private static let softPromptMaxAsks = 3
    private static let softPromptMinInterval: TimeInterval = 3 * 24 * 60 * 60

    /// Shows the game's own question before the system alert. iOS shows an
    /// app's permission alert once; a "Not now" here keeps that one chance
    /// for a later ask (three asks at most, three days apart).
    func offerSoftPromptIfDue() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        permissionStatus = settings.authorizationStatus
        guard settings.authorizationStatus == .notDetermined, !isSoftPromptPresented else { return }

        let defaults = UserDefaults.standard
        let asked = defaults.integer(forKey: Self.softPromptAskCountKey)
        guard asked < Self.softPromptMaxAsks else { return }
        if let last = defaults.object(forKey: Self.softPromptLastAskedKey) as? Date,
           Date().timeIntervalSince(last) < Self.softPromptMinInterval {
            return
        }
        defaults.set(Date(), forKey: Self.softPromptLastAskedKey)
        defaults.set(asked + 1, forKey: Self.softPromptAskCountKey)
        isSoftPromptPresented = true
        AnalyticsService.shared.track(.pushPrompt, ["stage": "asked", "ask": .int(asked + 1)])
    }

    /// The player said yes in the game: now show the system alert.
    func acceptSoftPrompt() async {
        isSoftPromptPresented = false
        await requestPermissionAndRegister()
    }

    /// The player said not now: the system alert stays unused.
    func declineSoftPrompt() {
        isSoftPromptPresented = false
    }

    // MARK: - Local reminders

    private static let staminaReminderId = "reminder.stamina_full"
    private static let mineReminderId = "reminder.mine_ready"
    private static var reminderIds: [String] { [staminaReminderId, mineReminderId] }

    /// A reminder sooner than this after leaving is noise.
    private static let minimumReminderDelay: TimeInterval = 30 * 60

    /// Schedules "come back" reminders when the app goes to the background.
    /// They are local notifications: no server and no APNs key, only the
    /// permission the player already gave. The texts match the server's
    /// automatic pushes (backend/src/lib/push/reengage.ts).
    func scheduleReminders(staminaFullIn: TimeInterval?, mineReadyAt: Date?) async {
        let center = UNUserNotificationCenter.current()
        center.removePendingNotificationRequests(withIdentifiers: Self.reminderIds)

        let wishes = SettingsManager.shared
        guard wishes.pushNotifications else { return }

        let settings = await center.notificationSettings()
        permissionStatus = settings.authorizationStatus
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        if wishes.remindsOfStamina, let delay = staminaFullIn, delay >= Self.minimumReminderDelay {
            await addReminder(
                id: Self.staminaReminderId,
                body: tr("Your stamina is full. The arena is waiting.", "Выносливость восстановилась. Арена ждёт."),
                after: delay
            )
        }
        if wishes.remindsOfMine, let readyAt = mineReadyAt {
            let delay = readyAt.timeIntervalSinceNow
            if delay >= Self.minimumReminderDelay {
                await addReminder(
                    id: Self.mineReminderId,
                    body: tr("Your mine cart is full. Come collect the gold.", "Вагонетка полна. Приходи за золотом."),
                    after: delay
                )
            }
        }
    }

    /// Drops pending reminders: the player is back in the game.
    func cancelReminders() {
        UNUserNotificationCenter.current().removePendingNotificationRequests(withIdentifiers: Self.reminderIds)
    }

    private func addReminder(id: String, body: String, after delay: TimeInterval) async {
        let content = UNMutableNotificationContent()
        content.title = tr("Skargath", "Скаргат")
        content.body = body
        content.sound = .default
        let trigger = UNTimeIntervalNotificationTrigger(timeInterval: delay, repeats: false)
        let request = UNNotificationRequest(identifier: id, content: content, trigger: trigger)
        do {
            try await UNUserNotificationCenter.current().add(request)
        } catch {
            #if DEBUG
            print("[Push] Reminder \(id) not scheduled: \(error)")
            #endif
        }
    }
}
