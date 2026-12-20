import Combine
import Foundation
import UserNotifications

protocol ReminderScheduling {
    func allowsAlerts(askingIfNeeded: Bool) async -> Bool
    func add(_ request: UNNotificationRequest) async throws
    func removePendingNotificationRequests(withIdentifiers identifiers: [String])
    func removeDeliveredNotifications(withIdentifiers identifiers: [String])
}

extension UNUserNotificationCenter: ReminderScheduling {
    func allowsAlerts(askingIfNeeded: Bool) async -> Bool {
        let settings = await notificationSettings()
        if settings.authorizationStatus == .notDetermined, askingIfNeeded {
            return (try? await requestAuthorization(options: [.alert, .sound])) == true
        }
        return settings.authorizationStatus == .authorized && settings.alertSetting == .enabled
    }
}

/// One reminder belongs to one grant, even across language changes and relaunches.
/// The notification center owns background delivery. The active app uses a single
/// banner, including when the parent declined notifications.
@MainActor
final class FiveMinuteReminder: NSObject, ObservableObject, UNUserNotificationCenterDelegate {
    @Published private(set) var visible = false
    private var session: PlaySession?
    private let center: any ReminderScheduling
    private let defaults: UserDefaults
    private(set) var registration: Task<Void, Never>?
    private var dismissal: Task<Void, Never>?

    private var scheduled: String? {
        get { defaults.string(forKey: "fiveMinute.scheduled") }
        set { defaults.set(newValue, forKey: "fiveMinute.scheduled") }
    }
    private var presented: String? {
        get { defaults.string(forKey: "fiveMinute.presented") }
        set { defaults.set(newValue, forKey: "fiveMinute.presented") }
    }

    init(center: any ReminderScheduling = UNUserNotificationCenter.current(), defaults: UserDefaults = .standard) {
        self.center = center
        self.defaults = defaults
        super.init()
        (center as? UNUserNotificationCenter)?.delegate = self
    }

    private static func identifier(_ grant: PlaySession) -> String {
        "playtime.fiveMinute." + grant.id.uuidString
    }

    // Use the first whole second inside the reminder window so the system
    // never announces five minutes while the clock still reads 05:01.
    private static func deliveryDate(for grant: PlaySession) -> Date {
        Date(timeIntervalSince1970: ceil(grant.reminderDate.timeIntervalSince1970))
    }

    private static func request(for grant: PlaySession, language: AppLanguage) -> UNNotificationRequest {
        let content = UNMutableNotificationContent()
        content.body = language.text("只有5分钟了。")
        content.sound = .default
        let date = deliveryDate(for: grant)
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .gmt
        let parts = calendar.dateComponents([.calendar, .timeZone, .year, .month, .day, .hour, .minute, .second], from: date)
        let trigger = UNCalendarNotificationTrigger(dateMatching: parts, repeats: false)
        return UNNotificationRequest(identifier: identifier(grant), content: content, trigger: trigger)
    }

    func update(for grant: PlaySession?, language: AppLanguage = .current,
                askingIfNeeded: Bool = false, at now: Date = .now) {
        registration?.cancel()
        let live = grant.flatMap { $0.remaining(at: now) > 0 ? $0 : nil }
        if session?.id != live?.id { dismiss() }
        session = live
        if let old = scheduled, old != live.map(Self.identifier) { cancel(old) }
        guard let live else { return }

        let id = Self.identifier(live)
        guard presented != id else { return }
        if live.reminderIsDue(at: now) {
            // After a background crossing the OS has already been entrusted
            // with this alert, even if the user cleared Notification Center.
            if scheduled != id {
                presentIfDue(at: now)
            } else if now >= Self.deliveryDate(for: live) {
                // A later clock adjustment must not reschedule this grant.
                presented = id
            }
            return
        }

        registration = Task {
            let allowed = await center.allowsAlerts(askingIfNeeded: askingIfNeeded)
            guard !Task.isCancelled else { return }
            guard allowed else {
                if scheduled == id { cancel(id) }
                return
            }
            guard Date.now < live.reminderDate, presented != id else { return }
            do {
                try await center.add(Self.request(for: live, language: language))
                // Ending or restarting while add() is suspended must not
                // revive an old request. A language change reuses the same ID.
                if session?.id != live.id || presented == id {
                    cancel(id)
                } else {
                    scheduled = id
                }
            } catch {
                if !Task.isCancelled, scheduled == id { cancel(id) }
                // The foreground check works independently of notification access.
            }
        }
    }

    private func cancel(_ id: String) {
        center.removePendingNotificationRequests(withIdentifiers: [id])
        center.removeDeliveredNotifications(withIdentifiers: [id])
        if scheduled == id { scheduled = nil }
    }

    func presentIfDue(at now: Date) {
        guard let session, session.reminderIsDue(at: now) else { return }
        let id = Self.identifier(session)
        guard presented != id else { return }
        presented = id
        if scheduled == id { cancel(id) }
        visible = true
        dismissal = Task {
            do { try await Task.sleep(for: .seconds(8)) } catch { return }
            visible = false
        }
    }

    func dismiss() {
        dismissal?.cancel()
        visible = false
    }

    nonisolated func userNotificationCenter(_ center: UNUserNotificationCenter,
                                             willPresent notification: UNNotification) async -> UNNotificationPresentationOptions {
        let id = notification.request.identifier
        await handleForegroundDelivery(id)
        return []
    }

    private func handleForegroundDelivery(_ id: String) {
        guard session.map(Self.identifier) == id else { return }
        presentIfDue(at: .now)
    }
}
