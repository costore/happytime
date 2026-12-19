import DeviceActivity
import ManagedSettings
import ManagedSettingsUI
import XCTest

final class ExtensionTests: XCTestCase {
    func testAppAndWebShieldsUseTheSameFamilyPrompt() {
        let appearance = ShieldAppearance()
        let app = appearance.configuration(shielding: Application(bundleIdentifier: "com.example.game"))
        let web = appearance.configuration(shielding: WebDomain(domain: "example.com"))
        for shield in [app, web] {
            XCTAssertEqual(shield.title?.text, "今日快乐额度已用完。")
            XCTAssertTrue(shield.subtitle?.text.hasPrefix("请自觉上交手机，争取明日宽大处理。") == true)
            XCTAssertEqual(shield.primaryButtonLabel?.text, "【召唤家长】")
            XCTAssertNotNil(shield.icon)
        }
    }

    func testAnExpiredShieldAlwaysUsesTheParentPrompt() throws {
        let store = try FamilyStore(directory: AppGroup.directory())
        try store.update { $0.session = PlaySession(minutes: 1, now: .now.addingTimeInterval(-65)) }
        defer { _ = try? store.update { $0.session = nil } }
        let shield = ShieldAppearance().configuration(shielding: Application(bundleIdentifier: "com.example.timed"))
        XCTAssertEqual(shield.title?.text, "今日快乐额度已用完。")
        XCTAssertEqual(shield.primaryButtonLabel?.text, "【召唤家长】")
    }

