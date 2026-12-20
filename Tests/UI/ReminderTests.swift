import UserNotifications
import XCTest

@MainActor
final class ReminderTests: XCTestCase {
    private final class Center: ReminderScheduling {
        var allowed = true
        var failing = false
        var asked = 0
        var pending: [String: UNNotificationRequest] = [:]
        var removed = Set<String>()
        var beforeAdd: (@MainActor () -> Void)?

        func allowsAlerts(askingIfNeeded: Bool) async -> Bool {
            if askingIfNeeded { asked += 1 }
            return allowed
        }

        func add(_ request: UNNotificationRequest) async throws {
            if failing { throw CocoaError(.fileWriteUnknown) }
            await beforeAdd?()
            pending[request.identifier] = request
        }

        func removePendingNotificationRequests(withIdentifiers ids: [String]) {
            for id in ids { pending[id] = nil }
        }

        func removeDeliveredNotifications(withIdentifiers ids: [String]) {
            removed.formUnion(ids)
        }
    }

    private let center = Center()
    private let suite = "reminder-tests." + UUID().uuidString
    private lazy var preferences = UserDefaults(suiteName: suite)!
    private func makeReminder() -> FiveMinuteReminder {
        FiveMinuteReminder(center: center, defaults: preferences)
    }

    override func tearDown() async throws {
        preferences.removePersistentDomain(forName: suite)
        try await super.tearDown()
    }

    func testLanguageChangeReplacesOneRequestAtTheSameDeadline() async throws {
        let grant = try XCTUnwrap(PlaySession(minutes: 720, now: .now))
        let reminder = makeReminder()
        for language in [AppLanguage.chinese, .english] {
            reminder.update(for: grant, language: language, askingIfNeeded: language == .chinese)
            await reminder.registration?.value
            XCTAssertEqual(center.pending.count, 1)
            let request = try XCTUnwrap(center.pending.values.first)
            let trigger = try XCTUnwrap(request.trigger as? UNCalendarNotificationTrigger)
            XCTAssertFalse(trigger.repeats)
            let time = try XCTUnwrap(trigger.nextTriggerDate())
            XCTAssertTrue(grant.reminderIsDue(at: time))
            XCTAssertLessThan(time.timeIntervalSince(grant.reminderDate), 1)
            XCTAssertEqual(request.content.body, language == .chinese ? "只有5分钟了。" : "Only 5 minutes left.")
            XCTAssertNotNil(request.content.sound)
        }
        XCTAssertEqual(center.asked, 1)
    }

    func testForegroundCrossingIsShownOnlyOnceEvenAfterDismissAndRelaunch() async throws {
        let grant = try XCTUnwrap(PlaySession(minutes: 10, now: .now))
        let reminder = makeReminder()
        reminder.update(for: grant)
        await reminder.registration?.value
        reminder.presentIfDue(at: grant.reminderDate.addingTimeInterval(-0.1))
        XCTAssertFalse(reminder.visible)
        reminder.presentIfDue(at: grant.reminderDate)
        XCTAssertTrue(reminder.visible)
        XCTAssertTrue(center.pending.isEmpty)
        reminder.dismiss()
        reminder.presentIfDue(at: grant.reminderDate.addingTimeInterval(1))
        XCTAssertFalse(reminder.visible)
        let restarted = makeReminder()
        restarted.update(for: grant, at: grant.deadline.addingTimeInterval(-20))
        XCTAssertFalse(restarted.visible)
    }

    func testBackgroundDeliveryDoesNotAlsoPresentOnResume() async throws {
        let grant = try XCTUnwrap(PlaySession(minutes: 30, now: .now))
        let reminder = makeReminder()
        reminder.update(for: grant)
        await reminder.registration?.value
        let id = try XCTUnwrap(center.pending.keys.first)
        center.pending[id] = nil // iOS delivered it while the app was closed.
        let restored = makeReminder()
        restored.update(for: grant, at: grant.reminderDate.addingTimeInterval(1))
        XCTAssertFalse(restored.visible)
        XCTAssertTrue(center.pending.isEmpty)
        let reopened = makeReminder()
        reopened.update(for: grant, at: grant.reminderDate.addingTimeInterval(-60))
        await reopened.registration?.value
        XCTAssertTrue(center.pending.isEmpty, "Moving the clock back must not schedule a second alert")
        reopened.presentIfDue(at: grant.reminderDate.addingTimeInterval(1))
        XCTAssertFalse(reopened.visible)
        restored.update(for: grant, at: grant.deadline)
        XCTAssertTrue(center.removed.contains(id))
        XCTAssertFalse(restored.visible)
    }

    func testMissingPermissionOrRegistrationFailureAllowsOneLateReminderUntilExpiry() async throws {
        for permitted in [false, true] {
            let grant = try XCTUnwrap(PlaySession(minutes: 10, now: .now))
            let reminder = makeReminder()
            center.allowed = permitted
            center.failing = true
            reminder.update(for: grant)
            await reminder.registration?.value
            XCTAssertTrue(center.pending.isEmpty)
            reminder.update(for: grant, at: grant.deadline.addingTimeInterval(-30))
            XCTAssertTrue(reminder.visible)
            reminder.update(for: grant, at: grant.deadline)
            XCTAssertFalse(reminder.visible)
            let expired = try XCTUnwrap(PlaySession(minutes: 10, now: .now.addingTimeInterval(-601)))
            reminder.update(for: expired)
            XCTAssertFalse(reminder.visible)
        }
    }

    func testRestartCancelsOnlyThePreviousReminderAndUnlockClearsTheNewOne() async throws {
        let first = try XCTUnwrap(PlaySession(minutes: 10, now: .now))
        let next = try XCTUnwrap(PlaySession(minutes: 60, now: .now))
        let reminder = makeReminder()
        reminder.update(for: first)
        await reminder.registration?.value
        let firstID = try XCTUnwrap(center.pending.keys.first)
        reminder.update(for: next)
        await reminder.registration?.value
        let nextID = try XCTUnwrap(center.pending.keys.first)
        XCTAssertEqual(center.pending.count, 1)
        XCTAssertNotEqual(firstID, nextID)
        XCTAssertTrue(center.removed.contains(firstID))
        reminder.presentIfDue(at: first.reminderDate)
        XCTAssertFalse(reminder.visible)
        reminder.update(for: nil)
        XCTAssertTrue(center.pending.isEmpty)
        XCTAssertTrue(center.removed.contains(nextID))
        reminder.presentIfDue(at: next.reminderDate)
        XCTAssertFalse(reminder.visible)
    }

    func testEndingDuringRegistrationDoesNotLeaveAPendingReminder() async throws {
        let grant = try XCTUnwrap(PlaySession(minutes: 10, now: .now))
        let reminder = makeReminder()
        center.beforeAdd = { [weak reminder] in reminder?.update(for: nil) }
        reminder.update(for: grant)
        await reminder.registration?.value
        XCTAssertTrue(center.pending.isEmpty)
        XCTAssertEqual(center.removed.count, 1)
        reminder.presentIfDue(at: grant.reminderDate)
        XCTAssertFalse(reminder.visible)
    }
}
