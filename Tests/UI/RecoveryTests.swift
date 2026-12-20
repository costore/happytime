import DeviceActivity
import XCTest

#if targetEnvironment(simulator)
final class RecoveryTests: XCTestCase {
    private final class TestCenter: ActivityScheduling {
        var schedules: [DeviceActivityName: DeviceActivitySchedule] = [:]
        var activities: [DeviceActivityName] { Array(schedules.keys) }
        var started: [DeviceActivityName] = []
        var failing: DeviceActivityName?

        func startMonitoring(_ activity: DeviceActivityName, during schedule: DeviceActivitySchedule,
                             events: [DeviceActivityEvent.Name: DeviceActivityEvent]) throws {
            started.append(activity)
            if activity == failing { throw DeviceActivityCenter.MonitoringError.excessiveActivities }
            schedules[activity] = schedule
        }

        func stopMonitoring(_ activities: [DeviceActivityName]) {
            XCTAssertFalse(activities.isEmpty, "An empty stop request cancels every activity")
            for name in activities { schedules[name] = nil }
        }
    }

    func testRecoverySpansTheFullDayAndStartsAtTheOriginalDeadline() throws {
        for minutes in [10, 30, 720] {
            let now = Date()
            let session = try XCTUnwrap(PlaySession(minutes: minutes, now: now))
            let center = TestCenter()
            try Protection.register(session, center: center)
            XCTAssertEqual(center.activities.count, 3)
            XCTAssertEqual(center.schedules[Protection.name(session)]?.repeats, false)
            let recovery = try XCTUnwrap(center.schedules[DeviceActivityName("happy-time.recovery.\(session.id)")])
            let followUp = try XCTUnwrap(center.schedules[DeviceActivityName("happy-time.followup.\(session.id)")])
            for schedule in [recovery, followUp] {
                XCTAssertTrue(schedule.repeats)
                XCTAssertNil(schedule.intervalStart.day)
                XCTAssertNil(schedule.intervalEnd.year)
                let interval = try XCTUnwrap(schedule.nextInterval)
                XCTAssertEqual(interval.duration, 12 * 3600 + 60, accuracy: 0.1)
            }
            // For a 12-hour grant the previous day's recovery interval can
            // still have a minute left. The next occurrence must hit expiry.
            var start = try XCTUnwrap(recovery.nextInterval).start
            if start < now { start = start.addingTimeInterval(24 * 3600) }
            XCTAssertEqual(start, session.monitorWindow.end)
            let firstEnd = try XCTUnwrap(followUp.nextInterval).end
            XCTAssertEqual(firstEnd, session.monitorWindow.end.addingTimeInterval(60))
            for name in center.activities {
                XCTAssertEqual(Protection.sessionID(for: name), session.id)
            }
            XCTAssertNil(Protection.sessionID(for: DeviceActivityName("other.\(session.id)")))
            XCTAssertNil(Protection.sessionID(for: DeviceActivityName("happy-time.invalid.\(session.id)")))
            Protection.cancel(session, center: center)
            XCTAssertTrue(center.activities.isEmpty)
        }
    }

    func testFailedRestartPreservesPreviousMonitorsAndRepairDoesNotExtendTime() throws {
        let now = Date()
        let current = try XCTUnwrap(PlaySession(minutes: 30, now: now))
        let proposed = try XCTUnwrap(PlaySession(minutes: 60, now: now))
        let center = TestCenter()
        let unrelated = DeviceActivityName("unrelated")
        center.schedules[unrelated] = Protection.schedule(for: current)
        try Protection.register(current, center: center)
        let original = Set(center.activities)
        center.failing = DeviceActivityName("happy-time.followup.\(proposed.id)")
        XCTAssertThrowsError(try Protection.register(proposed, center: center))
        XCTAssertEqual(Set(center.activities), original)

        let primary = Protection.name(current)
        center.schedules[primary] = nil
        center.started = []
        XCTAssertTrue(Protection.repair(current, at: now.addingTimeInterval(450), center: center))
        XCTAssertEqual(center.started, [primary])
        XCTAssertEqual(center.schedules[primary]?.nextInterval?.end, current.monitorWindow.end)
        XCTAssertTrue(Protection.repair(current, at: now.addingTimeInterval(550), center: center))
        XCTAssertEqual(center.started, [primary])
        XCTAssertTrue(Protection.repair(nil, at: now, center: center))
        XCTAssertEqual(center.activities, [unrelated])
    }

