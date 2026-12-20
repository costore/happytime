import DeviceActivity
import ManagedSettings
import ManagedSettingsUI
import UIKit
import XCTest

final class ExtensionTests: XCTestCase {
    func testBothLanguagesIncludeTheSameKeysAndFormatArguments() throws {
        func strings(_ language: AppLanguage) throws -> [String: String] {
            let url = try XCTUnwrap(Bundle(for: ExtensionTests.self).url(
                forResource: "Localizable", withExtension: "strings",
                subdirectory: "\(language.rawValue).lproj"
            ))
            return try PropertyListDecoder().decode([String: String].self, from: Data(contentsOf: url))
        }

        let chinese = try strings(.chinese)
        let english = try strings(.english)
        XCTAssertFalse(chinese.isEmpty)
        XCTAssertEqual(Set(chinese.keys), Set(english.keys))
        for (key, value) in english {
            XCTAssertFalse(value.isEmpty, key)
            XCTAssertNil(value.range(of: #"\p{Han}"#, options: .regularExpression), key)
            let arguments = #/%(?:lld|@)/#
            XCTAssertEqual(value.matches(of: arguments).map { String($0.output) },
                           key.matches(of: arguments).map { String($0.output) }, key)
        }
    }

    func testDefaultAndSharedLanguageForSystemShieldsAndDeadlines() throws {
        let defaults = AppLanguage.preferences
        let saved = defaults.object(forKey: AppLanguage.key)
        defer { defaults.set(saved, forKey: AppLanguage.key) }
        defaults.removeObject(forKey: AppLanguage.key)
        XCTAssertEqual(AppLanguage.current, .chinese)
        let appearance = ShieldAppearance()
        let site = WebDomain(domain: "example.com")
        XCTAssertEqual(appearance.configuration(shielding: site).title?.text, "今日快乐额度已用完。")
        defaults.set("en", forKey: AppLanguage.key)
        let app = appearance.configuration(shielding: Application(bundleIdentifier: "com.example.game"))
        let web = appearance.configuration(shielding: site)
        for shield in [app, web] {
            XCTAssertEqual(shield.title?.text, "Time’s up for today!")
            XCTAssertTrue(shield.subtitle?.text.hasPrefix("Hand back the phone and we’ll put in a good word for tomorrow.") == true)
            XCTAssertEqual(shield.primaryButtonLabel?.text, "Ask a Parent")
        }
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(secondsFromGMT: 0))
        let now = Date(timeIntervalSince1970: 23 * 3600)
        XCTAssertEqual(FamilyCopy.endTime(now, relativeTo: now, calendar: calendar), "Ends at 23:00:00")
        XCTAssertEqual(FamilyCopy.endTime(now.addingTimeInterval(3601), relativeTo: now, calendar: calendar),
                       "Ends tomorrow at 00:00:01")
        XCTAssertEqual(localized("已选 \(2) 个"), "2 selected")
        XCTAssertEqual(localized("计时 \(30) 分钟"), "30 min timer")
        XCTAssertEqual(localized("请在 \(60) 秒后重试"), "Try again in 60 s")
        defaults.set("unknown", forKey: AppLanguage.key)
        XCTAssertEqual(AppLanguage.current, .chinese)
        XCTAssertEqual(appearance.configuration(shielding: site).primaryButtonLabel?.text, "【召唤家长】")
    }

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

    func testShieldStaysBrightAndLegibleInBothAppearances() throws {
        func luminance(_ color: UIColor?, _ traits: UITraitCollection) throws -> CGFloat {
            let rgb = try XCTUnwrap(color).resolvedColor(with: traits)
            var r: CGFloat = 0, g: CGFloat = 0, b: CGFloat = 0, alpha: CGFloat = 0
            XCTAssertTrue(rgb.getRed(&r, green: &g, blue: &b, alpha: &alpha))
            XCTAssertEqual(alpha, 1, accuracy: 0.001)
            func linear(_ c: CGFloat) -> CGFloat {
                c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(r) + 0.7152 * linear(g) + 0.0722 * linear(b)
        }

        let appearance = ShieldAppearance()
        let app = appearance.configuration(shielding: Application(bundleIdentifier: "com.example.game"))
        let web = appearance.configuration(shielding: WebDomain(domain: "example.com"))
        func contrast(_ a: CGFloat, _ b: CGFloat) -> CGFloat {
            (max(a, b) + 0.05) / (min(a, b) + 0.05)
        }
        for shield in [app, web] {
            XCTAssertEqual(shield.backgroundBlurStyle, .extraLight)
            for style in [UIUserInterfaceStyle.light, .dark] {
                let traits = UITraitCollection(userInterfaceStyle: style)
                let background = try luminance(shield.backgroundColor, traits)
                let button = try luminance(shield.primaryButtonBackgroundColor, traits)
                XCTAssertGreaterThan(background, 0.92)
                XCTAssertGreaterThan(button, 0.55)
                for label in [shield.title, shield.subtitle] {
                    let text = try luminance(label?.color, traits)
                    XCTAssertGreaterThanOrEqual(contrast(background, text), 4.5)
                }
                let label = try luminance(shield.primaryButtonLabel?.color, traits)
                XCTAssertGreaterThanOrEqual(contrast(button, label), 4.5)
            }
        }
    }

    func testAnExpiredShieldAlwaysUsesTheParentPrompt() throws {
        let store = try FamilyStore(directory: AppGroup.directory())
        try store.update { $0.session = PlaySession(minutes: 10, now: .now.addingTimeInterval(-605)) }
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
        let selection = TimedApps()
        XCTAssertEqual(selection.scope, .wholeDevice)
        XCTAssertTrue(selection.isValid)
        XCTAssertEqual(selection.appCount, 0)
        XCTAssertTrue(selection.preventRemoval)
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

    func testRemovalProtectionDefaultsOnForBothScopesAndRemembersOptOut() throws {
        for scope in [LimitScope.wholeDevice, .selected] {
            var selection = TimedApps(scope: scope)
            XCTAssertTrue(selection.preventRemoval)
            selection.preventRemoval = false
            let data = try JSONEncoder().encode(selection)
            var saved = try JSONDecoder().decode(TimedApps.self, from: data)
            saved.prepareForConfirmation(onChildDevice: false)
            XCTAssertFalse(saved.preventRemoval)
            saved.preventRemoval = true
            saved.prepareForConfirmation(onChildDevice: true)
            XCTAssertFalse(saved.preventRemoval)
        }
    }

    func testPreviousSampleSelectionCanBeReadAfterUpgrade() throws {
        let now = Date()
        let deadline = now.addingTimeInterval(300)
        let saved = """
        {"selection":{"samples":["drawing","books"]},
         "session":{"id":"\(UUID())","minutes":5,"deadline":\(deadline.timeIntervalSinceReferenceDate),"isLocked":false}}
        """
        var old = try JSONDecoder().decode(FamilyRecord.self, from: Data(saved.utf8))
        XCTAssertEqual(old.session?.deadline, deadline)
        XCTAssertEqual(old.session?.minutes, 5)
        XCTAssertEqual(old.selection?.samples, [.drawing, .books])
        XCTAssertEqual(old.selection?.scope, .selected)
        XCTAssertEqual(old.selection?.preventRemoval, false)
        XCTAssertTrue(old.shieldedApps(at: now).isEmpty)
        XCTAssertNil(old.rule(at: now).removalSetting)
        var draft = try XCTUnwrap(old.selection)
        draft.prepareForConfirmation(onChildDevice: false)
        XCTAssertTrue(draft.preventRemoval)
        XCTAssertNil(old.rule(at: now).removalSetting)
        old.selection = draft
        XCTAssertEqual(old.rule(at: now).removalSetting, true)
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

        let apps = AccessRule(scope: .selected, session: session, at: session.deadline, preventRemoval: false)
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
        for minutes in [10, 15, 30, 90, 120, 720] {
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