    #if targetEnvironment(simulator)
    func testSelectionPersistsAndBlocksOnlySelectedIDsAtDeadline() throws {
        let store = try FamilyStore(directory: AppGroup.directory())
        let start = Date()
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: start))
        var selection = TimedApps(scope: .selected)
        selection.samples = [.wechat, .douyin]
        try store.update { $0 = FamilyRecord(session: session, selection: selection) }
        defer { _ = try? store.update { $0 = FamilyRecord() } }

        let running = try store.read()
        XCTAssertTrue(running.shieldedApps(at: start.addingTimeInterval(1799)).isEmpty)
        let deadline = start.addingTimeInterval(1800)
        let expired = try store.refresh(at: deadline, from: session.id) { record in
            XCTAssertEqual(record.shieldedApps(at: deadline), [.wechat, .douyin])
        }
        XCTAssertTrue(expired.session?.isLocked == true)
        XCTAssertFalse(try store.read().shieldedApps(at: deadline).contains(.maps))
        try store.update { $0.session = nil }
        XCTAssertTrue(try store.read().shieldedApps(at: deadline).isEmpty)
    }

    func testWholeDevicePersistsProtectionUntilParentUnlocks() throws {
        let store = try FamilyStore(directory: AppGroup.directory())
        let now = Date()
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: now))
        var selection = TimedApps()
        XCTAssertEqual(selection.scope, .wholeDevice)
        XCTAssertTrue(selection.isValid)
        XCTAssertEqual(selection.appCount, 0)
        selection.preventRemoval = true
        try store.update { $0 = FamilyRecord(session: session, selection: selection) }
        defer { _ = try? store.update { $0 = FamilyRecord() } }

        let running = try store.read()
        XCTAssertTrue(running.shieldedApps(at: now).isEmpty)
        XCTAssertTrue(running.rule(at: now).denyAppRemoval)
        let deadline = now.addingTimeInterval(1800)
        let expired = try store.refresh(at: deadline, from: session.id) { _ in }
        XCTAssertEqual(expired.shieldedApps(at: deadline), Set(SampleApp.allCases))
        XCTAssertTrue(expired.rule(at: deadline).shieldAllCategories)
        XCTAssertTrue(expired.rule(at: deadline).denyAppRemoval)
        let unlocked = try store.update { $0.session = nil }
        XCTAssertTrue(unlocked.shieldedApps(at: deadline).isEmpty)
        XCTAssertFalse(unlocked.rule(at: deadline).denyAppRemoval)
        XCTAssertEqual(unlocked.selection?.preventRemoval, true)
    }

    func testPreviousSampleSelectionCanBeReadAfterUpgrade() throws {
        let saved = Data(#"{"selection":{"samples":["drawing","books"]}}"#.utf8)
        let old = try JSONDecoder().decode(FamilyRecord.self, from: saved)
        XCTAssertEqual(old.selection?.samples, [.drawing, .books])
        XCTAssertEqual(old.selection?.scope, .selected)
        XCTAssertEqual(old.selection?.preventRemoval, false)
        XCTAssertTrue(old.shieldedApps(at: .now).isEmpty)
    }
    #endif

    func testManagedSettingsForRunningExpiredAndReleasedDevice() throws {
        let now = Date()
        let session = try XCTUnwrap(PlaySession(minutes: 30, now: now))
        let running = AccessRule(scope: .wholeDevice, session: session, at: now, preventRemoval: true)
        XCTAssertEqual(running.removalSetting, true)
        XCTAssertNil(running.appCategories)
        XCTAssertNil(running.siteCategories)
        XCTAssertNil(running.applicationSetting(["微信", "抖音"]))

        let ended = AccessRule(scope: .wholeDevice, session: session, at: session.deadline, preventRemoval: true)
        XCTAssertEqual(ended.removalSetting, true)
        XCTAssertEqual(ended.appCategories, .all(except: []))
        XCTAssertEqual(ended.siteCategories, .all(except: []))
        XCTAssertNil(ended.applicationSetting(["微信", "抖音"]))

        let apps = AccessRule(scope: .selected, session: session, at: session.deadline)
        XCTAssertNil(apps.removalSetting)
        XCTAssertNil(apps.appCategories)
        XCTAssertNil(apps.siteCategories)
        XCTAssertEqual(apps.applicationSetting(["微信", "抖音"]), ["微信", "抖音"])
        XCTAssertNil(apps.applicationSetting(Set<String>()))

        let released = AccessRule(scope: .wholeDevice, session: nil, at: session.deadline, preventRemoval: true)
        XCTAssertNil(released.removalSetting)
        XCTAssertNil(released.appCategories)
        XCTAssertNil(released.siteCategories)
        XCTAssertNil(released.applicationSetting(["微信", "抖音"]))
    }

    func testDeadlineUses24HourClockWithPaddedMinutesAndLabelsMidnight() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let before = Date(timeIntervalSince1970: 23 * 3600)
        let sameDay = before.addingTimeInterval(187)
        let nextDay = before.addingTimeInterval(3601)
        XCTAssertEqual(FamilyCopy.endTime(sameDay, relativeTo: before, calendar: calendar), "23:03:07 结束")
        XCTAssertEqual(FamilyCopy.endTime(nextDay, relativeTo: before, calendar: calendar), "次日 00:00:01 结束")
        XCTAssertEqual(FamilyCopy.endTime(nextDay, relativeTo: nextDay, calendar: calendar), "00:00:01 结束")
    }

    func testSystemScheduleIsOneShotAndIncludesNow() throws {
        for minutes in [1, 15, 30, 90, 120, 720] {
            let now = Date()
            let session = try XCTUnwrap(PlaySession(minutes: minutes, now: now))
            let schedule = Protection.schedule(for: session)
            XCTAssertFalse(schedule.repeats)
            let interval = try XCTUnwrap(schedule.nextInterval)
            XCTAssertLessThanOrEqual(interval.start, now)
            XCTAssertGreaterThanOrEqual(interval.duration, 900)
            XCTAssertEqual(interval.end.timeIntervalSince1970,
                           ceil(now.timeIntervalSince1970) + Double(minutes * 60), accuracy: 0.1)
        }
    }

    func testShieldOpensParentAppOnlyForThePrimaryAction() {
        let handler = ShieldActionHandler()
        XCTAssertEqual(handler.response(to: .secondaryButtonPressed), .close)
        if #available(iOS 26.5, *) {
            XCTAssertEqual(handler.response(to: .primaryButtonPressed), .openParentalControlsApp)
        } else {
            XCTAssertEqual(handler.response(to: .primaryButtonPressed), .close)
        }
    }
}