    func testRepairKeepsWorkingMonitorsWhenOneFailsAndNeverRenewsExpiredGrants() throws {
        let session = try XCTUnwrap(PlaySession(minutes: 10, now: .now))
        let center = TestCenter()
        center.failing = Protection.name(session)
        XCTAssertFalse(Protection.repair(session, at: .now, center: center))
        XCTAssertEqual(center.activities.count, 2)
        center.started = []
        XCTAssertTrue(Protection.repair(session, at: session.deadline, center: center))
        XCTAssertTrue(center.started.isEmpty)
        var locked = session
        locked.expireIfDue(at: session.deadline)
        center.schedules = [:]
        XCTAssertTrue(Protection.repair(locked, at: .now, center: center))
        XCTAssertEqual(center.activities.count, 2)
        XCTAssertTrue(center.schedules.values.allSatisfy(\.repeats))
    }

    func testCallbacksBeforeDeadlineOrFromAPreviousRoundAreIgnored() throws {
        let store = try FamilyStore(directory: AppGroup.directory())
        let current = try XCTUnwrap(PlaySession(minutes: 30, now: .now))
        let older = try XCTUnwrap(PlaySession(minutes: 10, now: .now.addingTimeInterval(-720)))
        try store.update { $0 = FamilyRecord(session: current, selection: TimedApps()) }
        defer { _ = try? store.update { $0 = FamilyRecord() } }

        let monitor = ActivityMonitor()
        monitor.intervalDidStart(for: DeviceActivityName("happy-time.followup.\(current.id)"))
        monitor.intervalDidEnd(for: Protection.name(older))
        XCTAssertEqual(try store.read().session, current)
        try store.update { $0.session = older }
        monitor.intervalDidStart(for: DeviceActivityName("happy-time.recovery.\(current.id)"))
        XCTAssertEqual(try store.read().session, older)
        monitor.intervalDidEnd(for: DeviceActivityName("happy-time.followup.\(older.id)"))
        let restored = try store.read()
        XCTAssertTrue(restored.session?.isLocked == true)
        XCTAssertEqual(restored.shieldedApps(at: .now), Set(SampleApp.allCases))
    }

    // Use the test runner's own app group substitute. No main app launch or tick.
    func testFirstUseAfterPowerOffLocksTheSavedSelectionWithoutTheMainApp() throws {
        let store = try FamilyStore(directory: AppGroup.directory())
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: Date().addingTimeInterval(-3 * 86400)))
        var selection = TimedApps(scope: .selected)
        selection.samples = [.wechat, .douyin]
        selection.preventRemoval = true
        try store.update { $0 = FamilyRecord(session: session, selection: selection) }
        defer { _ = try? store.update { $0 = FamilyRecord() } }

        let callback = DeviceActivityName("happy-time.recovery.\(session.id.uuidString)")
        ActivityMonitor().intervalDidStart(for: callback)
        let restored = try store.read()
        XCTAssertEqual(restored.session?.isLocked, true)
        XCTAssertEqual(restored.session?.deadline, session.deadline)
        XCTAssertEqual(restored.shieldedApps(at: .now), [.wechat, .douyin])
        XCTAssertTrue(restored.rule(at: .now).denyAppRemoval)
        // A repeated callback must not release a lock or resurrect it after a parent ends it.
        ActivityMonitor().intervalDidEnd(for: callback)
        XCTAssertEqual(try store.read().session, restored.session)
        try store.update { $0.session = nil }
        ActivityMonitor().intervalDidStart(for: callback)
        XCTAssertNil(try store.read().session)
    }
}
#endif
