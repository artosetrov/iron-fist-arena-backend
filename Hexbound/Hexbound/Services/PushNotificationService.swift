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
        if settings.authorizationStatus == .notDetermined && pvpWins == 0 { return }
        await requestPermissionAndRegister()
    }

    /// Ask once the player has felt a win — they now have a reason to come back.
    func askAfterFirstWinIfNeeded() async {
        let settings = await UNUserNotificationCenter.current().notificationSettings()
        guard settings.authorizationStatus == .notDetermined else { return }
        // Let the victory card land before the system alert.
        try? await Task.sleep(for: .seconds(2.5))
        await requestPermissionAndRegister()
    }

    /// Request push notification permission and register with APNS.
    /// Should be called after user logs in and has a valid auth token.
    func requestPermissionAndRegister() async {
        let center = UNUserNotificationCenter.current()

        do {
            let granted = try await center.requestAuthorization(options: [.alert, .badge, .sound])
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

        let settings = await center.notificationSettings()
        permissionStatus = settings.authorizationStatus
        guard settings.authorizationStatus == .authorized || settings.authorizationStatus == .provisional else { return }

        if let delay = staminaFullIn, delay >= Self.minimumReminderDelay {
            await addReminder(
                id: Self.staminaReminderId,
                body: "Your stamina is full. The arena is waiting.",
                after: delay
            )
        }
        if let readyAt = mineReadyAt {
            let delay = readyAt.timeIntervalSinceNow
            if delay >= Self.minimumReminderDelay {
                await addReminder(
                    id: Self.mineReminderId,
                    body: "Your mine cart is full. Come collect the gold.",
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
        content.title = "Hexbound"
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
